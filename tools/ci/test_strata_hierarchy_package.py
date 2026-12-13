"""Synthetic portable custody controls; these do not execute a Windows runtime."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package_strata_worldgen as package


class HierarchyPackageTests(unittest.TestCase):
    def test_ordinary_launchers_keep_legacy_selection(self):
        source = {"source_commit": "a" * 40, "source_tree": "b" * 40}
        for scene in package.SCENES + package.NATIVE_SCENES:
            command = package.launcher(source, scene)
            self.assertIn("--scene " + scene, command)
            self.assertNotIn("--native-hierarchy", command)
        for scene in package.NATIVE_SCENES:
            self.assertIn("--native-hierarchy", package.launcher(source, scene, True))

    def smoke(self, native_field="native_hierarchy", source_override=None):
        with tempfile.TemporaryDirectory(prefix="strata-package-control-") as temp:
            root = Path(temp)
            payload = root / "payload"
            payload.mkdir()
            (payload / "synthetic-fixture.txt").write_text("No executable runtime.\n")
            source = "a" * 40
            manifest = {"source_commit": source, "source_built_native": {"synthetic": True},
                        "files_sha256": package.ledger(payload)}
            (payload / package.MANIFEST).write_text(json.dumps(manifest))
            archive = root / "synthetic.zip"
            with zipfile.ZipFile(archive, "w") as zipped:
                for path in payload.iterdir():
                    zipped.write(path, path.name)
            observed = []

            def launch(args, **kwargs):
                name = args[3].removesuffix(".cmd")
                native = name.startswith("Native hierarchy - ")
                scene = name.removeprefix("Native hierarchy - ")
                observed.append((scene, native))
                receipt = {"id": scene, "source": source_override or source,
                           native_field: native}
                marker = "STRATA_DIRECT_LAUNCH_READY " + json.dumps(receipt) + "\n"
                return subprocess.CompletedProcess(args, 0, marker.encode())

            with patch.object(package.subprocess, "run", side_effect=launch):
                package.extracted(archive, root / "installation", root / "evidence")
            receipt = json.loads((root / "evidence/receipt.json").read_text())
            return observed, receipt

    def test_emitted_sampler_field_covers_all_six_explicit_launchers(self):
        observed, receipt = self.smoke()
        self.assertEqual(len(observed), 8)
        self.assertEqual({scene for scene, native in observed if native},
                         set(package.NATIVE_SCENES))
        self.assertEqual(receipt["status"], "passed")

    def test_wrong_sampler_field_cannot_claim_hierarchy_smoke(self):
        with self.assertRaisesRegex(ValueError, "Wrong extracted scene/source/sampler"):
            self.smoke(native_field="native_sampler")

    def test_wrong_source_cannot_claim_extracted_smoke(self):
        with self.assertRaisesRegex(ValueError, "Wrong extracted scene/source/sampler"):
            self.smoke(source_override="b" * 40)


if __name__ == "__main__":
    unittest.main()
