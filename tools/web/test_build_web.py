#!/usr/bin/env python3
"""Web delivery safety: current source, correct profile and isolated staging."""
from __future__ import annotations

import importlib.util
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import sys


SOURCE_ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("cybersand_build_web", SOURCE_ROOT / "tools/build_web.py")
assert SPEC and SPEC.loader
build = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(build)


class BuildIdentityTests(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.library = self.root / "engine.wasm"
        self.library.write_bytes(b"\x00asmtest-native-module")
        self.inputs = {"native/src/world.cpp": "current-source-sha"}
        self.manifest = {
            "schema_version": 2, "profile": "compat", "godot_cpp": build.CPP_REV,
            "emscripten": build.EMSCRIPTEN_VERSION, "scons": build.SCONS_VERSION,
            "sha256": build.sha256(self.library), "native_inputs": self.inputs,
        }
        build.manifest_path(self.library).write_text(json.dumps(self.manifest))
        source_patch = patch.object(build, "native_inputs", return_value=self.inputs.copy())
        self.source_mock = source_patch.start()
        self.addCleanup(source_patch.stop)

    def test_current_native_module_is_accepted(self) -> None:
        self.assertEqual(build.verify_compiled_library(self.library, False), self.manifest)

    def test_native_edit_requires_recompile_even_at_same_commit(self) -> None:
        self.source_mock.return_value["native/src/world.cpp"] = "edited-source-sha"
        with self.assertRaisesRegex(RuntimeError, "native_inputs"):
            build.verify_compiled_library(self.library, False)

    def test_replaced_library_requires_recompile(self) -> None:
        self.library.write_bytes(b"\x00asmwrong-module")
        with self.assertRaisesRegex(RuntimeError, "sha256"):
            build.verify_compiled_library(self.library, False)

    def test_thread_profile_cannot_reuse_compatibility_library(self) -> None:
        with self.assertRaisesRegex(RuntimeError, "profile"):
            build.verify_compiled_library(self.library, True)



class NativeInputClosureTests(unittest.TestCase):
    def test_transitive_native_headers_invalidate_the_compiled_input_identity(self) -> None:
        # Post-976 bridge code includes terramechanics and M5 headers outside
        # native/include. Editing either must invalidate export-only reuse.
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            required = set(build.SOURCES) | {
                "tools/build_web.py", "tools/web/build_profile.json",
                "third_party/web-toolchain.lock.json",
                "native/experiments/terramechanics/fleet.hpp",
                "tools/objectshard_m5/native_debris/owner_contact.hpp",
            }
            for name in required:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("original source\n")
            with patch.object(build, "ROOT", root):
                first = build.native_inputs()
                for name in ("native/experiments/terramechanics/fleet.hpp",
                             "tools/objectshard_m5/native_debris/owner_contact.hpp"):
                    self.assertIn(name, first)
                    (root / name).write_text("changed transitive source\n")
                    changed = build.native_inputs()
                    self.assertNotEqual(first[name], changed[name])
                    self.assertEqual(set(first), set(changed))
                    first = changed


class SourceCommitTests(unittest.TestCase):
    def test_wrong_explicit_commit_refuses_before_compilation_or_output(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "source.txt").write_text("source checkout\n")
            subprocess.run(["git", "-C", str(root), "add", "source.txt"], check=True)
            subprocess.run(["git", "-C", str(root), "-c", "user.name=Web fixture",
                            "-c", "user.email=web-fixture@example.invalid", "commit", "-qm", "source"], check=True)
            head = subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip()
            wrong = "a" * 40 if head != "a" * 40 else "b" * 40
            with patch.object(build, "ROOT", root), patch.object(build, "compile_extension") as compile_native:
                self.assertEqual(build.verify_source_commit(head), head)
                self.assertEqual(build.verify_source_commit(None), head)
                with patch.object(sys, "argv", ["build_web.py", "--cpp", str(root),
                                               "--source-commit", wrong]):
                    with self.assertRaisesRegex(RuntimeError, "does not match Git HEAD"):
                        build.main()
                compile_native.assert_not_called()
                self.assertFalse((root / "build").exists())

    def test_history_free_archive_requires_and_preserves_explicit_identity(self) -> None:
        with tempfile.TemporaryDirectory() as folder, patch.object(build, "ROOT", Path(folder)):
            self.assertIsNone(build.verify_source_commit("a" * 40))
            with self.assertRaisesRegex(RuntimeError, "without Git history requires"):
                build.verify_source_commit(None)


class ProjectStagingTests(unittest.TestCase):
    def test_export_excludes_editor_entrypoints_and_literal_dependents_only(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            stage = Path(folder)
            files = {
                "tests/test_architectural_generator.gd": "extends SceneTree\n",
                "tests/fixtures/editor_only.gd": 'extends "res://tests/test_architectural_generator.gd"\n',
                "tools/qualify_gentek80_workbench.gd": 'extends "res://tests/fixtures/editor_only.gd"\n',
                "tests/support/web_owner_controls.gd": "extends RefCounted\n",
                "tests/fixtures/persistent_area_native_fixture.gd": "extends RefCounted\n",
                "scripts/web_residency_probe.gd": 'extends RefCounted\nconst Fixture = preload("res://tests/fixtures/persistent_area_native_fixture.gd")\n',
                "tools/world_art_render_rig.gd": "extends Node\n",
                "scripts/batch_lab/batch_lab_panel.gd": 'extends Window\nconst Rig = preload("res://tools/world_art_render_rig.gd")\n',
            }
            for name, content in files.items():
                path = stage / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            self.assertEqual(build.web_export_exclusions(stage), [
                "tests/test_*", "tests/fixtures/editor_only.gd",
                "tools/qualify_gentek80_workbench.gd"])
            self.assertEqual({name: (stage / name).read_text() for name in files}, files,
                             "Export filtering must not remove source-stage tests")

    def test_runtime_dependency_on_an_excluded_test_refuses_export(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            stage = Path(folder)
            (stage / "tests/support").mkdir(parents=True)
            (stage / "scripts").mkdir()
            (stage / "tests/test_required.gd").write_text("extends RefCounted\n")
            support = stage / "tests/support/runtime.gd"
            support.write_text('extends "res://tests/test_required.gd"\n')
            (stage / "scripts/runtime.gd").write_text('extends "res://tests/support/runtime.gd"\n')
            with self.assertRaisesRegex(RuntimeError, "Browser runtime depends.*scripts/runtime.gd"):
                build.web_export_exclusions(stage)

    def test_isolated_goblin_shell_precedes_engine_and_preserves_normal_entry(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            original = '<script>const GODOT_CONFIG = {};\nconst engine = new Engine(GODOT_CONFIG);</script>'
            (root / "index.html").write_text(original)
            (root / "index.wasm").write_bytes(b"\x00asmpinned-engine")
            (root / "index.side.wasm").write_bytes(b"\x00asmpinned-engine-side")
            native = root / "native.wasm"
            native.write_bytes(b"\x00asmpinned-native")
            identity = {"source_commit":"a"*40,"source_tree":"b"*40,"has_local_changes":True,
                        "profile":"threaded","rapier_sha256":"c"*64,"application_inputs_sha256":"d"*64}
            build.write_goblin_entry(root, identity, native)
            html = (root / "goblin.html").read_text()
            self.assertEqual((root / "index.html").read_text(), original)
            self.assertLess(html.index("GODOT_CONFIG.persistentPaths = []"), html.index("new Engine("))
            self.assertIn("GODOT_CONFIG.persistentDrops = false", html)
            self.assertIn("GODOT_CONFIG.args = ['--', '--web-goblin']", html)
            self.assertIn("writable:false, configurable:false", html)
            self.assertIn('"platform":"web-threaded"', html)
            self.assertIn('"source_dirty":true', html)
            self.assertIn(build.sha256(native), html)
            self.assertNotIn('replay_identity', html)

    def test_changed_official_shell_refuses_unproven_goblin_isolation(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "index.html").write_text("<script>unexpectedEngineStart()</script>")
            with self.assertRaisesRegex(RuntimeError, "isolated Goblin startup"):
                build.write_goblin_entry(root, {}, root / "unused.wasm")


    def test_cellular_evaluator_cannot_publish_a_goblin_entry(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            original = '<script>const GODOT_CONFIG = {};\nconst engine = new Engine(GODOT_CONFIG);</script>'
            (root / "index.html").write_text(original)
            with self.assertRaisesRegex(RuntimeError, "declared Rapier Web runtime"):
                build.write_goblin_entry(root, {"rapier_sha256": None}, root / "unused.wasm")
            self.assertFalse((root / "goblin.html").exists())
            self.assertEqual((root / "index.html").read_text(), original)


    def test_web_compiles_same_native_translation_units_as_desktop(self) -> None:
        desktop = (SOURCE_ROOT / "tools/build_native_extension.sh").read_text()
        files = re.findall(r'"\$project_root/([^"\n]+\.cpp)"', desktop)
        self.assertTrue(files, "Desktop native source inventory was not found")
        self.assertCountEqual(build.SOURCES, files)

    def test_application_identity_includes_new_scripts_but_not_generated_uids(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            stage = Path(folder)
            (stage / "new_browser_helper.gd").write_text("extends Node\n")
            first = build.staged_application_inputs(stage)
            self.assertIn("new_browser_helper.gd", first)
            (stage / "new_browser_helper.gd.uid").write_text("uid://generated\n")
            self.assertEqual(first, build.staged_application_inputs(stage))
            (stage / "new_browser_helper.gd").write_text("extends RefCounted\n")
            self.assertNotEqual(first, build.staged_application_inputs(stage))

    def test_authored_texture_import_parameters_and_tracked_uid_are_inputs(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q", str(root)], check=True)
            (root / "godot").mkdir()
            (root / "godot/authored.gd.uid").write_text("uid://authored")
            subprocess.run(["git", "-C", str(root), "add", "godot/authored.gd.uid"], check=True)
            stage = root / "stage"
            stage.mkdir()
            (stage / "authored.gd.uid").write_text("uid://authored")
            (stage / "generated.gd.uid").write_text("uid://generated")
            (stage / "texture.png.import").write_text("[params]\nmipmaps/generate=false\n")
            with patch.object(build, "ROOT", root):
                first = build.staged_application_inputs(stage)
                self.assertIn("authored.gd.uid", first)
                self.assertNotIn("generated.gd.uid", first)
                self.assertIn("texture.png.import", first)
                (stage / "texture.png.import").write_text("[params]\nmipmaps/generate=true\n")
                self.assertNotEqual(first, build.staged_application_inputs(stage))

    def test_modern_launcher_and_worldgen_are_packaged_without_desktop_mutation(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            project = root / "godot"
            (project / "addons/cybersand_native/bin").mkdir(parents=True)
            (project / "addons/godot-rapier2d").mkdir(parents=True)
            examples = root / "examples/worldgen"
            examples.mkdir(parents=True)
            (examples / "example.json").write_text('{"seed":42}')
            original = ('[application]\nrun/main_scene="res://feature_launcher.tscn"\n'
                        '[autoload]\nFeatureNavigation="*res://scripts/feature_navigation.gd"\n'
                        '[cybersand]\nnative_worker_threads=0\n'
                        '[physics]\n2d/physics_engine="Rapier2D"\n')
            (project / "project.godot").write_text(original)
            library = root / "lib-test.wasm"
            library.write_bytes(b"\x00asm")
            with patch.object(build, "ROOT", root):
                for threaded in (False, True):
                    staged = build.stage_project(library, None, True, threaded)
                    text = (staged / "project.godot").read_text()
                    self.assertIn('run/main_scene="res://feature_launcher.tscn"', text)
                    self.assertIn('FeatureNavigation="*res://scripts/feature_navigation.gd"', text)
                    self.assertIn("web_demo=false\nweb_renaissance=true", text)
                    self.assertIn(f"native_worker_threads={0 if threaded else 1}", text)
                    self.assertIn('2d/physics_engine="GodotPhysics2D"', text)
                    self.assertFalse((staged / "addons/godot-rapier2d").exists())
                    self.assertEqual((staged / "authoring/worldgen/example.json").read_text(), '{"seed":42}')
            self.assertEqual((project / "project.godot").read_text(), original)

    def test_godot_zero_exit_with_script_errors_is_not_a_valid_export(self) -> None:
        completed = subprocess.CompletedProcess([], 0, "SCRIPT ERROR: Parse failed\n")
        with patch.object(build, "resolve_command", side_effect=lambda args: args), \
             patch.object(build.subprocess, "run", return_value=completed), redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(RuntimeError, "not a valid export"):
                build.run(["godot", "--headless", "--export-release", "Web Demo"])


if __name__ == "__main__":
    unittest.main()
