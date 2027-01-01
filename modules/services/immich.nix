#    _  ___        ____            _     __
#   / |/ (_)_ __  /  _/_ _  __ _  (_)___/ /
#  /    / /\ \ / _/ //  ' \/  ' \/ / __/ _ \
# /_/|_/_//_\_\ /___/_/_/_/_/_/_/_/\__/_//_/
# ------------------------------------------
# Immich nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: let
  dataDir = "/srv/gallery";
  port = 2283;
in {
  options.modules.services.immich.enable =
    lib.mkEnableOption "Immich";

  config = lib.mkIf config.modules.services.immich.enable {
    services.immich = {
      enable = true;
      mediaLocation = dataDir; # DAS
      host = "0.0.0.0";
      port = port;
      openFirewall = false;

      # AMD Radeon 780M via VAAPI.
      accelerationDevices = ["/dev/dri/renderD128"];
    };

    modules.storage.datasets.gallery = {
      mountpoint = dataDir;
      services = ["immich-server"];
    };

    modules.backups.paths = ["/var/lib/immich"];
    modules.backups.exclude = ["/var/lib/immich/cache"];
    modules.backups.postgresDatabases = ["immich"];

    modules.proxy.routes.gallery = {
      subdomain = "immich";
      port = port;
    };

    systemd.tmpfiles.rules = [
      "d ${dataDir} 0700 immich immich -"
    ];

    # Let Immich use the GPU render nodes.
    users.users.immich.extraGroups = ["render" "video"];

    # PostgreSQL and Redis live on the NVMe and can start independently;
    # the machine learning worker follows nas.target.
    systemd.services.immich-machine-learning = lib.mkIf config.services.immich.machine-learning.enable {
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target"];
    };
  };
}
