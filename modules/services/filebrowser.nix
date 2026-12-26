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

  settings = {
    http.port = 8081;

    server.sources = [
      {path = "/srv/music";}
      {path = "/srv/cinema";}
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

    networking.firewall.allowedTCPPorts = [8081];

    # Filebrowser belongs to the services grouped in nas.target: nas-unlock
    # starts it once the DAS is mounted and nas-lock stops it before exporting.
    systemd.services.filebrowser = {
      description = "FileBrowser Quantum";
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target" "network.target"];

      # Never start FileBrowser unless both DAS folders it serves are mounted.
      unitConfig.ConditionPathIsMountPoint = ["/srv/music" "/srv/cinema"];

      environment.FILEBROWSER_CONFIG = "${configFile}";

      # ffmpeg for video thumbnails.
      path = [pkgs.ffmpeg-headless];

      serviceConfig = {
        User = "filebrowser";
        Group = "filebrowser";
        WorkingDirectory = "/var/lib/filebrowser";
        StateDirectory = "filebrowser";
        ExecStart = "${lib.getExe pkgs.filebrowser-quantum}";

        ReadWritePaths = ["/srv/music" "/srv/cinema"];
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
