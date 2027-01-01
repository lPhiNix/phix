#     ______                __
#    / ____/________  _____/ /_
#   / /_  / ___/ __ \/ ___/ __/
#  / __/ / /  / /_/ (__  ) /_
# /_/   /_/   \____/____/\__/
# ---------------------------------------
# Frost host nix configuration by lPhiNix
#
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [
    # Machine
    ./hardware.nix
    inputs.disko.nixosModules.disko
    ./disko.nix

    # Authorized SSH keys (mesh).
    ./keys.nix

    # Host-specific network configuration.
    ./vpn.nix

    # Services enabled on this host.
    ./services.nix
  ];

  myConfig = {
    username = "phinix";
    profiles = ["server"];
    domain = "frost.local";
    gpu.provider = "amd";
  };

  # Host-specific NixOS options
  time.timeZone = "Europe/Madrid";
  console.keyMap = "es";

  # Stable 32-bit identifier for ZFS; must be unique per machine.
  networking.hostId = "1b5080b5";

  # Trust locally built paths signed by blizz's phix-local signing key.
  nix.settings.trusted-public-keys = [
    "phix-local:qRHMaCyUgx60KnvTfJ6X3t3RxoAMz8pNhZpB920Uy48="
  ];

  # Unlock the root LUKS with the YubiKey FIDO2 token.
  boot.initrd.luks.devices."main".crypttabExtraOpts = ["fido2-device=auto" "token-timeout=60"];

  environment.systemPackages = [pkgs.kitty.terminfo];

  # SSH only on the wired LAN interface; WireGuard access is configured in vpn.nix.
  services.openssh.openFirewall = false;
  networking.firewall.interfaces.eno1.allowedTCPPorts = [22];

  # Keep mDNS LAN discovery out of the server firewall.
  services.avahi.openFirewall = false;

  modules.audio.enable = true;
  modules.storage = {
    enable = true;
    dasDisks = {
      das1 = "disk-das1-luks";
      das2 = "disk-das2-luks";
    };
  };
  modules.backups = {
    enable = true;
    paths =
      lib.optionals config.modules.proxy.enable [config.modules.proxy.stateDir]
      ++ lib.optional config.modules.vpn.enable config.modules.vpn.stateDir;
  };
  modules.proxy.enable = true;

  system.stateVersion = "26.05";
}
