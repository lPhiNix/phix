#   _  ___        ____                _______             __
#  / |/ (_)_ __  / __ \___  ___ ___  / ___/ /__  __ _____/ /
# /    / /\ \ / / /_/ / _ \/ -_) _ \/ /__/ / _ \/ // / _  /
#/_/|_/_//_\_\  \____/ .__/\__/_//_/\___/_/\___/\_,_/\_,_/
#                   /_/
# ----------------------------------------------
# OpenCloud nix service module by lPhiNix
#
{
  config,
  lib,
  pkgs,
  ...
}: {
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

      stateDir = "/srv/cloud"; # DAS
      address = "0.0.0.0";
      port = 9200;
      url = "https://${config.myConfig.domain}:9200";
    };

    modules.storage.datasets.cloud.mountpoint = "/srv/cloud";

    networking.firewall.allowedTCPPorts = [9200];

    # OpenCloud belongs to the services grouped in nas.target: nas-unlock starts
    # it once the DAS is mounted and nas-lock stops it before exporting.
    systemd.services.opencloud = {
      wantedBy = lib.mkForce ["nas.target"];
      partOf = ["nas.target"];
      after = ["nas.target"];

      # Never start OpenCloud on top of an unmounted /srv/cloud.
      unitConfig.ConditionPathIsMountPoint = "/srv/cloud";
    };

    # The module generates /etc/opencloud/opencloud.yaml once and never migrates
    # it. On a major upgrade, refresh it and apply the diff by hand:
    #   opencloud init --diff --config-path /etc/opencloud
  };
}
