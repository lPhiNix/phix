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

    # Tied to both of its datasets: requires srv-music.mount and
    # srv-cinema.mount. nas.target pulls everything in when the DAS is unlocked.
    systemd.services.filebrowser = {
      description = "FileBrowser Quantum";
      wantedBy = lib.mkForce ["nas.target" "srv-music.mount" "srv-cinema.mount"];
      partOf = ["nas.target"];
      requires = ["srv-music.mount" "srv-cinema.mount"];
      after = ["srv-music.mount" "srv-cinema.mount" "network.target"];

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
