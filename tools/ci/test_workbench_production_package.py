#!/usr/bin/env python3
"""Receipt/package and launcher-harness tests; no native execution claims."""
from __future__ import annotations

import argparse
import ast
from copy import deepcopy
import hashlib
import inspect
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import package_workbench_production_002 as package
import test_creative_workflow_003 as original
from wb_production import package_identity as installed_identity

SOURCE, TREE = original.SOURCE, original.TREE


def persistence(runtime):
    value = {"source_commit": SOURCE, "source_tree": TREE, "host": "win32",
             "status": "passed", "completed": True, "errors": [], "import": {"exit_code": 0},
             "engine": {"version": runtime["version"], "console_sha256": runtime["engine_sha256"],
                        "runtime_sha256": "a" * 64},
             "runtime": {"native_sha256": runtime["payloads"][package.NATIVE],
                         "rapier_sha256": runtime["payloads"][package.RAPIER]},
             "cases": [{"name": name, "status": "passed", "returncode": 0,
                        "natural_completion": True, "skip_messages": [], "diagnostic_error": None}
                       for name in package.PERSISTENCE_CASES]}
    for name, schema, population in (("authored", "workbench-save-qualification-v1", package.AUTHORED_POPULATION),
                                     ("profiles", "profile-save-qualification-v1", package.PROFILE_POPULATION)):
        value[name] = {"schema": schema, "source_head": SOURCE, "platform": "win32",
                       "status": "passed", "completed": True,
                       "cases": [{"kind": kind, "evidence_class": evidence, "fault": fault}
                                 for kind, evidence, fault in population],
                       "engine_version": runtime["version"], "engine_sha256": runtime["engine_sha256"],
                       "input_sha256": {"fixture.txt": "f" * 64}}
    value["authored"]["native_sha256"] = runtime["payloads"][package.NATIVE]
    return value


def ergonomics(runtime, gui_sha="a" * 64):
    return {"schema": "wb-maintenance-ergonomics-graphical-qualification-v1",
            "mission": "WORKBENCH-MAINTENANCE-CONVERGENCE-001-B", "source_commit": SOURCE,
            "source_tree": TREE, "platform": "windows", "passed": True,
            "engine": {"version": runtime["version"], "sha256": gui_sha},
            "population": list(package.ERGONOMICS_CASES),
            "cases": [{"name": name, "passed": True, "process": {"exit_code": 0, "timed_out": False}}
                      for name in package.ERGONOMICS_CASES],
            "runtime": {name: {"artifact": artifact, "sha256": runtime["payloads"][artifact]}
                        for name, artifact in zip(package.RUNTIME_MANIFESTS, (package.NATIVE, package.RAPIER))}}


def write_fixture(root):
    """Deliberately synthetic bytes; these files cannot launch a real Workbench."""
    identity = original.write_package(root)
    proofs = {name: package.read_json(root / "qualification" / (name + ".json"))
              for name in ("headless", "displayed")}
    pointers = {}
    for artifact in (package.NATIVE, package.RAPIER):
        target = root / artifact
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(("Synthetic non-executable fixture: " + artifact).encode())
        digest = package.retained.sha(target)
        for proof in proofs.values():
            proof["runtime"]["payloads"][artifact] = digest
        raw = f"version https://git-lfs.github.com/spec/v1\noid sha256:{digest}\nsize {target.stat().st_size}\n"
        pointers[artifact] = {"pointer_utf8": raw, "pointer_sha256": hashlib.sha256(raw.encode()).hexdigest(),
                              "oid_sha256": digest, "size": target.stat().st_size}
    headless = json.dumps(proofs["headless"]).encode()
    proofs["displayed"]["prerequisites"][0]["summary_sha256"] = hashlib.sha256(headless).hexdigest()
    (root / "qualification/headless.json").write_bytes(headless)
    (root / "qualification/displayed.json").write_text(json.dumps(proofs["displayed"]))
    runtime = proofs["headless"]["runtime"]
    (root / "qualification/persistence.json").write_text(json.dumps(persistence(runtime)))
    gui = root / "Godot_v4.7-stable_win64.exe"
    gui.write_bytes(b"Synthetic non-executable GUI fixture")
    (root / "qualification/ergonomics.json").write_text(json.dumps(ergonomics(runtime, package.retained.sha(gui))))
    tool_files = ["tools/wb_production/package_identity.py"]
    files = set(package.EXTRA) | set(package.RUNTIME_MANIFESTS) | set(tool_files)
    for relative in files:
        target = root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps({"source_inputs": {}}) if relative in package.RUNTIME_MANIFESTS else "Synthetic source fixture\n")
    (root / "Open Workbench.cmd").write_text('@echo off\nset "WB_WORKBENCH_EVALUATOR=1"\n')
    identity.update(programme=package.PROGRAMME, workbench_package_schema=package.SCHEMA,
                    committed_runtime_pointers=pointers, qualification_tool_files=tool_files,
                    source_files_sha256={name: package.retained.sha(root / name) for name in files})
    identity["files_sha256"] = {p.relative_to(root).as_posix(): package.retained.sha(p)
        for p in root.rglob("*") if p.is_file() and p.name != "candidate-manifest.json"}
    (root / "candidate-manifest.json").write_text(json.dumps(identity))
    return identity


