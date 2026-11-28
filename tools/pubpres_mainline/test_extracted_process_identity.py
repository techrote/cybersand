"""PID-reuse controls for extracted persistent-shortcut process identity."""
from __future__ import annotations

from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extracted


def instance(pid: int, start_id: int, exit_time: int) -> dict:
    return {"pid": pid, "start_id": start_id, "exit_filetime_100ns": exit_time}


def shortcut(session: str, processes: list[dict]) -> dict:
    return {"profile": {"session_id": session}, "engine_process_instances": processes}


class FreshPersistentProcessIdentityTests(unittest.TestCase):
    def valid_shortcuts(self):
        # PID 1784 is reused by Windows after the first process has exited.
        # Its creation FILETIME distinguishes the later process instance.
        first = shortcut("same-session", [instance(1784, 100, 150), instance(2444, 160, 220)])
        reopened = shortcut("same-session", [instance(5872, 300, 350), instance(1784, 400, 450)])
        return [first, reopened]

    def test_accepts_pid_reuse_after_all_first_processes_exit(self):
        result = extracted.validate_fresh_persistent_processes(self.valid_shortcuts())
        self.assertIsNone(result)

    def test_refuses_same_pid_and_creation_identity_in_both_launches(self):
        shortcuts = self.valid_shortcuts()
        shortcuts[1]["engine_process_instances"][1] = instance(1784, 100, 450)
        with self.assertRaises(ValueError):
            extracted.validate_fresh_persistent_processes(shortcuts)

    def test_refuses_missing_creation_identity(self):
        shortcuts = self.valid_shortcuts()
        del shortcuts[1]["engine_process_instances"][0]["start_id"]
        with self.assertRaises(ValueError):
            extracted.validate_fresh_persistent_processes(shortcuts)

    def test_refuses_first_engine_process_still_alive_at_reopen(self):
        shortcuts = self.valid_shortcuts()
        shortcuts[0]["engine_process_instances"][1]["exit_filetime_100ns"] = 320
        with self.assertRaises(ValueError):
            extracted.validate_fresh_persistent_processes(shortcuts)

    def test_refuses_different_saved_profile_sessions(self):
        shortcuts = self.valid_shortcuts()
        shortcuts[1]["profile"]["session_id"] = "another-session"
        with self.assertRaises(ValueError):
            extracted.validate_fresh_persistent_processes(shortcuts)

    def test_refuses_duplicate_process_instance_within_one_launch(self):
        shortcuts = self.valid_shortcuts()
        shortcuts[0]["engine_process_instances"][1] = instance(1784, 100, 220)
        with self.assertRaises(ValueError):
            extracted.validate_fresh_persistent_processes(shortcuts)


if __name__ == "__main__":
    unittest.main()
