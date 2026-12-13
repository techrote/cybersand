"""Reject startup-bound substitution, hidden native failures and missing camera phases."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
import common as c
import qualification_maintenance as q


class NativeCameraWaitCustody(unittest.TestCase):
    def setUp(self):
        self.source = c.ROOT
        path = self.source / "godot/tests/support/ci_execution_policy.json"
        raw = json.loads(path.read_bytes())
        keys = ("main_ack_seconds", "graphical_case_seconds", "godot_import_seconds",
                "operation_seconds", "complex_fixture_seconds", "hosted_job_minutes",
                "diagnostic_capture_seconds", "terminate_grace_seconds")
        state = {"host_valid": True, "applied": True, "workbench_busy": False, "editor_busy": False,
                 "pending_apply": False, "paint_busy": False, "native_failed": False,
                 "snapshot_failed": False, "owner_refusal": ""}
        cold = {"operation": "ordinary Workbench ready", "watchdog": "main_ack_seconds", "limit_ms": 600000,
                "elapsed_ms": 61234, "completed": True, "stop_reason": "predicate",
                "readiness_before": dict(state, applied=False, pending_apply=True),
                "readiness_after": dict(state)}
        operation = dict(copy.deepcopy(cold), operation="native readback arrives",
                         watchdog="fixed_fixture_30000_ms", limit_ms=30000, elapsed_ms=42)
        self.result = {"schema": "native-pixel-camera-v1", "checks": 1728, "failures": [], "headless": False,
            "display_server": "Windows", "execution_watchdogs": {
                "ok": True, "schema_version": 1, "scale": 1.0,
                "path": "res://tests/support/ci_execution_policy.json", "sha256": c.digest(path),
                "watchdogs": {key: raw["watchdogs"][key] for key in keys}},
            "source_hashes": {"res://tests/support/"+name: c.digest(self.source/"godot/tests/support"/name)
                              for name in ("ci_execution_policy.gd", "ci_execution_policy.json")},
            "wait_observations": [cold, operation],
            "root_stretch_receipts": [{"sample_count": 8, "root_scale": [0.5, 0.5]} for _ in range(3)]
                + [{"cursor": [31, 29], "expected_cursor": [31, 29], "hover_window": [960, 720],
                    "ambient_gui_input_disabled": True} for _ in range(3)],
            "moving_follow_receipts": [{"physics_step": i+1, "source": "live",
                **{key: [1.0, 2.0] for key in ("position", "camera_origin", "presented_origin", "terrain_origin", "selected")}}
                for i in range(12)],
            "native_receipts": [{"backend": "CyberNativeCellWorld", "materials_sha256": "a"*64} for _ in range(6)],
            "geometry_receipts": [{"graphical": True, "draws_waited": 1}],
            "mounted_bounds_receipt": {key: [1.0, 2.0] for key in
                ("content", "physical_basis", "physical_origin", "sample", "inverse_sample")}}

    def reject(self, result):
        with self.assertRaises(ValueError):
            q.verify_native_camera_waits(result, self.source)

    def test_policy_bound_startup_and_original_operation_bounds_are_accepted(self):
        # Cold startup may exceed the old 60s limit while remaining honestly recorded.
        q.verify_native_camera_waits(self.result, self.source)

    def test_policy_or_executed_watchdog_input_substitution_is_rejected(self):
        for key, value in (("sha256", "f"*64), ("path", "another.json"), ("scale", 0.5),
                           ("scale", True), ("scale", float("inf")), ("ok", False)):
            with self.subTest(key=key, value=value):
                changed = copy.deepcopy(self.result)
                changed["execution_watchdogs"][key] = value
                self.reject(changed)
        changed = copy.deepcopy(self.result)
        changed["execution_watchdogs"]["watchdogs"]["main_ack_seconds"] = 900
        self.reject(changed)
        changed = copy.deepcopy(self.result)
        changed["source_hashes"]["res://tests/support/ci_execution_policy.gd"] = "f"*64
        self.reject(changed)

    def test_missing_duplicate_or_reordered_initial_wait_is_rejected(self):
        for rows in ([], self.result["wait_observations"][1:],
                     [self.result["wait_observations"][0]]*2,
                     list(reversed(self.result["wait_observations"]))):
            changed = copy.deepcopy(self.result)
            changed["wait_observations"] = copy.deepcopy(rows)
            self.reject(changed)

    def test_changed_cold_or_later_bound_is_rejected(self):
        for index, key, value in ((0, "limit_ms", 60000), (0, "watchdog", "fixed_fixture_30000_ms"),
                                  (1, "limit_ms", 600000), (1, "watchdog", "main_ack_seconds")):
            changed = copy.deepcopy(self.result)
            changed["wait_observations"][index][key] = value
            self.reject(changed)

    def test_failure_deadline_and_invalid_elapsed_cannot_be_presented_as_success(self):
        for key, value in (("completed", False), ("stop_reason", "deadline"), ("stop_reason", "native_failure"),
                           ("elapsed_ms", -1), ("elapsed_ms", True), ("elapsed_ms", 600001)):
            changed = copy.deepcopy(self.result)
            changed["wait_observations"][0][key] = value
            self.reject(changed)

    def test_native_failure_or_unready_owner_cannot_qualify(self):
        for boundary in ("readiness_before", "readiness_after"):
            for key, value in (("native_failed", True), ("snapshot_failed", True), ("owner_refusal", "refused"),
                               ("host_valid", False)):
                changed = copy.deepcopy(self.result)
                changed["wait_observations"][0][boundary][key] = value
                self.reject(changed)
        for key, value in (("applied", False), ("workbench_busy", True), ("editor_busy", True),
                           ("pending_apply", True), ("paint_busy", True)):
            changed = copy.deepcopy(self.result)
            changed["wait_observations"][0]["readiness_after"][key] = value
            self.reject(changed)

    def test_missing_or_placeholder_mounted_phases_are_rejected(self):
        for key, value in (("root_stretch_receipts", []), ("root_stretch_receipts", [{}]*6),
                           ("moving_follow_receipts", []), ("moving_follow_receipts", [{}]*12),
                           ("native_receipts", []), ("geometry_receipts", []), ("mounted_bounds_receipt", {})):
            changed = copy.deepcopy(self.result)
            changed[key] = value
            self.reject(changed)
        changed = copy.deepcopy(self.result)
        changed["moving_follow_receipts"][5]["physics_step"] = changed["moving_follow_receipts"][4]["physics_step"]
        self.reject(changed)

    def test_summary_binds_persisted_camera_receipt_to_process_footer(self):
        with tempfile.TemporaryDirectory() as directory:
            location = Path(directory)
            case = next(row for row in q.CASES if row[0] == "native-pixel-camera")
            (location/"process.log").write_text("NATIVE_PIXEL_CAMERA_RESULT "+json.dumps(self.result)+"\n")
            (location/"native-pixel-camera.json").write_text(json.dumps(self.result))
            self.assertEqual(q.summary(location, case, self.source), self.result)
            changed = copy.deepcopy(self.result)
            changed["wait_observations"][0]["elapsed_ms"] += 1
            (location/"native-pixel-camera.json").write_text(json.dumps(changed))
            with self.assertRaises(ValueError): q.summary(location, case, self.source)

    def test_other_case_summaries_do_not_require_camera_specific_receipts(self):
        with tempfile.TemporaryDirectory() as directory:
            location = Path(directory)
            (location/"process.log").write_text('WB_NUMERIC_FOCUS {"checks":29,"failures":[]}\n')
            self.assertEqual(q.summary(location, q.CASES[0], self.source), {"checks":29,"failures":[]})


if __name__ == "__main__":
    unittest.main()