class ProofTests(unittest.TestCase):
    def test_windows_console_wrapper_is_compared_to_console_identity(self):
        runtime = original.proof()["runtime"]
        value = persistence(runtime)
        self.assertNotEqual(value["engine"]["runtime_sha256"], runtime["engine_sha256"])
        self.assertIs(package.validate_persistence(value, SOURCE, TREE, runtime), value)
        value["engine"]["console_sha256"] = "f" * 64
        with self.assertRaises(ValueError): package.validate_persistence(value, SOURCE, TREE, runtime)

    def test_foreign_incomplete_or_failed_receipts_refuse(self):
        runtime = original.proof()["runtime"]
        gui_sha = "a" * 64
        for builder, validator in ((persistence, package.validate_persistence),
                (ergonomics, lambda value, commit, tree, run: package.validate_ergonomics(value, commit, tree, run, gui_sha))):
            value = builder(runtime)
            validator(value, SOURCE, TREE, runtime)
            for key in ("source_commit", "source_tree"):
                wrong = deepcopy(value); wrong[key] = "f" * 40
                with self.assertRaises(ValueError): validator(wrong, SOURCE, TREE, runtime)
            wrong = deepcopy(value); wrong["cases"] = wrong["cases"][:-1]
            with self.assertRaises(ValueError): validator(wrong, SOURCE, TREE, runtime)
            wrong = deepcopy(value); wrong["cases"] = list(reversed(wrong["cases"]))
            with self.assertRaises(ValueError): validator(wrong, SOURCE, TREE, runtime)
        wrong = persistence(runtime); wrong["cases"][0]["natural_completion"] = False
        with self.assertRaises(ValueError): package.validate_persistence(wrong, SOURCE, TREE, runtime)
        wrong = persistence(runtime); wrong["authored"]["completed"] = False
        with self.assertRaises(ValueError): package.validate_persistence(wrong, SOURCE, TREE, runtime)
        for name in ("authored", "profiles"):
            for mutation in (lambda rows: [rows[0], *rows[:-1]], lambda rows: list(reversed(rows))):
                wrong = persistence(runtime); wrong[name]["cases"] = mutation(wrong[name]["cases"])
                with self.assertRaises(ValueError): package.validate_persistence(wrong, SOURCE, TREE, runtime)
        wrong = ergonomics(runtime); wrong["cases"][0]["process"]["timed_out"] = True
        with self.assertRaises(ValueError): package.validate_ergonomics(wrong, SOURCE, TREE, runtime, gui_sha)

    def test_changed_original_log_refuses(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); log = root / "original.log"; log.write_text("original\n")
            value = {"before": {"log": log.name, "log_sha256": package.retained.sha(log)}}
            self.assertEqual(package.check_original_logs(value, root), 1)
            log.write_text("changed\n")
            with self.assertRaises(ValueError): package.check_original_logs(value, root)

    def test_nested_caller_receipt_must_match_unchanged_original_process_result(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); log = root / "original.log"
            result = {"error": "", "readable": True, "material": 14}
            log.write_text("WORKBENCH_SAVE_RESULT " + json.dumps(result) + "\n")
            value = {"replacement": {**result, "exit_code": 0, "log": log.name,
                                      "log_sha256": package.retained.sha(log)}}
            self.assertEqual(package.check_original_logs(value, root, result_marker="WORKBENCH_SAVE_RESULT "), 1)
            value["replacement"]["material"] = 58
            with self.assertRaisesRegex(ValueError, "original process result"):
                package.check_original_logs(value, root, result_marker="WORKBENCH_SAVE_RESULT ")


