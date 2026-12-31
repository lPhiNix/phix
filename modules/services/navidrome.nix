#    _  ___        _  __          _    __
#   / |/ (_)_ __  / |/ /__ __  __(_)__/ /______  __ _  ___
#  /    / /\ \ / /    / _ `/ |/ / / _  / __/ _ \/  ' \/ -_)
# /_/|_/_//_\_\ /_/|_/\_,_/|___/_/\_,_/_/  \___/_/_/_/\__/
# ---------------------------------------------------------
# Navidrome nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: let
  dataDir = "/srv/music";
  port = 4533;
in {
  options.modules.services.navidrome.enable =
    lib.mkEnableOption "Navidrome";

  config = lib.mkIf config.modules.services.navidrome.enable {
    services.navidrome = {
      enable = true;
      settings = {
        Address = "0.0.0.0";
        Port = port;
        MusicFolder = dataDir; # DAS
        EnableInsightsCollector = false;
      };
    };

    modules.storage.datasets.music = {
      mountpoint = dataDir;
      services = ["navidrome"];
    };

    modules.backups.paths = ["/var/lib/navidrome"];
    modules.backups.exclude = [
      "/var/lib/navidrome/cache"
      "/var/lib/navidrome/navidrome.db*"
    ];
    modules.backups.sqlite.navidrome = "/var/lib/navidrome/navidrome.db";

    modules.proxy.routes.music = {
      subdomain = "navidrome";
      port = port;
    };

    networking.firewall.allowedTCPPorts = [port];
  };
}
