#    _  ___        ____                    _
#   / |/ (_)_ __  / __/__  _______ ____   (_)__
#  /    / /\ \ / / _// _ \/ __/ _ `/ -_) / / _ \
# /_/|_/_//_\_\ /_/  \___/_/  \_, /\__/_/ /\___/
#                            /___/   |___/
# ----------------------------------------------
# Forgejo nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: let
  dataDir = "/srv/git";
  port = 3000;
  subdomain = "forgejo";
in {
  options.modules.services.forgejo.enable =
    lib.mkEnableOption "Forgejo";

  config = lib.mkIf config.modules.services.forgejo.enable {
    services.forgejo = {
      enable = true;
      stateDir = "/var/lib/forgejo"; # NVMe
      repositoryRoot = "${dataDir}/repositories"; # DAS
      database.type = "sqlite3";

      settings.server = {
        DOMAIN = config.myConfig.domain;
        ROOT_URL =
          if config.modules.proxy.enable
          then "https://${subdomain}.${config.myConfig.domain}/"
          else "http://${config.myConfig.domain}:${toString port}/";
        HTTP_PORT = port;

        # HTTP only for now; Git over SSH can be added later.
        DISABLE_SSH = true;
      };

      settings.service.DISABLE_REGISTRATION = true;
    };

    modules.storage.datasets.git = {
      mountpoint = dataDir;
      services = ["forgejo"];
    };

    modules.backups.paths = ["/var/lib/forgejo"];
    modules.backups.exclude = ["/var/lib/forgejo/data/forgejo.db*"];
    modules.backups.sqlite.forgejo = "/var/lib/forgejo/data/forgejo.db";

    modules.proxy.routes.git = {
      inherit subdomain;
      port = port;
    };

    networking.firewall.allowedTCPPorts = [port];
  };
}