class PackageTests(unittest.TestCase):
    def test_explicit_workbench_dispatch_preserves_creative_default(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); write_fixture(root)
            self.assertEqual(package.verify(root)["programme"], package.PROGRAMME)
            self.assertEqual(original.runner.package_identity(root)["programme"], package.PROGRAMME)
            with self.assertRaises(ValueError): package.creative.verify(root)

    def test_other_source_proof_and_missing_pointer_refuse(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory); identity = write_fixture(root)
            proof_path = root / "qualification/persistence.json"
            proof = package.read_json(proof_path); proof["source_commit"] = "f" * 40
            proof_path.write_text(json.dumps(proof))
            identity["files_sha256"]["qualification/persistence.json"] = package.retained.sha(proof_path)
            (root / "candidate-manifest.json").write_text(json.dumps(identity))
            with self.assertRaises(ValueError): package.verify(root)
            identity = write_fixture(root)
            del identity["committed_runtime_pointers"][package.RAPIER]
            (root / "candidate-manifest.json").write_text(json.dumps(identity))
            with self.assertRaises(ValueError): package.verify(root)

    def test_archive_omits_generated_profile_and_diagnostics(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "Portable Workbench"; root.mkdir(); identity = write_fixture(root)
            (root / "profile").mkdir(); (root / "profile/private.txt").write_text("not payload")
            (root / "diagnostics").mkdir(); (root / "diagnostics/session.log").write_text("not payload")
            archive = package.archive(root)
            import zipfile
            with zipfile.ZipFile(archive) as bundle:
                expected = {root.name + "/" + relative for relative in [*identity["files_sha256"], "candidate-manifest.json"]}
                self.assertEqual(set(bundle.namelist()), expected)

    def test_verifier_imports_from_installation_and_unrelated_cwd(self):
        declaration = next(node for node in ast.walk(ast.parse(inspect.getsource(package.retained.build)))
                           if isinstance(node, ast.Assign)
                           and any(isinstance(target, ast.Name) and target.id == "inputs" for target in node.targets))
        exported = [getattr(package.retained, item.id) if isinstance(item, ast.Name)
                    else ast.literal_eval(item) for item in declaration.value.elts]
        exported += [*package.creative.EXTRA, "tools/package_workbench_production_002.py"]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "Standalone evaluator tools"; root.mkdir()
            caller = Path(directory) / "Unrelated launch directory"; caller.mkdir()
            for relative in exported:
                if not relative.startswith("tools/"): continue
                target = root / relative; target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / relative, target)
            command = [sys.executable, "-E", "-s", str(root / "tools/package_workbench_production_002.py"), "--help"]
            completed = subprocess.run(command, cwd=caller, capture_output=True, text=True, timeout=30)
            self.assertEqual(completed.returncode, 0, completed.stdout + completed.stderr)
            self.assertIn("--persistence", completed.stdout)
            (root / "tools/ci/native_candidate_identity.py").unlink()
            missing = subprocess.run(command, cwd=caller, capture_output=True, text=True, timeout=30)
            self.assertNotEqual(missing.returncode, 0)


