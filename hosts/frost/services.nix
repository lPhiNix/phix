#  _____              _     ____                  _
# |  ___| __ ___  ___| |_  / ___|  ___ _ ____   _(_) ___ ___  ___
# | |_ | '__/ _ \/ __| __| \___ \ / _ \ '__\ \ / / |/ __/ _ \/ __|
# |  _|| | | (_) \__ \ |_   ___) |  __/ |   \ V /| | (_|  __/\__ \
# |_|  |_|  \___/|___/\__| |____/ \___|_|    \_/ |_|\___\___||___/
# ----------------------------------------------------------------
# Frost services nix configuration by lPhiNix
#
{...}: {
  modules.services.forgejo.enable = true;
  modules.services.immich.enable = true;
  modules.services.opencloud.enable = true;
  modules.services.beszel.enable = true;
  modules.services.navidrome.enable = true;
  modules.services.jellyfin.enable = true;
  modules.services.filebrowser.enable = true;
  modules.services.cockpit.enable = true;
}
