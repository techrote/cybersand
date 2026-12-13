"""Strict restart custody keeps the console owner and binds its actual engine."""
import copy
import ntpath
import unittest

import workbench_restart_context as subject


LAUNCHER = r"C:\qualified engine\Godot_v4.7-stable_win64_console.exe"
ENGINE = subject.engine_executable(LAUNCHER)


class Reader:
    def __init__(self):
        self.rows = {
            42: {"pid": 42, "parent_pid": 10, "image_name": ntpath.basename(LAUNCHER),
                 "start_id": 100, "executable": LAUNCHER},
            43: {"pid": 43, "parent_pid": 42, "image_name": ntpath.basename(ENGINE),
                 "start_id": 105, "executable": ENGINE},
        }
        self.reads = 0

    def inventory(self):
        self.reads += 1
        return copy.deepcopy(self.rows)

    def identity(self, row):
        return copy.deepcopy(self.rows[row["pid"]])


class RestartEngineIdentityTests(unittest.TestCase):
    def record(self, observer):
        return {"pid": 42, "command": [LAUNCHER], "engine_process": observer.result}

    def test_engine_is_observed_once_and_wrapper_remains_the_launched_owner(self):
        reader = Reader()
        observer = subject.WindowsEngineObserver(LAUNCHER, reader)
        observer.sample(42)
        record = self.record(observer)
        self.assertEqual(subject.engine_pid(record), 43)
        self.assertEqual(record["pid"], 42)
        self.assertEqual(record["command"], [LAUNCHER])
        reader.rows.clear()
        observer.sample(42)
        self.assertEqual(reader.reads, 1)
        self.assertEqual(subject.engine_pid(record), 43)

    def test_waits_for_actual_child_and_ignores_unrelated_engine(self):
        reader = Reader()
        reader.rows[43]["parent_pid"] = 999
        observer = subject.WindowsEngineObserver(LAUNCHER, reader)
        observer.sample(42)
        self.assertFalse(observer.result["available"])
        reader.rows[43]["parent_pid"] = 42
        observer.sample(42)
        self.assertEqual(subject.engine_pid(self.record(observer)), 43)

    def test_ambiguous_children_wrong_image_and_reused_pid_are_refused(self):
        for failure in ("ambiguous", "wrong_image", "older_child", "wrong_launcher"):
            with self.subTest(failure=failure):
                reader = Reader()
                if failure == "ambiguous":
                    reader.rows[44] = dict(reader.rows[43], pid=44)
                elif failure == "wrong_image":
                    reader.rows[43]["executable"] = r"C:\unrelated\Godot_v4.7-stable_win64.exe"
                elif failure == "older_child":
                    reader.rows[43]["start_id"] = 99
                else:
                    reader.rows[42]["executable"] = r"C:\unrelated\Godot_v4.7-stable_win64_console.exe"
                observer = subject.WindowsEngineObserver(LAUNCHER, reader)
                observer.sample(42)
                self.assertTrue(observer.result["errors"])
                with self.assertRaisesRegex(ValueError, "independently observed"):
                    subject.engine_pid(self.record(observer))

    def test_self_reported_fixture_pid_cannot_replace_external_observation(self):
        record = {"pid": 42, "command": [LAUNCHER],
                  "restart_evidence": {"summary": {"process_id": 43}}}
        with self.assertRaisesRegex(ValueError, "independently observed"):
            subject.engine_pid(record)

    def test_writer_arguments_use_only_observed_engine_pid(self):
        observer = subject.WindowsEngineObserver(LAUNCHER, Reader())
        observer.sample(42)
        record = {**self.record(observer), "name": subject.PREF_SEED, "status": "passed",
                  "restart_evidence": {"restart_input": {"relative_path": subject.maintenance.PREFERENCES_SAVE,
                                                        "sha256": "a" * 64}}}
        self.assertEqual(subject.writer_witness(subject.PREF_REOPEN, record),
                         ["--wb-preferences-writer-pid=43", "--wb-preferences-sha256=" + "a" * 64])

    def test_direct_engine_launch_keeps_original_process_identity(self):
        self.assertEqual(subject.engine_pid({"pid": 42, "command": ["/qualified/godot"]}), 42)


if __name__ == "__main__":
    unittest.main()
