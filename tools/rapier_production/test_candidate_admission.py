#!/usr/bin/env python3
"""Identity/refusal tests; synthetic build records do not qualify physics."""
import copy
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import types
import unittest

import run_candidate_adversarial as candidate


class AdmissionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.root = self.base / "target"
        self.root.mkdir()
        self.build = self.base / "build"
        self.build.mkdir()
        self.engine = self.base / "engine"
        self.engine.write_bytes(b"synthetic test engine")
        self.platform = "windows" if os.name == "nt" else "linux"
        self.name = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if os.name == "nt" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
        self.rapier = "addons/godot-rapier2d/bin/" + self.name
        self.native = "addons/cybersand_native/bin/fixture.native"
        self.runtime_bytes = {self.rapier: b"selected-rapier" * 200, self.native: b"selected-native" * 200}
        self.lock = {"patch": "third_party/patches/join.patch", "patched_join_source_sha256": "1" * 64, "upstream_cargo_lock_sha256": "2" * 64}
        self.boundary_names = ["addon-query.patch", "core-ccd.patch"]
        files = {candidate.LOCK: json.dumps(self.lock), self.lock["patch"]: "join correction",
                 candidate.APPARATUS + "/build.py": "# build source\n",
                 candidate.APPARATUS + "/patch-applicability.json": json.dumps({"patches": self.boundary_names}),
                 candidate.APPARATUS + "/core_boundary_probe.rs": "// exact core witness\n"}
        names = self.boundary_names + ["addon-0.35.2-shape-replacement-ownership.patch", "addon-0.35.2-retired-object-shape-owners.patch"]
        for name in names:
            files[candidate.APPARATUS + "/patches/" + name] = name + "\n"
        for relative, data in self.runtime_bytes.items():
            files["godot/" + relative] = "version https://git-lfs.github.com/spec/v1\noid sha256:" + candidate.sha(data) + "\nsize " + str(len(data)) + "\n"
        for relative, data in files.items():
            p = self.root / relative
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(data)
        self.git("init", "-q")
        self.git("config", "user.email", "qualification@example.invalid")
        self.git("config", "user.name", "Qualification fixture")
        self.git("config", "core.autocrlf", "false")
        self.git("add", ".")
        self.git("commit", "-qm", "synthetic fixture")
        self.source = self.git("rev-parse", "HEAD")
        for relative, data in self.runtime_bytes.items():
            (self.root / "godot" / relative).write_bytes(data)
        (self.build / self.name).write_bytes(b"candidate-backend" * 200)
        (self.build / "Cargo.lock").write_text("synthetic resolved lock\n")
        self.manifest = {"schema_version": 1, "source_sha": self.source, "variant": "boundary-repair", "platform": self.platform,
                         "join_regression_exit": 0, "core_probe_exit": 0,
                         "boundary_patches_applied": True, "addon_patch_applied": True, "retirement_patch_applied": True,
                         "rustc": "rustc fixture\nrelease: 1.98.0\n", "godot_version": "4.7.stable.official.5b4e0cb0f",
                         "godot_sha256": candidate.digest(self.engine), "build_inputs": self.lock,
                         "build_lock_sha256": candidate.digest(self.root / candidate.LOCK),
                         "join_source_sha256": self.lock["patched_join_source_sha256"],
                         "upstream_cargo_lock_sha256": self.lock["upstream_cargo_lock_sha256"],
                         "core_probe_sha256": candidate.digest(self.root / candidate.APPARATUS / "core_boundary_probe.rs"),
                         "resolved_cargo_lock_sha256": candidate.digest(self.build / "Cargo.lock")}
        self.manifest["boundary_patch_sha256"] = {n: candidate.digest(self.root / candidate.APPARATUS / "patches" / n) for n in self.boundary_names}
        self.manifest["addon_patch_sha256"] = candidate.digest(self.root / candidate.APPARATUS / "patches/addon-0.35.2-shape-replacement-ownership.patch")
        self.manifest["retirement_patch_sha256"] = candidate.digest(self.root / candidate.APPARATUS / "patches/addon-0.35.2-retired-object-shape-owners.patch")
        self.manifest["artifacts"] = {p.name: candidate.digest(p) for p in self.build.iterdir()}
        self.manifest_path = self.build / "rapier-build.json"
        self.write_manifest()

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True).strip()

    def write_manifest(self):
        self.manifest_path.write_text(json.dumps(self.manifest))

    def verify(self):
        return candidate.verify_build(self.root, self.manifest_path, self.source, self.engine)

    def test_exact_source_and_artifacts_admit_with_separate_candidate_identity(self):
        result = self.verify()
        self.assertEqual(result["candidate_source"], self.source)
        self.assertEqual(result["backend_build_source"], self.source)
        self.assertEqual(result["runtime_sha256"], candidate.digest(self.build / self.name))
        self.assertFalse(result["accepted_runtime_publication"])

    def test_library_tamper_refused(self):
        with (self.build / self.name).open("ab") as stream:
            stream.write(b"unexpected")
        with self.assertRaisesRegex(ValueError, "Build artifact mismatch"):
            self.verify()

    def test_declared_backend_tree_must_match_exact_source(self):
        self.manifest["source_tree"] = "0" * 40
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "Backend build tree mismatch"):
            self.verify()
        self.manifest["source_tree"] = self.git("rev-parse", "HEAD^{tree}")
        self.write_manifest()
        self.assertEqual(self.verify()["backend_build_tree"], self.manifest["source_tree"])

    def test_uncommitted_backend_input_refused(self):
        (self.root / candidate.APPARATUS / "build.py").write_text("changed builder\n")
        with self.assertRaisesRegex(ValueError, "Uncommitted backend"):
            self.verify()

    def test_committed_input_drift_refused(self):
        path = candidate.APPARATUS + "/build.py"
        (self.root / path).write_text("different builder\n")
        self.git("add", path)
        self.git("commit", "-qm", "different build input")
        with self.assertRaisesRegex(ValueError, "differs from candidate source"):
            self.verify()

    def test_wrong_engine_and_failed_join_refused(self):
        self.engine.write_bytes(b"different engine")
        with self.assertRaisesRegex(ValueError, "Engine differs"):
            self.verify()
        self.engine.write_bytes(b"synthetic test engine")
        self.manifest["join_regression_exit"] = 1
        self.write_manifest()
        with self.assertRaisesRegex(ValueError, "Cooperative join"):
            self.verify()

    def test_manifest_duplicates_and_path_escape_refused(self):
        self.manifest_path.write_text('{"schema_version":1,"schema_version":1}')
        with self.assertRaisesRegex(ValueError, "Duplicate JSON"):
            self.verify()
        for path in ("../outside", "/outside", "folder/../outside", "folder\\outside", "./outside"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                candidate.safe_relative(path)

    def test_staging_breaks_hardlink_preserves_original_and_rechecks_native(self):
        admission = self.verify()
        original_rapier = (self.root / "godot" / self.rapier).read_bytes()
        def verify(root, project, commit):
            return {r: candidate.committed_runtime(root, project, commit, r) for r in self.runtime_bytes}
        def stage(root, output):
            project = output / "project"
            for relative in self.runtime_bytes:
                path = project / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                os.link(root / "godot" / relative, path)
            return project
        def write(path, value):
            Path(path).write_text(json.dumps(value))
        lab = types.SimpleNamespace(verify_lfs=verify, stage=stage, write_json=write, runtime_paths=lambda: list(self.runtime_bytes))
        candidate.install_hooks(lab, self.root.resolve(), admission)
        lab.verify_lfs(self.root, self.root / "godot", self.source)
        out = self.base / "output"
        out.mkdir()
        project = lab.stage(self.root, out)
        self.assertEqual((self.root / "godot" / self.rapier).read_bytes(), original_rapier)
        self.assertFalse(os.path.samefile(self.root / "godot" / self.rapier, project / self.rapier))
        verified = lab.verify_lfs(self.root, project, self.source)
        self.assertTrue(verified[self.rapier]["candidate_override"])
        # Replace rather than modify the still-shared native test file.
        (project / self.native).unlink()
        (project / self.native).write_bytes(b"wrong-native")
        with self.assertRaisesRegex(ValueError, "Unchanged runtime differs"):
            lab.verify_lfs(self.root, project, self.source)
        with self.assertRaisesRegex(ValueError, "Unregistered disposable"):
            lab.verify_lfs(self.root, self.base / "unregistered", self.source)

    def native_overlay_fixture(self):
        backend = self.verify()
        library = self.build / "candidate-native"
        library.write_bytes(b"source-built-native" * 200)
        native = {"candidate_source": self.source, "candidate_tree": backend["candidate_tree"],
                  "runtime_path": self.native, "runtime_sha256": candidate.digest(library),
                  "runtime_size": library.stat().st_size, "library": str(library),
                  "manifest_sha256": "3" * 64, "manifest": {"source_commit": self.source},
                  "accepted_runtime_publication": False}
        def verify(root, project, commit):
            return {r: candidate.committed_runtime(root, project, commit, r) for r in self.runtime_bytes}
        def stage(root, output):
            project = output / "project"
            for relative in self.runtime_bytes:
                path = project / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                os.link(root / "godot" / relative, path)
            return project
        def write(path, value):
            Path(path).write_text(json.dumps(value))
        return backend, native, types.SimpleNamespace(verify_lfs=verify, stage=stage,
                    write_json=write, runtime_paths=lambda: list(self.runtime_bytes))

    def test_dual_overlay_preserves_references_and_rechecks_native_candidate(self):
        backend, native, lab = self.native_overlay_fixture()
        candidate.install_hooks(lab, self.root.resolve(), backend, native)
        out = self.base / "cumulative"
        out.mkdir()
        project = lab.stage(self.root, out)
        verified = lab.verify_lfs(self.root, project, self.source)
        for relative, original in self.runtime_bytes.items():
            self.assertEqual((self.root / "godot" / relative).read_bytes(), original)
            self.assertFalse(os.path.samefile(self.root / "godot" / relative, project / relative))
            self.assertTrue(verified[relative]["candidate_override"])
        receipt = json.loads((out / "runtime-admission.json").read_text())
        self.assertEqual(receipt["retained_runtime_references"][self.native]["sha256"], candidate.sha(self.runtime_bytes[self.native]))
        self.assertEqual(verified[self.native]["native_build_source"], self.source)
        lab.write_json(out / "identity.json", {"schema": "cybersand.rapier-adversarial.identity.v1"})
        identity = json.loads((out / "identity.json").read_text())
        self.assertEqual(identity["candidate_native_runtime_admission"]["manifest_sha256"], native["manifest_sha256"])
        self.assertNotIn("library", identity["candidate_native_runtime_admission"])
        (project / self.native).write_bytes(b"lost native candidate")
        with self.assertRaisesRegex(ValueError, "Candidate runtime changed"):
            lab.verify_lfs(self.root, project, self.source)

    def test_dual_overlay_still_refuses_corrupted_retained_reference(self):
        backend, native, lab = self.native_overlay_fixture()
        candidate.install_hooks(lab, self.root.resolve(), backend, native)
        (self.root / "godot" / self.native).write_bytes(b"corrupt selected runtime")
        out = self.base / "refusal"
        out.mkdir()
        with self.assertRaisesRegex(ValueError, "Unchanged runtime differs"):
            lab.stage(self.root, out)
        self.assertFalse((out / "project").exists())

    def test_dual_overlay_refuses_mixed_checkout_and_duplicate_runtime(self):
        backend, native, lab = self.native_overlay_fixture()
        for key in ("candidate_source", "candidate_tree"):
            changed = dict(native, **{key: "0" * 40})
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "different candidate sources"):
                candidate.install_hooks(lab, self.root.resolve(), backend, changed)
        with self.assertRaisesRegex(ValueError, "Duplicate candidate runtime"):
            candidate.install_hooks(lab, self.root.resolve(), backend, dict(native, runtime_path=self.rapier))


if __name__ == "__main__":
    unittest.main()
