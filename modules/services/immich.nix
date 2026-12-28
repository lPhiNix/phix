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
}: {
  options.modules.services.immich.enable =
    lib.mkEnableOption "Immich";

  config = lib.mkIf config.modules.services.immich.enable {
    services.immich = {
      enable = true;
      mediaLocation = "/srv/gallery"; # DAS
      host = "0.0.0.0";
      port = 2283;
      openFirewall = true;

      # AMD Radeon 780M via VAAPI.
      accelerationDevices = ["/dev/dri/renderD128"];
    };

    modules.storage.datasets.gallery.mountpoint = "/srv/gallery";

    systemd.tmpfiles.rules = [
      "d /srv/gallery 0700 immich immich -"
    ];

    # Let Immich use the GPU render nodes.
    users.users.immich.extraGroups = ["render" "video"];

    # Tied to its dataset: requires srv-gallery.mount. PostgreSQL and Redis
    # live on the NVMe and can start independently.
    systemd.services.immich-server = {
      wantedBy = lib.mkForce ["nas.target" "srv-gallery.mount"];
      partOf = ["nas.target"];
      requires = ["srv-gallery.mount"];
      after = ["srv-gallery.mount"];
    };

    systemd.services.immich-machine-learning = lib.mkIf config.services.immich.machine-learning.enable {
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target"];
    };
  };
}
