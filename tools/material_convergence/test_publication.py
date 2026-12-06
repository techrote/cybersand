"""Adversarial controls for cumulative publication; no target execution claims."""
from __future__ import annotations

from copy import deepcopy
import hashlib
import json
import os
from pathlib import Path, PureWindowsPath
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch
import zipfile

import publication as pub

SOURCE, TREE, NATIVE = "a" * 40, "b" * 40, "c" * 64
RUN, ATTEMPT = 12345, 2
ENV = {"GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_EVENT_NAME": "push",
       "GITHUB_REF": "refs/heads/" + pub.BRANCH, "GITHUB_SHA": SOURCE,
       "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + pub.WORKFLOW + "@refs/heads/" + pub.BRANCH,
       "GITHUB_RUN_ID": str(RUN), "GITHUB_RUN_ATTEMPT": str(ATTEMPT)}


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")


def process(directory, stem, text="complete\n", timeout=1200, command=None):
    directory.mkdir(parents=True, exist_ok=True)
    log = directory / (stem + ".log")
    log.write_text(text, encoding="utf-8")
    row = {"command": command or ["test"], "timeout_seconds": timeout, "status": "passed",
           "exit_code": 0, "process_id": 42, "elapsed_seconds": 0.1, "log_sha256": pub.custody.sha(log)}
    write(directory / (stem + ".receipt.json"), row)
    return row


def snapshot(admission, source=SOURCE, run=RUN, attempt=ATTEMPT):
    jobs, artifacts, ordinal = [], [], 1
    for gate in admission.GATES:
        jobs.append({"id": ordinal, "name": gate.job, "run_id": run, "run_attempt": attempt,
                     "head_sha": source, "status": "completed", "conclusion": "success",
                     "steps": [{"name": name, "status": "completed", "conclusion": "success"} for name in gate.steps]})
        ordinal += 1
        for name in gate.artifacts:
            artifacts.append({"id": ordinal, "name": f"{admission.PREFIX}{name}-{source}-{run}-{attempt}",
                              "digest": "sha256:" + NATIVE, "expired": False, "size_in_bytes": 10,
                              "workflow_run": {"id": run, "head_sha": source}})
            ordinal += 1
    return {"run": {"id": run, "run_attempt": attempt, "head_sha": source},
            "jobs_endpoint": f"/repos/techrote/cybersand/actions/runs/{run}/attempts/{attempt}/jobs",
            "jobs": {"total_count": len(jobs), "jobs": jobs},
            "artifacts": {"total_count": len(artifacts), "artifacts": artifacts},
            "observed_at": "2026-12-02T22:40:00Z"}


def shipped_commands():
    package, evidence = PureWindowsPath(r"C:\Fresh extraction with spaces"), PureWindowsPath(r"C:\unrelated\evidence")
    return {"shipped_launcher": {"process": {"command": [str(package / "Open Workbench.cmd"), "--quit-after", "1800",
            "--max-fps", "30", "--log-file", str(evidence / "shipped-launcher-engine.log")]}}, "processes": {
        "verify": {"command": [str(package / "Verify performance package.cmd"), "--noninteractive"]},
        "diagnostics": {"command": [str(package / "Collect performance diagnostics.cmd"), "--noninteractive", "--output", str(evidence / "owner-diagnostics")]},
        "native_comparison": {"command": [str(package / "Compare native performance.cmd"), "--noninteractive", "--output", str(evidence / "native-comparison"), "--workers", "1"]},
        "mature_application": {"command": [str(package / "Exercise mature forest.cmd"), "--noninteractive", "--output", str(evidence / "mature-application")]},
        "botanical": {"command": [str(package / "dependencies/python/python.exe"), "-B", str(package / "source/tools/megaflora002/qualification.py"),
            "run", "--root", str(package / "source"), "--candidate", str(package / "qualification/candidate"),
            "--godot", str(package / "Godot_v4.7-stable_win64_console.exe"), "--evidence", str(evidence / "botanical")]},
        "legacy_botanical": {"command": [str(package / "dependencies/python/python.exe"), "-B", str(package / "source/tools/material_convergence/legacy_app.py"),
            "run", "--root", str(package / "source"), "--candidate", str(package / "qualification/candidate"),
            "--godot", str(package / "Godot_v4.7-stable_win64_console.exe"), "--evidence", str(evidence / "legacy-botanical")]},
    }}


