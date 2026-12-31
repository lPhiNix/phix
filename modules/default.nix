#     _   ___         __  ___          __      __
#    / | / (_)  __   /  |/  /___  ____/ /_  __/ /__  _____
#   /  |/ / / |/_/  / /|_/ / __ \/ __  / / / / / _ \/ ___/
#  / /|  / />  <   / /  / / /_/ / /_/ / /_/ / /  __(__  )
# /_/ |_/_/_/|_|  /_/  /_/\____/\__,_/\__,_/_/\___/____/
# --------------------------------------------------------
# Nix modules configuration by lPhiNix
#
# Aggregates every shared system module and translates the per-host myConfig
# values into real system configuration. It is the entry point imported for
# every host.
#
{...}: {
  imports = [
    # Modules: shared, reusable system modules.
    ./options.nix
    ./core.nix
    ./graphics.nix
    ./audio.nix
    ./remote.nix
    ./secure.nix
    ./secrets.nix
    ./desktop.nix
    ./gaming.nix
    ./virtualisation.nix
    ./storage.nix
    ./backups.nix
    ./vpn.nix
    ./proxy.nix
    ./power.nix
    ./recording.nix
    ./shell.nix
    ./users.nix
    ./services

    # Profiles: per-machine-type defaults for the features above.
    ./profiles/laptop.nix
    ./profiles/desktop.nix
    ./profiles/server.nix
  ];
}
