#  _   _ _        ____  _
# | \ | (_)_  __ / ___|| |_ ___  _ __ __ _  __ _  ___
# |  \| | \ \/ / \___ \| __/ _ \| '__/ _` |/ _` |/ _ \
# | |\  | |>  <   ___) | || (_) | | | (_| | (_| |  __/
# |_| \_|_/_/\_\ |____/ \__\___/|_|  \__,_|\__, |\___|
#                                          |___/
# ----------------------------------------------------
# Nix storage module by lPhiNix
#
# Provides ZFS-backed storage for hosts with a DAS: filesystem support,
# pool import policy, TRIM and periodic scrubbing.
#
{
  config,
  lib,
  pkgs,
  ...
}: {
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

  config = lib.mkIf config.modules.storage.enable {
    boot.supportedFilesystems = ["zfs"];
    boot.zfs.forceImportRoot = false;

    # HDDs in the DAS: TRIM is not useful.
    services.zfs.trim.enable = false;

    services.zfs.autoScrub.enable = true;

    # Services that need the encrypted DAS join this target. nas-unlock starts
    # it after mounting the pool; nas-lock stops it before exporting the pool.
    systemd.targets.nas = {
      description = "Services that require the encrypted DAS";
      wantedBy = [];
    };

    # Create the datasets declared by each service module. nas-unlock starts
    # this unit before nas.target.
    systemd.services.nas-datasets = {
      description = "Create missing DAS datasets";
      wantedBy = ["nas.target"];
      before = ["nas.target"];
      path = [pkgs.zfs pkgs.coreutils pkgs.systemd];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: ds: ''
            if ! zfs list "tank/${name}" >/dev/null 2>&1; then
              echo "  tank/${name}: creating"
              zfs create -o "mountpoint=${ds.mountpoint}" "tank/${name}"
            fi
          '')
          config.modules.storage.datasets)}
        systemd-tmpfiles --create
      '';
    };
  };
}