class LauncherHarnessTests(unittest.TestCase):
    def test_real_caller_directory_is_separate_and_recorded(self):
        """Harness unit test; hosted Windows later executes the real CMD."""
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory) / "Package with spaces"; root.mkdir()
            (root / "diagnostics").mkdir()
            evidence = Path(directory) / "Evidence"
            identity = {"source_commit": SOURCE, "files_sha256": {}}
            observed = {}
            class CompletedLauncher:
                pid = 123
                def wait(self, timeout): return 0
            def start(argv, *, cwd, env, stdout, stderr):
                caller = Path(cwd).resolve()
                self.assertTrue(caller.is_dir())
                self.assertFalse(caller.is_relative_to(root.resolve()))
                self.assertIn(" ", str(caller))
                # Windows TEMP can use an 8.3 alias (RUNNER~1); the launcher
                # deliberately passes the canonical absolute package path.
                self.assertEqual(argv, ["cmd.exe", "/d", "/c", str(root.resolve() / "Open Workbench.cmd")])
                observed["cwd"] = str(caller)
                (root / "diagnostics/art-responsiveness.json").write_text(json.dumps({
                    "source_commit": SOURCE, "display": "Windows", "teardown_completed": True,
                    "events": [{"event": "workbench_ready"}]}))
                return CompletedLauncher()
            args = argparse.Namespace(output=root, evidence=evidence)
            with patch.object(package.retained, "verify", return_value=identity), \
                 patch.object(package.retained, "import_descriptor_snapshot", return_value={}), \
                 patch.object(package.retained.subprocess, "Popen", side_effect=start):
                package.retained.smoke(args)
            result = package.read_json(evidence / "installed-execution.json")
            self.assertEqual(result["exit_code"], 0)
            self.assertEqual(result["package_directory"], str(root.resolve()))
            self.assertTrue(result["launcher_working_directory_outside_package"])
            self.assertEqual(result["launcher_working_directory"], observed["cwd"])
            self.assertFalse(Path(observed["cwd"]).exists())


