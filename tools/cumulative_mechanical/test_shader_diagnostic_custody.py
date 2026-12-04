"""The cold shader arm must enter the unchanged strict package launcher."""
import hashlib
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import diagnose_shader_startup as subject


class ShaderDiagnosticCustodyTests(unittest.TestCase):
    def package(self, root):
        shader = b"registered original shader\n"
        launcher = b"unchanged strict launcher\n"
        for name, data in ((subject.SHADER, shader), ("Start Cumulative Workbench.ps1", launcher)):
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        manifest = {"source_commit": subject.original.SOURCE,
                    "files_sha256": {subject.SHADER: subject.digest(shader),
                                     "Start Cumulative Workbench.ps1": subject.digest(launcher)}}
        subject.original.artifact.write_manifest(root, manifest)
        return manifest

    def test_overlay_is_sealed_before_launch_with_distinct_truthful_source_identity(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest = self.package(root)
            original_metadata = subject.metadata_digests(root)
            source = "a" * 40
            candidate = b"registered candidate shader\n"
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]), \
                 mock.patch.object(subject, "CANDIDATE_SHADER_SHA", subject.digest(candidate)):
                changed = subject.assemble_diagnostic_variant(root, manifest, candidate, source)
            self.assertEqual(changed["source_commit"], subject.original.SOURCE)
            identity = changed["diagnostic_variant"]
            self.assertEqual(identity["overlay_source_commit"], source)
            self.assertEqual(identity["arm"], "candidate")
            self.assertEqual(identity["baseline_manifest_sha256"], original_metadata[subject.original.artifact.MANIFEST])
            self.assertFalse(identity["complete_source_matched_application"])
            self.assertFalse(identity["owner_evaluator"])
            self.assertEqual(set(changed["files_sha256"]), set(manifest["files_sha256"]))
            differences = {name for name, sha in manifest["files_sha256"].items()
                           if sha != changed["files_sha256"][name]}
            self.assertEqual(differences, {subject.SHADER})
            self.assertNotIn("diagnostic_variant", manifest)
            self.assertEqual(json.loads((root / subject.original.artifact.MANIFEST).read_text()), changed)
            self.assertEqual((root / subject.original.artifact.SEAL).read_text().strip(),
                             subject.digest((root / subject.original.artifact.MANIFEST).read_bytes()))
            for name, sha in changed["files_sha256"].items():
                self.assertEqual(subject.digest((root / name).read_bytes()), sha)
            identity_sha = identity.pop("identity_sha256")
            self.assertEqual(identity_sha, hashlib.sha256(json.dumps(identity, sort_keys=True,
                separators=(",", ":")).encode()).hexdigest())

    def test_changed_original_payload_is_refused_before_overlay(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest = self.package(root)
            (root / "Start Cumulative Workbench.ps1").write_bytes(b"changed launcher")
            before = (root / subject.SHADER).read_bytes()
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]):
                with self.assertRaisesRegex(ValueError, "baseline payload differs"):
                    subject.assemble_diagnostic_variant(root, manifest, b"candidate", "a" * 40)
            self.assertEqual((root / subject.SHADER).read_bytes(), before)

    def test_control_has_its_own_exact_source_and_payload_registration(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest = self.package(root)
            control = b"current cumulative control\n"
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]), \
                 mock.patch.object(subject, "CONTROL_SHADER_SHA", subject.digest(control)):
                with self.assertRaisesRegex(ValueError, "control source differs"):
                    subject.assemble_diagnostic_variant(root, manifest, control, "0" * 40, arm="control")
                changed = subject.assemble_diagnostic_variant(root, manifest, control, subject.CONTROL_SOURCE, arm="control")
            self.assertEqual(changed["diagnostic_variant"]["arm"], "control")
            self.assertEqual(changed["diagnostic_variant"]["overlay_source_commit"], subject.CONTROL_SOURCE)
            self.assertEqual(changed["source_commit"], subject.original.SOURCE)

    def test_unregistered_shader_or_arm_is_refused_without_payload_mutation(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest = self.package(root)
            before = (root / subject.SHADER).read_bytes()
            metadata = subject.metadata_digests(root)
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]):
                for arm in ("control", "candidate", "unknown"):
                    with self.subTest(arm=arm), self.assertRaisesRegex(ValueError, "registered arm"):
                        subject.assemble_diagnostic_variant(root, manifest, b"unregistered", subject.CONTROL_SOURCE, arm=arm)
            self.assertEqual((root / subject.SHADER).read_bytes(), before)
            self.assertEqual(subject.metadata_digests(root), metadata)

    def test_complete_observed_frames_are_bound_to_retained_bytes(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            rows = []
            for layout in ("blocks", "bars"):
                for condition in (0, 128, 255):
                    name = f"bounded-{layout}-{condition}.raw"
                    raw = name.encode()
                    (root / name).write_bytes(raw)
                    rows.append({"capture":{"raw":name, "raw_sha256":subject.digest(raw),
                                             "format":12, "size":[320,160]}})
            report = {"ok":True,"variant":"bounded","material_slots":198,"rows":rows}
            def read(value):
                return subject.probe_frames("PALETTE_DISPATCH_DIAGNOSTIC " + json.dumps(value), root)
            self.assertEqual(len(read(report)), 6)
            for change in ("missing", "duplicate", "size", "digest", "slots", "failed"):
                wrong = copy.deepcopy(report)
                if change == "missing": wrong["rows"].pop()
                if change == "duplicate": wrong["rows"][-1] = wrong["rows"][0]
                if change == "size": wrong["rows"][0]["capture"]["size"] = [160,160]
                if change == "digest": wrong["rows"][0]["capture"]["raw_sha256"] = "0" * 64
                if change == "slots": wrong["material_slots"] = 164
                if change == "failed": wrong["ok"] = False
                with self.subTest(change=change), self.assertRaises(ValueError): read(wrong)

    def test_changed_original_manifest_seal_is_refused_before_overlay(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            manifest = self.package(root)
            (root / subject.original.artifact.SEAL).write_text("0" * 64 + "\n")
            before = (root / subject.SHADER).read_bytes()
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]):
                with self.assertRaisesRegex(ValueError, "manifest seal differs"):
                    subject.assemble_diagnostic_variant(root, manifest, b"candidate", "a" * 40)
            self.assertEqual((root / subject.SHADER).read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
