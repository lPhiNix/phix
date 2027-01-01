#  _____              _    __     ______  _   _
# |  ___| __ ___  ___| |_  \ \   / /  _ \| \ | |
# | |_ | '__/ _ \/ __| __|  \ \ / /| |_) |  \| |
# |  _|| | | (_) \__ \ |_    \ V / |  __/| |\  |
# |_|  |_|  \___/|___/\__|    \_/  |_|   |_| \_|
# ----------------------------------------------
# Frost VPN configuration by lPhiNix
#
{
  config,
  lib,
  ...
}: let
  vpn = config.modules.vpn;
  vpnIp = lib.head (lib.splitString "/" vpn.address);
in {
  modules.vpn = {
    enable = true;
    port = 51820;
    address = "10.252.0.1/24";

    clients.blizz = {
      publicKey = "o2H3qe/JIvzodaylh19J+g9w+SMZYIjjWJg7M1p1yVY=";
      ip = "10.252.0.2";
    };
  };

  # Expose the reverse proxy only over the VPN.
  modules.proxy.listenAddresses = [vpnIp];

  networking.firewall.interfaces.${vpn.interfaceName}.allowedTCPPorts =
    [22] ++ lib.optional config.modules.proxy.enable 443;

  systemd.services.caddy = lib.mkIf config.modules.proxy.enable {
    requires = ["wireguard-${vpn.interfaceName}.service"];
    after = ["wireguard-${vpn.interfaceName}.service"];
  };
}
