#    _  ___           __    ____     ____
#   / |/ (_)_ __  __ / /__ / / /_ __/ _(_)__
#  /    / /\ \ / / // / -_) / / // / _/ / _ \
# /_/|_/_//_\_\  \___/\__/_/_/\_, /_//_/_//_/
#                            /___/
# -------------------------------------------
# Jellyfin nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: {
  options.modules.services.jellyfin.enable =
    lib.mkEnableOption "Jellyfin";

  config = lib.mkIf config.modules.services.jellyfin.enable {
    services.jellyfin = {
      enable = true;
      openFirewall = true; # 8096 (HTTP) + 8920 + discovery 1900/7359 UDP

      # AMD Radeon 780M via VAAPI. The module writes encoding.xml on first
      # start with these settings.
      hardwareAcceleration = {
        enable = true;
        type = "vaapi";
        device = "/dev/dri/renderD128";
      };

      transcoding = {
        enableHardwareEncoding = true;
        hardwareEncodingCodecs = {
          hevc = true;
          av1 = true;
        };
        hardwareDecodingCodecs = {
          h264 = true;
          hevc = true;
          vp9 = true;
          av1 = true;
          hevc10bit = true;
        };
      };
    };

    # Access to the /dev/dri/renderD128 node (alongside the module's DeviceAllow).
    users.users.jellyfin.extraGroups = ["render" "video"];

    modules.storage.datasets.cinema.mountpoint = "/srv/cinema";

    # Copy media as the primary user; Jellyfin reads it through the group.
    systemd.tmpfiles.rules = [
      "d /srv/cinema 2775 ${config.myConfig.username} jellyfin -"
    ];

    # Jellyfin belongs to the services grouped in nas.target: nas-unlock starts
    # it once the DAS is mounted and nas-lock stops it before exporting.
    systemd.services.jellyfin = {
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target"];

      # Never start Jellyfin on top of an unmounted /srv/cinema.
      unitConfig.ConditionPathIsMountPoint = "/srv/cinema";
    };
  };
}
