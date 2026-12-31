#    _  ___        ____                _______             __
#   / |/ (_)_ __  / __ \___  ___ ___  / ___/ /__  __ _____/ /
#  /    / /\ \ / / /_/ / _ \/ -_) _ \/ /__/ / _ \/ // / _  /
# /_/|_/_//_\_\  \____/ .__/\__/_//_/\___/_/\___/\_,_/\_,_/
#                    /_/
# -----------------------------------------------------------
# OpenCloud nix service module by lPhiNix
#
{
  config,
  lib,
  pkgs,
  ...
}: let
  dataDir = "/srv/cloud";
  port = 9200;
  subdomain = "opencloud";
in {
  options.modules.services.opencloud.enable =
    lib.mkEnableOption "OpenCloud";

  config = lib.mkIf config.modules.services.opencloud.enable {
    services.opencloud = {
      enable = true;

      # Rolling release (9.x) with the current web UI. nixpkgs still ships
      # opencloud-production stuck on 7.x, two majors behind upstream's own
      # production branch (9.1.x), with a much older frontend. Going 7.x -> 9.x
      # is an upgrade; the reverse is a downgrade, which OpenCloud refuses.
      package = pkgs.opencloud;

      stateDir = dataDir; # DAS
      address = "0.0.0.0";
      port = port;
      url =
        if config.modules.proxy.enable
        then "https://${subdomain}.${config.myConfig.domain}"
        else "https://${config.myConfig.domain}:${toString port}";
    };

    modules.storage.datasets.cloud = {
      mountpoint = dataDir;
      services = ["opencloud"];
    };

    modules.backups.paths = ["/etc/opencloud"];

    modules.proxy.routes.cloud = {
      inherit subdomain;
      port = port;
      scheme = "https";
      tlsInsecure = true;
    };

    networking.firewall.allowedTCPPorts = [port];

    # The module generates /etc/opencloud/opencloud.yaml once and never migrates
    # it. On a major upgrade, refresh it and apply the diff by hand:
    #   opencloud init --diff --config-path /etc/opencloud
  };
}
