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
}: let
  dataDir = "/srv/cinema";
  port = 8096;
in {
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

    modules.storage.datasets.cinema = {
      mountpoint = dataDir;
      services = ["jellyfin"];
    };

    modules.backups.paths = ["/var/lib/jellyfin"];
    modules.backups.exclude = [
      "/var/lib/jellyfin/cache"
      "/var/lib/jellyfin/log"
      "/var/lib/jellyfin/transcodes"
      "/var/lib/jellyfin/data/*.db*"
    ];
    modules.backups.sqliteDirs.jellyfin = {path = "/var/lib/jellyfin/data";};

    modules.proxy.routes.cinema = {
      subdomain = "jellyfin";
      port = port;
    };

    # Copy media as the primary user; Jellyfin reads it through the group.
    systemd.tmpfiles.rules = [
      "d ${dataDir} 2775 ${config.myConfig.username} jellyfin -"
    ];
  };
}
