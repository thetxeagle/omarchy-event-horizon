#!/usr/bin/bash
set -euo pipefail

if (( EUID != 0 )); then
  printf '%s\n' 'Run this installer with sudo from a desktop terminal.' >&2
  exit 1
fi

if ! /usr/bin/systemctl is-active --quiet immurok-daemon.service; then
  printf '%s\n' 'Install and start the Immurok Linux companion first.' >&2
  exit 1
fi

owner="$(/usr/bin/head -c 32 /var/lib/immurok/owner)"
if [[ ! "$owner" =~ ^[1-9][0-9]{0,9}$ ]] || ! /usr/bin/getent passwd "$owner" >/dev/null; then
  printf '%s\n' 'Pair the IK-1 to a local account in the Immurok companion first.' >&2
  exit 1
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
/usr/bin/install -o root -g root -d -m 0755 /usr/local/libexec/oligarchy-lock
/usr/bin/install -o root -g root -m 0644 auth.py /usr/local/libexec/oligarchy-lock/immurok-auth.py
/usr/bin/install -o root -g root -m 0644 oligarchy-immurok-auth.socket oligarchy-immurok-auth@.service /etc/systemd/system/
drop_in=/etc/systemd/system/oligarchy-immurok-auth.socket.d
/usr/bin/install -o root -g root -d -m 0755 "$drop_in"
printf '[Socket]\nSocketUser=%s\n' "$owner" > "$drop_in/owner.conf"
/usr/bin/systemctl daemon-reload
/usr/bin/systemctl enable oligarchy-immurok-auth.socket
/usr/bin/systemctl restart oligarchy-immurok-auth.socket
