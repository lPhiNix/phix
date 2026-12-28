#  _   _ _        ____  _
# | \ | (_)_  __ / ___|| |_ ___  _ __ __ _  __ _  ___
# |  \| | \ \/ / \___ \| __/ _ \| '__/ _` |/ _` |/ _ \
# | |\  | |>  <   ___) | || (_) | | | (_| | (_| |  __/
# |_| \_|_/_/\_\ |____/ \__\___/|_|  \__,_|\__, |\___|
#                                          |___/
# ----------------------------------------------------
# Nix storage module by lPhiNix
#
# Provides ZFS-backed storage for hosts with an encrypted DAS.
#
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.storage;

  # /srv/music -> srv-music.mount
  mountUnitFor = ds: "${lib.replaceStrings ["/"] ["-"] (lib.removePrefix "/" ds.mountpoint)}.mount";

  datasets = lib.mapAttrsToList (name: ds: ds // {inherit name;}) cfg.datasets;
  mountUnits = map mountUnitFor datasets;

  keyFile = "/var/lib/nas/das.key";
in {
  options.modules.storage = {
    enable = lib.mkEnableOption "Storage (ZFS)";

    datasets = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options.mountpoint = lib.mkOption {
          type = lib.types.str;
          description = "Mount point of the dataset under tank.";
        };
      });
      default = {};
      description = "ZFS datasets that must exist on the encrypted DAS.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.supportedFilesystems = ["zfs"];
    boot.zfs.forceImportRoot = false;
    boot.zfs.extraPools = ["tank"];

    # HDDs in the DAS: TRIM is not useful.
    services.zfs.trim.enable = false;

    services.zfs.autoScrub.enable = true;

    # LUKS volumes of the DAS. `noauto` keeps them out of cryptsetup.target:
    # the udev rules below start them whenever the disks show up.
    environment.etc.crypttab = {
      enable = true;
      text = ''
        das1 /dev/disk/by-partlabel/disk-das1-luks ${keyFile} luks,discard,noauto
        das2 /dev/disk/by-partlabel/disk-das2-luks ${keyFile} luks,discard,noauto
      '';
    };

    services.udev.extraRules = ''
      # Open the DAS LUKS volumes as soon as their partitions appear (at boot
      # or when the DAS is powered on later).
      ACTION=="add", SUBSYSTEM=="block", ENV{ID_PART_ENTRY_NAME}=="disk-das1-luks", ENV{SYSTEMD_WANTS}+="systemd-cryptsetup@das1.service"
      ACTION=="add", SUBSYSTEM=="block", ENV{ID_PART_ENTRY_NAME}=="disk-das2-luks", ENV{SYSTEMD_WANTS}+="systemd-cryptsetup@das2.service"

      # Once the LUKS mapping exists, import the pool and start the DAS services.
      # device-mapper emits "change" when cryptsetup creates the mapping.
      ACTION=="add|change", SUBSYSTEM=="block", ENV{DM_NAME}=="das1", ENV{SYSTEMD_WANTS}+="zfs-import-tank.service nas.target"
      ACTION=="add|change", SUBSYSTEM=="block", ENV{DM_NAME}=="das2", ENV{SYSTEMD_WANTS}+="zfs-import-tank.service nas.target"
    '';

    # Directory that holds the DAS keyfile on the encrypted root.
    systemd.tmpfiles.rules = [
      "d /var/lib/nas 0700 root root -"
    ];

    # Services that need the encrypted DAS join this target.
    systemd.targets.nas = {
      description = "Services that require the encrypted DAS";
      wantedBy = [];
    };

    # One systemd mount unit per dataset. `noauto` keeps them out of
    # local-fs.target: each mount unit is started on demand by the services
    # that require it (which in turn pulls zfs-import-tank.service).
    fileSystems = lib.listToAttrs (
      map (ds:
        lib.nameValuePair ds.mountpoint {
          device = "tank/${ds.name}";
          fsType = "zfs";
          options = ["noauto"];
        })
      datasets
    );

    # Clean shutdown: mounts stop before preStop exports the pool, and this
    # unit stops before cryptsetup closes the LUKS mappings. It must be active
    # during runtime: systemd orders stop jobs, but a unit started at shutdown
    # always runs after the stop jobs.
    systemd.services.zfs-export-tank = {
      description = "Export ZFS pool \"tank\" on shutdown";
      wantedBy = ["multi-user.target"];
      conflicts = ["shutdown.target"];
      before = ["shutdown.target"] ++ mountUnits;
      after = [
        "systemd-cryptsetup@das1.service"
        "systemd-cryptsetup@das2.service"
      ];
      unitConfig.DefaultDependencies = false;
      path = [pkgs.zfs pkgs.coreutils];
      script = "true";
      preStop = ''
        if zpool list -H -o name tank >/dev/null 2>&1; then
          sync
          zpool export tank
        fi
      '';
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
    };

    # The pool is imported with `zpool import -N` (no mounting), so systemd
    # owns every mount. Create missing datasets as legacy from systemd and
    # apply tmpfiles once the datasets are available.
    systemd.services.nas-datasets = {
      description = "Create missing DAS datasets";
      requiredBy = mountUnits;
      before = mountUnits;
      after = ["zfs-import-tank.service"];
      requires = ["zfs-import-tank.service"];
      # Same as zfs-import-tank: no implicit default dependencies, otherwise
      # the ordering against sysinit/local-fs.target creates a cycle at
      # shutdown and breaks the stop order (export must precede cryptsetup).
      unitConfig.DefaultDependencies = false;
      path = [pkgs.zfs pkgs.coreutils pkgs.systemd];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        ${lib.concatStringsSep "\n" (map (ds: ''
            if zfs list "tank/${ds.name}" >/dev/null 2>&1; then
              if [ "$(zfs get -H -o value mountpoint "tank/${ds.name}")" != "legacy" ]; then
                echo "  tank/${ds.name}: mountpoint -> legacy"
                zfs set mountpoint=legacy "tank/${ds.name}"
              fi
            else
              echo "  tank/${ds.name}: creating"
              zfs create -o mountpoint=legacy "tank/${ds.name}"
            fi
          '')
          datasets)}
        systemd-tmpfiles --create
      '';
    };
  };
}
