"""Web exports use the shared launcher and only the selected authored starts."""
import importlib.util
import argparse
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location("feature_build_web", Path(__file__).resolve().parents[1] / "build_web.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class FeatureWebStaging(unittest.TestCase):
    def test_export_identity_does_not_claim_browser_execution(self):
        for profile in ("compat", "threaded"):
            with self.subTest(profile=profile), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                stage = root / "project"
                (stage / "addons/cybersand_native").mkdir(parents=True)
                library = root / "native.wasm"
                library.write_bytes(b"\x00asmtest-build-identity")
                args = argparse.Namespace(source_commit="a" * 40, profile=profile)
                with self.assertRaises(FileNotFoundError):
                    MODULE.write_runtime_identity(stage, library, args)
                record = {"schema_version": 2, "source_commit": args.source_commit,
                          "profile": profile, "godot_cpp": MODULE.CPP_REV,
                          "emscripten": MODULE.EMSCRIPTEN_VERSION, "scons": MODULE.SCONS_VERSION,
                          "sha256": MODULE.sha256(library), "godot_cpp_library_sha256": "1"*64,
                          "native_inputs": MODULE.native_inputs()}
                MODULE.manifest_path(library).write_text(json.dumps(record))
                identity = MODULE.write_runtime_identity(stage, library, args)
                library.write_bytes(b"\x00asmchanged")
                with self.assertRaisesRegex(RuntimeError, "stale"):
                    MODULE.write_runtime_identity(stage, library, args)
                stored = json.loads((stage / "addons/cybersand_native/runtime-provenance.web.json").read_text())
                self.assertEqual(stored, identity)
                self.assertEqual(identity["sha256"], record["sha256"])
                self.assertEqual(identity["source_commit"], args.source_commit)
                self.assertEqual(identity["browser_execution_status"], "not-established-by-export")
                self.assertNotIn("validated_platform", identity)
                self.assertEqual(identity["status"], "source-built-web-export-unqualified")

    def test_staging_preserves_source_and_web_entry(self):
        for scene in ("main.tscn", "feature_launcher.tscn"):
            with self.subTest(scene=scene), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                project = root / "godot/project.godot"
                project.parent.mkdir()
                original = f'run/main_scene="res://{scene}"\n[autoload]\nFeatureNavigation="*res://scripts/feature_navigation.gd"\n[cybersand]\nnative_worker_threads=0\n'
                project.write_text(original)
                (root / "godot/addons/cybersand_native/bin").mkdir(parents=True)
                (root / "godot/addons/godot-rapier2d").mkdir()
                (root / "examples/worldgen").mkdir(parents=True)
                maps = root / "godot/data/exemplar_maps"
                maps.mkdir(parents=True)
                for name in (*MODULE.WEB_STARTS, "oversize"):
                    for suffix in (".play", ".json"):
                        (maps / (name + suffix)).write_text("authored")
                library = root / "test.wasm"
                library.write_bytes(b"test staging input")
                with patch.object(MODULE, "ROOT", root):
                    stage = MODULE.stage_project(library, None, True, False)
                staged = (stage / "project.godot").read_text()
                self.assertIn('run/main_scene="res://feature_launcher.tscn"', staged)
                self.assertIn('FeatureNavigation=', staged)
                self.assertIn('native_worker_threads=1\nweb_demo=false\nweb_renaissance=true', staged)
                self.assertEqual(project.read_text(), original)
                self.assertTrue((maps / "oversize.play").exists())
                self.assertFalse((stage / "data/exemplar_maps/oversize.play").exists())
                self.assertTrue((stage / "data/exemplar_maps/greenglass.play").exists())


if __name__ == "__main__":
    unittest.main()
