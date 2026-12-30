#  _   _ _        ____             _
# | \ | (_)_  __ | __ )  __ _  ___| | ___   _ _ __  ___
# |  \| | \ \/ / |  _ \ / _` |/ __| |/ / | | | '_ \/ __|
# | |\  | |>  <  | |_) | (_| | (__|   <| |_| | |_) \__ \
# |_| \_|_/_/\_\ |____/ \__,_|\___|_|\_\\__,_| .__/|___/
#                                            |_|
# ------------------------------------------------------
# Nix backups module by lPhiNix
#
# Provides restic backups to Filen with consistent database dumps,
# retention, integrity checks and a daily systemd timer.
#
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.backups;
  host = config.networking.hostName;
  stagingDir = "/var/lib/restic/dumps";
  sqlite3 = "${pkgs.sqlite}/bin/sqlite3";

  backedUpDatasets = lib.filterAttrs (_: ds: ds.backup) config.modules.storage.datasets;
  dasPaths = lib.mapAttrsToList (_: ds: ds.mountpoint) backedUpDatasets;
  dasMountUnits = lib.mapAttrsToList (_: ds: ds.mountUnit) backedUpDatasets;

  hasSqlite = cfg.sqlite != {} || cfg.sqliteDirs != {};
  hasPostgres = cfg.postgresDatabases != [];

  prepareScript = ''
    #!${pkgs.bash}/bin/bash
    set -euo pipefail

    mkdir -p ${stagingDir}
    rm -rf ${stagingDir}/*

    ${lib.optionalString hasSqlite ''
      dump_sqlite() {
        src="$1"
        dest="$2"
        if [ -f "$src" ]; then
          echo "dumping sqlite: $src -> $dest"
          ${sqlite3} "$src" ".timeout 5000" ".backup '$dest'"
        fi
      }
    ''}

    ${lib.optionalString hasPostgres ''
      # PostgreSQL: dump roles and each declared database consistently.
      runuser -u postgres -- pg_dumpall --globals-only > ${stagingDir}/postgresql-globals.sql
      ${lib.concatMapStringsSep "\n" (db: ''
          runuser -u postgres -- pg_dump -Fc ${lib.escapeShellArg db} > ${lib.escapeShellArg "${stagingDir}/postgresql-${db}.dump"}
        '')
        cfg.postgresDatabases}
    ''}

    ${lib.optionalString (cfg.sqlite != {}) (
      lib.concatStringsSep "\n" (lib.mapAttrsToList (name: db: ''
          dump_sqlite ${lib.escapeShellArg db} ${lib.escapeShellArg "${stagingDir}/sqlite-${name}.sqlite"}
        '')
        cfg.sqlite)
    )}

    ${lib.optionalString (cfg.sqliteDirs != {}) (
      lib.concatStringsSep "\n" (lib.mapAttrsToList (name: dir: ''
          if [ -d ${lib.escapeShellArg dir.path} ]; then
            find ${lib.escapeShellArg dir.path} -maxdepth ${toString dir.depth} -type f \( -name '*.db' -o -name '*.sqlite' \) -print0 |
              while IFS= read -r -d "" db; do
                dump_sqlite "$db" "${stagingDir}/${name}-$(basename "$db")"
              done
          fi
        '')
        cfg.sqliteDirs)
    )}
  '';
in {
  options.modules.backups = {
    enable = lib.mkEnableOption "Restic to Filen";

    paths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Additional paths (state on NVMe) to include in backups.";
    };

    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Extra patterns to exclude from the backup.";
    };

    sqlite = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "SQLite databases to dump: dump name -> database path.";
    };

    sqliteDirs = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          path = lib.mkOption {type = lib.types.str;};
          depth = lib.mkOption {
            type = lib.types.int;
            default = 1;
          };
        };
      });
      default = {};
      description = "Directories to scan for SQLite databases to dump.";
    };

    postgresDatabases = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "PostgreSQL databases to dump with pg_dump.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [pkgs.restic pkgs.rclone];

    services.restic.backups = {
      ${host} = {
        initialize = true;
        repository = "rclone:filen:backups/${host}/restic";
        passwordFile = "/var/lib/restic/restic-password";
        rcloneConfigFile = "/var/lib/restic/rclone.conf";

        paths = dasPaths ++ [stagingDir] ++ cfg.paths;
        exclude = cfg.exclude;

        backupPrepareCommand = prepareScript;
        backupCleanupCommand = ''
          rm -rf ${stagingDir}/*
        '';

        extraBackupArgs = ["--tag" host];

        pruneOpts = [
          "--keep-daily 7"
          "--keep-weekly 4"
          "--keep-monthly 6"
        ];

        checkOpts = ["--read-data-subset=1%"];

        timerConfig = {
          OnCalendar = "03:30";
          RandomizedDelaySec = "30min";
          Persistent = true;
        };
      };
    };

    # The backup job needs the DAS mounted and the tools used by the dump
    # script (including rclone for the rclone: repository backend).
    systemd.services."restic-backups-${host}" = {
      after =
        dasMountUnits
        ++ lib.optional hasPostgres "postgresql.service";
      requires =
        dasMountUnits
        ++ lib.optional hasPostgres "postgresql.service";
      path =
        (with pkgs; [
          rclone
          coreutils
          bash
        ])
        ++ lib.optional hasSqlite pkgs.sqlite
        ++ lib.optional hasPostgres config.services.postgresql.package
        ++ lib.optional hasPostgres pkgs.util-linux
        ++ lib.optional (cfg.sqliteDirs != {}) pkgs.findutils;
    };

    systemd.tmpfiles.rules = [
      "d /var/lib/restic 0700 root root -"
      "d ${stagingDir} 0700 root root -"
    ];
  };
}
