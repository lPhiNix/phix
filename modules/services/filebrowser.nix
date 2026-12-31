#    _  ___        _____ __    ___
#   / |/ (_)_ __  / __(_) /__ / _ )_______ _    _____ ___ ____
#  /    / /\ \ / / _// / / -_) _  / __/ _ \ |/|/ (_-</ -_) __/
# /_/|_/_//_\_\ /_/ /_/_/\__/____/_/  \___/__,__/___/\__/_/
# ------------------------------------------------------------
# FileBrowser Quantum nix service module by lPhiNix
#
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.services.filebrowser;
  musicDir = "/srv/music";
  cinemaDir = "/srv/cinema";
  port = 8081;

  settings = {
    http.port = port;

    server.sources = [
      {path = musicDir;}
      {path = cinemaDir;}
    ];
  };

  configFile = (pkgs.formats.yaml {}).generate "filebrowser-config.yaml" settings;
in {
  options.modules.services.filebrowser.enable =
    lib.mkEnableOption "FileBrowser Quantum";

  config = lib.mkIf cfg.enable {
    users.users.filebrowser = {
      isSystemUser = true;
      group = "filebrowser";
      home = "/var/lib/filebrowser";
    };
    users.groups.filebrowser = {};

    # Write access to the DAS folders consumed by Navidrome and Jellyfin.
    users.users.filebrowser.extraGroups = ["navidrome" "jellyfin"];

    networking.firewall.allowedTCPPorts = [port];

    modules.storage.datasets.music = {
      mountpoint = musicDir;
      services = ["filebrowser"];
    };

    modules.storage.datasets.cinema = {
      mountpoint = cinemaDir;
      services = ["filebrowser"];
    };

    modules.backups.paths = ["/var/lib/filebrowser"];
    modules.backups.exclude = [
      "/var/lib/filebrowser/tmp"
      "/var/lib/filebrowser/filebrowser.sqlite*"
    ];
    modules.backups.sqlite.filebrowser = "/var/lib/filebrowser/filebrowser.sqlite";

    modules.proxy.routes.files = {
      subdomain = "filebrowser";
      port = port;
    };

    systemd.services.filebrowser = {
      description = "FileBrowser Quantum";
      after = ["network.target"];

      environment.FILEBROWSER_CONFIG = "${configFile}";

      # ffmpeg for video thumbnails.
      path = [pkgs.ffmpeg-headless];

      serviceConfig = {
        User = "filebrowser";
        Group = "filebrowser";
        WorkingDirectory = "/var/lib/filebrowser";
        StateDirectory = "filebrowser";
        ExecStart = "${lib.getExe pkgs.filebrowser-quantum}";

        ReadWritePaths = [musicDir cinemaDir];
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        NoNewPrivileges = true;

        # Uploads must stay readable by the navidrome/jellyfin groups.
        UMask = "0002";

        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
