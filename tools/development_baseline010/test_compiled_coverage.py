"""Real Git controls for the integrated vehicle/ObjectShard dependencies."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import common as c

sys.path.insert(0, str(c.ROOT / "tools/ci"))
sys.path.insert(0, str(c.ROOT / "tools/pubpres_playability_build"))
import native_candidate_identity as identity
producer = c.module("baseline010_native_producer_controls", c.ROOT / "tools/pubpres_playability_build/build_runtime.py")


class CompiledCoverage(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="010-compiled-coverage-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git("init", "-q")
        self.git("config", "user.name", "Compiled custody control")
        self.git("config", "user.email", "control@example.invalid")
        self.names = ("native/include/material.hpp", "native/src/world.cpp",
                      "godot/native_extension/bridge.cpp", "native/experiments/terramechanics/lab.cpp",
                      "native/experiments/terramechanics/contact.hpp", "tools/objectshard_m5/native_debris/lab.hpp",
                      "tools/objectshard_m5/native_debris/world_lane.hpp")
        self.headers = ("native/experiments/terramechanics/contact.hpp", "tools/objectshard_m5/native_debris/world_lane.hpp")
        for name in self.names:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"// synthetic source, never compiled or executed\n")
        self.git("add", ".")
        self.git("commit", "-qm", "complete native input control")
        self.commit = self.git("rev-parse", "HEAD")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True,
                                       stderr=subprocess.PIPE, timeout=30).strip()

    def test_original_producer_and_canonical_consumer_cover_identical_vehicle_dependencies(self):
        native = identity.source(self.root)[2]
        built = producer.committed_inputs(self.root, self.commit)
        self.assertEqual(set(native), set(self.names))
        self.assertEqual(built, native)
        self.assertIn("native/experiments/terramechanics", c.SOURCE_DIRS)
        self.assertIn("tools/objectshard_m5/native_debris", c.SOURCE_DIRS)

    def test_dirty_vehicle_header_refuses_both_original_boundaries(self):
        for name in self.headers:
            with self.subTest(header=name):
                path = self.root / name
                original = path.read_bytes()
                path.write_bytes(b"// changed compiled dependency\n")
                with self.assertRaises(subprocess.CalledProcessError):
                    identity.source(self.root)
                with self.assertRaisesRegex(ValueError, "Uncommitted native build input"):
                    producer.committed_inputs(self.root, self.commit)
                path.write_bytes(original)

    def test_untracked_vehicle_dependency_refuses_both_original_boundaries(self):
        for name in self.headers:
            with self.subTest(header=name):
                path = (self.root / name).with_name("untracked.hpp")
                path.write_bytes(b"// untracked\n")
                with self.assertRaisesRegex(ValueError, "Untracked native candidate source"):
                    identity.source(self.root)
                with self.assertRaisesRegex(ValueError, "source set differs"):
                    producer.committed_inputs(self.root, self.commit)
                path.unlink()

    def test_missing_vehicle_dependency_refuses_both_original_boundaries(self):
        for name in self.headers:
            with self.subTest(header=name):
                path = self.root / name
                original = path.read_bytes()
                path.unlink()
                with self.assertRaises(subprocess.CalledProcessError):
                    identity.source(self.root)
                with self.assertRaisesRegex(ValueError, "source set differs"):
                    producer.committed_inputs(self.root, self.commit)
                path.write_bytes(original)


if __name__ == "__main__":
    unittest.main()
