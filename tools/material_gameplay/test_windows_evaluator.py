"""Bounded refusal controls for the laboratory's source and evidence custody."""
from __future__ import annotations

import copy
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock
import warnings
import zipfile

import windows_evaluator as lab


class LaboratoryEvaluatorTests(unittest.TestCase):
    def setUp(self):
        self.source = "a" * 40
        self.record = json.loads((lab.ROOT / lab.REQUEST).read_text(encoding="utf-8"))
        ref = "refs/heads/" + lab.BRANCH
        self.environment = {
            "GITHUB_REPOSITORY": "techrote/cybersand", "GITHUB_REF": ref,
            "GITHUB_SHA": self.source, "GITHUB_EVENT_NAME": "push",
            "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1",
            "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + lab.WORKFLOW + "@" + ref,
        }

    def test_request_refuses_other_branch_source_and_scope(self):
        lab.validate_request(self.record, self.environment, self.source, self.source)
        for key, value in (
            ("GITHUB_REF", "refs/heads/main"),
            ("GITHUB_SHA", "b" * 40),
            ("GITHUB_WORKFLOW_REF", "another-workflow"),
            ("GITHUB_EVENT_NAME", "pull_request"),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                lab.validate_request(self.record, {**self.environment, key: value}, self.source, self.source)
        for key in ("native_rebuild", "runtime_publication", "complete_registry_claim", "owner_physical_acceptance"):
            with self.subTest(key=key), self.assertRaises(ValueError):
                lab.validate_request({**self.record, key: True}, self.environment, self.source, self.source)
        with self.assertRaises(ValueError):
            lab.validate_request(self.record, self.environment, self.source, "c" * 40)

    def test_manual_admission_routes_keep_actual_source_labels_and_donor_request(self):
        original = copy.deepcopy(self.record)
        for branch in (lab.BRANCH, *lab.MANUAL_BRANCHES):
            with self.subTest(branch=branch):
                ref = "refs/heads/" + branch
                environment = {**self.environment, "GITHUB_REF": ref,
                               "GITHUB_EVENT_NAME": "workflow_dispatch",
                               "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + lab.WORKFLOW + "@" + ref}
                context = lab.validate_request(self.record, environment, self.source, self.source)
                self.assertEqual(context, {"repository": "techrote/cybersand", "ref": ref,
                    "branch": branch, "event": "workflow_dispatch", "source": self.source,
                    "workflow_ref": environment["GITHUB_WORKFLOW_REF"], "run_id": "123", "run_attempt": "1"})
                self.assertEqual(self.record, original, "The registered donor request must not be rewritten")

    def test_manual_routes_refuse_push_spoofed_workflow_source_and_request_branch(self):
        for branch in lab.MANUAL_BRANCHES:
            ref = "refs/heads/" + branch
            environment = {**self.environment, "GITHUB_REF": ref,
                           "GITHUB_EVENT_NAME": "workflow_dispatch",
                           "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + lab.WORKFLOW + "@" + ref}
            for key, value in (("GITHUB_EVENT_NAME", "push"), ("GITHUB_EVENT_NAME", "pull_request"),
                               ("GITHUB_REPOSITORY", "foreign/repository"),
                               ("GITHUB_SHA", "b" * 40),
                               ("GITHUB_WORKFLOW_REF", self.environment["GITHUB_WORKFLOW_REF"]),
                               ("GITHUB_WORKFLOW_REF", "techrote/cybersand/.github/workflows/other.yml@" + ref),
                               ("GITHUB_RUN_ID", ""), ("GITHUB_RUN_ATTEMPT", "0")):
                with self.subTest(branch=branch, key=key, value=value), self.assertRaises(ValueError):
                    lab.validate_request(self.record, {**environment, key: value}, self.source, self.source)
            with self.subTest(branch=branch, request="substituted"), self.assertRaises(ValueError):
                lab.validate_request({**self.record, "branch": branch}, environment, self.source, self.source)
            with self.subTest(branch=branch, checkout="wrong"), self.assertRaises(ValueError):
                lab.validate_request(self.record, environment, self.source, "c" * 40)

    def test_actual_workflow_guards_admit_only_registered_manual_aliases(self):
        for platform in ("linux", "windows"):
            workflow = lab.ROOT / f".github/workflows/material-gameplay-laboratory-{platform}.yml"
            text = workflow.read_text(encoding="utf-8")
            self.assertIn("branches: [" + lab.BRANCH + "]", text)
            condition = " ".join(text.split("    if: >-\n", 1)[1].split("    runs-on:", 1)[0].split())
            for repository in ("techrote/cybersand", "foreign/repository"):
                for branch in (lab.BRANCH, *lab.MANUAL_BRANCHES, "main", "codex/admit-other"):
                    for event in ("push", "workflow_dispatch", "pull_request"):
                        with self.subTest(platform=platform, repository=repository, branch=branch, event=event):
                            expression = condition
                            for key, value in {"github.repository": repository, "github.ref": "refs/heads/" + branch,
                                               "github.event_name": event}.items():
                                expression = expression.replace(key, repr(value))
                            # Evaluate only this repository's literal comparison guard;
                            # there are no supplied variables, functions or builtins.
                            admitted = eval(expression.replace("&&", " and ").replace("||", " or "),
                                            {"__builtins__": {}})
                            self.assertEqual(admitted, repository == "techrote/cybersand" and
                                (branch == lab.BRANCH or (event == "workflow_dispatch" and branch in lab.MANUAL_BRANCHES)))

    def test_check_request_receipt_labels_actual_manual_delivery(self):
        for branch in lab.MANUAL_BRANCHES:
            ref = "refs/heads/" + branch
            environment = {**self.environment, "GITHUB_REF": ref, "GITHUB_EVENT_NAME": "workflow_dispatch",
                           "GITHUB_WORKFLOW_REF": "techrote/cybersand/" + lab.WORKFLOW + "@" + ref}
            output = io.StringIO()
            with self.subTest(branch=branch), mock.patch.object(lab.os, "environ", environment), \
                    mock.patch.object(lab, "git", return_value=self.source), \
                    mock.patch.object(lab.sys, "argv", ["windows_evaluator.py", "check-request",
                                                       "--expected-source", self.source]), \
                    mock.patch.object(lab.sys, "stdout", output):
                self.assertEqual(lab.main(), 0)
            receipt = json.loads(output.getvalue())
            self.assertEqual(receipt["request"], self.record)
            self.assertEqual(receipt["source_context"]["branch"], branch)
            self.assertEqual(receipt["source_context"]["ref"], ref)
            self.assertEqual(receipt["source_context"]["source"], self.source)
            self.assertEqual(receipt["source_context"]["workflow_ref"], environment["GITHUB_WORKFLOW_REF"])

    def test_immutable_files_reject_change_even_with_generated_files(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            original = root / "scene.gd"
            original.write_text("original", encoding="utf-8")
            expected = lab.inventory(root)
            (root / "generated.uid").write_text("new", encoding="utf-8")
            self.assertEqual(set(lab.verify_files(root, expected)), {"generated.uid"})
            with self.assertRaises(ValueError):
                lab.verify_files(root, expected, exact=True)
            original.write_text("changed", encoding="utf-8")
            with self.assertRaises(ValueError):
                lab.verify_files(root, expected)

    def test_exact_archive_extraction_and_duplicate_refusal(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "input"
            source.mkdir()
            (source / "file.txt").write_text("retained", encoding="utf-8")
            expected = lab.inventory(source)
            archive = root / "payload.zip"
            with zipfile.ZipFile(archive, "w") as bundle:
                bundle.write(source / "file.txt", "file.txt")
            lab.extract_exact(archive, root / "Extracted with spaces", expected)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", UserWarning)
                with zipfile.ZipFile(archive, "a") as bundle:
                    bundle.writestr("file.txt", "second")
            with self.assertRaises(ValueError):
                lab.extract_exact(archive, root / "duplicate", expected)

    def test_path_refusals(self):
        for name in ("../escape", "/absolute", "C:/drive", "one\\two", "./noncanonical", ""):
            with self.subTest(name=name), self.assertRaises(ValueError):
                lab.safe_name(name)

    def observed_record(self, root):
        frames = []
        for index in range(8):
            path = root / f"actual-frame-{index}.png"
            path.write_bytes(b"fixture bytes used only for custody refusal tests" + bytes([index]))
            frames.append({"file": path.name, "sha256": lab.sha(path)})
        return {
            "schema": "cybersand-material-gameplay-application-v1",
            "checks": 30, "failures": [], "preview_only": False, "display": "Windows",
            "owner_physical_acceptance": False,
            "source_identity": {"application_source": self.source, "os": "Windows", "native_sha256": "d" * 64},
            "observations": [{"scene_id": lab.SCENE, "samples": [{"tick": 0}, {"tick": lab.TICKS}],
                              "interventions": [{"receipt": {"status": "completed"}, "same_generation": True}] * 3}],
            "frames": frames, "comparison_frames": [], "performance": [],
        }

    def test_physical_horizon_and_interventions_are_required(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            record = self.observed_record(root)
            self.assertEqual(lab.validate_application(record, root, self.source, "d" * 64)["completed_tick"], lab.TICKS)
            short = copy.deepcopy(record)
            short["observations"][0]["samples"][-1]["tick"] = lab.TICKS - 1
            with self.assertRaises(ValueError):
                lab.validate_application(short, root, self.source, "d" * 64)
            cancelled = copy.deepcopy(record)
            cancelled["observations"][0]["interventions"][0]["receipt"]["status"] = "cancelled"
            with self.assertRaises(ValueError):
                lab.validate_application(cancelled, root, self.source, "d" * 64)
            with self.assertRaises(ValueError):
                lab.validate_application({**record, "preview_only": True}, root, self.source, "d" * 64)

    def test_actual_runtime_and_frame_bytes_are_required(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            record = self.observed_record(root)
            with self.assertRaises(ValueError):
                lab.validate_application(record, root, self.source, "e" * 64)
            (root / record["frames"][0]["file"]).write_bytes(b"changed")
            with self.assertRaises(ValueError):
                lab.validate_application(record, root, self.source, "d" * 64)

    def test_owner_preparation_requires_cold_import_and_original_logs(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            package = root / "Extracted with spaces"
            package.mkdir()
            evidence = root / "owner-evidence"
            evidence.mkdir()
            for name in ("import.stdout.log", "import.stderr.log"):
                (evidence / name).write_text("original import output", encoding="utf-8")
            record = {
                "schema": "cybersand-material-gameplay-owner-preparation-v1", "status": "PASS",
                "application_source": self.source, "package_manifest_sha256": "b" * 64,
                "console_sha256": "c" * 64, "project": str(package / "godot"),
                "arguments": ["--headless", "--path", '"' + str(package / "godot") + '"',
                              "--editor", "--import", "--quit"],
                "cache_present_before": False, "timed_out": False, "exit_code": 0,
                "immutable_verified_before": True, "immutable_verified_after": True,
                "owner_physical_acceptance": False,
                "logs": {name: lab.sha(evidence / name) for name in ("import.stdout.log", "import.stderr.log")},
            }
            lab.validate_owner_preparation(record, evidence, package, self.source, "b" * 64, "c" * 64)
            for key, value in (("cache_present_before", True), ("status", "FAIL"),
                               ("exit_code", 1), ("timed_out", True),
                               ("immutable_verified_after", False), ("arguments", [])):
                with self.subTest(key=key), self.assertRaises(ValueError):
                    lab.validate_owner_preparation({**record, key: value}, evidence, package,
                                                   self.source, "b" * 64, "c" * 64)
            (evidence / "import.stdout.log").write_text("changed", encoding="utf-8")
            with self.assertRaises(ValueError):
                lab.validate_owner_preparation(record, evidence, package, self.source, "b" * 64, "c" * 64)

    @unittest.skipUnless(os.name == "nt", "requires actual Windows PowerShell")
    def test_actual_owner_verifier_accepts_exact_files_and_rejects_a_change(self):
        # Deliberate small unit fixture; no engine or application execution is
        # claimed. Inherit the real CI shell environment, including module paths.
        with tempfile.TemporaryDirectory(prefix="laboratory verifier ") as temp:
            root = Path(temp) / "Extracted owner path with spaces"
            root.mkdir()
            script = root / "Verify-And-Open.ps1"
            shutil.copyfile(lab.ROOT / "tools/material_gameplay/Verify-And-Open.ps1", script)
            for index in range(100):
                (root / f"fixture-{index}.txt").write_text(f"exact fixture bytes {index}\n", encoding="utf-8")
            lab.write(root / "PACKAGE.json", {
                "schema": "cybersand-material-gameplay-windows-package-v1",
                "application_source": self.source, "owner_physical_acceptance": False,
                "runtime_publication": False, "files_sha256": lab.inventory(root),
            })
            (root / "PACKAGE.sha256").write_text(lab.sha(root / "PACKAGE.json") + "\n", encoding="ascii")
            command = ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass",
                       "-File", str(script), "-VerifyOnly"]
            good = subprocess.run(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  text=True, errors="replace", timeout=60, check=False)
            self.assertEqual(good.returncode, 0, good.stdout)
            self.assertIn("MIG001_PACKAGE_VERIFIED " + self.source, good.stdout)
            (root / "fixture-42.txt").write_text("changed fixture bytes", encoding="utf-8")
            bad = subprocess.run(command, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 text=True, errors="replace", timeout=60, check=False)
            self.assertNotEqual(bad.returncode, 0, bad.stdout)
            self.assertIn("Missing or changed laboratory file: fixture-42.txt", bad.stdout)
            self.assertNotIn("MIG001_PACKAGE_VERIFIED ", bad.stdout)

    def test_terminal_requires_one_actual_success(self):
        good = 'MIG001_GALLERY_GUARDS {"checks": 3, "failures": []}\n'
        self.assertEqual(lab.terminal_record(good, "MIG001_GALLERY_GUARDS ")["checks"], 3)
        for raw in ("", good + good, 'MIG001_GALLERY_GUARDS {"checks": 0, "failures": []}\n',
                    'MIG001_GALLERY_GUARDS {"checks": 3, "failures": ["adverse"]}\n'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                lab.terminal_record(raw, "MIG001_GALLERY_GUARDS ")


if __name__ == "__main__":
    unittest.main()
