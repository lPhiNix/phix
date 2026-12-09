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
  ...
}: {
  options.modules.storage.enable = lib.mkEnableOption "Storage (ZFS)";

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
  };
}
