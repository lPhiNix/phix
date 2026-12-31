#  _   _ _       __     ______  _   _
# | \ | (_)_  __ \ \   / /  _ \| \ | |
# |  \| | \ \/ /  \ \ / /| |_) |  \| |
# | |\  | |>  <    \ V / |  __/| |\  |
# |_| \_|_/_/\_\    \_/  |_|   |_| \_|
# ------------------------------------
# Nix VPN server module by lPhiNix
#
# Provides a self-hosted WireGuard-based VPN for remote access, with
# server-side key generation, client peers and an optional dnsmasq
# that resolves the host's local domain to the VPN address.
#
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.modules.vpn;
  wgIp =
    if cfg.address == null
    then ""
    else lib.head (lib.splitString "/" cfg.address);
in {
  options.modules.vpn = {
    enable = lib.mkEnableOption "VPN server (WireGuard)";

    interfaceName = lib.mkOption {
      type = lib.types.str;
      default = "wg0";
      description = "VPN interface name.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 51820;
      description = "UDP port the VPN server listens on.";
    };

    address = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Address of the VPN interface on the server (required when enabled).";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "/var/lib/vpn";
      description = "Directory holding VPN server state.";
    };

    dns = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run dnsmasq on the VPN interface for local names.";
    };

    clients = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          publicKey = lib.mkOption {
            type = lib.types.str;
            description = "Public key of the client peer.";
          };
          ip = lib.mkOption {
            type = lib.types.str;
            description = "Client IP in the WireGuard subnet, without CIDR.";
          };
        };
      });
      default = {};
      description = "VPN peers to allow.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.address != null;
        message = "modules.vpn.address must be set when modules.vpn.enable is true";
      }
    ];

    environment.systemPackages = [pkgs.wireguard-tools];

    # Server private key is generated on first start, root-only, on the
    # encrypted root filesystem. Add client public keys under clients.
    systemd.tmpfiles.rules = [
      "d ${cfg.stateDir} 0700 root root -"
    ];

    networking.wireguard.interfaces.${cfg.interfaceName} = {
      ips = [cfg.address];
      listenPort = cfg.port;
      privateKeyFile = "${cfg.stateDir}/${cfg.interfaceName}.key";
      generatePrivateKeyFile = true;
      peers =
        lib.mapAttrsToList (_: client: {
          publicKey = client.publicKey;
          allowedIPs = ["${client.ip}/32"];
        })
        cfg.clients;
    };

    # Only the VPN UDP port is exposed to the WAN.
    networking.firewall.allowedUDPPorts = [cfg.port];

    networking.firewall.interfaces.${cfg.interfaceName} = {
      allowedTCPPorts = lib.optional cfg.dns 53;
      allowedUDPPorts = lib.optional cfg.dns 53;
    };

    services.dnsmasq = lib.mkIf cfg.dns {
      enable = true;
      settings = {
        interface = cfg.interfaceName;
        bind-interfaces = true;
        address = "/${config.myConfig.domain}/${wgIp}";
      };
    };

    systemd.services.dnsmasq = lib.mkIf cfg.dns {
      requires = ["wireguard-${cfg.interfaceName}.service"];
      after = ["wireguard-${cfg.interfaceName}.service"];
    };
  };
}
