#   ____            _    _           _
#  / ___|___   ___ | | _(_)_ __  ___| |_
# | |   / _ \ / __|| |/ / | '_ \/ __| __|
# | |__| (_) | (__ |   <| | |_) \__ \ |_
#  \____\___/ \___||_|\_\_| .__/|___/\__|
#                         |_|
# ---------------------------------------
# Cockpit nix service module by lPhiNix
#
{
  config,
  lib,
  pkgs,
  ...
}: {
  options.modules.services.cockpit.enable =
    lib.mkEnableOption "Cockpit";

  config = lib.mkIf config.modules.services.cockpit.enable {
    services.cockpit = {
      enable = true;
      plugins = [pkgs.cockpit-zfs];
      port = 9090;
      openFirewall = false;

      # Do not allow logging into other hosts from this web console.
      settings.WebService.LoginTo = false;
    };

    networking.firewall.allowedTCPPorts = [config.services.cockpit.port];
  };
}
