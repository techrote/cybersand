#!/usr/bin/env python3
"""Adversarial evidence tests: failure isolation must not manufacture a PASS."""
import importlib.util
import copy
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location("read_campaign", Path(__file__).with_name("read_campaign.py"))
READER = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(READER)


class CampaignReaderTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="cybersand008-reader-")
        self.root = Path(self.temp.name)
        self.host = {"source": "a" * 40, "tree": "b" * 40, "native": {"sha256": "c" * 64},
                     "physical_acceptance": False, "fixtures": ["capacity-control", "empty"],
                     "repetitions": 1, "requested_workers": 6, "duration_seconds": 5, "minimum_ticks": 0,
                     "requested_gas_capacity": 1024, "profile": "capacity-c1024"}
        self.contract = {key: copy.deepcopy(self.host[key]) for key in
                         ("fixtures", "repetitions", "requested_workers", "requested_gas_capacity",
                          "duration_seconds", "minimum_ticks", "profile")}
        self.context = {"liquid_solver_policy": {
            "assignments": [{"material": 3, "applied_family": "pressure_flow_v1", "applied_variant": "cached_dormant"}],
            "family_parameters": {"pressure_flow_v1": {"gas_enabled": True, "compartment_capacity": 1024,
                "compartment_volume_limit": 16384, "atmospheric_head_rows": 32}}},
            "wave_flow": {"enabled": False, "scheduling_core_size": 64, "water_cells": 893792,
                          "construction_options": {**READER.PHYSICAL_OPTIONS, "pressure_gas_compartment_capacity": 1024}},
            "water_spray": {"capacity": 32768, "ballistic_enabled": True, "water": {"total": 227916960}}}
        self.campaign = {"schema": "cybersand008.campaign.v1", "complete": True, "failed": True, "cases": []}
        for index, name in enumerate(self.host["fixtures"]):
            failure = name == "capacity-control"
            folder = self.root / f"01-{name}"
            folder.mkdir()
            for stream in ("stdout.log", "stderr.log"):
                (folder / stream).write_text("retained process stream\n")
            process = {"process_id": 100 + index, "exit_code": int(failure), "timed_out": False}
            observation = {"source": self.host["source"], "native_sha256": self.host["native"]["sha256"],
                           "workers": 6, "effective_workers": 6, "applied_gas_capacity": 1024,
                           "applied_solver": "pressure_flow_v1", "driver": "opengl3_angle", "adapter": "test adapter",
                           "native_context_before": self.context, "native_context_after": self.context,
                           "requested_seconds": 5, "minimum_ticks": 0,
                           "recipe": {"extent": [2048, 1024], "edits": READER.OWNER_EDITS, "normalize": False},
                           "initial": {"tick": 0, "generation": 4},
                           "final": {"tick": 91 if failure else 0, "generation": 4, "worker_failed": failure},
                           "frames": [{"interval_usec": 10000, "timestamp_usec": 10000 + 10000 * n,
                                       "drawn_frame": n + 1, "native_tick": 0} for n in range(500)],
                           "ok": not failure, "failures": ["native failed"] if failure else [],
                           "observation_complete": not failure, "rectangle_cap": 32768,
                           "native_observation_window_usec": 5_100_000}
            row = {"fixture": name, "repetition": 1, "source": self.host["source"],
                   "native_sha256": self.host["native"]["sha256"], "requested_workers": 6,
                   "effective_workers": 6, "requested_gas_capacity": 1024, "applied_gas_capacity": 1024,
                   "applied_solver": "pressure_flow_v1", "renderer": "opengl3_angle", "adapter": "test adapter",
                   "outcome": "FAIL" if failure else "PASS", "failure_class": "native_tick_failure" if failure else "",
                   "profile": "capacity-c1024",
                   "process_exit_code": int(failure), "timed_out": False, "observation_complete": not failure,
                   "physical_acceptance": False, "frames": 500, "native_ticks": 91 if failure else 0,
                   "failed_tick_index": 92 if failure else None, "tick_failure_count": 1 if failure else None,
                   "last_tick_error": "pressure gas compartment capacity exhausted" if failure else None}
            self.put(folder / "process.json", process)
            self.put(folder / "gameplay.json", observation)
            self.put(folder / "summary.json", row)
            if failure:
                self.put(folder / "native-fault.json", {**{key: row[key] for key in READER.FAULT_KEYS}, "last_valid_tick": 91})
            self.campaign["cases"].append(row)
        self.save()

    def tearDown(self):
        self.temp.cleanup()

    def put(self, path, data):
        path.write_text(json.dumps(data))

    def save(self):
        self.put(self.root / "host.json", self.host)
        self.put(self.root / "campaign.json", self.campaign)

    def result(self):
        return READER.validate(self.root, expected_native_failures={"capacity-control"}, expected_contract=self.contract)

    def test_expected_native_failure_preserves_failed_campaign_and_later_pass(self):
        result = self.result()
        self.assertTrue(result["evidence_qualified"], result["errors"])
        self.assertFalse(result["campaign_pass"])
        self.assertEqual([row["reported_outcome"] for row in result["cases"]], ["FAIL", "PASS"])

    def test_failure_is_not_accepted_without_explicit_diagnostic_scope(self):
        self.assertFalse(READER.validate(self.root)["evidence_qualified"])

    def test_missing_later_fixture_cannot_qualify_failure_isolation(self):
        self.campaign["cases"].pop()
        self.save()
        self.assertFalse(self.result()["evidence_qualified"])

    def test_partial_observation_cannot_pass(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        observation["observation_complete"] = False
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_missing_native_snapshot_cannot_be_reconstructed_from_summary(self):
        (self.root / "01-capacity-control/native-fault.json").unlink()
        self.assertFalse(self.result()["evidence_qualified"])

    def test_underlying_native_error_must_be_preserved(self):
        path = self.root / "01-capacity-control/native-fault.json"
        fault = READER.read(path)
        del fault["last_tick_error"]
        self.put(path, fault)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_applied_capacity_mismatch_refused(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        observation["applied_gas_capacity"] = 2048
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_false_aggregate_success_refused(self):
        self.campaign["failed"] = False
        self.save()
        self.assertFalse(self.result()["evidence_qualified"])

    def test_mismatched_delivered_package_refused(self):
        result = READER.validate(self.root, package={"source_commit": "d" * 40},
                                 expected_native_failures={"capacity-control"})
        self.assertFalse(result["evidence_qualified"])

    def test_omitted_completed_draw_refused(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        observation["frames"][1]["drawn_frame"] = 5
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_self_reduced_campaign_population_refused(self):
        self.host["fixtures"] = ["capacity-control"]
        self.campaign["cases"].pop()
        self.save()
        self.assertFalse(self.result()["evidence_qualified"])

    def test_short_frames_cannot_hide_behind_claimed_elapsed_time(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        observation["frames"] = observation["frames"][:3]
        self.put(path, observation)
        row = self.campaign["cases"][1]
        row["frames"] = 3
        self.put(self.root / "01-empty/summary.json", row)
        self.save()
        self.assertFalse(self.result()["evidence_qualified"])

    def test_two_consistent_wrong_solver_claims_do_not_qualify(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        for key in ("native_context_before", "native_context_after"):
            observation[key]["liquid_solver_policy"]["assignments"][0]["applied_family"] = "cellular_yield"
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_gas_cannot_be_disabled_to_hide_capacity_failure(self):
        path = self.root / "01-empty/gameplay.json"
        observation = READER.read(path)
        observation["native_context_after"]["liquid_solver_policy"]["family_parameters"]["pressure_flow_v1"]["gas_enabled"] = False
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_owner_recipe_cannot_be_reduced(self):
        path = self.root / "01-capacity-control/gameplay.json"
        observation = READER.read(path)
        observation["recipe"]["edits"][3][3] = 500
        self.put(path, observation)
        self.assertFalse(self.result()["evidence_qualified"])

    def test_unrelated_script_error_cannot_be_hidden_by_expected_failure(self):
        (self.root / "01-capacity-control/stderr.log").write_text("SCRIPT ERROR: Parse Error: test\n")
        self.assertFalse(self.result()["evidence_qualified"])

    def test_native_fault_must_return_nonzero_process_status(self):
        path = self.root / "01-capacity-control/process.json"
        process = READER.read(path)
        process["exit_code"] = 0
        self.put(path, process)
        row = self.campaign["cases"][0]
        row["process_exit_code"] = 0
        self.put(self.root / "01-capacity-control/summary.json", row)
        self.save()
        self.assertFalse(self.result()["evidence_qualified"])


if __name__ == "__main__":
    unittest.main()
