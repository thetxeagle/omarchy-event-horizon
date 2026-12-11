import importlib.util
import os
from pathlib import Path
import pwd
import socket
import tempfile
from types import SimpleNamespace
import threading
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("immurok_auth", ROOT / "integrations/immurok/auth.py")
auth = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(auth)


class ImmurokTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.uid = os.getuid()
        self.owner = Path(directory.name) / "owner"
        self.owner.write_text(f"{self.uid}\n")
        self.socket_path = str(self.owner.parent / "daemon.sock")

    def relay(self, replies, *, canceled=False, daemon_uid=None):
        Path(self.socket_path).unlink(missing_ok=True)
        received = []
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
            listener.bind(self.socket_path)
            listener.listen()
            listener.settimeout(1)

            def server():
                try:
                    transport, _ = listener.accept()
                    with transport:
                        transport.settimeout(1)
                        received.append(transport.recv(256))
                        for reply in replies:
                            transport.sendall(reply)
                except OSError:
                    return

            worker = threading.Thread(target=server)
            worker.start()
            client, active_lock = socket.socketpair()
            with client, active_lock:
                if canceled:
                    active_lock.close()
                with (
                    patch.object(auth, "OWNER_FILE", self.owner),
                    patch.object(auth, "DAEMON_SOCKET", self.socket_path),
                    patch.object(auth.pwd, "getpwnam", return_value=SimpleNamespace(
                        pw_uid=self.uid if daemon_uid is None else daemon_uid
                    )),
                ):
                    decision = auth.authenticate(client)
            worker.join(timeout=2)

        self.assertFalse(worker.is_alive())
        return decision, received

    @unittest.skipIf(os.getuid() == 0, "The desktop authentication client must be unprivileged")
    def test_authenticates_the_kernel_identified_owner(self):
        approved, received = self.relay([b"OK:AUTH", b"ENTICATED\n"])
        username = pwd.getpwuid(self.uid).pw_name
        self.assertEqual(approved, b"authenticated\n")
        self.assertEqual(received, [f"AUTH:{username}:event-horizon-lock-login\n".encode()])

    def test_software_pre_auth_and_partial_results_are_rejected(self):
        for reply in (b"OK:PRE_AUTH\n", b"OK:AUTHENTICATED", b"DENY:FP_DENIED", b"DENY:NOT_AUTHORIZED\n", b""):
            with self.subTest(reply=reply):
                self.assertIsNone(self.relay([reply])[0])

    @unittest.skipIf(os.getuid() == 0, "The desktop authentication client must be unprivileged")
    def test_explicit_rejection_reports_retry(self):
        result, _ = self.relay([b"DENY:FP_", b"DENIED\n"])
        self.assertEqual(result, b"retry\n")

    def test_canceled_lock_cannot_start_a_challenge(self):
        approved, received = self.relay([auth.REPLY], canceled=True)
        self.assertIsNone(approved)
        self.assertTrue(all(reply == b"" for reply in received))

    def test_rejects_a_daemon_with_different_credentials(self):
        approved, received = self.relay([auth.REPLY], daemon_uid=self.uid + 1)
        self.assertIsNone(approved)
        self.assertTrue(all(reply == b"" for reply in received))

    def test_requires_a_matching_protected_owner(self):
        with patch.object(auth, "OWNER_FILE", self.owner):
            self.assertTrue(auth.is_owner(self.uid, self.uid))
            self.assertFalse(auth.is_owner(self.uid + 1, self.uid))
            self.owner.chmod(0o666)
            self.assertFalse(auth.is_owner(self.uid, self.uid))


if __name__ == "__main__":
    unittest.main()
