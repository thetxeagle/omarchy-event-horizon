"""Relay one owner-bound fingerprint challenge to the Immurok system daemon."""

import os
import pwd
import re
import select
import socket
import stat
import struct
import time
from pathlib import Path

OWNER_FILE = Path("/var/lib/immurok/owner")
DAEMON_SOCKET = "/run/immurok/pam.sock"
PEER_CREDENTIALS = struct.Struct("iii")
REPLY = b"OK:AUTHENTICATED\n"
DAEMON_RESULTS = {REPLY: b"authenticated\n", b"DENY:FP_DENIED\n": b"retry\n"}
TIMEOUT = 37


def peer_uid(connection):
    credentials = connection.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, PEER_CREDENTIALS.size)
    return PEER_CREDENTIALS.unpack(credentials)[1]


def is_owner(uid, daemon_uid):
    # The daemon records the owner in its protected state directory at pairing.
    # Require an owner even if the daemon itself would accept an unbound request.
    flags = os.O_RDONLY | os.O_NOFOLLOW
    directory = os.open(OWNER_FILE.parent, flags | os.O_DIRECTORY)
    try:
        info = os.fstat(directory)
        if info.st_uid not in (0, daemon_uid) or info.st_mode & 0o022:
            return False
        with os.fdopen(os.open(OWNER_FILE.name, flags | os.O_NONBLOCK, dir_fd=directory), "rb") as owner:
            info = os.fstat(owner.fileno())
            if not stat.S_ISREG(info.st_mode) or info.st_uid not in (0, daemon_uid) or info.st_mode & 0o022:
                return False
            return owner.read(32).strip() == str(uid).encode()
    finally:
        os.close(directory)


def read_result(client, daemon):
    # Only complete, recognized replies may be reported to the client.
    deadline = time.monotonic() + TIMEOUT
    response = bytearray()
    while len(response) < len(REPLY):
        readable, _, _ = select.select((client, daemon), (), (), max(0, deadline - time.monotonic()))
        if client in readable or daemon not in readable:
            return None
        chunk = daemon.recv(len(REPLY) + 1)
        if not chunk:
            return None
        response.extend(chunk)
        result = DAEMON_RESULTS.get(bytes(response))
        if result:
            return result
        if not any(reply.startswith(response) for reply in DAEMON_RESULTS):
            return None
    return None


def authenticate(client):
    uid = peer_uid(client)
    daemon_uid = pwd.getpwnam("immurok").pw_uid
    if uid == 0 or not is_owner(uid, daemon_uid):
        return None

    username = pwd.getpwuid(uid).pw_name
    if not re.fullmatch(r"[A-Za-z0-9_.@-]+", username) or len(username) > 100:
        return None

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as daemon:
        daemon.settimeout(2)
        daemon.connect(DAEMON_SOCKET)
        if peer_uid(daemon) != daemon_uid or select.select((client,), (), (), 0)[0]:
            return None
        # Immurok 0.9.4 routes service names containing "login" through
        # Screen unlock. This distinct service cannot use its login pre-auth.
        daemon.sendall(f"AUTH:{username}:event-horizon-lock-login\n".encode())
        return read_result(client, daemon)


def main():
    # systemd passes a newly accepted local connection as stdin to each unit.
    with socket.socket(fileno=0) as client:
        try:
            result = authenticate(client)
            if result:
                client.settimeout(1)
                client.sendall(result)
        except (KeyError, OSError):
            # Missing or disconnected hardware leaves password and fprintd in use.
            return


if __name__ == "__main__":
    main()