class PublicationGuards(unittest.TestCase):
    def test_private_validators_keep_the_complete_cumulative_scope(self):
        self.assertEqual(pub.renaissance_package.renaissance.__file__, pub.renaissance.__file__)
        self.assertEqual(len(pub.NATIVE_MARKERS), 6)
        self.assertEqual(len(pub.evaluator.legacy_app.SCENES), 10)
        self.assertEqual(len(pub.evaluator.legacy_app.FRAMES), 20)
        self.assertEqual(len(pub.botanical.SCENES), 13)
        self.assertEqual(len(pub.captures.HISTORICAL_AUDITION_SCENES), 33)
        self.assertEqual(len([name for name in pub.captures.HISTORICAL_AUDITION_SCENES if name.startswith("megaflora")]), 23)
        self.assertEqual(len(pub.captures.AUDITION_SCENES), 41)
        self.assertEqual(len([name for name in pub.captures.AUDITION_SCENES if name.startswith("megaflora")]), 31)
        self.assertEqual(pub.captures.AUDITION_SCENES,
                         pub.captures.HISTORICAL_AUDITION_SCENES + pub.captures.LIVING_LANDSCAPE_SCENES)
        self.assertEqual(pub.renaissance.legacy.PRESENTATION_SIZE, (576, 408))
        self.assertEqual(pub.engine.BRANCH, pub.BRANCH)
        self.assertIn(pub.BRANCH, (pub.LEGACY_BRANCH, pub.CLOSURE_BRANCH))
        self.assertIn('BRANCH = "integration/material-renaissance-001"',
                      (pub.ROOT / "tools/material_renaissance/publication.py").read_text())

    def test_publication_request_requires_exact_identity_and_explicit_boolean(self):
        value = pub.REQUEST_VALUE | {"request_sequence": 1, "publish_runtimes": True}
        self.assertTrue(pub.validate_request(value, publication=True))
        disabled = value | {"publish_runtimes": False}
        self.assertFalse(pub.validate_request(disabled))
        for changed in (disabled, value | {"publish_runtimes": 1}, value | {"request_sequence": True},
                        value | {"disposition": "Ready"}, value | {"physical_owner_acceptance": "PASSED"},
                        value | {"mission": "MATERIAL-RENAISSANCE-001"}, value | {"override": True}):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                pub.validate_request(changed, publication=True)

    def test_context_refuses_main_other_workflows_and_stale_branch_heads(self):
        def git(*args):
            if args == ("rev-parse", "HEAD"):
                return SOURCE.encode()
            if args == ("rev-parse", SOURCE + "^{tree}"):
                return TREE.encode()
            self.fail(args)
        with patch.dict(os.environ, ENV), patch.object(pub.engine, "git", side_effect=git):
            self.assertEqual(pub.engine.context(SOURCE)["source_tree"], TREE)
            for key, value in (("GITHUB_REF", "refs/heads/main"), ("GITHUB_EVENT_NAME", "workflow_dispatch"),
                               ("GITHUB_WORKFLOW_REF", "techrote/cybersand/other.yml@refs/heads/" + pub.BRANCH),
                               ("GITHUB_SHA", "d" * 40)):
                with self.subTest(key=key), patch.dict(os.environ, {key: value}), self.assertRaises(RuntimeError):
                    pub.engine.context(SOURCE)
        with patch.object(pub.engine, "context", return_value={}), patch.object(pub, "request_enabled", return_value=True), \
             patch.object(pub.custody, "git", return_value=("d" * 40 + "\trefs/heads/" + pub.BRANCH).encode()), \
             self.assertRaisesRegex(ValueError, "branch changed"):
            pub.check_source(SOURCE)

    def test_admission_recomputed_not_trusted_as_a_green_boolean(self):
        admission = pub.private_module("admission_test", "tools/material_convergence/admission.py")
        complete = snapshot(admission)
        with patch.dict(os.environ, ENV):
            value = admission.build_register(SOURCE, [complete])
            self.assertEqual(pub.verify_admission(value, SOURCE, [complete], []), value)
            forged = deepcopy(value)
            forged["requirements"][0]["status"] = "failed"
            with self.assertRaisesRegex(ValueError, "does not reproduce"):
                pub.verify_admission(forged, SOURCE, [complete], [])
            for conclusion in ("failure", "skipped", "cancelled"):
                changed = deepcopy(complete)
                changed["jobs"]["jobs"][0]["conclusion"] = conclusion
                refused = admission.build_register(SOURCE, [changed])
                with self.subTest(conclusion=conclusion), self.assertRaisesRegex(ValueError, "Mandatory cumulative"):
                    pub.verify_admission(refused, SOURCE, [changed], [])
            stale = snapshot(admission, source="d" * 40)
            with self.assertRaises(ValueError):
                pub.verify_admission(admission.build_register(SOURCE, [stale]), SOURCE, [stale], [])

    def test_admission_requires_this_run_and_actual_producer_attempt(self):
        admission = pub.private_module("admission_attempt_test", "tools/material_convergence/admission.py")
        with patch.dict(os.environ, ENV):
            for run, attempt in ((RUN - 1, ATTEMPT), (RUN, ATTEMPT + 1)):
                changed = snapshot(admission, run=run, attempt=attempt)
                with self.subTest(run=run, attempt=attempt), self.assertRaisesRegex(ValueError, "producer attempt"):
                    pub.verify_admission(admission.build_register(SOURCE, [changed]), SOURCE, [changed], [])
            prior_producer = snapshot(admission, attempt=1)
            pub.verify_admission(admission.build_register(SOURCE, [prior_producer]), SOURCE, [prior_producer], [])
            missing_digest = snapshot(admission)
            missing_digest["artifacts"]["artifacts"][0]["digest"] = None
            with self.assertRaisesRegex(ValueError, "artifact digest"):
                pub.verify_admission(admission.build_register(SOURCE, [missing_digest]), SOURCE, [missing_digest], [])

    def test_additional_required_failed_finding_remains_a_publication_blocker(self):
        admission = pub.private_module("admission_finding_test", "tools/material_convergence/admission.py")
        complete = snapshot(admission)
        finding = {"id": "amd-rest", "source_commit": SOURCE, "status": "failed",
                   "required_for_hosted_admission": True, "evidence": ["raw.json"], "reason": "retained regression"}
        with patch.dict(os.environ, ENV), self.assertRaisesRegex(ValueError, "Mandatory cumulative"):
            pub.verify_admission(admission.build_register(SOURCE, [complete], [finding]), SOURCE, [complete], [finding])

    def test_original_process_log_and_natural_exit_are_required(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            row = process(directory, "run")
            self.assertEqual(pub.verify_process(directory, "run", row, 1200), row)
            for field, value in (("exit_code", False), ("status", "failed"), ("process_id", 0),
                                 ("elapsed_seconds", float("nan")), ("timeout_seconds", 1201)):
                changed = row | {field: value}
                write(directory / "run.receipt.json", changed)
                with self.subTest(field=field), self.assertRaises(ValueError):
                    pub.verify_process(directory, "run", changed, 1200)
            write(directory / "run.receipt.json", row)
            (directory / "run.log").write_text("mutated")
            with self.assertRaisesRegex(ValueError, "log changed"):
                pub.verify_process(directory, "run", row, 1200)

    def test_current_native_markers_include_both_second_renaissance_suites(self):
        markers = {
            "test_material_renaissance_quality": "MATERIAL-RENAISSANCE-001 quality controls PASS",
            "test_material_renaissance_exotic": "PASS MATERIAL-RENAISSANCE-001 exotic contracts assertions=1",
            "test_material_renaissance_living": "MATERIAL_RENAISSANCE_LIVING: PASS assertions=1",
            "test_material_renaissance_persistence": "RENAISSANCE_PERSISTENCE_PASS assertions=1",
            "material_renaissance002_artistic_tests": "PASS MATERIAL-RENAISSANCE-002 artistic assertions=1",
            "material_renaissance002_living_tests": "MATERIAL_RENAISSANCE002_LIVING: PASS assertions=1",
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary); built, evidence = root / "build", root / "evidence"
            candidate = {"platform": "linux", "source_commit": SOURCE, "source_tree": TREE, "native_inputs": {"fixture": NATIVE}}
            build = {"schema": "cybersand.material-renaissance.native-build", "status": "built-not-executed",
                     "sanitizers": False, **candidate, "tests": []}
            report = {"schema": "cybersand.material-renaissance.native-execution", "status": "passed",
                      **{key: candidate[key] for key in ("platform", "source_commit", "source_tree")}, "tests": []}
            for name, marker in markers.items():
                compilation = process(built, name + ".build", timeout=900, command=["g++", "-O2"])
                build["tests"].append({"name": name, "source_sha256": pub.renaissance.legacy.source_text_sha(
                    pub.ROOT / "native/tests" / (name + ".cpp")), "binary_sha256": NATIVE, "build": compilation})
                execution = process(evidence, name, marker + "\n")
                report["tests"].append({"name": name, "binary_sha256": NATIVE, **execution})
            write(built / "native-build.json", build)
            report.update(build_sha256=pub.custody.sha(built / "native-build.json"),
                          files_sha256=pub.renaissance.legacy.inventory(evidence, ("native-execution.json",)))
            write(evidence / "native-execution.json", report)
            pub.verify_native(built, evidence, candidate, sanitizers=False)
            omitted = deepcopy(report); omitted["tests"].pop()
            write(evidence / "native-execution.json", omitted)
            with self.assertRaisesRegex(ValueError, "coverage omitted"):
                pub.verify_native(built, evidence, candidate, sanitizers=False)
            write(evidence / "native-execution.json", report)
            with self.assertRaisesRegex(ValueError, "configuration"):
                pub.verify_native(built, evidence, candidate, sanitizers=True)

    def test_matched_matrix_cannot_shrink_workers_families_or_incomplete_windows(self):
        with tempfile.TemporaryDirectory() as temporary:
            paths = []
            for index, case in enumerate(pub.timing.FULL):
                path = Path(temporary) / (str(index) + ".json")
                write(path, {"cases": [case], "workers": [1, 2, 4, 6], "status": "passed"})
                paths.append(path)
            def reviewed(path, repository, source):
                self.assertEqual(source, SOURCE)
                return {"source_inputs": {"candidate": {"commit": SOURCE}}, "hardware": {"cpu_model": "AMD EPYC 7763"},
                        "groups": [{"case": json.loads(path.read_text())["cases"][0], "workers": 1,
                        "qualified_comparison": True, "speedups": {"rest_nonwrap": {
                        "comparable": True, "control_ticks_per_second": [100, 100],
                        "candidate_ticks_per_second": [100, 100], "candidate_over_control": 1.0}}}]}
            with patch.object(pub.review, "review", side_effect=reviewed):
                self.assertEqual(len(pub.verify_matched(paths, SOURCE)), 7)
                with self.assertRaises(ValueError): pub.verify_matched(paths[:-1], SOURCE)
                with self.assertRaises(ValueError): pub.verify_matched(paths[:-1] + [paths[0]], SOURCE)
                write(paths[0], {"cases": [pub.timing.FULL[0]], "workers": [4], "status": "passed"})
                with self.assertRaises(ValueError): pub.verify_matched(paths, SOURCE)
                write(paths[0], {"cases": [pub.timing.FULL[0]], "workers": [1, 2, 4, 6], "status": "failed"})
                with self.assertRaises(ValueError): pub.verify_matched(paths, SOURCE)

    def test_mature_rest_requires_actual_amd_coverage_and_preserves_nonwrap_floor(self):
        def report(model="AMD EPYC 7763", ratio=1.0, workers=1, case="botanical-forest-2048x1024"):
            return {"source_inputs": {"candidate": {"commit": SOURCE}}, "hardware": {"cpu_model": model},
                "report_sha256": NATIVE, "groups": [{"case": case, "workers": workers,
                "qualified_comparison": True, "speedups": {"rest_nonwrap": {"comparable": True,
                "control_ticks_per_second": [100, 100], "candidate_ticks_per_second": [100 * ratio, 100 * ratio],
                "candidate_over_control": ratio}}}]}
        self.assertEqual(pub.mature_rest_screen([report(ratio=0.95)], SOURCE)["status"], "passed")
        for changed in (report(model="Intel Xeon"), report(model="unknown"), report(workers=4),
                        report(case="botanical-fungal-8192x1024"), report(ratio=0.949999)):
            with self.subTest(changed=changed):
                self.assertEqual(pub.mature_rest_screen([changed], SOURCE)["status"], "failed")
        # A successful AMD profile cannot erase an adverse Intel or other-worker profile.
        result = pub.mature_rest_screen([report(), report(model="Intel Xeon", ratio=0.80)], SOURCE)
        self.assertEqual(result["status"], "failed")
        self.assertEqual(result["profiles"][1]["retention"], 0.80)
        self.assertEqual(result["profiles"][1]["cpu_model"], "Intel Xeon")
        for mode, status in (("empty", "unsupported"), ("incomplete", "incomplete"), ("forged", "invalid")):
            changed = report()
            group = changed["groups"][0]
            if mode == "empty": group["speedups"]["rest_nonwrap"] = None
            if mode == "incomplete": group["qualified_comparison"] = False
            if mode == "forged": group["speedups"]["rest_nonwrap"]["candidate_over_control"] = 2.0
            result = pub.mature_rest_screen([changed], SOURCE)
            self.assertEqual(result["status"], "failed")
            self.assertEqual(result["profiles"][0]["status"], status)
        changed = report(); changed["source_inputs"]["candidate"]["commit"] = "f" * 40
        with self.assertRaisesRegex(ValueError, "another source"):
            pub.mature_rest_screen([changed], SOURCE)

    def test_failed_admission_stops_before_runtime_staging(self):
        # Supply each route's prerequisites so this checks the admission gate.
        # Missing closure forest evidence belongs to a different earlier guard.
        args = SimpleNamespace(source_sha=SOURCE, admission=Path("admission"), snapshot=[Path("snapshot")],
                               findings=None, extended_forest=Path("forest-evidence"))
        for branch in (pub.LEGACY_BRANCH, pub.CLOSURE_BRANCH):
            with self.subTest(branch=branch):
                forest = {"status": "passed"}
                replay = Mock(return_value=forest)
                with patch.object(pub, "BRANCH", branch), \
                     patch.object(pub, "check_source"), patch.object(pub.custody, "git", return_value=b""), \
                     patch.object(pub, "private_module", return_value=SimpleNamespace(replay=replay)) as reader, \
                     patch.object(pub, "read", return_value={}), \
                     patch.object(pub, "verify_admission", side_effect=ValueError("HOLD")) as admit, \
                     patch.object(pub.shutil, "copyfile") as copied, patch.object(pub.custody, "write") as written, \
                     self.assertRaisesRegex(ValueError, "HOLD"):
                    pub.stage(args)
                admit.assert_called_once_with({}, SOURCE, [{}], [],
                    extended_forest=forest if branch == pub.CLOSURE_BRANCH else None)
                if branch == pub.CLOSURE_BRANCH:
                    reader.assert_called_once_with('extended_admission', 'tools/material_convergence/extended_admission.py')
                    replay.assert_called_once_with(args.extended_forest, SOURCE, pub)
                else:
                    reader.assert_not_called(); replay.assert_not_called()
                copied.assert_not_called(); written.assert_not_called()

    def test_missing_closure_forest_stops_before_admission_and_runtime_staging(self):
        args = SimpleNamespace(source_sha=SOURCE, admission=Path("admission"), snapshot=[Path("snapshot")], findings=None)
        with patch.object(pub, "BRANCH", pub.CLOSURE_BRANCH), \
             patch.object(pub, "verify_admission") as admit, patch.object(pub, "private_module") as reader, \
             patch.object(pub.shutil, "copyfile") as copied, patch.object(pub.custody, "write") as written, \
             patch.object(pub, "check_source"), patch.object(pub.custody, "git", return_value=b""), \
             self.assertRaisesRegex(ValueError, "complete original and extended forest evidence"):
            pub.stage(args)
        admit.assert_not_called(); reader.assert_not_called()
        copied.assert_not_called(); written.assert_not_called()

    def test_shipped_routes_refuse_zero_exit_substitutes_and_foreign_outputs(self):
        correct = shipped_commands()
        pub.verify_shipped_commands(correct)
        for key in correct["processes"]:
            changed = deepcopy(correct)
            changed["processes"][key]["command"][0] = r"C:\somewhere\true.exe"
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "shipped command"):
                pub.verify_shipped_commands(changed)
        changed = deepcopy(correct)
        changed["processes"]["native_comparison"]["command"][-1] = "4"
        with self.assertRaises(ValueError): pub.verify_shipped_commands(changed)
        changed = deepcopy(correct)
        changed["shipped_launcher"]["process"]["command"][-1] = r"C:\Fresh extraction with spaces\shipped-launcher-engine.log"
        with self.assertRaisesRegex(ValueError, "unrelated"):
            pub.verify_shipped_commands(changed)

    def test_independent_requires_original_post_execution_archive_revalidation(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            archive = directory / "owner.zip"
            payload = b"original exact delivery"
            identity = {"source_commit": SOURCE, "files_sha256": {"payload": hashlib.sha256(payload).hexdigest()}}
            manifest_bytes = json.dumps(identity).encode()
            with zipfile.ZipFile(archive, "w") as zipped:
                zipped.writestr(pub.evaluator.MANIFEST, manifest_bytes)
                zipped.writestr("payload", payload)
            report = {"schema": "cybersand.megaflora-performance.independent-package.v1", "status": "passed",
                      "source_commit": SOURCE, "native_sha256": NATIVE, "disposition": "Draft/HOLD",
                      "physical_owner_acceptance": False, "fresh_extraction_path_contains_spaces": True,
                      "unrelated_working_directory": True, "shipped_launcher_natural_shutdown": True,
                      "archive_bytes": archive.stat().st_size, "archive_sha256": pub.custody.sha(archive),
                      "package_manifest_sha256": hashlib.sha256(manifest_bytes).hexdigest()}
            write(directory / "independent-execution.json", report)
            candidate = {"source_commit": SOURCE, "native_sha256": NATIVE}
            with self.assertRaisesRegex(ValueError, "omitted the immutable"):
                pub.verify_independent(directory, archive, candidate)
            report["archive_revalidation"] = pub.evaluator.verify_archive_payload(
                archive, report["archive_sha256"], SOURCE, report["package_manifest_sha256"])
            report["archive_revalidation"]["payload_files"] = 0
            write(directory / "independent-execution.json", report)
            with self.assertRaisesRegex(ValueError, "omitted the immutable"):
                pub.verify_independent(directory, archive, candidate)


    def test_relocated_requires_the_same_sealed_archive_after_execution(self):
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            archive = directory / "owner.zip"
            payload = {"payload": b"exact delivery", "Godot_v4.7-stable_win64_console.exe": b"engine fixture"}
            manifest_bytes = json.dumps({"source_commit": SOURCE, "files_sha256": {
                name: hashlib.sha256(value).hexdigest() for name, value in payload.items()}}).encode()
            with zipfile.ZipFile(archive, "w") as zipped:
                zipped.writestr(pub.evaluator.MANIFEST, manifest_bytes)
                for name, value in payload.items(): zipped.writestr(name, value)
            for relative in ("inherited/package-execution.json", "botanical/execution.json"):
                write(directory / relative, {"fixture": relative})
            process(directory, "botanical-extraction", timeout=7800)
            report = {"schema": "cybersand.megaflora002.package-execution.v1", "status": "passed",
                "source_commit": SOURCE, "relocated_zip_executed": True, "owner_acceptance": "PENDING",
                "sealed_archive_consumed": True, "archive_sha256": pub.custody.sha(archive),
                "archive_bytes": archive.stat().st_size,
                "package_manifest_sha256": hashlib.sha256(manifest_bytes).hexdigest(),
                "inherited_execution_sha256": pub.custody.sha(directory / "inherited/package-execution.json"),
                "botanical_execution_sha256": pub.custody.sha(directory / "botanical/execution.json")}
            report["archive_revalidation"] = pub.evaluator.verify_archive_payload(
                archive, report["archive_sha256"], SOURCE, report["package_manifest_sha256"])
            candidate = {"source_commit": SOURCE}
            with patch.object(pub.renaissance_package, "verify_archive_execution"), \
                 patch.object(pub.botanical, "verify_execution"):
                write(directory / "package-execution.json", report)
                self.assertEqual(pub.verify_relocated(directory, archive, candidate, NATIVE), report)
                for field in ("sealed_archive_consumed", "archive_revalidation"):
                    changed = deepcopy(report); changed.pop(field)
                    write(directory / "package-execution.json", changed)
                    with self.subTest(field=field), self.assertRaisesRegex(ValueError, "another archive"):
                        pub.verify_relocated(directory, archive, candidate, NATIVE)
                changed = deepcopy(report); changed["archive_revalidation"]["payload_files"] = 0
                write(directory / "package-execution.json", changed)
                with self.assertRaisesRegex(ValueError, "another archive"):
                    pub.verify_relocated(directory, archive, candidate, NATIVE)
                write(directory / "package-execution.json", report)
                with zipfile.ZipFile(archive, "a") as zipped:
                    zipped.writestr("unlisted-after-execution", b"mutation")
                with self.assertRaises(ValueError):
                    pub.verify_relocated(directory, archive, candidate, NATIVE)


if __name__ == "__main__":
    unittest.main()
