#!/usr/bin/env bash
#                    __         __
#   ___  ___ ____   / /__  ____/ /__
#  / _ \/ _ `(_-<  / / _ \/ __/  '_/
# /_//_/\_,_/___/ /_/\___/\__/_/\_\
#
# Script to stop nas.target, exports tank and closes the LUKS containers.

if [ "$(id -u)" -ne 0 ]; then
  echo "nas-lock: must run as root (use sudo)" >&2
  exit 1
fi

usage() {
  echo "usage: nas-lock [--reboot|--poweroff]" >&2
}

action=""
case $# in
  0) ;;
  1)
    case $1 in
      --reboot) action=reboot ;;
      --poweroff) action=poweroff ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;
  *)
    usage
    exit 1
    ;;
esac

if systemctl is-active --quiet nas.target; then
  echo "  nas.target: stopping"
  systemctl stop nas.target
fi

if systemctl is-active --quiet nas.target; then
  echo "nas-lock: nas.target is still active; not exporting the pool" >&2
  exit 1
fi

if zpool list -H -o name tank >/dev/null 2>&1; then
  echo "  tank: syncing"
  sync
  zpool sync tank

  echo "  tank: exporting"
  if ! zpool export tank; then
    echo "nas-lock: 'zpool export tank' failed; something is still using /srv/git" >&2
    echo "  open files:" >&2
    fuser -vm /srv/git 2>&1 || true
    echo "  stop the service using it and retry (do not use 'zpool export -f')." >&2
    exit 1
  fi
else
  echo "  tank: not imported"
fi

close_luks() {
  local name=$1

  if cryptsetup status "$name" >/dev/null 2>&1; then
    echo "  $name: closing"
    cryptsetup close "$name"
  else
    echo "  $name: not open"
  fi
}

close_luks das1
close_luks das2

case $action in
  reboot)
    echo "DAS locked. Rebooting."
    systemctl reboot
    ;;
  poweroff)
    echo "DAS locked. Powering off."
    systemctl poweroff
    ;;
  *)
    echo "DAS locked. Forgejo stopped."
    ;;
esac
