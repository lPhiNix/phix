#    ____             __    _  _____   ____
#   / __/______  ___ / /_  / |/ / _ | / __/
#  / _// __/ _ \(_-</ __/ /    / __ |_\ \
# /_/ /_/  \___/___/\__/ /_/|_/_/ |_/___/
# -----------------------------------------
# Frost NAS nix commands by lPhiNix
#
# Installs the nas-unlock and nas-lock commands. Their shell bodies live in
# unlock.sh and lock.sh next to this module.
{pkgs, ...}: {
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "nas-unlock";
      runtimeInputs = with pkgs; [coreutils cryptsetup systemd util-linux zfs];
      text = builtins.readFile ./unlock.sh;
    })

    (pkgs.writeShellApplication {
      name = "nas-lock";
      runtimeInputs = with pkgs; [coreutils cryptsetup psmisc systemd util-linux zfs];
      text = builtins.readFile ./lock.sh;
    })
  ];
}
