"""Fail-closed evidence-reader regressions; run with unittest or directly."""

from __future__ import annotations

import copy
import importlib.util
import math
from pathlib import Path
import tempfile
import unittest
from unittest import mock

_spec = importlib.util.spec_from_file_location("flight_diagnostics", Path(__file__).with_name("flight_diagnostics.py"))
assert _spec is not None and _spec.loader is not None
reader = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(reader)


def response_probe(*, control: bool = False, failed: bool = False) -> dict:
    name = "initial_raw_omitted_force_control" if control else "initial_raw_custom_both_warm1_force"
    spec = {"id": name, "family": "initial", "factory": "raw", "properties": "custom_both", "input": "force", "warmup": 1}
    if control:
        spec.update({"omit_input": True, "expected_failure_codes": reader.RESPONSE_FAILURES.copy()})
    before = {"velocity": [0.0, 0.0], "angular_velocity": 0.0, "mass": 2.0, "inertia": 200.0}
    after = {"velocity": [0.0, 0.0 if failed else 1.0], "angular_velocity": 0.0 if failed else 0.03,
             "mass": 2.0, "inertia": 200.0}
    probe = {"id": name, "family": "initial", "spec": spec, "events": [{"sequence": 0, "manual_step": 1}],
             "manual_steps": 1, "measurement": {"before_input": before, "after_measurement_step": after,
             "immediate_after_input": after}}
    checks = reader.recomputed_checks(probe)
    probe.update({"checks": [{"code": code, "passed": passed} for code, passed in checks.items()],
                  "failure_codes": [code for code, passed in checks.items() if not passed],
                  "status": reader.classify(checks, spec.get("expected_failure_codes", []))})
    return probe


def receipt(probe: dict) -> dict:
    status = probe["status"]
    return {"schema": reader.SCHEMA, "status": "FAIL" if status in ("FAIL", "CONTROL_INVALID") else "PASS",
            "summary": {"selection_complete": True, "probes": 1, "failing_treatments": int(status == "FAIL"),
                        "controls_detected": int(status == "CONTROL_DETECTED"), "controls_invalid": int(status == "CONTROL_INVALID"),
                        "manual_steps": probe["manual_steps"]}, "probes": [probe]}


def ccd_probe(*, control: bool = False) -> dict:
    name = "ccd_raw_kinematic_disabled_control" if control else "ccd_raw_kinematic_tiny_enabled"
    spec = {"id": name, "family": "ccd", "factory": "raw", "target_mode": "kinematic",
            "radius": 0.125, "wall_width": 0.25, "ccd": not control, "target_ccd": False}
    if control:
        spec["expected_failure_codes"] = reader.CCD_FAILURES.copy()
    trajectory = [{"step": step, "subject": {"position": [216.0 + 200.0 * step if control else 127.75, 32.0],
                   "velocity": [12000.0 if control else 0.0, 0.0], "contacts": 0 if control else 1,
                   "ccd_mode": 0 if control else 1, "mode": 2, "shape_count": 1, "shape_kind": "circle", "shape_data": 0.125},
                   "target": {"position": [128.0, 32.0], "ccd_mode": 0, "mode": 1, "shape_count": 1,
                              "shape_kind": "box", "shape_data": [0.125, 32.0]}}
                  for step in range(12)]
    probe = {"id": name, "family": "ccd", "spec": spec, "trajectory": trajectory, "measurement": {},
             "events": [{"sequence": step, "manual_step": step + 1} for step in range(12)], "manual_steps": 12}
    checks = reader.recomputed_checks(probe)
    probe.update({"checks": [{"code": code, "passed": passed} for code, passed in checks.items()],
                  "failure_codes": [code for code, passed in checks.items() if not passed],
                  "status": reader.classify(checks, spec.get("expected_failure_codes", []))})
    return probe


