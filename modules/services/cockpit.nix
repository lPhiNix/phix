#    _  ___        _____         __         _ __
#   / |/ (_)_ __  / ___/__  ____/ /__ ___  (_) /_
#  /    / /\ \ / / /__/ _ \/ __/  '_// _ \/ / __/
# /_/|_/_//_\_\  \___/\___/\__/_/\_\/ .__/_/\__/
#                                  /_/
# -----------------------------------------------
# Cockpit nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: let
  port = 9090;
  subdomain = "cockpit";
in {
  options.modules.services.cockpit.enable =
    lib.mkEnableOption "Cockpit";

  config = lib.mkIf config.modules.services.cockpit.enable {
    services.cockpit = {
      enable = true;
      port = port;
      openFirewall = false;

      allowed-origins = [
        "https://${config.myConfig.domain}:${toString port}"
        "https://${subdomain}.${config.myConfig.domain}"
      ];

      # Do not allow logging into other hosts from this web console.
      settings.WebService.LoginTo = false;
    };

    modules.proxy.routes.cockpit = {
      inherit subdomain;
      port = port;
      scheme = "https";
      tlsInsecure = true;
    };

    networking.firewall.allowedTCPPorts = [config.services.cockpit.port];
  };
}
