#!/usr/bin/bash
set -euo pipefail

if (( EUID != 0 )); then
  printf '%s\n' 'Follow the verified release install procedure in the README.' >&2
  exit 1
fi

stage="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
if [[ ! "$stage" =~ ^/run/event-horizon-immurok\.[A-Za-z0-9]+$ ]] ||
  [[ "$(/usr/bin/stat -c '%u:%a' -- "$stage")" != 0:700 ]]; then
  printf '%s\n' 'Install from a verified release in root-owned staging. See the README.' >&2
  exit 1
fi

auth_socket=event-horizon-immurok-auth.socket
auth_service=event-horizon-immurok-auth@.service
for payload in install.sh auth.py "$auth_socket" "$auth_service"; do
  file="$stage/$payload"
  if [[ ! -f "$file" || -L "$file" || "$(/usr/bin/stat -c '%u:%a' -- "$file")" != 0:600 ]]; then
    printf 'Unexpected staged file: %s\n' "$payload" >&2
    exit 1
  fi
done

if ! /usr/bin/systemctl is-active --quiet immurok-daemon.service; then
  printf '%s\n' 'Install and start the Immurok Linux companion first.' >&2
  exit 1
fi

owner_file=/var/lib/immurok/owner
if [[ ! -f "$owner_file" || -L "$owner_file" ]]; then
  printf '%s\n' 'Pair the IK-1 to a local account in the Immurok companion first.' >&2
  exit 1
fi
owner="$(/usr/bin/head -c 32 "$owner_file")"
if [[ ! "$owner" =~ ^[1-9][0-9]{0,9}$ ]] || ! /usr/bin/getent passwd "$owner" >/dev/null; then
  printf '%s\n' 'Pair the IK-1 to a local account in the Immurok companion first.' >&2
  exit 1
fi

printf '[Socket]\nSocketUser=%s\n' "$owner" > "$stage/owner.conf"
/usr/bin/systemd-analyze verify "$stage/$auth_socket" "$stage/$auth_service"

/usr/bin/install -o root -g root -d -m 0755 /usr/local/libexec/event-horizon
/usr/bin/install -o root -g root -m 0644 "$stage/auth.py" /usr/local/libexec/event-horizon/immurok-auth.py
/usr/bin/install -o root -g root -m 0644 "$stage/$auth_socket" "$stage/$auth_service" /etc/systemd/system/
drop_in="/etc/systemd/system/$auth_socket.d"
/usr/bin/install -o root -g root -d -m 0755 "$drop_in"
/usr/bin/install -o root -g root -m 0644 "$stage/owner.conf" "$drop_in/owner.conf"
/usr/bin/systemctl daemon-reload
/usr/bin/systemctl enable "$auth_socket"
/usr/bin/systemctl restart "$auth_socket"
