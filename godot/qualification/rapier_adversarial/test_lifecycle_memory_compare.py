"""Negative controls for memory-comparison eligibility, independent of timing."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import lifecycle_memory_compare as comparison


def write(path, value):
    path.write_text(json.dumps(value) + "\n")


class MemoryComparisonTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bounded, self.retained = self.root / "bounded", self.root / "retained"
        digest = "a" * 64
        self.identity = {"schema": "cybersand.rapier-adversarial.identity.v1", "target_source": "b" * 40,
                         "godot_version": "pinned-test", "godot_sha256": digest, "runner_sha256": digest,
                         "policy_sha256": digest, "lab_files": {"fixture.gd": digest},
                         "project_inputs": {"fixture.gd": digest}, "runtimes": {"native.so": {"sha256": digest, "size": 100}}}
        for retained, case in enumerate((self.bounded, self.retained)):
            case.mkdir()
            chain = ""
            with (case / "samples.jsonl").open("w") as handle:
                for step in range(1, 721):
                    state = hashlib.sha256(str(step).encode()).hexdigest()
                    chain = hashlib.sha256((chain + state).encode()).hexdigest()
                    row = {"step": step, "generation": (step - 1) // 60 + 1, "bodies": 2, "dynamic_bodies": 2,
                           "static_bodies": 0, "shapes": 2, "joints": 0, "sleeping": 0, "reported_contact_points": 0,
                           "max_speed": 12, "finite": True, "semantic_step_executed": True, "state_digest": state,
                           "trace_digest": chain, "godot_static_memory_bytes": 50000 + step * (10 if retained else 1)}
                    handle.write(json.dumps(row) + "\n")
            receipt = {"completed": True, "physics_outcome": "PASS", "failures": 0, "steps_completed": 720,
                       "semantic_steps": 720, "trace_digest": chain,
                       "configuration": {"id": "lifecycle_memory_soak", "steps": 720, "bodies": 2, "adapter": "direct",
                                         "streaming_observer": True, "sample_retention_limit": -1 if retained else 0,
                                         "success_check_retention_limit": 64},
                       "sample_accounting": {"total": 720, "retained": 720 if retained else 0, "dropped": 0 if retained else 720},
                       "check_accounting": {"total": 80, "retained": 64, "successes_dropped": 16, "failures_retained": 0}}
            write(case / "receipt.json", receipt)
            write(case / "process.json", {"returncode": 0, "timed_out": False})
            write(case / "evaluation.json", {"errors": [], "failed_check_codes": []})
            write(case / "rss.json", [{"elapsed_sec": 1.0, "rss_bytes": 1000000}])

    def compare(self, other=None):
        return comparison.compare(self.bounded, self.retained, self.identity, self.identity if other is None else other)

    def mutate_receipt(self, case, action):
        path = case / "receipt.json"
        value = json.loads(path.read_text())
        action(value)
        write(path, value)

    def test_matched_pair_is_descriptive(self):
        result = self.compare()
        self.assertTrue(result["eligible_for_comparison"])
        self.assertEqual(result["leak_verdict"], "NOT_ESTABLISHED")
        self.assertFalse(result["production_acceptance"])
        self.assertEqual(result["retained_minus_bounded_slope_bytes_per_1000_steps"], 9000)
        self.assertEqual(result["bounded"]["static_allocator"]["observations"], 6)

    def test_different_source_rejected(self):
        other = copy.deepcopy(self.identity)
        other["lab_files"]["fixture.gd"] = "c" * 64
        with self.assertRaisesRegex(ValueError, "identity differs"):
            self.compare(other)

    def test_missing_source_rejected(self):
        other = copy.deepcopy(self.identity)
        other["godot_sha256"] = None
        with self.assertRaisesRegex(ValueError, "hash"):
            self.compare(other)

    def test_same_invalid_identity_rejected(self):
        self.identity["runtimes"] = {}
        with self.assertRaisesRegex(ValueError, "runtime identity"):
            self.compare()

    def test_changed_body_count_rejected(self):
        self.mutate_receipt(self.retained, lambda r: r["configuration"].update(bodies=3))
        with self.assertRaisesRegex(ValueError, "configuration differs"):
            self.compare()

    def test_short_stream_rejected(self):
        path = self.retained / "samples.jsonl"
        path.write_text("\n".join(path.read_text().splitlines()[:-1]) + "\n")
        with self.assertRaisesRegex(ValueError, "different lengths"):
            self.compare()

    def test_both_truncated_rejected(self):
        for case in (self.bounded, self.retained):
            path = case / "samples.jsonl"
            path.write_text("\n".join(path.read_text().splitlines()[:-1]) + "\n")
        with self.assertRaisesRegex(ValueError, "Truncated"):
            self.compare()

    def test_changed_physical_trace_rejected(self):
        path = self.retained / "samples.jsonl"
        rows = path.read_text().splitlines()
        value = json.loads(rows[100]); value["state_digest"] = "d" * 64
        rows[100] = json.dumps(value); path.write_text("\n".join(rows) + "\n")
        with self.assertRaisesRegex(ValueError, "Physical trace differs"):
            self.compare()

    def test_equally_corrupted_chain_rejected(self):
        for case in (self.bounded, self.retained):
            path = case / "samples.jsonl"
            rows = path.read_text().splitlines()
            value = json.loads(rows[100]); value["trace_digest"] = "d" * 64
            rows[100] = json.dumps(value); path.write_text("\n".join(rows) + "\n")
        with self.assertRaisesRegex(ValueError, "Broken trace chain"):
            self.compare()

    def test_claimed_bounded_but_retained_rejected(self):
        self.mutate_receipt(self.bounded, lambda r: r["sample_accounting"].update(retained=1, dropped=719))
        with self.assertRaisesRegex(ValueError, "contradicts treatment"):
            self.compare()

    def test_second_observer_variable_rejected(self):
        self.mutate_receipt(self.retained, lambda r: (r["configuration"].update(success_check_retention_limit=63), r["check_accounting"].update(retained=63, successes_dropped=17)))
        with self.assertRaisesRegex(ValueError, "Successful-check treatment differs"):
            self.compare()

    def test_large_success_limit_cannot_claim_constant_observer(self):
        self.mutate_receipt(self.bounded, lambda r: r["configuration"].update(success_check_retention_limit=10**1000))
        with self.assertRaisesRegex(ValueError, "constant observer bound"):
            self.compare()

    def test_unbounded_checks_rejected(self):
        self.mutate_receipt(self.bounded, lambda r: r["check_accounting"].update(retained=65, successes_dropped=15))
        with self.assertRaisesRegex(ValueError, "not bounded"):
            self.compare()

    def test_boolean_sample_limit_rejected(self):
        self.mutate_receipt(self.bounded, lambda r: r["configuration"].update(sample_retention_limit=False))
        with self.assertRaisesRegex(ValueError, "Wrong observer"):
            self.compare()

    def test_godot_integral_configuration_numbers_accepted(self):
        for case, limit in ((self.bounded, 0.0), (self.retained, -1.0)):
            self.mutate_receipt(case, lambda r: r["configuration"].update(sample_retention_limit=limit, success_check_retention_limit=64.0))
        self.assertTrue(self.compare()["eligible_for_comparison"])

    def test_different_evidence_paths_accepted(self):
        for case in (self.bounded, self.retained):
            self.mutate_receipt(case, lambda r: r["configuration"].update(request=str(case / "request.json"), receipt=str(case / "receipt.json")))
        self.assertTrue(self.compare()["eligible_for_comparison"])

    def test_fractional_configuration_limit_rejected(self):
        self.mutate_receipt(self.bounded, lambda r: r["configuration"].update(success_check_retention_limit=64.5))
        with self.assertRaisesRegex(ValueError, "accounting"):
            self.compare()

    def test_process_timeout_rejected(self):
        write(self.bounded / "process.json", {"returncode": 0, "timed_out": True})
        with self.assertRaisesRegex(ValueError, "Incomplete"):
            self.compare()

    def test_reader_failure_rejected(self):
        write(self.bounded / "evaluation.json", {"errors": ["missing_samples"], "failed_check_codes": []})
        with self.assertRaisesRegex(ValueError, "reader rejected"):
            self.compare()

    def test_nonfinite_memory_rejected(self):
        path = self.bounded / "samples.jsonl"
        path.write_text(path.read_text().replace('"godot_static_memory_bytes": 50001', '"godot_static_memory_bytes": NaN', 1))
        with self.assertRaisesRegex(ValueError, "Non-finite"):
            self.compare()

    def frame_pair(self):
        for enabled, case in enumerate((self.bounded, self.retained)):
            def mutate(r):
                r["configuration"].update(sample_retention_limit=0, allow_frame_drains=True, lifecycle_drain_world_boundaries=bool(enabled))
                r["sample_accounting"] = {"total": 720, "retained": 0, "dropped": 720}
                r["timing"] = {"process_frame_drains": 12 if enabled else 0, "process_frame_drain_usec": 1000 if enabled else 0, "drain_physics_frame_opportunities": 1 if enabled else 0}
                r["check_counts"] = {"drain_preserves_physical_state": {"passed": 12, "failed": 0}} if enabled else {}
            self.mutate_receipt(case, mutate)

    def compare_frames(self):
        return comparison.compare(self.bounded, self.retained, self.identity, self.identity, "frame-drain")

    def test_frame_pair_requires_real_state_witnesses(self):
        self.frame_pair()
        result = self.compare_frames()
        self.assertTrue(result["eligible_for_comparison"])
        self.assertEqual(result["frame_drain"]["process_frames"]["count"], 12)
        self.assertEqual(result["leak_verdict"], "NOT_ESTABLISHED")

    def test_missing_frame_drains_rejected(self):
        self.frame_pair()
        self.mutate_receipt(self.retained, lambda r: r["timing"].update(process_frame_drains=11))
        with self.assertRaisesRegex(ValueError, "incomplete boundary"):
            self.compare_frames()

    def test_unwitnessed_frame_drains_rejected(self):
        self.frame_pair()
        self.mutate_receipt(self.retained, lambda r: r.update(check_counts={}))
        with self.assertRaisesRegex(ValueError, "preserve the physical state"):
            self.compare_frames()

    def test_hidden_frame_work_rejected(self):
        self.frame_pair()
        self.mutate_receipt(self.bounded, lambda r: r["timing"].update(process_frame_drain_usec=1))
        with self.assertRaisesRegex(ValueError, "Undeclared frame"):
            self.compare_frames()


if __name__ == "__main__":
    unittest.main()
