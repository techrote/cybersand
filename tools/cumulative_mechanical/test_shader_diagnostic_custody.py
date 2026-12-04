"""The cold shader arm must enter the unchanged strict package launcher."""
import hashlib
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
            with mock.patch.object(subject, "ORIGINAL_SHADER_SHA", manifest["files_sha256"][subject.SHADER]):
                changed = subject.assemble_diagnostic_variant(root, manifest, candidate, source)
            self.assertEqual(changed["source_commit"], subject.original.SOURCE)
            identity = changed["diagnostic_variant"]
            self.assertEqual(identity["overlay_source_commit"], source)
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
