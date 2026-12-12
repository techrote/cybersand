#!/usr/bin/env python3
"""Adversarial receipt and package tests; these do not execute a native World."""
from __future__ import annotations

import argparse
import ast
from copy import deepcopy
from contextlib import chdir
import hashlib
import inspect
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_creative_workflow_003 as runner
import package_creative_workflow_003 as package
import report_creative_workflow_003 as evidence_report

SOURCE = "a" * 40
TREE = "b" * 40
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
PROCESS = "FIXTURE_CONTRACT: 1 checks, 0 failures\n"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def proof(graphical: bool = False) -> dict:
    return {
        "schema": runner.SCHEMA,
        "status": "passed",
        "source": {"commit": SOURCE, "tree": TREE, "clean": True},
        "graphical": graphical,
        "platform": "windows",
        "prerequisites": [{"case": "test_native_module_catalogue_native",
                          "source_commit": SOURCE, "source_tree": TREE, "platform": "windows",
                          "summary_sha256": "1" * 64, "library_sha256": "2" * 64,
                          "report_sha256": "3" * 64}] if graphical else [],
        "runtime": {"version": runner.VERSION, "engine_sha256": "c" * 64,
                    "payloads": {NATIVE: "d" * 64, RAPIER: "e" * 64}},
        "cases": [{"name": name, "status": "passed", "exit_code": 0,
                   "timed_out": False, "log_sha256": digest(PROCESS.encode()),
                   "result": runner.parse_result(PROCESS)}
                  for name in (runner.DISPLAYED if graphical else runner.HEADLESS)],
    }


def write_package(root: Path) -> dict:
    """Minimal bytes for inventory tests; explicitly no real executable payload."""
    headless = proof()
    native_case = next(item for item in headless["cases"]
                       if item["name"] == "test_native_module_catalogue_native")
    native_case["artifacts_sha256"] = {"curated-library-v2.json": "2" * 64,
                                      "native-catalogue-report.json": "3" * 64}
    headless_bytes = json.dumps(headless).encode()
    displayed = proof(True)
    displayed["prerequisites"][0]["summary_sha256"] = digest(headless_bytes)
    values = {
        "qualification/headless.json": headless_bytes,
        "qualification/displayed.json": json.dumps(displayed).encode(),
        "Open Workbench.cmd": b"@echo Unit fixture, not an executable evaluator\r\n",
    }
    for name, data in values.items():
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    identity = {"schema": "art-workbench-final-evaluator-v1", "programme": package.PROGRAMME,
                "source_commit": SOURCE, "source_tree": TREE,
                "files_sha256": {name: digest(data) for name, data in values.items()}}
    (root / package.retained.MANIFEST).write_text(json.dumps(identity), encoding="utf-8")
    return identity


