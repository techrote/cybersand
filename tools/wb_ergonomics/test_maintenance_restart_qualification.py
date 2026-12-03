"""Reject restarted-profile evidence that cannot be tied to its actual writer."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import common as c
import qualification_maintenance as q


class RestartCustody(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.output = Path(self.temporary.name)
        saved = self.output / "canvas-save-load/saved-start.json"
        saved.parent.mkdir()
        saved.write_text('{"fixture":"actual closed writer input"}\n', encoding="utf-8")
        self.sha = c.digest(saved)
        self.writer = {"passed": True, "process": {"pid": 41}, "restart_input": {
            "user_data_dir": "/isolated/profile/Cyber Sand Reference Sandbox", "relative_path": q.CANVAS_SAVE,
            "sha256": self.sha, "bytes": saved.stat().st_size, "evidence_path": "canvas-save-load/saved-start.json"}}
        self.reader = {"passed": True, "process": {"pid": 42, "argv": ["--wb-writer-pid=41", "--wb-saved-sha256=" + self.sha]},
            "summary": {"schema": "wb-canvas-reopen-v1", "process_id": 42, "writer_process_id": 41,
                "user_data_dir": self.writer["restart_input"]["user_data_dir"], "saved_relative_path": q.CANVAS_SAVE,
                "saved_name": "canvas-regression", "reopen_mode": True, "readback_completed": True,
                "refusal_witnesses": {"missing": True, "corrupt": True}, "saved_file_sha256": self.sha,
                "expected_saved_file_sha256": self.sha, "saved_file_sha256_after": self.sha}}

    def test_original_writer_and_separate_reader_are_accepted(self):
        q.verify_canvas_restart(self.writer, self.reader, self.output)

    def test_same_process_wrong_profile_partial_readback_or_changed_bytes_are_rejected(self):
        for key, value in (("process_id", 41), ("writer_process_id", 99), ("user_data_dir", "/another/profile"),
                           ("reopen_mode", False), ("readback_completed", False), ("saved_file_sha256_after", "f" * 64),
                           ("expected_saved_file_sha256", "f" * 64), ("saved_relative_path", "another.json"),
                           ("refusal_witnesses", {"missing": True, "corrupt": False})):
            with self.subTest(field=key):
                reader = copy.deepcopy(self.reader)
                reader["summary"][key] = value
                with self.assertRaises(ValueError): q.verify_canvas_restart(self.writer, reader, self.output)

    def test_missing_original_input_and_substituted_arguments_are_rejected(self):
        reader = copy.deepcopy(self.reader)
        reader["process"]["argv"] = []
        with self.assertRaises(ValueError): q.verify_canvas_restart(self.writer, reader, self.output)
        saved = self.output / self.writer["restart_input"]["evidence_path"]
        saved.write_text("changed")
        with self.assertRaises(ValueError): q.verify_canvas_restart(self.writer, self.reader, self.output)

    def test_windows_directory_spelling_is_normalized_without_relaxing_linux_case(self):
        self.writer["restart_input"]["user_data_dir"] = r"D:\Fresh Profile\Godot\app_userdata\Sandbox"
        self.reader["summary"]["user_data_dir"] = "d:/Fresh Profile/Godot/app_userdata/Sandbox"
        q.verify_canvas_restart(self.writer, self.reader, self.output)
        self.writer["restart_input"]["user_data_dir"] = "/tmp/CaseSensitive"
        self.reader["summary"]["user_data_dir"] = "/tmp/casesensitive"
        with self.assertRaises(ValueError): q.verify_canvas_restart(self.writer, self.reader, self.output)

    def preference_pair(self):
        expected = {"version": 1, "preset": "Architecture", "density": "compact", "text_scale": 130,
                    "collapsed": True, "tab": 1, "blueprint": True, "grid_spacing": 16,
                    "grid_coordinates": True, "grid_boundaries": True,
                    "netgraph_mode": "micro", "navigation": {"pan_sensitivity": 2.0, "fine_zoom": True, "zoom_step": 1.5}}
        saved = self.output / "preferences-seed/saved-preferences.json"
        saved.parent.mkdir()
        saved.write_text(json.dumps(expected) + "\n", encoding="utf-8")
        sha = c.digest(saved)
        seed = {"passed": True, "process": {"pid": 51, "argv": ["--wb-preferences-phase=seed"]}, "restart_input": {
            "relative_path": q.PREFERENCES_SAVE, "evidence_path": "preferences-seed/saved-preferences.json",
            "bytes": saved.stat().st_size, "sha256": sha, "user_data_dir": "/isolated/preferences"}}
        seed["summary"] = {"schema": "wb-preferences-restart-v1", "settings_relative_path": q.PREFERENCES_SAVE,
                           "phase": "seed", "process_id": 51, "user_data_dir": "/isolated/preferences",
                           "settings_file_sha256": sha, "settings_file_sha256_after": sha, "settings_file_sha256_before": "",
                           "explicit_save_via_menu": True, "preference_setter_calls": 1,
                           "native_invariants": {key: True for key in ("authored_world", "camera_origin", "camera_view", "generation", "revision", "tick")},
                           "expected": expected, "observed": expected}
        reopen = {"passed": True, "process": {"pid": 52, "argv": ["--wb-preferences-phase=reopen",
            "--wb-preferences-writer-pid=51", "--wb-preferences-sha256=" + sha]},
            "summary": dict(seed["summary"], phase="reopen", process_id=52, writer_process_id=51,
                            settings_file_sha256_before=sha, startup_restored=True, startup_observed=expected, preference_setter_calls=0,
                            expected_settings_file_sha256=sha)}
        return seed, reopen

    def test_full_preference_configuration_is_restored_by_another_process(self):
        seed, reopen = self.preference_pair()
        q.verify_preferences_restart(seed, reopen, self.output)

    def test_incomplete_or_substituted_preference_restore_is_rejected(self):
        seed, original = self.preference_pair()
        for key, value in (("phase", "seed"), ("writer_process_id", 52), ("settings_file_sha256", "f" * 64),
                           ("expected_settings_file_sha256", "f" * 64), ("observed", {}), ("user_data_dir", "/other"),
                           ("startup_restored", False), ("startup_observed", {}), ("preference_setter_calls", 1),
                           ("settings_file_sha256_before", ""), ("settings_file_sha256_after", "f" * 64), ("native_invariants", {})):
            with self.subTest(field=key):
                reopen = copy.deepcopy(original)
                reopen["summary"][key] = value
                with self.assertRaises(ValueError): q.verify_preferences_restart(seed, reopen, self.output)


if __name__ == "__main__":
    unittest.main()