class EvidenceReaderTests(unittest.TestCase):
    def test_windows_console_launcher_binds_underlying_engine(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            launcher = Path(temporary) / "Godot_v4.7-stable_win64_console.exe"
            engine = Path(temporary) / "Godot_v4.7-stable_win64.exe"
            launcher.write_bytes(b"console wrapper")
            engine.write_bytes(b"actual engine")
            self.assertEqual(reader.engine_binary(launcher, "Windows"), engine)
            self.assertNotEqual(reader.digest(launcher), reader.digest(engine))

    def test_missing_windows_engine_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            launcher = Path(temporary) / "Godot_v4.7-stable_win64_console.exe"
            launcher.write_bytes(b"console wrapper")
            with self.assertRaises(ValueError):
                reader.engine_binary(launcher, "Windows")

    def test_linux_executable_is_its_own_runtime(self) -> None:
        path = Path("/temporary/Godot_v4.7-stable_linux.x86_64")
        self.assertEqual(reader.engine_binary(path, "Linux"), path)

    def test_portable_bootstrap_allows_crlf_but_binds_both_hashes(self) -> None:
        extensions = "res://addons/cybersand_native/cybersand_native.gdextension\nres://addons/godot-rapier2d/godot-rapier2d.gdextension"
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "godot/.godot"
            directory.mkdir(parents=True)
            (directory / "extension_list.cfg").write_bytes(extensions.replace("\n", "\r\n").encode() + b"\r\n")
            (directory / "global_script_class_cache.cfg").write_bytes(b"list=[]\r\n")
            with mock.patch.object(reader, "git", side_effect=[extensions, "list=[]"]):
                identity = reader.bootstrap_identity(root, "test")
            self.assertEqual(len(identity), 2)
            self.assertIn("normalized_sha256", identity["godot/.godot/extension_list.cfg"])

    def test_changed_bootstrap_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "godot/.godot"
            directory.mkdir(parents=True)
            (directory / "extension_list.cfg").write_text("different", encoding="utf-8")
            with mock.patch.object(reader, "git", return_value="committed"):
                with self.assertRaises(ValueError):
                    reader.bootstrap_identity(root, "test")

    def test_missing_extension_registration_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "godot/.godot"
            directory.mkdir(parents=True)
            (directory / "extension_list.cfg").write_text("res://unrelated.gdextension", encoding="utf-8")
            with mock.patch.object(reader, "git", return_value="res://unrelated.gdextension"):
                with self.assertRaises(ValueError):
                    reader.bootstrap_identity(root, "test")

    def test_valid_physical_pass(self) -> None:
        self.assertEqual(reader.validate_receipt(receipt(response_probe())), [])

    def test_actual_failure_remains_valid_failed_evidence(self) -> None:
        value = receipt(response_probe(failed=True))
        self.assertEqual(value["status"], "FAIL")
        self.assertEqual(reader.validate_receipt(value), [])

    def test_control_requires_both_physical_failures(self) -> None:
        value = receipt(response_probe(control=True, failed=True))
        self.assertEqual(value["probes"][0]["status"], "CONTROL_DETECTED")
        self.assertEqual(reader.validate_receipt(value), [])

    def test_control_that_does_not_fail_is_invalid(self) -> None:
        value = receipt(response_probe(control=True))
        self.assertEqual(value["status"], "FAIL")
        self.assertEqual(value["probes"][0]["status"], "CONTROL_INVALID")

    def test_partial_control_is_invalid(self) -> None:
        checks = {"INPUT_LINEAR_RESPONSE": False, "INPUT_ANGULAR_RESPONSE": True}
        self.assertEqual(reader.classify(checks, reader.RESPONSE_FAILURES), "CONTROL_INVALID")

    def test_additional_failure_invalidates_control(self) -> None:
        checks = {**dict.fromkeys(reader.RESPONSE_FAILURES, False), "CCD_MODE_DELIVERED": False}
        self.assertEqual(reader.classify(checks, reader.RESPONSE_FAILURES), "CONTROL_INVALID")

    def test_duplicate_expected_failures_are_not_accepted(self) -> None:
        self.assertEqual(reader.classify({"x": False}, ["x", "x"]), "CONTROL_INVALID")

    def test_weakened_control_registration_is_rejected(self) -> None:
        value = receipt(response_probe(control=True, failed=True))
        value["probes"][0]["spec"]["expected_failure_codes"] = ["INPUT_LINEAR_RESPONSE"]
        self.assertTrue(any("control registration" in error for error in reader.validate_receipt(value)))

    def test_treatment_cannot_declare_its_failure_expected(self) -> None:
        value = receipt(response_probe(failed=True))
        value["probes"][0]["spec"]["expected_failure_codes"] = reader.RESPONSE_FAILURES.copy()
        self.assertTrue(any("control registration" in error for error in reader.validate_receipt(value)))

    def test_claimed_green_checks_do_not_override_actual_state(self) -> None:
        value = receipt(response_probe(failed=True))
        for check in value["probes"][0]["checks"]:
            check["passed"] = True
        self.assertTrue(any("independent state oracle" in error for error in reader.validate_receipt(value)))

    def test_matching_cached_mass_cannot_replace_impulse_response(self) -> None:
        probe = response_probe()
        probe["spec"].update({"family": "mutation", "mutate": True, "input": "impulse"})
        probe["measurement"]["immediate_after_input"].update({"mass": 10.0, "inertia": 1000.0})
        checks = reader.recomputed_checks(probe)
        self.assertFalse(checks["INPUT_LINEAR_RESPONSE"])
        self.assertFalse(checks["INPUT_ANGULAR_RESPONSE"])

    def test_forged_expectation_vector_is_ignored(self) -> None:
        probe = response_probe(failed=True)
        probe["measurement"]["expected_delta_velocity"] = [0.0, 0.0]
        self.assertFalse(reader.recomputed_checks(probe)["INPUT_LINEAR_RESPONSE"])

    def test_force_uses_declared_manual_dt_in_oracle(self) -> None:
        probe = response_probe()
        probe["spec"]["dt"] = 1.0 / 30.0
        self.assertFalse(reader.recomputed_checks(probe)["INPUT_LINEAR_RESPONSE"])

    def test_duplicate_probe_identity_is_rejected(self) -> None:
        value = receipt(response_probe())
        value["probes"].append(copy.deepcopy(value["probes"][0]))
        self.assertTrue(any("duplicate probe" in error for error in reader.validate_receipt(value)))

    def test_missing_check_is_rejected(self) -> None:
        value = receipt(response_probe())
        value["probes"][0]["checks"].pop()
        self.assertTrue(any("independent state oracle" in error for error in reader.validate_receipt(value)))

    def test_missing_event_is_rejected(self) -> None:
        value = receipt(response_probe())
        value["probes"][0]["events"][0]["sequence"] = 1
        self.assertTrue(any("event sequence" in error for error in reader.validate_receipt(value)))

    def test_false_summary_is_rejected(self) -> None:
        value = receipt(response_probe(failed=True))
        value["status"] = "PASS"
        self.assertTrue(any("overall verdict" in error for error in reader.validate_receipt(value)))

    def test_unknown_selection_is_rejected(self) -> None:
        value = receipt(response_probe())
        value["summary"]["selection_complete"] = False
        self.assertTrue(any("incomplete probe" in error for error in reader.validate_receipt(value)))

    def test_non_finite_evidence_is_rejected(self) -> None:
        value = receipt(response_probe())
        value["probes"][0]["measurement"]["unrelated"] = math.nan
        self.assertIn("non-finite value", reader.validate_receipt(value))

    def test_digest_changes_with_physical_state(self) -> None:
        a = receipt(response_probe())
        b = copy.deepcopy(a)
        b["probes"][0]["measurement"]["after_measurement_step"]["velocity"][0] = 0.001
        self.assertNotEqual(reader.semantic_digest(a), reader.semantic_digest(b))

    def test_ccd_enabled_positive_pair(self) -> None:
        self.assertEqual(reader.validate_receipt(receipt(ccd_probe())), [])

    def test_ccd_disabled_control_requires_full_traversal(self) -> None:
        probe = ccd_probe(control=True)
        self.assertEqual(probe["status"], "CONTROL_DETECTED")
        self.assertEqual(reader.validate_receipt(receipt(probe)), [])

    def test_incorrect_delivered_ccd_mode_is_rejected(self) -> None:
        value = receipt(ccd_probe())
        for row in value["probes"][0]["trajectory"]:
            row["subject"]["ccd_mode"] = 0
        self.assertTrue(any("independent state oracle" in error for error in reader.validate_receipt(value)))

    def test_ccd_trace_truncation_is_rejected(self) -> None:
        value = receipt(ccd_probe())
        value["probes"][0]["trajectory"].pop()
        self.assertTrue(any("12 ordered" in error for error in reader.validate_receipt(value)))

    def test_wrong_target_body_type_is_rejected(self) -> None:
        probe = ccd_probe(control=True)
        for row in probe["trajectory"]:
            row["target"]["mode"] = 0
        checks = reader.recomputed_checks(probe)
        self.assertFalse(checks["TARGET_BODY_MODE_DELIVERED"])
        self.assertEqual(reader.classify(checks, reader.CCD_FAILURES), "CONTROL_INVALID")

    def test_wrong_thin_geometry_is_rejected(self) -> None:
        probe = ccd_probe()
        for row in probe["trajectory"]:
            row["target"]["shape_data"] = [10.0, 32.0]
        self.assertFalse(reader.recomputed_checks(probe)["TARGET_GEOMETRY_DELIVERED"])

    def test_static_contact_does_not_certify_disabled_control(self) -> None:
        probe = ccd_probe(control=True)
        for row in probe["trajectory"]:
            row["subject"].update({"position": [127.75, 32.0], "velocity": [0.0, 0.0], "contacts": 1})
        self.assertEqual(reader.classify(reader.recomputed_checks(probe), reader.CCD_FAILURES), "CONTROL_INVALID")

    def test_forged_ccd_maximum_does_not_override_trajectory(self) -> None:
        probe = ccd_probe(control=True)
        probe["measurement"]["max_penetration"] = 0.0
        self.assertFalse(reader.recomputed_checks(probe)["CCD_FULL_TRAVERSAL"])


if __name__ == "__main__":
    unittest.main()
