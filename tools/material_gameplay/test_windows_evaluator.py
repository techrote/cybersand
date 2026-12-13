"""Bounded refusal controls for the laboratory's source and evidence custody."""
from __future__ import annotations

import copy
import json
from pathlib import Path
import tempfile
import unittest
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

    def test_terminal_requires_one_actual_success(self):
        good = 'MIG001_GALLERY_GUARDS {"checks": 3, "failures": []}\n'
        self.assertEqual(lab.terminal_record(good, "MIG001_GALLERY_GUARDS ")["checks"], 3)
        for raw in ("", good + good, 'MIG001_GALLERY_GUARDS {"checks": 0, "failures": []}\n',
                    'MIG001_GALLERY_GUARDS {"checks": 3, "failures": ["adverse"]}\n'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                lab.terminal_record(raw, "MIG001_GALLERY_GUARDS ")


if __name__ == "__main__":
    unittest.main()
