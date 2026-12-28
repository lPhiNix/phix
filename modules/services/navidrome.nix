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

    # Tied to its dataset: requires srv-music.mount (so starting the mount
    # starts Navidrome, and stopping it stops Navidrome). nas.target pulls
    # everything in when the DAS is unlocked.
    systemd.services.navidrome = {
      wantedBy = lib.mkForce ["nas.target" "srv-music.mount"];
      partOf = ["nas.target"];
      requires = ["srv-music.mount"];
      after = ["srv-music.mount"];
    };
  };
}
