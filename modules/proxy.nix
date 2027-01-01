#  _   _ _        ____
# | \ | (_)_  __ |  _ \ _ __ _____  ___   _
# |  \| | \ \/ / | |_) | '__/ _ \ \/ / | | |
# | |\  | |>  <  |  __/| | | (_) >  <| |_| |
# |_| \_|_/_/\_\ |_|   |_|  \___/_/\_\\__, |
#                                     |___/
# ------------------------------------------
# Nix reverse proxy module by lPhiNix
#
# Provides an internal-CA HTTPS reverse proxy. Services declare their
# routes through modules.proxy.routes.
#
{
  config,
  lib,
  ...
}: let
  cfg = config.modules.proxy;
  domain = config.myConfig.domain;

  mkVhost = route: let
    upstream = "${route.scheme}://127.0.0.1:${toString route.port}";
    proxy = ''
      reverse_proxy ${upstream} {
        header_up Host {host}
        ${lib.optionalString route.tlsInsecure ''
          transport http {
            tls_insecure_skip_verify
          }
        ''}
      }
    '';
  in {
    listenAddresses = cfg.listenAddresses;
    extraConfig = ''
      tls internal
      ${proxy}
    '';
  };
in {
  options.modules.proxy = {
    enable = lib.mkEnableOption "Reverse proxy";

    listenAddresses = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Addresses the proxy binds to; empty means all interfaces.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open HTTP and HTTPS ports in the firewall.";
    };

    stateDir = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = config.services.caddy.dataDir;
      description = "Directory holding reverse proxy state.";
    };

    routes = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          subdomain = lib.mkOption {
            type = lib.types.str;
            description = "Subdomain under the host's local domain.";
          };
          port = lib.mkOption {
            type = lib.types.port;
            description = "Upstream port on localhost.";
          };
          scheme = lib.mkOption {
            type = lib.types.enum ["http" "https"];
            default = "http";
            description = "Upstream scheme.";
          };
          tlsInsecure = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Skip TLS verification for a self-signed upstream.";
          };
        };
      });
      default = {};
      description = "Published routes: name -> virtual host.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.caddy = {
      enable = true;
      virtualHosts = lib.mapAttrs' (name: route:
        lib.nameValuePair "${route.subdomain}.${domain}" (mkVhost route))
      cfg.routes;
    };

    networking.firewall.allowedTCPPorts =
      lib.optionals cfg.openFirewall [80 443];
  };
}