class ProcessReceiptTests(unittest.TestCase):
    def test_parse_both_existing_result_shapes(self) -> None:
        self.assertEqual(runner.parse_result(PROCESS)["checks"], 1)
        self.assertEqual(runner.parse_result('ACTUAL_RESULT {"checks":12,"failures":[],"model_calls":0}\n')["checks"], 12)

    def test_original_failures_and_absent_assertions_are_not_success(self) -> None:
        negatives = ["", "FIXTURE_CONTRACT: 0 checks, 0 failures\n",
                     "FIXTURE_CONTRACT: 8 checks, 1 failures\n",
                     PROCESS + "SCRIPT ERROR: delayed teardown error\n",
                     "RESULT {\"checks\":4,\"failures\":[\"stale source accepted\"]}\n",
                     "RESULT {\"checks\":true,\"failures\":0}\n",
                     "RESULT {\"checks\":4,\"failures\":0,\"model_calls\":1}\n"]
        for text in negatives:
            with self.subTest(log=text):
                with self.assertRaises(ValueError):
                    runner.parse_result(text)

    def test_exact_windows_source_and_both_campaigns(self) -> None:
        for graphical in (False, True):
            value = proof(graphical)
            self.assertIs(runner.validate_summary(value, SOURCE, TREE, graphical), value)
            for field, changed in (("commit", "f" * 40), ("tree", "f" * 40), ("clean", False)):
                altered = deepcopy(value)
                altered["source"][field] = changed
                with self.subTest(graphical=graphical, field=field):
                    with self.assertRaises(ValueError):
                        runner.validate_summary(altered, SOURCE, TREE, graphical)
            for field, changed in (("platform", "linux"), ("graphical", not graphical), ("status", "running")):
                altered = deepcopy(value)
                altered[field] = changed
                with self.subTest(graphical=graphical, field=field):
                    with self.assertRaises(ValueError):
                        runner.validate_summary(altered, SOURCE, TREE, graphical)

    def test_displayed_prerequisite_cannot_be_omitted_or_retargeted(self) -> None:
        original = proof(True)
        cases = [[], {}, original["prerequisites"] * 2]
        for field, replacement in (("case", "another-fixture"), ("source_commit", "f" * 40),
                                   ("source_tree", "f" * 40), ("platform", "linux"),
                                   ("summary_sha256", ""), ("library_sha256", "unknown"),
                                   ("report_sha256", None)):
            changed = deepcopy(original["prerequisites"])
            changed[0][field] = replacement
            cases.append(changed)
        for entries in cases:
            value = deepcopy(original)
            value["prerequisites"] = entries
            with self.subTest(prerequisite=entries):
                with self.assertRaises(ValueError):
                    runner.validate_summary(value, SOURCE, TREE, True)
        value = proof()
        value["prerequisites"] = original["prerequisites"]
        with self.assertRaises(ValueError):
            runner.validate_summary(value, SOURCE, TREE, False)

    def test_missing_duplicate_reordered_and_failed_cases_refuse(self) -> None:
        value = proof()
        negatives = [value["cases"][:-1], value["cases"] + [value["cases"][0]], list(reversed(value["cases"]))]
        for rows in negatives:
            altered = deepcopy(value)
            altered["cases"] = rows
            with self.assertRaises(ValueError):
                runner.validate_summary(altered, SOURCE, TREE, False)
        for field, changed in (("status", "running"), ("exit_code", 1), ("timed_out", True), ("log_sha256", "missing")):
            altered = deepcopy(value)
            altered["cases"][0][field] = changed
            with self.subTest(field=field):
                with self.assertRaises(ValueError):
                    runner.validate_summary(altered, SOURCE, TREE, False)

    def test_runtime_proof_cannot_omit_or_retarget_dependencies(self) -> None:
        for payloads in ({}, {NATIVE: "d" * 64}, {NATIVE: "d" * 64, RAPIER: "e" * 64, "../outside": "f" * 64},
                         {NATIVE: "not-a-hash", RAPIER: "e" * 64}):
            altered = proof()
            altered["runtime"]["payloads"] = payloads
            with self.subTest(payloads=payloads):
                with self.assertRaises(ValueError):
                    runner.validate_summary(altered, SOURCE, TREE, False)
        for field, changed in (("version", "4.7.2.stable.official"), ("engine_sha256", "unknown")):
            altered = proof()
            altered["runtime"][field] = changed
            with self.subTest(field=field):
                with self.assertRaises(ValueError):
                    runner.validate_summary(altered, SOURCE, TREE, False)

    def test_modified_assertion_summary_cannot_reuse_original_log_hash(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            value = proof()
            for case in value["cases"]:
                folder = root / case["name"]
                folder.mkdir()
                (folder / "process.log").write_bytes(PROCESS.encode("utf-8"))
            value["cases"][0]["result"]["checks"] = 99
            summary = root / "summary.json"
            summary.write_text(json.dumps(value), encoding="utf-8")
            args = argparse.Namespace(headless=summary, displayed=root / "unused.json", engine=root / "not-run.exe")
            with patch.object(package.retained, "git", side_effect=[SOURCE, TREE]), patch.object(package.retained, "build") as build:
                with self.assertRaisesRegex(ValueError, "Original log differs"):
                    package.build(args)
                build.assert_not_called()


class IndependentLauncherBoundaryTests(unittest.TestCase):
    """Apparatus tests only; the hosted workflow executes the actual CMD."""

    def test_rejects_related_working_directory_before_launch(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            installation = root / "package with spaces"
            installation.mkdir()
            write_package(installation)
            for related in (root, installation):
                args = argparse.Namespace(output=installation, evidence=root / "evidence",
                                          launch_cwd=related)
                with patch.object(package.retained.subprocess, "Popen") as launch:
                    with self.assertRaisesRegex(ValueError, "unrelated"):
                        package.retained.smoke(args)
                    launch.assert_not_called()

    def test_rejects_previous_profile_or_diagnostics_before_launch(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            installation = root / "package"
            installation.mkdir()
            outside = root / "unrelated"
            outside.mkdir()
            write_package(installation)
            for stale in ("profile", "profile-local", "diagnostics"):
                old = installation / stale
                old.mkdir()
                args = argparse.Namespace(output=installation, evidence=root / "evidence",
                                          launch_cwd=outside)
                with patch.object(package.retained.subprocess, "Popen") as launch:
                    with self.assertRaisesRegex(ValueError, "fresh installation"):
                        package.retained.smoke(args)
                    launch.assert_not_called()
                old.rmdir()

    def test_rejects_previous_evidence_before_launch(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            installation, outside, evidence = (root / name for name in
                                                ("package", "unrelated", "evidence"))
            for path in (installation, outside, evidence):
                path.mkdir()
            write_package(installation)
            args = argparse.Namespace(output=installation, evidence=evidence, launch_cwd=outside)
            with patch.object(package.retained.subprocess, "Popen") as launch:
                with self.assertRaises(FileExistsError):
                    package.retained.smoke(args)
                launch.assert_not_called()


class SourceIdentityTests(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / "Source identity fixture"
        self.root.mkdir()
        self.git("init", "--quiet")
        self.git("config", "core.autocrlf", "false")
        self.write("godot/scripts/tracked.gd", "extends RefCounted\n")
        self.write("evidence/tracked.txt", "committed evidence\n")
        self.git("add", ".")
        self.git("-c", "user.name=Qualification fixture", "-c", "user.email=fixture@invalid",
                 "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "Fixture source")
        root_patch = patch.object(runner, "ROOT", self.root)
        root_patch.start()
        self.addCleanup(root_patch.stop)

    def git(self, *args: str) -> str:
        return subprocess.check_output(["git", *args], cwd=self.root, text=True, timeout=30)

    def write(self, name: str, text: str) -> None:
        target = self.root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8")

    def test_spaced_untracked_evidence_remains_clean(self) -> None:
        # Exercise actual Git quoting, including the ordinary Godot profile name.
        self.write("evidence/workflow/profile/Cyber Sand Reference Sandbox/logs/godot.log", "native log\n")
        self.write("godot/tests/generated fixture.gd.uid", "uid://fixture\n")
        readable = self.git("status", "--porcelain=v1", "--untracked-files=all")
        self.assertIn('?? "evidence/', readable)
        identity = runner.source_identity(False, False)
        self.assertTrue(identity["clean"])
        self.assertEqual(identity["changed_paths"], [])
        self.assertEqual(identity["commit"], self.git("rev-parse", "HEAD").strip())
        self.assertEqual(identity["tree"], self.git("rev-parse", "HEAD^{tree}").strip())

    def test_tracked_edits_and_untracked_source_still_refuse(self) -> None:
        for name in ("godot/scripts/tracked.gd", "evidence/tracked.txt",
                     "godot/scripts/new source.gd", "evidence-other/generated log.txt"):
            with self.subTest(path=name):
                target = self.root / name
                original = target.read_bytes() if target.exists() else None
                self.write(name, "changed qualification input\n")
                with self.assertRaisesRegex(ValueError, "Commit qualification inputs first"):
                    runner.source_identity(False, False)
                allowed = runner.source_identity(False, True)
                self.assertFalse(allowed["clean"])
                self.assertTrue(any(row[3:] == name for row in allowed["changed_paths"]))
                if original is None:
                    target.unlink()
                else:
                    target.write_bytes(original)


class PackageInventoryTests(unittest.TestCase):
    def test_shipped_tools_import_without_checkout_dependencies(self) -> None:
        # Use the retained builder's actual export declaration, rather than a
        # second hand-maintained list that could conceal a missing shipped file.
        declaration = next(node for node in ast.walk(ast.parse(inspect.getsource(package.retained.build)))
                           if isinstance(node, ast.Assign)
                           and any(isinstance(target, ast.Name) and target.id == "inputs"
                                   for target in node.targets))
        exported = [getattr(package.retained, item.id) if isinstance(item, ast.Name)
                    else ast.literal_eval(item) for item in declaration.value.elts]
        exported.extend(package.EXTRA)
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "Standalone evaluator tools"
            root.mkdir()
            for name in exported:
                if not name.startswith("tools/"):
                    continue
                source = ROOT / name
                target = root / name
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, target)
            command = [sys.executable, "-E", "-s", str(root / "tools/package_creative_workflow_003.py"), "--help"]
            completed = subprocess.run(command, cwd=root, text=True, stdout=subprocess.PIPE,
                                       stderr=subprocess.STDOUT, timeout=30)
            self.assertEqual(completed.returncode, 0, completed.stdout)
            self.assertIn("{build,verify,zip,smoke}", completed.stdout)
            # A real missing dependency must fail; the checkout cannot supply it
            # through the current directory, PYTHONPATH or the parent's imports.
            (root / "tools/ci/native_candidate_identity.py").unlink()
            missing = subprocess.run(command, cwd=root, text=True, stdout=subprocess.PIPE,
                                     stderr=subprocess.STDOUT, timeout=30)
            self.assertNotEqual(missing.returncode, 0, missing.stdout)
            self.assertIn("native_candidate_identity", missing.stdout)

    def test_valid_hex_prerequisite_mismatch_refuses(self) -> None:
        for field in ("summary_sha256", "library_sha256", "report_sha256"):
            with self.subTest(field=field), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                identity = write_package(root)
                displayed = root / "qualification/displayed.json"
                value = json.loads(displayed.read_bytes())
                value["prerequisites"][0][field] = "f" * 64
                displayed.write_bytes(json.dumps(value).encode())
                # The ordinary file inventory remains consistent, so only the
                # cross-proof check can detect the unrelated original identity.
                identity["files_sha256"]["qualification/displayed.json"] = digest(displayed.read_bytes())
                (root / package.retained.MANIFEST).write_text(json.dumps(identity), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "does not match the supplied headless originals"):
                    package.verify(root)

    def test_inventory_tamper_refuses(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            write_package(root)
            self.assertEqual(package.verify(root)["source_commit"], SOURCE)
            (root / "Open Workbench.cmd").write_bytes(b"changed")
            with self.assertRaisesRegex(ValueError, "Packaged file changed"):
                package.verify(root)

    def test_escape_paths_refuse_before_retained_reader(self) -> None:
        for path in ("../outside", "/outside", "C:/outside", "sub\\outside"):
            with self.subTest(path=path), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                identity = write_package(root)
                identity["files_sha256"][path] = "c" * 64
                (root / package.retained.MANIFEST).write_text(json.dumps(identity), encoding="utf-8")
                with patch.object(package.retained, "verify") as retained_verify:
                    with self.assertRaises(ValueError):
                        package.verify(root)
                    retained_verify.assert_not_called()

    def test_symlink_escape_refuses_before_read(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "package"
            root.mkdir()
            identity = write_package(root)
            outside = Path(temp) / "outside"
            outside.write_bytes(b"outside")
            try:
                (root / "linked").symlink_to(outside)
            except (OSError, NotImplementedError):
                self.skipTest("Host cannot create a symlink; textual path attacks are tested separately")
            identity["files_sha256"]["linked"] = digest(b"outside")
            (root / package.retained.MANIFEST).write_text(json.dumps(identity), encoding="utf-8")
            with patch.object(package.retained, "verify") as retained_verify:
                with self.assertRaisesRegex(ValueError, "escapes package"):
                    package.verify(root)
                retained_verify.assert_not_called()

    def test_unhashed_qualification_file_refuses(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            identity = write_package(root)
            del identity["files_sha256"]["qualification/headless.json"]
            (root / package.retained.MANIFEST).write_text(json.dumps(identity), encoding="utf-8")
            with self.assertRaises(ValueError):
                package.verify(root)

    def test_zip_excludes_generated_profiles_and_diagnostics(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "Fixture Package"
            root.mkdir()
            identity = write_package(root)
            for name in ("profile/provider-settings.json", "diagnostics/private-traffic.jsonl", "godot/.godot/cache"):
                target = root / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text("PRIVATE UNIT TEST SENTINEL", encoding="utf-8")
            archive = package.archive(root)
            with zipfile.ZipFile(archive) as opened:
                expected = {root.name + "/" + name for name in [*identity["files_sha256"], package.retained.MANIFEST]}
                self.assertEqual(set(opened.namelist()), expected)
                self.assertNotIn(b"PRIVATE UNIT TEST SENTINEL", b"".join(opened.read(name) for name in opened.namelist()))
            self.assertEqual(archive.with_suffix(".zip.sha256").read_text().split()[0], digest(archive.read_bytes()))



class OriginalEvidenceReplayTests(unittest.TestCase):
    """Adverse tooling controls; these fixtures do not execute a native World."""

    def write_evidence(self, root: Path, graphical: bool = False) -> Path:
        value = proof(graphical)
        for case in value["cases"]:
            directory = root / case["name"]
            directory.mkdir()
            (directory / "process.log").write_bytes(PROCESS.encode())
            case["artifacts_sha256"] = {"process.log": digest(PROCESS.encode())}
        path = root / "summary.json"
        path.write_text(json.dumps(value), encoding="utf-8")
        return path

    def write_native_catalogue_evidence(self, root: Path) -> Path:
        # Synthetic custody fixture only; these bytes do not qualify a World.
        path = self.write_evidence(root)
        value = json.loads(path.read_text())
        case = next(item for item in value["cases"]
                    if item["name"] == "test_native_module_catalogue_native")
        folder = root / case["name"]
        payloads = {
            "curated-library-v2.json": {"unit_fixture": True, "native_execution": False},
            "native-catalogue-report.json": {
                "format": "cybersand-native-catalogue-qualification-v1",
                "passed": True, "source_revision": SOURCE},
        }
        for name, payload in payloads.items():
            data = json.dumps(payload).encode()
            (folder / name).write_bytes(data)
            case["artifacts_sha256"][name] = digest(data)
        path.write_text(json.dumps(value), encoding="utf-8")
        return path

    def test_native_catalogue_prerequisite_requires_same_source_and_runtime(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_native_catalogue_evidence(root)
            current = proof()
            folder, binding = runner.native_catalogue_input(
                path, current["source"], current["runtime"], "windows")
            self.assertEqual(folder, (root / "test_native_module_catalogue_native").resolve())
            self.assertEqual(binding["source_commit"], SOURCE)
            self.assertEqual(binding["source_tree"], TREE)
            self.assertEqual(binding["summary_sha256"], digest(path.read_bytes()))
            self.assertEqual(binding["library_sha256"], digest((folder / "curated-library-v2.json").read_bytes()))
            with self.assertRaises(ValueError):
                runner.native_catalogue_input(None, current["source"], current["runtime"], "windows")
            changed_runtime = deepcopy(current["runtime"])
            changed_runtime["engine_sha256"] = "f" * 64
            for source, runtime, system in (
                ({**current["source"], "commit": "f" * 40}, current["runtime"], "windows"),
                ({**current["source"], "tree": "f" * 40}, current["runtime"], "windows"),
                (current["source"], changed_runtime, "windows"),
                (current["source"], current["runtime"], "linux"),
            ):
                with self.subTest(source=source, system=system, runtime=runtime):
                    with self.assertRaises(ValueError):
                        runner.native_catalogue_input(path, source, runtime, system)
            displayed = root / "displayed"
            displayed.mkdir()
            displayed_path = self.write_evidence(displayed, True)
            with self.assertRaises(ValueError):
                runner.native_catalogue_input(
                    displayed_path, current["source"], current["runtime"], "windows")

    def test_relative_native_prerequisite_resolves_for_project_subprocess(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "source with spaces"
            root.mkdir()
            self.write_native_catalogue_evidence(root)
            (root / "godot").mkdir()
            current = proof()
            with chdir(root):
                folder, _binding = runner.native_catalogue_input(
                    Path("summary.json"), current["source"], current["runtime"], "windows")
                self.assertTrue(folder.is_absolute())
                self.assertEqual(folder, (root / "test_native_module_catalogue_native").resolve())
                # The same environment path must remain usable after the child
                # selects its Godot project rather than the Python caller's cwd.
                with chdir(root / "godot"):
                    self.assertTrue((folder / "curated-library-v2.json").is_file())

    def test_native_catalogue_prerequisite_rejects_missing_or_changed_originals(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_native_catalogue_evidence(root)
            original = json.loads(path.read_text())
            current = proof()
            folder = root / "test_native_module_catalogue_native"
            invoke = lambda: runner.native_catalogue_input(
                path, current["source"], current["runtime"], "windows")
            for name in ("curated-library-v2.json", "native-catalogue-report.json"):
                file = folder / name
                data = file.read_bytes()
                file.write_bytes(data + b" ")
                with self.assertRaisesRegex(ValueError, "artifact changed"):
                    invoke()
                file.write_bytes(data)
                changed = deepcopy(original)
                case = next(item for item in changed["cases"]
                            if item["name"] == "test_native_module_catalogue_native")
                del case["artifacts_sha256"][name]
                path.write_text(json.dumps(changed), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "lacks its recorded"):
                    invoke()
                path.write_text(json.dumps(original), encoding="utf-8")
            report = folder / "native-catalogue-report.json"
            original_report = report.read_bytes()
            for payload in ([], {"format": "another-format", "passed": True, "source_revision": SOURCE},
                            {"format": "cybersand-native-catalogue-qualification-v1",
                             "passed": False, "source_revision": SOURCE},
                            {"format": "cybersand-native-catalogue-qualification-v1",
                             "passed": True, "source_revision": "f" * 40}):
                data = json.dumps(payload).encode()
                report.write_bytes(data)
                changed = deepcopy(original)
                case = next(item for item in changed["cases"]
                            if item["name"] == "test_native_module_catalogue_native")
                case["artifacts_sha256"]["native-catalogue-report.json"] = digest(data)
                path.write_text(json.dumps(changed), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, "does not describe this passed source"):
                    invoke()
            report.write_bytes(original_report)
            path.write_text(json.dumps(original), encoding="utf-8")
            with patch.object(evidence_report, "MAX_JSON_BYTES", 1):
                with self.assertRaisesRegex(ValueError, "bounded"):
                    invoke()

    def test_displayed_cross_proof_binds_exact_headless_originals(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = self.write_native_catalogue_evidence(Path(temp))
            headless = json.loads(path.read_bytes())
            displayed = proof(True)
            _folder, binding = runner.native_catalogue_input(
                path, headless["source"], headless["runtime"], "windows")
            displayed["prerequisites"] = [binding]
            headless_hash = digest(path.read_bytes())
            self.assertEqual(runner.validate_cross_proof(headless, displayed, headless_hash), binding)
            for field in ("summary_sha256", "library_sha256", "report_sha256"):
                changed = deepcopy(displayed)
                changed["prerequisites"][0][field] = "f" * 64
                with self.subTest(field=field):
                    with self.assertRaisesRegex(ValueError, "does not match the supplied headless originals"):
                        runner.validate_cross_proof(headless, changed, headless_hash)
            other_run = deepcopy(headless)
            other_run["independent_run_note"] = "Another valid same-source headless receipt"
            other_bytes = json.dumps(other_run).encode()
            with self.assertRaisesRegex(ValueError, "does not match the supplied headless originals"):
                runner.validate_cross_proof(other_run, displayed, digest(other_bytes))
            changed = deepcopy(headless)
            changed["runtime"]["engine_sha256"] = "f" * 64
            with self.assertRaisesRegex(ValueError, "source, platform or runtime differs"):
                runner.validate_cross_proof(changed, displayed, headless_hash)

    def test_replays_complete_originals_and_source(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = self.write_evidence(Path(temp))
            report, logs = evidence_report.read_summary(path, SOURCE, TREE)
            self.assertEqual(report["case_count"], len(runner.HEADLESS))
            self.assertEqual(report["checks"], len(runner.HEADLESS))
            self.assertEqual(report["artifact_count"], len(runner.HEADLESS))
            self.assertEqual(len(logs), len(runner.HEADLESS))
            self.assertEqual(report["summary_sha256"], digest(path.read_bytes()))
            self.assertEqual(logs[0]["utf8"], PROCESS)
            with self.assertRaisesRegex(ValueError, "source"):
                evidence_report.read_summary(path, "f" * 40, TREE)

    def test_external_tree_and_complete_platform_runtime_are_required(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = self.write_evidence(Path(temp))
            original = json.loads(path.read_text())
            for platform_name in ("windows", "linux"):
                value = deepcopy(original)
                value["platform"] = platform_name
                paths = (runner.WINDOWS_RUNTIME_PATHS if platform_name == "windows"
                         else runner.LINUX_RUNTIME_PATHS)
                value["runtime"]["payloads"] = {name: "d" * 64 for name in paths}
                path.write_text(json.dumps(value), encoding="utf-8")
                evidence_report.read_summary(path, SOURCE, TREE)
                with self.assertRaisesRegex(ValueError, "tree"):
                    evidence_report.read_summary(path, SOURCE, "f" * 40)
                for field, replacement in (("payloads", {}), ("engine_sha256", "missing")):
                    changed = deepcopy(value)
                    changed["runtime"][field] = replacement
                    path.write_text(json.dumps(changed), encoding="utf-8")
                    with self.assertRaises(ValueError):
                        evidence_report.read_summary(path, SOURCE, TREE)

    def test_export_bounds_refuse_before_reading_large_file(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "oversized"
            path.write_bytes(b"12345")
            with patch.object(Path, "open", side_effect=AssertionError("Must refuse from stat")):
                with self.assertRaisesRegex(ValueError, "bounded"):
                    evidence_report.bounded_read(path, 4)
            self.assertEqual(evidence_report.bounded_read(path, 5), b"12345")

    def test_original_log_and_reported_counts_cannot_diverge(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_evidence(root)
            log = root / runner.HEADLESS[0] / "process.log"
            log.write_bytes(PROCESS.replace("1 checks", "2 checks").encode())
            with self.assertRaisesRegex(ValueError, "log changed"):
                evidence_report.read_summary(path, SOURCE, TREE)
            value = json.loads(path.read_text())
            value["cases"][0]["log_sha256"] = digest(log.read_bytes())
            value["cases"][0]["artifacts_sha256"]["process.log"] = digest(log.read_bytes())
            path.write_text(json.dumps(value), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "assertions disagree"):
                evidence_report.read_summary(path, SOURCE, TREE)

    def test_missing_duplicate_partial_and_interrupted_cases_refuse(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = self.write_evidence(Path(temp))
            original = json.loads(path.read_text())
            changed = []
            for rows in [original["cases"][:-1], original["cases"] + [original["cases"][0]]]:
                item = deepcopy(original)
                item["cases"] = rows
                changed.append(item)
            item = deepcopy(original)
            item["status"] = "running"
            changed.append(item)
            item = deepcopy(original)
            item["cases"][0]["timed_out"] = True
            changed.append(item)
            for value in changed:
                path.write_text(json.dumps(value), encoding="utf-8")
                with self.assertRaises(ValueError):
                    evidence_report.read_summary(path, SOURCE, TREE)

    def test_artifact_corruption_and_escape_refuse(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_evidence(root)
            original = json.loads(path.read_text())
            for name in ["../outside", "/outside", "C:/outside", "sub\\outside"]:
                value = deepcopy(original)
                value["cases"][0]["artifacts_sha256"][name] = "e" * 64
                path.write_text(json.dumps(value), encoding="utf-8")
                with self.assertRaises(ValueError):
                    evidence_report.read_summary(path, SOURCE, TREE)
            value = deepcopy(original)
            value["cases"][0]["artifacts_sha256"]["process.log"] = "e" * 64
            path.write_text(json.dumps(value), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "artifact changed"):
                evidence_report.read_summary(path, SOURCE, TREE)

    def test_original_json_bytes_inventory_and_bounds(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_evidence(root)
            name = runner.HEADLESS[0]
            payload = b'{"scope":"tooling fixture, not native evidence","count":3}'
            document = root / name / "metrics.json"
            document.write_bytes(payload)
            value = json.loads(path.read_text())
            value["cases"][0]["artifacts_sha256"][document.name] = digest(payload)
            path.write_text(json.dumps(value), encoding="utf-8")
            report, _ = evidence_report.read_summary(path, SOURCE, TREE)
            selector = name + "/" + document.name
            records = evidence_report.json_records(path, report, [selector])
            self.assertEqual(records[0]["utf8"].encode("utf-8"), payload)
            self.assertEqual(records[0]["sha256"], digest(payload))
            self.assertEqual(records[0]["source_commit"], SOURCE)
            for selection in ([selector, selector], ["missing/metrics.json"],
                              [name + "/../outside.json"], [name + "/not-recorded.json"],
                              [name + "/process.log"]):
                with self.assertRaises(ValueError):
                    evidence_report.json_records(path, report, selection)
            with patch.object(evidence_report, "MAX_JSON_BYTES", 4):
                with self.assertRaisesRegex(ValueError, "bounded"):
                    evidence_report.json_records(path, report, [selector])
            document.write_bytes(payload + b" ")
            with self.assertRaisesRegex(ValueError, "JSON changed"):
                evidence_report.json_records(path, report, [selector])

    def test_original_frame_bytes_identity_and_bounds(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = self.write_evidence(root, True)
            # A tiny static tooling fixture, not an application capture.
            png = evidence_report.base64.b64decode(
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aVVcAAAAASUVORK5CYII=")
            case_name = runner.DISPLAYED[0]
            frame = root / case_name / "unit-fixture.png"
            frame.write_bytes(png)
            value = json.loads(path.read_text())
            value["cases"][0]["artifacts_sha256"][frame.name] = digest(png)
            path.write_text(json.dumps(value), encoding="utf-8")
            report, _ = evidence_report.read_summary(path, SOURCE, TREE)
            frames = evidence_report.frame_records(path, report, [case_name], 1)
            self.assertEqual(len(frames), 1)
            self.assertEqual(evidence_report.base64.b64decode(frames[0]["base64"]), png)
            self.assertEqual(frames[0]["sha256"], digest(png))
            self.assertEqual((frames[0]["width"], frames[0]["height"]), (1, 1))
            self.assertEqual(evidence_report.frame_records(path, report, [case_name], 0), [])
            with self.assertRaisesRegex(ValueError, "did not execute"):
                evidence_report.frame_records(path, report, ["not-executed"], 1)
            with self.assertRaises(ValueError):
                evidence_report.frame_records(path, report, [case_name], 9)
            later = root / case_name / "zz-later-compact.png"
            later.write_bytes(png)
            value["cases"][0]["artifacts_sha256"][later.name] = digest(png)
            path.write_text(json.dumps(value), encoding="utf-8")
            report, _ = evidence_report.read_summary(path, SOURCE, TREE)
            exact = evidence_report.frame_records(path, report, [], 1, [case_name + "/" + later.name])
            self.assertEqual(exact[0]["file"], later.name)
            self.assertEqual(evidence_report.base64.b64decode(exact[0]["base64"]), png)
            for selection in ([case_name + "/not-recorded.png"], [case_name + "/../outside.png"],
                              ["not-executed/frame.png"], [case_name + "/process.log"],
                              [case_name + "/" + later.name] * 2):
                with self.assertRaises(ValueError):
                    evidence_report.frame_records(path, report, [], 1, selection)
            frame.write_bytes(png + b"changed")
            with self.assertRaisesRegex(ValueError, "Frame changed"):
                evidence_report.frame_records(path, report, [case_name], 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
