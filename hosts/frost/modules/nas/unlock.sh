#!/usr/bin/env bash
#                              __         __
#   ___  ___ ____   __ _____  / /__  ____/ /__
#  / _ \/ _ `(_-<  / // / _ \/ / _ \/ __/  '_/
# /_//_/\_,_/___/  \_,_/_//_/_/\___/\__/_/\_\
#
# Script to open the LUKS containers, imports tank and starts nas.target.

if [ "$(id -u)" -ne 0 ]; then
  echo "nas-unlock: must run as root (use sudo)" >&2
  exit 1
fi

das1_dev=/dev/disk/by-partlabel/disk-das1-luks
das2_dev=/dev/disk/by-partlabel/disk-das2-luks

for dev in "$das1_dev" "$das2_dev"; do
  if [ ! -e "$dev" ]; then
    echo "nas-unlock: missing $dev (is the DAS powered on?)" >&2
    exit 1
  fi
done

open_luks() {
  local dev=$1
  local name=$2

  if cryptsetup status "$name" >/dev/null 2>&1; then
    echo "  $name: already open"
  else
    echo "  $name: opening"
    cryptsetup open --allow-discards "$dev" "$name"
  fi
}

open_luks "$das1_dev" das1
open_luks "$das2_dev" das2

if zpool list -H -o name tank >/dev/null 2>&1; then
  echo "  tank: already imported"
else
  echo "  tank: importing"
  if ! zpool import tank; then
    echo "nas-unlock: 'zpool import tank' failed." >&2
    echo "  Inspect it with 'zpool import'. Only force it with" >&2
    echo "  'zpool import -f tank' if you are sure it was not exported cleanly." >&2
    exit 1
  fi
fi

i=0
while [ "$i" -lt 30 ]; do
  if findmnt -rn /srv/git >/dev/null 2>&1; then
    break
  fi
  i=$((i + 1))
  sleep 0.5
done

if ! findmnt -rn /srv/git >/dev/null 2>&1; then
  echo "nas-unlock: /srv/git is not mounted" >&2
  echo "  try: zfs mount tank/git" >&2
  exit 1
fi

systemctl start nas.target
if ! systemctl is-active --quiet nas.target; then
  echo "nas-unlock: nas.target did not start" >&2
  systemctl status nas.target --no-pager -n 10 >&2 || true
  exit 1
fi

echo
echo "DAS unlocked:"
zpool status -x tank
findmnt -rn /srv/git
echo
echo "nas.target: $(systemctl is-active nas.target)"
