"""Retain the registered M5 readers in the exact external World snapshot."""
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import lab
import mechanical_consumers
import world_candidate as world


class DevelopmentWorldStagingBoundary(unittest.TestCase):
    def test_reader_registration_helper_change_refuses_before_publication(self):
        _identity, source = world._source_snapshot()
        name = "tools/material_catalogue/mechanical_consumers.py"
        self.assertEqual(source[name], (world.ROOT / name).read_bytes())
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copied = root / "source"
            for path, data in source.items():
                target = copied / path
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
            staging = root / "staging"
            staging.mkdir()
            normalized = lab.create_candidate(2)
            with mock.patch.object(world, "ROOT", copied):
                identity, inputs = world._source_snapshot()
                receipt = {"source_identity": identity}
                for side in ("reference", "candidate"):
                    receipt[side + "_stage"] = world._stage(
                        staging / side, inputs, lab.baseline(), candidate=side == "candidate")
                (copied / name).write_bytes(source[name] + b"\n# unreviewed reader registration\n")
                with self.assertRaisesRegex(lab.LabError, "source changed before publication.*mechanical_consumers.py"):
                    world._publish(staging, root / "export", receipt, normalized, lab.digest(normalized))
                self.assertFalse((root / "export").exists())
                self.assertEqual(list(root.glob(".lab-world-publish-*")), [])

    def test_registered_readers_are_exact_and_missing_or_edited_readers_refuse(self):
        _identity, source = world._source_snapshot()
        with tempfile.TemporaryDirectory() as temporary:
            stage = Path(temporary) / "reference"
            manifest = world._stage(stage, source, lab.baseline(), candidate=False)
            for name in sorted(mechanical_consumers.PATHS):
                path = stage / name
                self.assertEqual(path.read_bytes(), source[name])
                self.assertIn(name, manifest["files_sha256"])
                for mutation in ("missing", "edited"):
                    with self.subTest(path=name, mutation=mutation):
                        if mutation == "missing":
                            path.unlink()
                        else:
                            path.write_bytes(source[name] + b"\n// unreviewed staged reader\n")
                        with self.assertRaisesRegex(lab.LabError, "staged compiler input changed or disappeared"):
                            world._verify_stage(stage, manifest)
                        path.write_bytes(source[name])
            world._verify_stage(stage, manifest)

    def test_unregistered_native_test_is_not_added_to_the_external_snapshot(self):
        _identity, source = world._source_snapshot()
        rogue = "native/tests/unregistered_capability_reader.cpp"
        source[rogue] = b'#include "cybersand/material_capabilities.hpp"\n'
        with tempfile.TemporaryDirectory() as temporary:
            stage = Path(temporary) / "reference"
            manifest = world._stage(stage, source, lab.baseline(), candidate=False)
            self.assertFalse((stage / rogue).exists())
            self.assertNotIn(rogue, manifest["files_sha256"])
            world._verify_stage(stage, manifest)
            (stage / rogue).write_bytes(source[rogue])
            with self.assertRaisesRegex(lab.LabError, "unrecorded staged file"):
                world._verify_stage(stage, manifest)


if __name__ == "__main__":
    unittest.main()