class AssemblyCompositionTests(unittest.TestCase):
    def test_actual_wrapper_assembly_binds_committed_inputs_for_independent_reader(self):
        """Synthetic host assembly: no native/Windows process or source proof claim.

        Only the underlying Windows builder and already tested original-evidence
        replay are replaced. The wrapper's Git export, source inventory, LFS
        pointers, proof validation, launcher update, ZIP and independent runtime
        reader all execute against a small real committed fixture repository.
        """
        with tempfile.TemporaryDirectory(prefix="workbench assembly ") as directory:
            area = Path(directory)
            source = area / "Fixture source"; source.mkdir()
            destination = area / "Portable Workbench"
            engine = area / "Godot_v4.7-stable_win64.exe"
            engine.write_bytes(b"Synthetic non-executable GUI")
            payloads = {package.NATIVE: b"Synthetic non-executable native",
                        package.RAPIER: b"Synthetic non-executable Rapier"}
            sources = {name: b"Synthetic committed package source\n" for name in package.EXTRA}
            sources[package.GUIDE] = (ROOT / package.GUIDE).read_bytes()
            sources[package.creative.GUIDE] = (ROOT / package.creative.GUIDE).read_bytes()
            input_name = "native/src/fixture.cpp"
            sources[input_name] = b"// Synthetic retained input\n"
            sources["tools/wb_production/package_identity.py"] = (
                ROOT / "tools/wb_production/package_identity.py").read_bytes()
            for name, artifact in zip(package.RUNTIME_MANIFESTS, payloads):
                digest = hashlib.sha256(payloads[artifact]).hexdigest()
                sources[name] = json.dumps({"artifact": artifact, "sha256": digest,
                    "size": len(payloads[artifact]), "source_commit": "c" * 40,
                    "source_inputs": {input_name: hashlib.sha256(sources[input_name]).hexdigest()}}).encode()
                sources[artifact] = (f"version https://git-lfs.github.com/spec/v1\n"
                    f"oid sha256:{digest}\nsize {len(payloads[artifact])}\n").encode()
            for name, content in sources.items():
                path = source / name; path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
            def git(*arguments):
                return subprocess.check_output(["git", "-c", "core.autocrlf=false", "-C", str(source),
                                                *arguments], stderr=subprocess.PIPE, text=True).strip()
            git("init", "--quiet")
            git("config", "core.autocrlf", "false")
            git("add", ".")
            git("-c", "user.name=Workbench fixture", "-c", "user.email=fixture@example.invalid",
                "commit", "--quiet", "-m", "Synthetic package source")
            commit, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
            headless = original.proof()
            headless["source"].update(commit=commit, tree=tree)
            headless["runtime"]["payloads"] = {
                name: hashlib.sha256(content).hexdigest() for name, content in payloads.items()}
            catalogue = next(row for row in headless["cases"] if row["name"] == "test_native_module_catalogue_native")
            catalogue["artifacts_sha256"] = {"curated-library-v2.json": "2" * 64,
                                             "native-catalogue-report.json": "3" * 64}
            headless_bytes = json.dumps(headless).encode()
            displayed = original.proof(True)
            displayed["source"].update(commit=commit, tree=tree)
            displayed["runtime"] = deepcopy(headless["runtime"])
            displayed["prerequisites"][0].update(source_commit=commit, source_tree=tree,
                summary_sha256=hashlib.sha256(headless_bytes).hexdigest())
            proofs = {"headless": headless_bytes, "displayed": json.dumps(displayed).encode()}
            save = persistence(headless["runtime"])
            save.update(source_commit=commit, source_tree=tree)
            for name in ("authored", "profiles"): save[name]["source_head"] = commit
            ergonomics_proof = ergonomics(headless["runtime"], package.retained.sha(engine))
            ergonomics_proof.update(source_commit=commit, source_tree=tree)
            proofs.update(persistence=json.dumps(save).encode(), ergonomics=json.dumps(ergonomics_proof).encode())
            for name, content in proofs.items(): (area / (name + ".json")).write_bytes(content)
            args = argparse.Namespace(output=destination, engine=engine,
                **{name: area / (name + ".json") for name in proofs})

            def synthetic_base(_args):
                identity = original.write_package(destination)
                identity.update(source_commit=commit, source_tree=tree, status="Draft/HOLD",
                                automatic_model_requests=False)
                for name in ("headless", "displayed"):
                    (destination / "qualification" / (name + ".json")).write_bytes(proofs[name])
                for name, content in payloads.items():
                    path = destination / name; path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(content)
                shutil.copyfile(engine, destination / engine.name)
                guide = destination / package.creative.GUIDE
                guide.parent.mkdir(parents=True, exist_ok=True)
                guide.write_bytes(sources[package.creative.GUIDE])
                (destination / "Open Workbench.cmd").write_bytes(b"@echo off\r\nsetlocal\r\n")
                return identity

            with patch.object(package, "ROOT", source), patch.object(package.retained, "ROOT", source), \
                 patch.object(package.creative, "build", side_effect=synthetic_base), \
                 patch.object(package, "verify_build_originals", return_value={"scope": "synthetic host fixture"}):
                identity = package.build(args)
                bundle = package.archive(destination)
            self.assertEqual(identity["source_commit"], commit)
            self.assertEqual(identity["source_tree"], tree)
            self.assertEqual(set(identity["committed_runtime_pointers"]), set(payloads))
            extracted = area / "Fresh extraction with spaces"; extracted.mkdir()
            with zipfile.ZipFile(bundle) as archive: archive.extractall(extracted)
            installed = extracted / destination.name
            # Removing Git's readonly object files with shutil.rmtree is not
            # portable to Windows. Retire the original source path; the outer
            # TemporaryDirectory owns permission-aware fixture cleanup.
            source.rename(area / "Retired fixture checkout")
            self.assertFalse(source.exists())
            # Resolve the real owner's local links from the installed root,
            # after extracting the produced ZIP and retiring its source path.
            local_links = [target.split("#", 1)[0] for target in re.findall(
                r"\[[^\]]+\]\(([^)]+)\)", (installed / "READ-ME.md").read_text(encoding="utf-8"))
                if "://" not in target and not target.startswith("#")]
            self.assertTrue(local_links, "The actual owner guide must exercise a local follow-up route")
            for target in local_links:
                self.assertTrue((installed / target).is_file(), "Broken installed READ-ME link: " + target)
            self.assertEqual((installed / package.GUIDE).read_bytes(), sources[package.GUIDE],
                             "The canonical committed guide remains byte-identical")
            with patch("subprocess.check_output", side_effect=AssertionError("No source checkout is available")):
                records = installed_identity.runtime(installed)
                self.assertEqual(len(records), 2)
                self.assertTrue(all(row["unchanged_source_inputs"] == 1 for row in records.values()))
                self.assertEqual(installed_identity.source_identity(installed)["source_tree"], tree)


if __name__ == "__main__":
    unittest.main(verbosity=2)
