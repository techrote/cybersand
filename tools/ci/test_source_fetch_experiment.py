"""Real bounded Git transports and rejection controls for the isolated study."""
import copy
import ast
import base64
import gzip
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import exact_source_ancestry as ancestry
import source_fetch_bootstrap as bootstrap
import source_fetch_experiment as subject
import test_exact_source_ancestry as fixtures


def canonical(value):
    return (json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n").encode()


class BootstrapTests(unittest.TestCase):
    def setUp(self):
        self.fixture = fixtures.ExactAncestryTests()
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.directory, self.upstream = self.fixture.directory, self.fixture.upstream
        for module in (bootstrap, ancestry):
            path = self.upstream / "tools/ci" / Path(module.__file__).name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(Path(module.__file__).read_bytes())
        (self.upstream / ".gitattributes").write_text("*.dll filter=lfs diff=lfs merge=lfs -text\n*.py text eol=lf\n")
        self.pointer = b"version https://git-lfs.github.com/spec/v1\noid sha256:" + b"c" * 64 + b"\nsize 1200\n"
        (self.upstream / "runtime.dll").write_bytes(self.pointer)
        fixtures.command(self.upstream, "add", ".")
        fixtures.command(self.upstream, "commit", "-qm", "frozen trusted helpers and runtime pointer")
        self.source = fixtures.command(self.upstream, "rev-parse", "HEAD")
        fixtures.command(self.fixture.origin, "fetch", "-q", "--no-tags", str(self.upstream), self.source + ":refs/heads/main")
        self.root = self.directory / "source-fetch-trial-01"
        self.settings = {"schema": "ci-source-checkout-settings-v1", "settings": dict.fromkeys(bootstrap.SETTINGS)}
        self.output, self.log = self.directory / "original.json", self.directory / "original.log"

    def acquire(self, **kwargs):
        options = {"root": self.root, "workspace": self.directory, "source": self.source,
                   "source_ref": "refs/heads/experiment", "run_id": "42", "attempt": "1",
                   "settings": self.settings, "output": self.output, "log": self.log,
                   "origin": self.fixture.url}
        options.update(kwargs)
        return bootstrap.bootstrap(**options)

    def test_single_exact_fetch_authenticates_complete_ancestry_and_unmaterialized_lfs(self):
        result = self.acquire()
        self.assertEqual(result["status"], "verified-source", result)
        self.assertEqual(len([r for r in result["commands"] if r["phase"] == "fetch"]), 1)
        self.assertFalse(result["history"]["source_state"]["shallow"])
        self.assertEqual(result["lfs"]["count"], 1)
        self.assertEqual((self.root / "runtime.dll").read_bytes(), self.pointer)
        self.assertEqual(fixtures.command(self.root, "show", self.fixture.baseline + ":historical-only.txt"), "retained baseline bytes")
        self.assertEqual(fixtures.command(self.root, "rev-parse", "refs/heads/experiment"), self.source)
        for oid in (self.fixture.unrelated, self.fixture.unrelated_blob):
            self.assertNotEqual(subprocess.run(["git", "cat-file", "-e", oid], cwd=self.root, capture_output=True).returncode, 0)
        self.assertEqual(hashlib.sha256(self.log.read_bytes()).hexdigest(), result["original_log_sha256"])
        self.assertEqual(self.output.read_bytes(), canonical(result))
        self.assertGreaterEqual(result["seconds"], result["acquisition_seconds"] + result["required_guard_seconds"])
        self.assertEqual(result["trusted_tool_sha256"]["source_fetch_bootstrap.py"], hashlib.sha256(Path(bootstrap.__file__).read_bytes()).hexdigest())

    def test_original_failed_fetch_stops_before_ref_checkout_and_cannot_be_repaired_into_success(self):
        calls = []
        def failing(command, **kwargs):
            calls.append(command)
            if "fetch" in command:
                return subprocess.CompletedProcess(command, 128)
            return subprocess.run(command, **kwargs)
        result = self.acquire(execute=failing)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["commands"][-1]["returncode"], 128)
        self.assertNotIn("checkout", [r["phase"] for r in result["commands"]])
        self.assertEqual(json.loads(self.output.read_bytes())["status"], "failed")

    def test_unknown_exact_source_has_no_branch_fallback(self):
        result = self.acquire(source="f" * 40)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["commands"][-1]["phase"], "fetch")
        self.assertNotEqual(result["commands"][-1]["returncode"], 0)

    def test_fresh_boundary_and_original_evidence_are_enforced_before_mutation(self):
        for changes in ({"root": self.directory / "outside"}, {"workspace": self.upstream},
                        {"output": self.root / "original.json"}, {"log": self.root / "original.log"},
                        {"source": "main"}, {"source_ref": "refs/heads/../wrong"}, {"attempt": True}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.acquire(**changes)
            self.assertFalse(self.root.exists())
        self.output.write_text("preserved original")
        with self.assertRaises(ValueError):
            self.acquire()
        self.assertEqual(self.output.read_text(), "preserved original")
        self.output.unlink()
        self.root.symlink_to(self.upstream, target_is_directory=True)
        with self.assertRaises(ValueError):
            self.acquire()

    def test_git_environment_and_template_hooks_are_not_inherited(self):
        template = self.directory / "inherited-template"
        (template / "hooks").mkdir(parents=True)
        (template / "hooks/post-checkout").write_text("#!/bin/sh\nexit 77\n")
        (template / "hooks/post-checkout").chmod(0o755)
        config = self.directory / "inherited.config"
        config.write_text('[url "file:///nonexistent"]\n    insteadOf = file://\n')
        overrides = {"GIT_CONFIG_GLOBAL": str(config), "GIT_TEMPLATE_DIR": str(template),
                     "GIT_DIR": str(self.upstream / ".git"), "GIT_WORK_TREE": str(self.upstream),
                     "GIT_ALTERNATE_OBJECT_DIRECTORIES": str(self.upstream / ".git/objects"),
                     "GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "core.hooksPath", "GIT_CONFIG_VALUE_0": str(template / "hooks"),
                     "GIT_ASKPASS": "/invalid/askpass", "GIT_EXEC_PATH": "/invalid/git"}
        with mock.patch.dict(os.environ, overrides):
            result = self.acquire()
        self.assertEqual(result["status"], "verified-source", result)
        self.assertFalse((self.root / ".git/hooks/post-checkout").exists())

    def test_checkout_setting_injection_or_missing_field_is_refused(self):
        for settings in ({"schema": "wrong", "settings": self.settings["settings"]},
                         {"schema": self.settings["schema"], "settings": {"core.autocrlf": "false"}},
                         {"schema": self.settings["schema"], "settings": {**self.settings["settings"], "core.autocrlf": "false\ninclude.path=/other"}}):
            with self.subTest(settings=settings), self.assertRaises(ValueError):
                self.acquire(settings=settings)
            self.assertFalse(self.root.exists())

    def test_wrong_trusted_tool_bytes_are_refused_after_authenticating_git_content(self):
        path = self.upstream / "tools/ci/source_fetch_bootstrap.py"
        path.write_bytes(path.read_bytes() + b"\n# unregistered bootstrap\n")
        fixtures.command(self.upstream, "commit", "-qam", "different bootstrap bytes")
        source = fixtures.command(self.upstream, "rev-parse", "HEAD")
        fixtures.command(self.fixture.origin, "fetch", "-q", "--no-tags", str(self.upstream), source + ":refs/heads/main")
        result = self.acquire(source=source)
        self.assertEqual(result["status"], "failed")
        self.assertIn("Trusted bootstrap", result["error"])

    def test_lfs_smudge_or_substitution_is_rejected(self):
        result = self.acquire()
        self.assertEqual(result["status"], "verified-source", result)
        (self.root / "runtime.dll").write_bytes(b"runtime materialized without registration")
        with self.assertRaisesRegex(ValueError, "changed, smudged or substituted"):
            ancestry.verify_lfs_pointers(self.root)


def receipts():
    source, tree, source_ref = "a" * 40, "b" * 40, "refs/heads/experiment"
    empty = hashlib.sha256(b"").hexdigest()
    integrity = {"command": ["git", "fsck", "--full", "--no-reflogs", "--no-dangling", source],
                 "returncode": 0, "elapsed_seconds": 1, "stdout": "", "stderr": "", "stdout_sha256": empty, "stderr_sha256": empty}
    pointers = [{"path": "runtime.dll", "git_blob": "c" * 40, "pointer_sha256": "d" * 64,
                 "runtime_sha256": "e" * 64, "runtime_bytes": 1200}]
    lfs = {"count": 1, "pointers": pointers, "inventory_sha256": subject.sha(subject.encode(pointers)), "runtime_materialized": False}
    settings = {"schema": "ci-source-checkout-settings-v1", "settings": dict.fromkeys(bootstrap.SETTINGS)}
    trusted = {"source_fetch_bootstrap.py": "e" * 64, "exact_source_ancestry.py": "f" * 64}
    preparation = {"schema": "ci-source-fetch-preparation-v1", "source": source, "run_id": "42", "run_attempt": "1",
                   "trusted_tool_sha256": trusted, "seconds": 0.5,
                   "clock_start": {"python": "3.11 fixture", "monotonic_seconds": 10,
                        "clock": {"implementation": "fixture-monotonic", "resolution": 0.000001, "monotonic": True, "adjustable": False}},
                   "clock_end": {"python": "3.12 fixture", "monotonic_seconds": 10.5,
                        "clock": {"implementation": "fixture-monotonic", "resolution": 0.000001, "monotonic": True, "adjustable": False}}}
    ref_digest = subject.sha((source_ref + "\0" + source + "\n").encode())
    rows = []
    for sequence, mode in enumerate(subject.ORDERS["Linux"], 1):
        root = "/workspace/source-fetch-trial-" + str(sequence).zfill(2)
        row = {"schema": subject.SCHEMA, "status": "passed", "qualification": subject.QUALIFICATION,
               "sequence": sequence, "mode": mode, "source_ref": source_ref, "run_id": "42", "run_attempt": "1",
               "host": {"os": "Linux", "architecture": "x86_64", "cpu": "fixture", "logical_cpus": 4, "name_sha256": "a" * 64},
               "checkout": {"commit": source, "tree": tree, "head_tree_manifest_sha256": "a" * 64,
                    "policy_sha256": "b" * 64, "reachable_object_count": 30, "reachable_object_inventory_sha256": "c" * 64,
                    "tracked_files": 10, "materialized_tracked_bytes": 2000, "git_directory_bytes": 3000,
                    "fetched_ref_count": 1 if mode == "fresh" else 3, "fetched_refs_sha256": ref_digest if mode == "fresh" else "d" * 64,
                    "complete_retained_history": True, "skipped_archives": []},
               "plan_sha256": "e" * 64, "case_counts": {"linux": 3, "windows": 2}, "shard_counts": {"linux": 1, "windows": 1},
               "protected_inputs": {name: {"count": 3, "sha256": "f" * 64} for name in ("linux_supplemental", "windows_full")},
               "required_commits": ["f" * 40], "compatibility_source_sha256": "c" * 64, "lfs": copy.deepcopy(lfs),
               "object_integrity": copy.deepcopy(integrity), "effective_settings": copy.deepcopy(settings),
               "trusted_tool_sha256": trusted.copy(), "admission_seconds": 20 if mode == "control" else 18,
               "acquisition_envelope_seconds": 20 if mode == "control" else 17.5,
               "bootstrap_preparation": copy.deepcopy(preparation), "bootstrap_preparation_sha256": subject.sha(canonical(preparation)),
               "common_source_guard_seconds": 2, "compatibility_seconds": 2, "plan_seconds": 1, "protected_input_seconds": 1,
               "common_validation_seconds": 7, "validated_total_seconds": 27 if mode == "control" else 25,
               "trial_wall_seconds": 27 if mode == "control" else 24.5}
        if mode == "fresh":
            proof = {"schema": "ci-fresh-source-bootstrap-v1", "status": "verified-source", "qualification": subject.QUALIFICATION,
                     "source": source, "source_ref": source_ref, "run_id": "42", "run_attempt": "1", "origin": bootstrap.ORIGIN,
                     "root": root, "workspace": "/workspace", "settings": copy.deepcopy(settings), "credential_configuration_absent": True,
                     "commands": [{"phase": phase, "command": cmd, "returncode": 0, "seconds": 0.5}
                                  for phase, cmd in bootstrap.registered_commands(root, source, source_ref, settings)],
                     "history": {"schema": "ci-exact-source-ancestry-result-v1", "status": "complete-source-history", "qualification": ancestry.QUALIFICATION,
                          "run_id": "42", "run_attempt": "1", "original_fetch_returncode": 0,
                          "source_state": {"source": source, "tree": tree, "origin": bootstrap.ORIGIN, "shallow": False,
                              "tracked_files": 10, "ref_count": 1, "refs_sha256": ref_digest,
                              "required_commits": ["f" * 40], "compatibility_source_sha256": "c" * 64},
                          "reachable_object_count": 30, "reachable_object_inventory_sha256": "c" * 64, "object_integrity": copy.deepcopy(integrity)},
                     "lfs": copy.deepcopy(lfs), "effective_settings": copy.deepcopy(settings), "trusted_tool_sha256": trusted.copy(),
                     "original_log_sha256": "b" * 64, "acquisition_seconds": 13, "required_guard_seconds": 4, "seconds": 17}
            row.update(bootstrap=proof, bootstrap_sha256=subject.sha(canonical(proof)))
        rows.append(row)
    return rows


class ReductionTests(unittest.TestCase):
    def reduce(self, rows, **changes):
        with tempfile.TemporaryDirectory() as directory:
            paths = []
            for index, row in enumerate(rows):
                path = Path(directory) / f"trial-{index}.json"
                path.write_bytes(canonical(row))
                paths.append(path)
            parameters = {"expected_source": "a" * 40, "expected_tree": "b" * 40,
                          "source_ref": "refs/heads/experiment", "run_id": "42", "attempt": "1"}
            parameters.update(changes)
            return subject.reduce_trials(paths, **parameters)

    def test_registered_original_population_reports_separate_fair_denominators(self):
        result = self.reduce(receipts())
        self.assertEqual(result["medians"]["control"]["admission_seconds"], 20)
        self.assertEqual(result["medians"]["fresh"]["admission_seconds"], 18)
        self.assertEqual(result["qualification"], subject.QUALIFICATION)
        self.assertEqual(len(result["input_sha256"]), 6)

    def test_missing_duplicate_failed_and_changed_trial_refused(self):
        for mutate in (lambda rows: rows.pop(), lambda rows: rows[1].update(sequence=1),
                       lambda rows: rows[1].update(status="failed"), lambda rows: rows[1].update(mode="control"),
                       lambda rows: rows[1].update(run_attempt="2"), lambda rows: rows[1].update(source_ref="refs/heads/other"),
                       lambda rows: rows[1]["checkout"].update(commit="c" * 40),
                       lambda rows: rows[1]["host"].update(name_sha256="b" * 64)):
            rows = receipts()
            mutate(rows)
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_matching_malformed_identity_and_inventory_cannot_be_consensus(self):
        for mutate in (lambda row: row["checkout"].update(tree="malformed"),
                       lambda row: row["checkout"].update(head_tree_manifest_sha256="invalid"),
                       lambda row: row["checkout"].update(reachable_object_count=0),
                       lambda row: row["checkout"].update(complete_retained_history=1),
                       lambda row: row["protected_inputs"]["windows_full"].update(count=11),
                       lambda row: row["case_counts"].update(linux=0),
                       lambda row: row.update(required_commits=[]),
                       lambda row: row["trusted_tool_sha256"].update(source_fetch_bootstrap_py="a" * 64)):
            rows = receipts()
            for row in rows:
                mutate(row)
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_candidate_guard_cost_cannot_be_excluded_or_hidden_in_total(self):
        for field, value in (("admission_seconds", 13), ("validated_total_seconds", 0),
                             ("validated_total_seconds", 20), ("common_validation_seconds", 4),
                             ("plan_seconds", float("inf"))):
            rows = receipts()
            rows[1][field] = value
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_full_trusted_preparation_is_charged_to_each_candidate_and_never_control(self):
        for index in (0, 1):
            rows = receipts()
            rows[index]["admission_seconds"] = rows[index]["acquisition_envelope_seconds"] + (0.5 if index == 0 else 0)
            with self.subTest(index=index), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_forged_original_command_or_nested_history_cannot_pass(self):
        for mutate in (lambda proof: proof["commands"][0].update(returncode=1),
                       lambda proof: proof["commands"][0].update(returncode=False),
                       lambda proof: proof["commands"].pop(),
                       lambda proof: proof["commands"][-1].update(command=["git", "checkout", "main"]),
                       lambda proof: proof["history"].update(run_attempt="2"),
                       lambda proof: proof["history"]["source_state"].update(tree="c" * 40),
                       lambda proof: proof["history"]["source_state"].update(refs_sha256="d" * 64),
                       lambda proof: proof["history"]["object_integrity"].update(returncode=3),
                       lambda proof: proof["history"]["source_state"].update(shallow=True),
                       lambda proof: proof.update(required_guard_seconds=0.5),
                       lambda proof: proof.update(seconds=14)):
            rows = receipts()
            mutate(rows[1]["bootstrap"])
            rows[1]["bootstrap_sha256"] = subject.sha(canonical(rows[1]["bootstrap"]))
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_preparation_cannot_omit_provisioning_or_change_clock_implementation(self):
        for mutate in (lambda value: value.update(seconds=0.25),
                       lambda value: value["clock_start"].update(monotonic_seconds=10.25),
                       lambda value: value["clock_end"]["clock"].update(implementation="other-monotonic"),
                       lambda value: value["clock_start"]["clock"].update(adjustable=True),
                       lambda value: value["clock_end"]["clock"].update(resolution=0),
                       lambda value: value["clock_start"].update(python=None)):
            rows = receipts()
            for row in rows:
                mutate(row["bootstrap_preparation"])
                row["bootstrap_preparation_sha256"] = subject.sha(canonical(row["bootstrap_preparation"]))
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_candidate_ref_inventory_and_trial_child_cannot_contradict_original_registration(self):
        for change in ("refs", "child"):
            rows = receipts()
            row = rows[2]
            if change == "refs":
                row["checkout"].update(fetched_ref_count=1000, fetched_refs_sha256="0" * 64)
            else:
                proof = row["bootstrap"]
                proof["root"] = rows[1]["bootstrap"]["root"]
                proof["commands"] = copy.deepcopy(rows[1]["bootstrap"]["commands"])
                row["bootstrap_sha256"] = subject.sha(canonical(proof))
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_changed_lfs_and_checkout_settings_are_refused(self):
        for mutate in (lambda row: row["lfs"].update(runtime_materialized=True),
                       lambda row: row["lfs"].update(count=2),
                       lambda row: row["lfs"]["pointers"][0].update(runtime_sha256="b" * 64),
                       lambda row: row["effective_settings"]["settings"].update({"core.autocrlf": "true"})):
            rows = receipts()
            mutate(rows[1])
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.reduce(rows)

    def test_hash_binding_uses_one_read_per_original_receipt(self):
        rows = receipts()
        paths = [Path(f"original-{index}.json") for index in range(6)]
        originals = {path: canonical(row) for path, row in zip(paths, rows)}
        counts = dict.fromkeys(paths, 0)
        def read(path):
            counts[path] += 1
            if counts[path] > 1:
                return b'{"status":"changed"}'
            return originals[path]
        with mock.patch.object(Path, "read_bytes", read):
            result = subject.reduce_trials(paths, expected_source="a" * 40, expected_tree="b" * 40,
                                           source_ref="refs/heads/experiment", run_id="42", attempt="1")
        self.assertEqual(set(counts.values()), {1})
        self.assertEqual(result["input_sha256"], {str(path): subject.sha(raw) for path, raw in originals.items()})


class WorkflowTests(unittest.TestCase):
    def workflow(self):
        import yaml
        return yaml.safe_load((Path(__file__).resolve().parents[2] / ".github/workflows/ci-source-fetch-experiment.yml").read_text())

    def test_exact_twelve_trial_registration_stays_sequential_and_isolated(self):
        workflow = self.workflow()
        self.assertEqual(workflow["on"]["push"]["branches"], ["ci/qualification-source-fetch-experiment-001"])
        self.assertEqual(workflow["permissions"], {"contents": "read"})
        self.assertEqual(workflow["concurrency"]["cancel-in-progress"], False)
        self.assertIn("github.run_id", workflow["concurrency"]["group"])
        self.assertEqual(set(workflow["jobs"]), {"linux-source", "windows-source"})
        self.assertEqual(workflow["jobs"]["windows-source"]["needs"], "linux-source")
        self.assertEqual(workflow["jobs"]["windows-source"]["if"], "always() && !cancelled()")
        for job_name, os_name, runner in (("linux-source", "Linux", "ubuntu-24.04"), ("windows-source", "Windows", "windows-2022")):
            job = workflow["jobs"][job_name]
            self.assertEqual(job["steps"][0]["id"], "preparation_clock")
            self.assertTrue(job["steps"][1]["uses"].startswith("actions/setup-python@"))
            self.assertEqual(job["runs-on"], runner)
            self.assertEqual(job["strategy"]["max-parallel"], 1)
            self.assertIs(job["strategy"]["fail-fast"], False)
            self.assertEqual(len(job["strategy"]["matrix"]["include"]), 1)
            matrix = job["strategy"]["matrix"]["include"][0]
            self.assertEqual(tuple(matrix["arm" + str(i)] for i in range(1, 7)), subject.ORDERS[os_name])
            steps = {row["id"]: row for row in job["steps"] if "id" in row}
            for i in range(1, 7):
                n = str(i).zfill(2)
                control, fresh = steps["control_" + n], steps["fresh_" + n]
                self.assertEqual(control["uses"], "actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683")
                self.assertEqual(control["with"], {"ref": "${{ github.sha }}", "path": "source-fetch-trial-" + n,
                                                  "fetch-depth": 0, "lfs": False, "persist-credentials": False})
                self.assertIn("$SOURCE_FETCH_TRUSTED/source_fetch_bootstrap.py", fresh["run"])
                self.assertLessEqual(fresh["timeout-minutes"], 10)
                self.assertIn("--preparation", steps["inspect_" + n]["run"])
            uploads = [row for row in job["steps"] if row.get("uses", "").startswith("actions/upload-artifact@")]
            self.assertEqual(len(uploads), 1)
            self.assertEqual(uploads[0]["if"], "always()")
            self.assertEqual(uploads[0]["with"]["retention-days"], 90)

    def test_staged_trusted_bytes_match_the_committed_helpers_before_checkout(self):
        for job in self.workflow()["jobs"].values():
            staged = next(step for step in job["steps"] if step.get("id") == "trusted")
            program = staged["run"].split("\n", 1)[1].rsplit("\nPY", 1)[0]
            payload = next(ast.literal_eval(node.value) for node in ast.parse(program).body
                           if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "payloads" for t in node.targets))
            self.assertEqual(set(payload), {"source_fetch_bootstrap.py", "exact_source_ancestry.py"})
            for name, record in payload.items():
                original = (Path(__file__).parent / name).read_bytes()
                self.assertEqual(gzip.decompress(base64.b64decode(record["gzip_base64"], validate=True)), original)
                self.assertEqual(hashlib.sha256(original).hexdigest(), record["sha256"])

    def test_actual_trusted_preparation_retains_source_and_measured_cost_before_any_checkout(self):
        job = self.workflow()["jobs"]["linux-source"]
        steps = {step.get("id"): step for step in job["steps"] if step.get("id")}
        with tempfile.TemporaryDirectory() as directory:
            work, temporary = Path(directory) / "work", Path(directory) / "temporary"
            work.mkdir()
            temporary.mkdir()
            environment = {**os.environ, "GITHUB_WORKSPACE": str(work), "RUNNER_TEMP": str(temporary),
                "SOURCE_FETCH_EVIDENCE": str(work / "source-fetch-evidence"), "GITHUB_ENV": str(temporary / "environment"),
                "GITHUB_SHA": "a" * 40, "GITHUB_RUN_ID": "42", "GITHUB_RUN_ATTEMPT": "1"}
            for name in ("preparation_clock", "trusted", "settings"):
                result = subprocess.run(["bash", "-e", "-o", "pipefail", "-c", steps[name]["run"]],
                                        cwd=work, env=environment, capture_output=True, timeout=20)
                self.assertEqual(result.returncode, 0, result.stderr.decode())
                if name == "trusted":
                    for row in (temporary / "environment").read_text().splitlines():
                        key, value = row.split("=", 1)
                        environment[key] = value
            evidence = work / "source-fetch-evidence"
            preparation = json.loads((evidence / "bootstrap-preparation.json").read_bytes())
            self.assertEqual((evidence / "bootstrap-preparation.json").read_bytes(), canonical(preparation))
            self.assertEqual(preparation["source"], "a" * 40)
            self.assertEqual(preparation["run_id"], "42")
            self.assertGreater(preparation["seconds"], 0)
            self.assertEqual(preparation["trusted_tool_sha256"]["source_fetch_bootstrap.py"],
                             hashlib.sha256(Path(bootstrap.__file__).read_bytes()).hexdigest())
            self.assertEqual(list(work.glob("source-fetch-trial-*")), [])

    def test_actual_cleanup_cannot_remove_sibling_evidence_or_follow_child_symlink(self):
        job = self.workflow()["jobs"]["linux-source"]
        script = next(step["run"] for step in job["steps"] if step["name"].startswith("Remove only registered child 01"))
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            target, evidence = work / "source-fetch-trial-01", work / "source-fetch-evidence"
            target.mkdir()
            (target / "original.txt").write_text("source")
            evidence.mkdir()
            (evidence / "original.log").write_text("preserve")
            env = {**os.environ, "GITHUB_WORKSPACE": str(work)}
            result = subprocess.run(["bash", "-e", "-c", script], env=env, capture_output=True, timeout=10)
            self.assertEqual(result.returncode, 0, result.stderr.decode())
            self.assertFalse(target.exists())
            target.symlink_to(evidence, target_is_directory=True)
            result = subprocess.run(["bash", "-e", "-c", script], env=env, capture_output=True, timeout=10)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual((evidence / "original.log").read_text(), "preserve")


if __name__ == "__main__":
    unittest.main()
