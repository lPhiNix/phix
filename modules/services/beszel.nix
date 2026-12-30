#    _  ___        ___                 __
#   / |/ (_)_ __  / _ )___ ______ ___ / /
#  /    / /\ \ / / _  / -_|_-<_ // -_) /
# /_/|_/_//_\_\ /____/\__/___/__/\__/_/
# ---------------------------------------
# Beszel nix service module by lPhiNix
#
{
  config,
  lib,
  ...
}: {
  options.modules.services.beszel.enable =
    lib.mkEnableOption "Beszel";

  config = lib.mkIf config.modules.services.beszel.enable {
    services.beszel.hub = {
      enable = true;
      host = "0.0.0.0";
      port = 8090;

      environment = {
        APP_URL = "http://${config.myConfig.domain}:8090";
      };
    };

    services.beszel.agent = {
      enable = true;

      # Local-only listener: the hub reaches it from the same host over SSH.
      environment = {
        LISTEN = "127.0.0.1:45876";

        # Frost has an AMD Radeon 780M; read its usage from the amdgpu sysfs.
        GPU_COLLECTOR = "amd_sysfs";
      };

      # KEY is the hub's public key, shown in the web UI when adding a system.
      # Keep it out of the Nix store, in a root-only file (see below).
      environmentFile = "/etc/beszel-agent.env";

      # S.M.A.R.T. health for the NVMe and DAS disks.
      smartmon.enable = true;
    };

    modules.backups.paths = ["/var/lib/private/beszel-hub" "/etc/beszel-agent.env"];
    modules.backups.exclude = [
      "/var/lib/private/beszel-hub/*.db*"
      "/var/lib/private/beszel-hub/*/*.db*"
    ];
    modules.backups.sqliteDirs."beszel-hub" = {
      path = "/var/lib/private/beszel-hub";
      depth = 2;
    };

    # The agent exits if KEY is missing, and the key can only be read from the
    # hub UI after its first start. Skip the unit until the file exists instead
    # of crash-looping.
    systemd.services.beszel-agent.unitConfig.ConditionPathExists = "/etc/beszel-agent.env";

    networking.firewall.allowedTCPPorts = [8090];
  };
}
