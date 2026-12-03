"""Adverse-control tests for the new continuous evidence reader.

Every record made here is synthetic unit-test data, never engine qualification.
No application is launched and no shortened continuous execution is substituted.
"""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import continuous as campaign


SOURCE = {"source_commit": "1" * 40, "source_tree": "2" * 40}
REGISTRATION_SHA = "3" * 64


def request():
    return {"schema": "workbench-production-002-netgraph-continuous-run-v1", "run_epoch": 1,
            "phases": copy.deepcopy(campaign.PHASES), "minimum_memavailable_bytes": campaign.MIN_AVAILABLE,
            "scope": "new-full-1200-second-continuous-actor-workshop",
            "historical_driver_byte_equivalence": False, "disposition": "Draft/HOLD"}


def synthetic_data():
    """Complete declared 1200-second shape solely for reader rejection tests."""
    data = {"schema": "workbench-netgraph-continuous-v1", "source_commit": SOURCE["source_commit"],
            "registration_sha256": REGISTRATION_SHA, "historical_driver_byte_equivalence": False,
            "completed": True, "failures": [], "checks": 200, "platform": "Linux", "display": "x11",
            "renderer": "opengl3", "engine": {"string": "4.7-stable (official)"},
            "setup_sha256": campaign.SETUP_SHA256, "settings": copy.deepcopy(campaign.SETTINGS),
            "warmup": {"minimum_seconds": 60.0, "limit_usec": 300_000_000, "started_usec": 10_000_000,
                       "ended_usec": 70_000_000, "owner_count": 96, "callback_count": 512},
            "phases": [], "observations": [],
            "shutdown": {"host_tree_exited": True, "host_freed": True, "native_thread_stopped": True}}
    started = 100_000_000
    for index, phase in enumerate(campaign.PHASES):
        duration = phase["seconds"] * 1_000_000
        rows = []
        for nominal in range(0, duration + 1, 10_000_000):
            stamp = started + nominal
            off = phase["mode"] == "off"
            owner_count = 0 if off else (96 if index == 0 else min(96, nominal // 200_000))
            frame_count = 0 if off else (512 if index == 0 else min(512, nominal // 100_000))
            observer = {key: 0 for key in campaign.COUNTERS}
            if not off:
                base = 1000 if index == 0 else 0
                observer.update({key: base + nominal // 100_000 for key in campaign.COUNTERS})
                observer["sampling_calls"] = base + nominal // 200_000
                observer["presentation_calls"] = base + nominal // (500_000 if index == 0 else 1_000_000)
            observer.update(history_size=owner_count, history_capacity=96,
                            frame_history_size=frame_count, frame_history_capacity=512)
            row = {"phase": index, "kind": "start" if nominal == 0 else ("end" if nominal == duration else "periodic"),
                   "monotonic_usec": stamp, "phase_elapsed_usec": nominal, "nominal_phase_usec": nominal,
                   "mode": phase["mode"], "healthy": True, "world_generation": 7, "physical_epoch": 2,
                   "actors": 6, "bodies": 24, "native_tick": stamp // 100_000, "physical_step": stamp // 100_000,
                   "observer": observer, "owner_history_usec": [stamp - 10_000 - offset * 200_000
                                                                for offset in reversed(range(owner_count))],
                   "callback_history_first_usec": stamp - 10_000 - (frame_count - 1) * 100_000 if frame_count else -1,
                   "callback_history_last_usec": stamp - 10_000 if frame_count else -1}
            if row["kind"] == "periodic":
                row["missed_prior_intervals"] = 0
            rows.append(row)
        last = rows[-1]
        owner = {key: list(last["owner_history_usec"]) if key == "times_usec" else [1.0] * len(last["owner_history_usec"])
                 for key in campaign.OWNER_FIELDS}
        times = list(range(last["callback_history_first_usec"], last["callback_history_last_usec"] + 1, 100_000)) if not off else []
        data["phases"].append({"index": index, **phase, "requested_seconds": phase["seconds"],
                               "started_usec": started, "ended_usec": started + duration, "elapsed_usec": duration,
                               "callbacks": duration // 100_000, "missed_record_intervals": 0,
                               "start": rows[0], "end": rows[-1], "owner_history": owner,
                               "callback_history": {"times_usec": times, "intervals_ms": [100.0] * len(times)}})
        data["observations"].extend(rows)
        started += duration + 100_000
    return data


def synthetic_artifact(folder):
    """Synthetic files exercise the reader's custody checks, not a real archive."""
    evidence = folder / "engine-evidence"
    evidence.mkdir()
    inventory = {"godot/example.gd": {"sha256": "5" * 64, "bytes": 1}}
    contract = {"source": SOURCE, "request": request(), "original_contract_inputs_sha256": {"original.py": "7" * 64},
                "driver_sha256": "8" * 64, "reader_sha256": "9" * 64, "copied_inputs": inventory,
                "runtime": {"native-test-fixture": {"sha256": "a" * 64}, "rapier-test-fixture": {"sha256": "b" * 64}}}
    registration = {"schema": "workbench-production-002-continuous-registration-v1", **contract, "phases": campaign.PHASES,
                    "maximum_records": 128, "record_interval_seconds": 10, "historical_driver_available": False,
                    "source_inputs_sha256": campaign.inventory_hash(inventory)}
    campaign.c.write_json(folder / "registration.json", registration)
    campaign.c.write_json(folder / "memory-precondition.json", {"passed": True,
                          "observed_bytes": campaign.MIN_AVAILABLE, "required_bytes": campaign.MIN_AVAILABLE,
                          "candidate_copy_started": False, "engine_started": False, "engine_phase_seconds": 0})
    data = synthetic_data()
    data["registration_sha256"] = campaign.c.digest(folder / "registration.json")
    campaign.c.write_json(evidence / "continuous.json", data)
    (evidence / "observations.jsonl").write_text("".join(json.dumps(row) + "\n" for row in data["observations"]))
    (evidence / "process.log").write_text("WB_NETGRAPH_CONTINUOUS " + json.dumps({"checks": data["checks"], "failures": [], "completed": True, "phases": 3}) + "\n")
    for name in ("laboratory-start.png", "compact-complete.png"):
        (evidence / name).write_bytes(b"synthetic fixture placeholder; not graphical evidence")
    receipt = {"source": SOURCE, "registration_sha256": campaign.c.digest(folder / "registration.json"),
               "memory_precondition_sha256": campaign.c.digest(folder / "memory-precondition.json"),
               "engine": {"platform": "linux", "version": campaign.c.VERSION, "engine_sha256": campaign.ENGINE_SHA256,
                          "archive_algorithm": "sha256", "archive_digest": campaign.ENGINE_ARCHIVE_SHA256},
               "process": {"exit_code": 0, "timed_out": False, "seconds": 1400,
                           "memory": {"samples": [{"rss_bytes": 1000}]}},
               "files_sha256": {path.name: campaign.c.digest(path) for path in evidence.iterdir()},
               "source_inputs_after_sha256": registration["source_inputs_sha256"],
               "copied_inputs_after_verified": True, "runtime_after": contract["runtime"], "engine_after_sha256": campaign.ENGINE_SHA256}
    campaign.c.write_json(folder / "receipt.json", receipt)
    return receipt, contract


class ContinuousAdmissionTests(unittest.TestCase):
    def test_only_full_original_phase_order_and_memory_threshold_are_admitted(self):
        value = request()
        self.assertEqual(campaign.validate_request(value), value)
        replacements = [{"phases": value["phases"][:2]}, {"phases": list(reversed(value["phases"]))},
                        {"phases": [{"mode": "laboratory", "seconds": 72}, *value["phases"][1:]]},
                        {"minimum_memavailable_bytes": campaign.MIN_AVAILABLE - 1},
                        {"historical_driver_byte_equivalence": True}, {"historical_driver_byte_equivalence": 0},
                        {"disposition": "Ready"}, {"seconds": 10}]
        for changed in replacements:
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                campaign.validate_request({**value, **changed})

    def test_boolean_or_unbounded_epoch_is_not_authorization(self):
        for epoch in (True, False, 0, 3, 1.0, "1"):
            with self.subTest(epoch=epoch), self.assertRaises(ValueError):
                campaign.validate_request({**request(), "run_epoch": epoch})

    def test_exact_memory_threshold_is_preserved(self):
        threshold_kib = campaign.MIN_AVAILABLE // 1024
        for kib, accepted in ((threshold_kib - 1, False), (threshold_kib, True), (threshold_kib + 1, True)):
            with self.subTest(kib=kib):
                result = campaign.memory_admission(f"MemTotal: 8000000 kB\nMemAvailable: {kib} kB\n")
                self.assertIs(result["passed"], accepted)
                self.assertEqual(result["observed_bytes"], kib * 1024)
                self.assertFalse(result["candidate_copy_started"] or result["engine_started"])

    def test_missing_duplicate_or_wrong_unit_memory_records_are_refused(self):
        for text in ("MemFree: 3000000 kB\n", "MemAvailable: 3 GB\n", "MemAvailable: -1 kB\n",
                     "MemAvailable: 3000000 kB\nMemAvailable: 4000000 kB\n"):
            with self.subTest(text=text), self.assertRaises(ValueError):
                campaign.memory_admission(text)

    def test_memory_refusal_precedes_directory_creation_and_copy(self):
        with tempfile.TemporaryDirectory() as folder, mock.patch.object(campaign.shutil, "copy2") as copier:
            destination = Path(folder) / "fresh source"
            with self.assertRaisesRegex(ValueError, "pre-copy memory"):
                campaign.copy_candidate_after_admission(Path(folder), destination, {"godot/absent": {}},
                                                         {"passed": False, "observed_bytes": campaign.MIN_AVAILABLE - 1024})
            self.assertFalse(destination.exists())
            copier.assert_not_called()

    def test_copy_verifies_actual_bytes_and_refuses_reuse(self):
        with tempfile.TemporaryDirectory() as folder:
            source, destination = Path(folder) / "original", Path(folder) / "fresh source"
            source.mkdir()
            payload = source / "data.txt"
            payload.write_bytes(b"source-bound bytes\n")
            inventory = {"data.txt": {"sha256": hashlib.sha256(payload.read_bytes()).hexdigest(), "bytes": payload.stat().st_size}}
            admitted = {"passed": True, "observed_bytes": campaign.MIN_AVAILABLE}
            campaign.copy_candidate_after_admission(source, destination, inventory, admitted)
            with self.assertRaisesRegex(ValueError, "fresh candidate"):
                campaign.copy_candidate_after_admission(source, destination, inventory, admitted)
            (destination / "data.txt").write_bytes(b"changed after copying")
            with self.assertRaisesRegex(ValueError, "immutable input differs"):
                campaign.verify_inventory(destination, inventory)


class ContinuousReaderTests(unittest.TestCase):
    def setUp(self):
        self.data = synthetic_data()

    def verify(self, data=None):
        return campaign.verify_data(data or self.data, SOURCE, REGISTRATION_SHA)

    def test_synthetic_complete_shape_is_descriptive_not_production_admission(self):
        result = self.verify()
        self.assertEqual(result["timed_seconds"], 1200)
        self.assertEqual([row["records"] for row in result["phases"]], [73, 13, 37])
        self.assertFalse(result["production_admission"] or result["matched_performance_comparison"])

    def test_truncated_phase_and_missing_periodic_record_are_refused(self):
        self.data["phases"][0]["ended_usec"] -= 1
        self.data["phases"][0]["elapsed_usec"] -= 1
        with self.assertRaises(ValueError): self.verify()
        self.data = synthetic_data()
        del self.data["observations"][5]
        with self.assertRaisesRegex(ValueError, "observation slots"):
            self.verify()

    def test_off_must_remain_completely_inactive(self):
        for key in campaign.COUNTERS:
            with self.subTest(counter=key):
                changed = synthetic_data()
                next(row for row in changed["observations"] if row["phase"] == 1)["observer"][key] = 1
                with self.assertRaisesRegex(ValueError, "Off performed"):
                    self.verify(changed)

    def test_final_ring_must_retain_all_512_actual_callbacks(self):
        self.data["phases"][2]["end"]["observer"]["frame_history_size"] = 511
        with self.assertRaisesRegex(ValueError, "callback history"):
            self.verify()

    def test_source_registration_engine_and_setup_substitutions_are_refused(self):
        for key, value in (("source_commit", "4" * 40), ("registration_sha256", "4" * 64),
                           ("setup_sha256", "4" * 64), ("historical_driver_byte_equivalence", True),
                           ("completed", False), ("display", "headless")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.verify({**self.data, key: value})

    def test_owner_drift_and_unhealthy_application_are_refused(self):
        for key, value in (("world_generation", 8), ("physical_epoch", 3), ("healthy", False), ("actors", 5), ("bodies", 23)):
            changed = synthetic_data()
            changed["observations"][5][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.verify(changed)

    def test_native_and_mechanical_owners_must_both_advance(self):
        for key in ("native_tick", "physical_step"):
            changed = synthetic_data()
            changed["phases"][1]["end"][key] = changed["phases"][1]["start"][key]
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "did not advance"):
                self.verify(changed)

    def test_intermediate_owner_counter_rollback_is_refused(self):
        for key in ("native_tick", "physical_step"):
            changed = synthetic_data()
            changed["observations"][5][key] = 0
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "every continuous observation"):
                self.verify(changed)

    def test_long_intermediate_stall_cannot_hide_behind_endpoint_progress(self):
        for key in ("native_tick", "physical_step"):
            changed = synthetic_data()
            for row in changed["observations"]:
                if row["phase"] == 0 and row["kind"] == "periodic":
                    row[key] = changed["phases"][0]["start"][key]
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "every continuous observation"):
                self.verify(changed)

    def test_missing_normal_shutdown_is_refused(self):
        self.data["shutdown"]["native_thread_stopped"] = False
        with self.assertRaisesRegex(ValueError, "Normal shutdown"):
            self.verify()

    def test_warmup_cannot_claim_unfilled_or_synthetic_immediate_histories(self):
        for key, value in (("owner_count", 95), ("callback_count", 511), ("ended_usec", 10_000_001)):
            changed = synthetic_data()
            changed["warmup"][key] = value
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "warmup"):
                self.verify(changed)

    def test_warmup_cannot_overlap_timed_phases_or_exceed_its_limit(self):
        self.data["warmup"].update(started_usec=50_000_000, ended_usec=110_000_000)
        with self.assertRaisesRegex(ValueError, "overlaps"):
            self.verify()
        self.data = synthetic_data()
        self.data["warmup"]["ended_usec"] = self.data["warmup"]["started_usec"] + 300_000_001
        with self.assertRaisesRegex(ValueError, "warmup"):
            self.verify()

    def test_history_chronology_and_missing_endpoint_values_are_refused(self):
        self.data["phases"][2]["callback_history"]["times_usec"][1] -= 1
        with self.assertRaisesRegex(ValueError, "chronology"):
            self.verify()
        self.data = synthetic_data()
        self.data["phases"][2]["owner_history"]["native_steps_per_second"].pop()
        with self.assertRaisesRegex(ValueError, "owner history"):
            self.verify()

    def test_reordered_original_records_are_refused(self):
        self.data["observations"] = self.data["observations"][73:] + self.data["observations"][:73]
        with self.assertRaises(ValueError): self.verify()

    def test_skipped_interval_or_counter_reset_is_refused(self):
        self.data["observations"][5]["missed_prior_intervals"] = 1
        with self.assertRaisesRegex(ValueError, "interval was skipped"):
            self.verify()
        self.data = synthetic_data()
        self.data["observations"][5]["observer"]["sampling_calls"] = 1
        with self.assertRaisesRegex(ValueError, "counter reset"):
            self.verify()

    def test_sampling_and_presentation_ceilings_cannot_be_relaxed(self):
        for key in ("sampling_calls", "presentation_calls"):
            changed = synthetic_data()
            changed["phases"][0]["end"]["observer"][key] += 1_000_000
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "cadence"):
                self.verify(changed)

    def test_nonfinite_original_json_is_refused(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "evidence.json"
            path.write_text('{"cost":NaN}')
            with self.assertRaisesRegex(ValueError, "Nonfinite"):
                campaign.read_json(path)


class ContinuousArtifactReaderTests(unittest.TestCase):
    def test_external_process_must_contain_the_full_declared_observation(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            receipt, contract = synthetic_artifact(folder)
            with mock.patch.object(campaign, "source_contract", return_value=contract):
                self.assertEqual(campaign.verify(folder, SOURCE["source_commit"])["timed_seconds"], 1200)
                receipt["process"]["seconds"] = 2
                campaign.c.write_json(folder / "receipt.json", receipt)
                with self.assertRaisesRegex(ValueError, "External process duration"):
                    campaign.verify(folder, SOURCE["source_commit"])

    def test_changed_original_file_is_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            _, contract = synthetic_artifact(folder)
            (folder / "engine-evidence/process.log").write_text("substituted original log\n")
            with mock.patch.object(campaign, "source_contract", return_value=contract), self.assertRaisesRegex(ValueError, "Original continuous evidence changed"):
                campaign.verify(folder, SOURCE["source_commit"])

    def test_memory_precondition_bytes_and_engine_identity_are_bound(self):
        for target in ("memory", "engine"):
            with self.subTest(target=target), tempfile.TemporaryDirectory() as temporary:
                folder = Path(temporary)
                receipt, contract = synthetic_artifact(folder)
                if target == "memory":
                    precondition = folder / "memory-precondition.json"
                    precondition.write_bytes(precondition.read_bytes() + b"\n")
                else:
                    receipt["engine"]["engine_sha256"] = "6" * 64
                    campaign.c.write_json(folder / "receipt.json", receipt)
                with mock.patch.object(campaign, "source_contract", return_value=contract), self.assertRaises(ValueError):
                    campaign.verify(folder, SOURCE["source_commit"])

    def test_self_declared_custody_must_match_the_requested_git_source(self):
        changes = {"schema": "another-schema", "source": {**SOURCE, "source_tree": "0" * 40},
                   "driver_sha256": "0" * 64, "reader_sha256": "0" * 64,
                   "original_contract_inputs_sha256": {}, "runtime": {}, "copied_inputs": {}}
        for key, value in changes.items():
            with self.subTest(key=key), tempfile.TemporaryDirectory() as temporary:
                folder = Path(temporary)
                _, contract = synthetic_artifact(folder)
                registration = campaign.read_json(folder / "registration.json")
                registration[key] = value
                campaign.c.write_json(folder / "registration.json", registration)
                with mock.patch.object(campaign, "source_contract", return_value=contract), self.assertRaises(ValueError):
                    campaign.verify(folder, SOURCE["source_commit"])

    def test_replay_requires_an_exact_expected_source(self):
        for source in ("", "HEAD", "1" * 39, "1" * 41):
            with self.subTest(source=source), self.assertRaisesRegex(ValueError, "exact expected source"):
                campaign.source_contract(source)


if __name__ == "__main__":
    unittest.main()
