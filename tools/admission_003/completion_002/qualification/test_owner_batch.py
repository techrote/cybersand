#!/usr/bin/env python3
"""Command/profile/custody controls; no Windows or physical acceptance credit."""
import json
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch
import zipfile

import isolated_cli
import owner_batch


class OwnerBatchControls(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def test_original_population_is_complete_and_timeouts_are_not_overridden(self):
        rows = owner_batch.commands("a" * 40, self.root / "inputs", self.root / "output",
                                    self.root / "extract", "Original-CyberSand.zip")
        self.assertEqual(len(rows), 21)
        self.assertEqual(len({row["label"] for row in rows}), 21)
        self.assertTrue(all(row["script"] in isolated_cli.ALLOWLIST for row in rows))
        for row in rows:
            self.assertNotIn("--smoke-only", row["arguments"])
            self.assertNotIn("--execution-seconds", row["arguments"])
            self.assertNotIn("--wall-budget", row["arguments"])
        cold = [row for row in rows if row["label"].startswith("portable-cold-")]
        self.assertEqual(len(cold), 3)
        self.assertEqual(len({row["arguments"][-1] for row in cold}), 3)
        mature = [row for row in rows if row["script"].endswith("run_foundation_regressions.py")]
        self.assertEqual([row["arguments"][3] for row in mature], ["both", "megaflora"])
        self.assertTrue(all(str(self.root / "inputs/Original-CyberSand.zip") in row["arguments"] for row in cold))
        domain = [row for row in rows if row["label"] == "material-domain-render-controls"]
        self.assertEqual(len(domain), 1)
        self.assertEqual(domain[0]["script"], "tools/admission_003/completion_002/qualification/run_candidate_controls.py")
        self.assertEqual(domain[0]["arguments"][:6], ["--platform", "windows", "--group", "render-controls",
            "--material-domain", "default"])
        region = [row for row in rows if row["label"] == "static-region-render-controls"]
        self.assertEqual(len(region), 1)
        self.assertEqual(region[0]["arguments"][:8], ["--platform", "windows", "--group", "region-render-controls",
            "--material-domain", "default", "--static-region-cache", "on"])
        region_abba = next(row for row in rows if row["label"] == "static-region-abba")
        self.assertEqual(region_abba["script"], "tools/admission_003/completion_002/presentation/run_domain_abba.py")
        self.assertEqual(region_abba["arguments"][:2], ["--mode", "region"])
        complete_main = next(row for row in rows if row["label"] == "main-complete-shader-off")
        self.assertEqual(complete_main["script"], "tools/admission_003/completion_002/qualification/run_candidate_controls.py")
        self.assertEqual(complete_main["arguments"][:8], ["--platform", "windows", "--group", "main",
            "--material-domain", "off", "--static-region-cache", "off"])
        import run_candidate_controls as controls
        cases = controls.select_cases("main", "windows", controls.runner.discover_cases())
        self.assertEqual(len(cases), 1)
        self.assertEqual(cases[0].name, "test_cumulative_mechanical_workbench")
        self.assertEqual(cases[0].timeout, 600)
        self.assertTrue(cases[0].requires_display)

    def test_evaluator_name_cannot_escape(self):
        for name in ("../archive.zip", "x/archive.zip", "x\\archive.zip"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                owner_batch.commands("a" * 40, self.root, self.root, self.root, name)

    def test_owner_domain_command_resolves_complete_registered_graphical_population(self):
        import run_candidate_controls as controls
        names = {"test_palette_material_domain_render", "test_palette_side_alpha_transport_render"}
        names.update(f"test_palette_material_domain_masks_batch{batch}_render" for batch in range(1, 6))
        cases = controls.select_cases("render-controls", "windows", controls.runner.discover_cases())
        self.assertEqual({case.name for case in cases}, names)
        self.assertEqual(len(cases), 7)
        self.assertTrue(all(case.requires_display and case.timeout == 1200 for case in cases))
        self.assertNotIn("test_palette_material_domain_masks_render", {case.name for case in cases})

    def test_input_hash_change_refused(self):
        path = self.root / "input.txt"
        path.write_text("original")
        files = {"input.txt": {"sha256": owner_batch.digest(path), "bytes": path.stat().st_size}}
        owner_batch.verify_input_files(self.root, files)
        path.write_text("modified")
        with self.assertRaisesRegex(ValueError, "Input differs"):
            owner_batch.verify_input_files(self.root, files)

    def test_return_manifest_retains_only_explicit_framebuffer_locations(self):
        allowed = [directory + "/actual-frame.png" for directory in owner_batch.PNG_EVIDENCE_DIRECTORIES]
        allowed += list(owner_batch.PNG_EVIDENCE_FILES)
        forbidden = ["profiles/child/TEMP/private.png", "standalone/icon.png", "archive/icon.png",
            "owner-main1080/main1080/not-the-authored-witness.png",
            "mature-repeat/test_megaflora_performance_app-artifacts/userdata/a.png",
            "independent-evaluator/execution/cumulative-workbench-user/secret.json",
            "independent-evaluator/fresh physics ZIP with spaces/runtime-manifest.json",
            "independent-evaluator/fresh physics ZIP with spaces/godot/data/catalogue.json",
            "material-domain-render-controls-children/profiles/child-00001/APPDATA/private.json"]
        for name in [*allowed, *forbidden, "batch-results.json", "supervisor.log", "runtime.dll", "RETURN-MANIFEST.json"]:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(name.encode())
        retained = owner_batch.return_manifest(self.root)
        self.assertEqual(set(retained), set(allowed) | {"batch-results.json", "supervisor.log"})
        for name in allowed:
            self.assertEqual(retained[name], {"sha256": hashlib.sha256(name.encode()).hexdigest(), "bytes": len(name)})

    @unittest.skipIf(os.name == "nt", "Symlink privilege is not assumed for owner Windows")
    def test_return_manifest_does_not_follow_external_framebuffer_link(self):
        outside = self.root / "outside.png"
        outside.write_bytes(b"private unrelated data")
        output = self.root / "output"
        frame = output / "owner-main1080/main1080/owner-main1080-after-timing.png"
        frame.parent.mkdir(parents=True)
        frame.symlink_to(outside)
        self.assertEqual(owner_batch.return_manifest(output), {})

    def test_ignored_godot_code_cannot_contaminate_sealed_owner_source(self):
        # Use real Git ignored-file semantics, not a mocked clean-diff result.
        sys.path.insert(0, str(owner_batch.BASE / "tools/ci"))
        repo = self.root / "repo"
        repo.mkdir()
        (repo / "godot/tests").mkdir(parents=True)
        (repo / "godot/tests/tracked.gd").write_text("extends SceneTree\n")
        (repo / ".gitignore").write_text("godot/tests/injected.gd\n")
        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *args], stderr=subprocess.DEVNULL, text=True).strip()
        git("init")
        git("add", ".")
        git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "commit", "-m", "fixture")
        source, tree = git("rev-parse", "HEAD"), git("rev-parse", "HEAD^{tree}")
        owner_batch.source_identity(repo, source, tree)
        (repo / "godot/tests/injected.gd").write_text("extends SceneTree\n")
        self.assertFalse(git("status", "--porcelain"))
        with self.assertRaisesRegex(ValueError, "Untracked or ignored source"):
            owner_batch.source_identity(repo, source, tree)

    def test_prepare_retains_evaluator_basename_after_engine_member_validation(self):
        """Synthetic validators isolate actual packet construction and ZIP loop."""
        repo, inputs = self.root / "repo", self.root / "inputs"
        inputs.mkdir()
        (inputs / "native-candidate").mkdir()
        (inputs / "native-candidate/native.dll").write_bytes(b"MZ synthetic")
        for relative in (owner_batch.SELF, owner_batch.ADAPTER, owner_batch.DEPENDENCY,
                "tools/admission_003/completion_002/qualification/owner_adjudication.py",
                "tools/admission_003/completion_002/qualification/owner_cache_custody.py",
                "tools/admission_003/completion_002/qualification/run_candidate_controls.py",
                "tools/admission_003/completion_002/qualification/static_region_readback.py",
                "tools/admission_003/completion_002/qualification/run_owner_main1080.py",
                "tools/admission_003/completion_002/qualification/owner_main_1080.gd",
                "tools/admission_003/completion_002/presentation/run_domain_abba.py",
                "tools/admission_003/completion_002/presentation/region_abba.gd",
                "tools/admission_003/completion_002/presentation/readback_region.py",
                "tools/admission_003/completion_002/presentation/readback.py"):
            target = repo / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("synthetic support")
        evaluator_name = "Original-CyberSand-Source.zip"
        (inputs / evaluator_name).write_bytes(b"synthetic evaluator; validated by explicit test stub")
        (inputs / "delivery-receipt.json").write_text(json.dumps({"zip": evaluator_name}))
        gui, console = "Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe"
        with zipfile.ZipFile(inputs / "godot-windows.zip", "w") as bundle:
            bundle.writestr(gui, b"synthetic GUI")
            bundle.writestr(console, b"synthetic console")
        manifest = {"engine": {"runtime_sha256": hashlib.sha256(b"synthetic GUI").hexdigest(),
            "console_sha256": hashlib.sha256(b"synthetic console").hexdigest()},
            "runtime": {"native": {"runtime_sha256": "c" * 64}, "rapier": {"runtime_sha256": "d" * 64}}}
        stubs = {
            "native_candidate_identity": SimpleNamespace(verify=lambda *_: {"source_commit": "a" * 40,
                "source_tree": "b" * 40, "sha256": "c" * 64}),
            "run_windows_godot_regressions": SimpleNamespace(verify_retained_runtime=lambda *_, **__: None,
                GODOT_VERSION="synthetic-only", GODOT_SHA512=hashlib.sha512((inputs / "godot-windows.zip").read_bytes()).hexdigest()),
            "foundation_portable_readback": SimpleNamespace(GUI=gui, CONSOLE=console, verify_source_manifest=lambda *_: None),
            "review_evaluator": SimpleNamespace(validate_archive=lambda *_: manifest)}
        args = SimpleNamespace(repo=repo, inputs=inputs, output=self.root / "packet",
                               expected_source="a" * 40, expected_tree="b" * 40)
        with patch.object(owner_batch, "source_identity"), patch.dict(sys.modules, stubs):
            owner_batch.prepare(args)
        packet = json.loads((args.output / "owner-packet.json").read_text())
        self.assertEqual(packet["required_physical_configuration"], owner_batch.owner_adjudication.OWNER_CONFIGURATION)
        self.assertEqual(packet["evaluator_name"], evaluator_name)
        self.assertIn(evaluator_name, packet["inputs"])
        commands = owner_batch.commands(packet["source"], inputs, self.root / "output", self.root / "extract", packet["evaluator_name"])
        self.assertIn(str(inputs / evaluator_name), commands[0]["arguments"])
        self.assertNotIn(str(inputs / console), commands[0]["arguments"])

    def test_actual_children_get_seven_unique_empty_roots(self):
        adapter = isolated_cli.IsolatedChildren(self.root, subprocess.Popen)
        before = {key: os.environ.get(key) for key in isolated_cli.PROFILE_KEYS}
        outputs = []
        for _ in range(3):
            command = [sys.executable, "-c",
                "import json,os,pathlib; k=" + repr(isolated_cli.PROFILE_KEYS) + "; "
                "print(json.dumps({n:{'path':os.environ[n],'empty':not any(pathlib.Path(os.environ[n]).iterdir())} for n in k}))"]
            child = adapter(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            stdout, stderr = child.communicate(timeout=10)
            self.assertEqual(child.returncode, 0, stderr)
            outputs.append(json.loads(stdout))
        paths = [row[key]["path"] for row in outputs for key in isolated_cli.PROFILE_KEYS]
        self.assertEqual(len(paths), 21)
        self.assertEqual(len(set(paths)), 21)
        self.assertTrue(all(row[key]["empty"] for row in outputs for key in isolated_cli.PROFILE_KEYS))
        self.assertEqual(before, {key: os.environ.get(key) for key in isolated_cli.PROFILE_KEYS})

    def test_child_handle_survives_receipt_write_failure(self):
        adapter = isolated_cli.IsolatedChildren(self.root, subprocess.Popen)
        with patch.object(adapter, "save", side_effect=OSError("synthetic full disk")):
            child = adapter([sys.executable, "-c", "print('retired')"], stdout=subprocess.PIPE, text=True)
        stdout, _ = child.communicate(timeout=10)
        self.assertEqual(stdout.strip(), "retired")
        self.assertEqual(child.returncode, 0)
        self.assertEqual(len(adapter.errors), 1)

    def test_profile_reuse_is_refused(self):
        isolated_cli.fresh_environment(self.root, "child")
        with self.assertRaises(FileExistsError):
            isolated_cli.fresh_environment(self.root, "child")

    def test_profile_escape_is_refused(self):
        with self.assertRaises(ValueError):
            isolated_cli.fresh_environment(self.root, "../escape")

    def test_caller_scope_is_preserved_except_profile_roots(self):
        environment = isolated_cli.fresh_environment(self.root, "child", {"ORIGINAL_CASE": "unchanged", "TEMP": "old"})
        self.assertEqual(environment["ORIGINAL_CASE"], "unchanged")
        self.assertNotEqual(environment["TEMP"], "old")


if __name__ == "__main__":
    unittest.main()
