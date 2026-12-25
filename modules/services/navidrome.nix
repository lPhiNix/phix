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
}: {
  options.modules.services.navidrome.enable =
    lib.mkEnableOption "Navidrome";

  config = lib.mkIf config.modules.services.navidrome.enable {
    services.navidrome = {
      enable = true;
      settings = {
        Address = "0.0.0.0";
        Port = 4533;
        MusicFolder = "/srv/music"; # DAS
        EnableInsightsCollector = false;
      };
    };

    modules.storage.datasets.music.mountpoint = "/srv/music";

    networking.firewall.allowedTCPPorts = [4533];

    # Navidrome belongs to the services grouped in nas.target: nas-unlock starts
    # it once the DAS is mounted and nas-lock stops it before exporting.
    systemd.services.navidrome = {
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target"];

      # Never start Navidrome on top of an unmounted /srv/music.
      unitConfig.ConditionPathIsMountPoint = "/srv/music";
    };
  };
}
