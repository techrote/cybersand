from __future__ import annotations

import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

from measurement_inputs import (
    BASELINE_CONTROL_COMMIT,
    BASELINE_FROZEN_ARTIFACT,
    BASELINE_WATER_ARTIFACT,
    CONTROL_POPULATIONS,
    INTENT_SCHEMA,
    InputError,
    MEASUREMENT_BRANCH,
    RAPIER_RELATIVE,
    RUNTIME_ARTIFACT,
    SUMMARY_SCHEMA,
    request_digest,
    intent_digest,
    portable_request_digest,
    validate_request_file,
    validate_summary,
    validate_raw_control_outcomes,
    verify_run_and_artifact,
    verify_producer_job,
    validate_intent,
    validate_driver_checkout,
)
from unittest.mock import patch


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


class MeasurementInputTests(unittest.TestCase):
    def test_hosted_detached_checkout_requires_the_exact_source_push(self):
        checkout = {"branch": "HEAD", "commit": "f" * 40}
        event = {"GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": "techrote/cybersand",
                 "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/" + MEASUREMENT_BRANCH,
                 "GITHUB_SHA": checkout["commit"]}
        validate_driver_checkout(checkout, event)
        for key in ("GITHUB_REPOSITORY", "GITHUB_EVENT_NAME", "GITHUB_REF", "GITHUB_SHA"):
            with self.subTest(key=key), self.assertRaises(InputError):
                validate_driver_checkout(checkout, dict(event, **{key: "foreign"}))
        with self.assertRaises(InputError):
            validate_driver_checkout(checkout, {})

    @patch("measurement_inputs.os.environ", {"GITHUB_ACTIONS": "false"})
    def test_future_candidate_intent_requires_ancestor_and_exact_frozen_water_pins(self):
        with tempfile.TemporaryDirectory() as directory:
            repository = Path(directory)
            git(repository, "init", "-q", "--initial-branch=main")
            git(repository, "config", "user.email", "measurement-test@example.invalid")
            git(repository, "config", "user.name", "Measurement Test")
            (repository / "source.txt").write_text("synthetic source\n", encoding="utf-8")
            git(repository, "add", "source.txt")
            git(repository, "commit", "-q", "-m", "synthetic CC82 base")
            baseline = git(repository, "rev-parse", "HEAD")
            tree = git(repository, "rev-parse", "HEAD^{tree}")
            environment = os.environ.copy()
            environment.update({"GIT_AUTHOR_NAME": "Measurement Test",
                                "GIT_AUTHOR_EMAIL": "measurement-test@example.invalid",
                                "GIT_COMMITTER_NAME": "Measurement Test",
                                "GIT_COMMITTER_EMAIL": "measurement-test@example.invalid"})
            candidate = subprocess.check_output(
                ["git", "-C", str(repository), "commit-tree", tree, "-p", baseline],
                input=b"synthetic future candidate\n", env=environment, timeout=30).decode().strip()
            self.assertNotEqual(candidate, baseline)

            def dynamic_pin(focus: str, artifact_id: int) -> dict:
                return {"run_id": 77001, "attempt": 2, "artifact_id": artifact_id,
                        "name": f"pubpres-mainline-qualified-windows-{focus}-77001-2",
                        "size_in_bytes": 4096 + artifact_id,
                        "digest": "sha256:" + ("a" if focus == "frozen" else "b") * 64,
                        "head_sha": candidate, "head_branch": "candidate-source-branch",
                        "producer_job": f"qualification-windows-{focus}",
                        "producer_runner_labels": ["windows-2022"]}

            controls = {"mode": "exact-source-controls",
                        "frozen": dynamic_pin("frozen", 99001),
                        "water": dynamic_pin("water", 99002)}
            evidence = {
                kind: {key: pin[key] for key in
                       ("run_id", "attempt", "artifact_id", "name", "digest", "producer_job")}
                for kind, pin in (("runtime", RUNTIME_ARTIFACT),
                                  ("frozen", BASELINE_FROZEN_ARTIFACT),
                                  ("water", BASELINE_WATER_ARTIFACT))
            }
            intent = {"schema": INTENT_SCHEMA, "phase": "measure",
                      "candidate_commit": candidate, "candidate_controls": controls,
                      "cases": ["wave_512_follow"], "evidence": evidence}
            intent["request_sha256"] = intent_digest(intent)
            intent_path = repository / "intent.json"
            intent_path.write_text(json.dumps(intent), encoding="utf-8")
            with patch("measurement_inputs.BASELINE_CONTROL_COMMIT", baseline), \
                    patch("measurement_inputs._prepare_candidate_gate_pins", return_value={"frozen": {}, "water": {}}) as live_check, \
                    patch("measurement_inputs.source_snapshot", return_value={"path": str(repository),
                           "commit": candidate, "tree": tree, "branch": MEASUREMENT_BRANCH,
                           "detached": False, "clean": True}), \
                    patch("measurement_inputs.driver_snapshot", return_value={"commit": "d" * 40,
                           "tree": "e" * 40, "files_sha256": {"runner.py": "f" * 64}}):
                accepted = validate_intent(intent_path, repository=repository)
            self.assertEqual(accepted["candidate_commit"], candidate)
            live_check.assert_called_once_with(candidate, 77001, 99001, 77001, 99002,
                                               expected_pins=controls)

            intent["candidate_controls"]["water"]["head_sha"] = baseline
            intent["request_sha256"] = intent_digest(intent)
            intent_path.write_text(json.dumps(intent), encoding="utf-8")
            with patch("measurement_inputs.BASELINE_CONTROL_COMMIT", baseline), \
                    patch("measurement_inputs._prepare_candidate_gate_pins") as live_check, \
                    patch("measurement_inputs.source_snapshot", return_value={"path": str(repository),
                           "commit": candidate, "tree": tree, "branch": MEASUREMENT_BRANCH,
                           "detached": False, "clean": True}), \
                    patch("measurement_inputs.driver_snapshot", return_value={"commit": "d" * 40,
                           "tree": "e" * 40, "files_sha256": {"runner.py": "f" * 64}}):
                with self.assertRaises(InputError):
                    validate_intent(intent_path, repository=repository)
            live_check.assert_not_called()

    def test_archived_attempt_one_artifact_requires_exact_run_and_digest(self):
        pin = RUNTIME_ARTIFACT
        run = {
            "databaseId": pin["run_id"], "headSha": pin["head_sha"], "headBranch": pin["head_branch"],
            "status": "completed", "conclusion": "success", "attempt": 1,
            "workflowName": "PUBPRES mainline convergence and source-exact qualification",
            "workflowPath": ".github/workflows/pubpres-mainline.yml", "event": "push",
        }
        artifact = {
            "id": pin["artifact_id"], "name": pin["name"], "size_in_bytes": pin["size_in_bytes"],
            "digest": pin["digest"], "expired": False,
            "workflow_run": {"id": pin["run_id"], "head_sha": pin["head_sha"]},
        }
        result = verify_run_and_artifact(pin, run, artifact)
        self.assertTrue(result["verified"])
        self.assertEqual(result["pin"]["attempt"], 1)

        with self.assertRaises(InputError):
            verify_run_and_artifact(pin, {**run, "attempt": 2}, artifact)
        with self.assertRaises(InputError):
            verify_run_and_artifact(pin, run, {**artifact, "digest": "sha256:" + "0" * 64})
        with self.assertRaises(InputError):
            verify_run_and_artifact(pin, run, {**artifact, "expired": True})

    def test_successful_exact_producer_is_admitted_even_if_unrelated_lanes_fail(self):
        pin = {**RUNTIME_ARTIFACT, "producer_job": "runtimes (windows)",
               "producer_runner_labels": ["ubuntu-24.04"]}
        artifact = {"created_at": "2026-11-28T10:00:01Z"}
        jobs = {"jobs": [
            {"id": 88, "name": pin["producer_job"], "run_id": pin["run_id"], "run_attempt": 1,
             "head_sha": pin["head_sha"], "status": "completed", "conclusion": "success",
             "labels": ["ubuntu-24.04"], "started_at": "2026-11-28T10:00:00Z",
             "completed_at": "2026-11-28T10:00:02Z", "check_run_url": "https://example.invalid/check/88"},
            {"id": 89, "name": "unrelated-mixed", "run_id": pin["run_id"], "run_attempt": 1,
             "head_sha": pin["head_sha"], "status": "completed", "conclusion": "failure",
             "labels": ["windows-2022"]},
        ]}
        self.assertEqual(verify_producer_job(pin, jobs, artifact)["id"], 88)
        with self.assertRaises(InputError):
            verify_producer_job(pin, {"jobs": [dict(jobs["jobs"][0], run_attempt=2)]}, artifact)
        with self.assertRaises(InputError):
            verify_producer_job(pin, {"jobs": [dict(jobs["jobs"][0], conclusion="failure")]}, artifact)
        with self.assertRaises(InputError):
            verify_producer_job(pin, jobs, {"created_at": "2026-11-28T10:00:03Z"})

    def test_sealed_request_digest_detects_case_changes(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "SEALED-REQUEST.json"
            request = {"schema": "pubpres-mainline-measurement-request-v1", "state": "sealed", "cases": ["wave_512_follow"]}
            request["request_sha256"] = request_digest(request)
            path.write_text(json.dumps(request), encoding="utf-8")
            self.assertEqual(validate_request_file(path)["cases"], ["wave_512_follow"])

            request["cases"].append("wave_1024_follow_4")
            path.write_text(json.dumps(request), encoding="utf-8")
            with self.assertRaises(InputError):
                validate_request_file(path)

    def test_frozen_and_water_controls_must_match_candidate_source_and_pass(self):
        with tempfile.TemporaryDirectory() as directory:
            repository = Path(directory)
            pointer = repository / RAPIER_RELATIVE
            pointer.parent.mkdir(parents=True)
            lfs_digest = "a" * 64
            pointer.write_text(f"version https://git-lfs.github.com/spec/v1\noid sha256:{lfs_digest}\nsize 5\n", encoding="ascii")
            git(repository, "init", "-q")
            git(repository, "config", "user.email", "measurement-test@example.invalid")
            git(repository, "config", "user.name", "Measurement Test")
            git(repository, "add", ".")
            git(repository, "commit", "-m", "fixture")
            commit = git(repository, "rev-parse", "HEAD")
            tree = git(repository, "rev-parse", "HEAD^{tree}")
            runtime_sha = "b" * 64
            record = {
                "schema": "pubpres-native-identical-input-reuse-v1",
                "application": {"source_commit": commit, "source_tree": tree},
                "original_build": {"source_commit": "c" * 40, "source_tree": "d" * 40},
                "platform": "windows", "binary_sha256": runtime_sha,
                "production_runtime_promotion": False,
            }
            summary = {
                "schema": SUMMARY_SCHEMA, "focus": "frozen", "complete": True,
                "physical_acceptance": "HOLD", "headless_only": False, "full_qualification": False,
                "source": {"source_commit": commit, "source_tree": tree, "qualified_exact_head": True,
                           "working_tree_changes": [], "untracked_source_files": []},
                "driver": {"source_commit": commit, "source_tree": tree},
                "engine_sha256": "e" * 64, "import_engine_sha256": "e" * 64,
                "rapier_sha256": lfs_digest, "render_thread": "safe", "lookahead": 0,
                "native": {"application_commit": commit, "binary_sha256": runtime_sha,
                           "native_input_reuse": {"record": record, "sha256": "f" * 64}},
                "outcomes": [{"test": test, "slots": slots, "graphical": graphical,
                              "valid": True, "returncode": 0, "timed_out": False}
                             for test, slots, graphical in CONTROL_POPULATIONS["frozen"]],
            }
            summary_path = repository / "SUMMARY.json"
            summary_path.write_text(json.dumps(summary), encoding="utf-8")
            accepted = validate_summary(summary_path, focus="frozen", source={"commit": commit, "tree": tree},
                                        engine_sha256="e" * 64, runtime_sha256=runtime_sha,
                                        repository=repository)
            self.assertEqual(accepted["source_commit"], commit)

            summary["outcomes"].pop()
            summary_path.write_text(json.dumps(summary), encoding="utf-8")
            with self.assertRaises(InputError):
                validate_summary(summary_path, focus="frozen", source={"commit": commit, "tree": tree},
                                 engine_sha256="e" * 64, runtime_sha256=runtime_sha,
                                 repository=repository)
            summary["outcomes"] = [{"test": test, "slots": slots, "graphical": graphical,
                                    "valid": True, "returncode": 0, "timed_out": False}
                                   for test, slots, graphical in CONTROL_POPULATIONS["frozen"]]

            with self.assertRaises(InputError):
                validate_summary(summary_path, focus="frozen", source={"commit": BASELINE_CONTROL_COMMIT,
                                                                         "tree": "9" * 40},
                                 engine_sha256="e" * 64, runtime_sha256=runtime_sha,
                                 repository=repository)

            summary["outcomes"][0]["valid"] = False
            summary_path.write_text(json.dumps(summary), encoding="utf-8")
            with self.assertRaises(InputError):
                validate_summary(summary_path, focus="frozen", source={"commit": commit, "tree": tree},
                                 engine_sha256="e" * 64, runtime_sha256=runtime_sha,
                                 repository=repository)

    def test_raw_control_processes_and_log_bytes_match_summary(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            summary_path = root / "mainline-qualified" / "SUMMARY.json"
            evidence = root / "mainline-qualified" / "import-slots2"
            evidence.mkdir(parents=True)
            log = b"original import completed\n"
            process = {"returncode": 0, "timed_out": False, "timeout_seconds": 600,
                       "log_sha256": __import__("hashlib").sha256(log).hexdigest()}
            (evidence / "stdout.log").write_bytes(log)
            (evidence / "process.json").write_text(json.dumps(process), encoding="utf-8")
            summary_path.parent.mkdir(exist_ok=True)
            summary_path.write_text(json.dumps({"outcomes": [{"test": "import", "slots": 2,
                "returncode": 0, "timed_out": False, "timeout_seconds": 600,
                "log_sha256": process["log_sha256"]}]}), encoding="utf-8")
            result = validate_raw_control_outcomes(root, summary_path, focus="frozen")
            self.assertTrue(result["verified"])
            (evidence / "stdout.log").write_bytes(b"tampered\n")
            with self.assertRaises(InputError):
                validate_raw_control_outcomes(root, summary_path, focus="frozen")

    def test_portable_seal_binding_ignores_runner_local_paths_but_binds_evidence(self):
        request = {"candidate_commit": "a" * 40, "candidate_tree": "b" * 40,
                   "cases": ["wave_512_follow"],
                   "registration": {"sha256": "c" * 64, "order": ["M", "P", "C", "C", "P", "M"],
                                    "registered_cases": ["wave_512_follow"]},
                   "application_checkouts": {role: {"commit": role, "tree": role + "tree",
                       "lfs": {"inventory_sha256": role + "lfs"}} for role in ("M", "P", "C")},
                   "measurement_driver": {"commit": "d" * 40, "tree": "e" * 40,
                                          "files_sha256": {"runner.py": "f" * 64}, "path": "C:/old"},
                   "runtime_identities": {"C": {"binary_sha256": "1" * 64}},
                   "runtime_paths": {"C": "C:/old/runtime"}, "engine": {"sha256": "2" * 64,
                                                                           "identity": "Godot 4.7",
                                                                           "path": "C:/old/godot.exe"},
                   "runtime_c_reuse": {"sha256": "3" * 64, "record": {"binary_sha256": "1" * 64}},
                   "baseline_controls": {"source_commit": "4" * 40, "source_tree": "5" * 40},
                   "candidate_controls": {"mode": "exact-source-controls"},
                   "source_evidence": {}, "artifact_extractions": {}, "raw_readers": {"reader.py": "6" * 64}}
        original = portable_request_digest(request)
        moved = json.loads(json.dumps(request))
        moved["measurement_driver"]["path"] = "D:/new"
        moved["runtime_paths"]["C"] = "D:/new/runtime"
        moved["engine"]["path"] = "D:/new/godot.exe"
        self.assertEqual(portable_request_digest(moved), original)
        moved["runtime_identities"]["C"]["binary_sha256"] = "7" * 64
        self.assertNotEqual(portable_request_digest(moved), original)

    def test_checkout_set_requires_the_sealed_lfs_inventory(self):
        from measurement_inputs import validate_checkout_set
        receipt = {"inventory_sha256": "a" * 64, "count": 1, "files": {"runtime.dll": {"sha256": "b" * 64}}}
        expected = {role: role * 40 for role in ("M", "P", "C")}
        entries = {role: {"path": f"C:/checkout/{role}", "tree": role + "tree", "lfs": receipt}
                   for role in ("M", "P", "C")}
        with patch("measurement_inputs.source_snapshot", side_effect=[
                {"path": entries[r]["path"], "commit": expected[r], "tree": entries[r]["tree"], "branch": "HEAD"}
                for r in ("M", "P", "C")]), patch("measurement_inputs.verify_lfs_worktree", return_value=receipt):
            result = validate_checkout_set(entries, expected)
        self.assertEqual(result["C"]["lfs"], receipt)
        entries["C"].pop("lfs")
        with patch("measurement_inputs.source_snapshot", side_effect=[
                {"path": entries[r]["path"], "commit": expected[r], "tree": entries[r]["tree"], "branch": "HEAD"}
                for r in ("M", "P", "C")]), patch("measurement_inputs.verify_lfs_worktree", return_value=receipt):
            with self.assertRaises(InputError):
                validate_checkout_set(entries, expected)


if __name__ == "__main__":
    unittest.main()
