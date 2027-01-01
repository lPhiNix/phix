#  _   _ _        ____
# | \ | (_)_  __ / ___|  ___  ___ _   _ _ __ ___
# |  \| | \ \/ / \___ \ / _ \/ __| | | | '__/ _ \
# | |\  | |>  <   ___) |  __/ (__| |_| | | |  __/
# |_| \_|_/_/\_\ |____/ \___|\___|\__,_|_|  \___|
# -----------------------------------------------
# Nix secure module by lPhiNix
#
# Provides the host firewall, gated behind its own per-host feature toggle.
# Defaults to a default-deny policy with ping allowed; tunable per host.
#
{
  config,
  lib,
  ...
}: {
  options.modules.secure.enable = lib.mkEnableOption "Secure (firewall)";

  config = lib.mkIf config.modules.secure.enable {
    networking.firewall = {
      enable = lib.mkDefault true;
      allowPing = lib.mkDefault true;
      logRefusedConnections = lib.mkDefault true;
      checkReversePath = lib.mkDefault true;
    };

    boot.kernel.sysctl = {
      # Hide kernel internals from unprivileged processes.
      "kernel.kptr_restrict" = 2;
      "kernel.dmesg_restrict" = 1;
      "kernel.yama.ptrace_scope" = 1;
      "kernel.perf_event_paranoid" = 3;
      "kernel.unprivileged_bpf_disabled" = 1;
      "net.core.bpf_jit_harden" = 2;
      "vm.unprivileged_userfaultfd" = 0;

      # Protect links, FIFOs and regular files in shared directories.
      "fs.protected_hardlinks" = 1;
      "fs.protected_symlinks" = 1;
      "fs.protected_fifos" = 2;
      "fs.protected_regular" = 2;

      # Network stack hardening.
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
      "net.ipv4.conf.all.accept_source_route" = 0;
      "net.ipv4.conf.default.accept_source_route" = 0;
      "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
      "net.ipv4.tcp_syncookies" = 1;
      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
      "net.ipv6.conf.all.accept_source_route" = 0;
      "net.ipv6.conf.default.accept_source_route" = 0;
    };
  };
}
