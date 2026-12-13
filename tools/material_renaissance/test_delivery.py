#!/usr/bin/env python3
"""Adversarial evidence guards; synthetic records are never runtime evidence."""
from __future__ import annotations
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import qualification as q
import package as evaluator


class DeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.candidate = {"platform": "windows", "source_commit": "a" * 40,
                          "source_tree": "b" * 40, "native_sha256": "c" * 64}
        frames = []
        (self.root / "frames").mkdir()
        for name in q.SCENES:
            path = self.root / "frames" / (name + ".png")
            path.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 640, 400))
            frames.append({"name": name, "file": path.name, "sha256": q.custody.sha(path), "width": 640, "height": 400})
        self.completion = {"checks": 12, "failures": 0, "display": "windows", "native_backend": True, "frames": frames}
        self.ramcache_completion = {"checks": 387, "failures": 0, "native_backend": True,
                                   "native_sha256": self.candidate["native_sha256"]}
        rows = []
        for name in ("import", "material_renaissance_ramcache_test", "material_renaissance_test"):
            log = self.root / (name + ".log")
            value = self.ramcache_completion if name == "material_renaissance_ramcache_test" else self.completion
            marker = q.RAMCACHE_MARKER if name == "material_renaissance_ramcache_test" else q.MARKER
            log.write_text("synthetic import\n" if name == "import" else marker + " " + json.dumps(value) + "\n")
            receipt = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log)}
            if name != "import":
                receipt["completion"] = value
            q.custody.write(self.root / (name + ".receipt.json"), receipt)
            rows.append({"name": name, **receipt})
        self.report = {"schema": q.SCHEMA, "status": "passed", "graphical": True,
            **self.candidate, "candidate_sha256": hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest(),
            "godot_version": q.custody.VERSION, "godot_sha256": "d" * 64, "cases": rows}
        self.save_report()

    def tearDown(self):
        self.tmp.cleanup()

    def save_report(self):
        self.report["files_sha256"] = q.inventory(self.root)
        q.custody.write(self.root / "execution.json", self.report)

    def test_complete_synthetic_record_is_structurally_valid(self):
        self.assertEqual(q.verify_execution(self.root, self.candidate, True, "d" * 64)["status"], "passed")

    def test_stale_source_is_refused(self):
        self.candidate["source_commit"] = "f" * 40
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_changed_frame_is_refused(self):
        (self.root / "frames" / (q.SCENES[0] + ".png")).write_bytes(b"changed")
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_headless_cannot_count_as_graphical(self):
        value = copy.deepcopy(self.completion); value["display"] = "headless"
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_fallback_cannot_count_as_native(self):
        value = copy.deepcopy(self.completion); value["native_backend"] = False
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, False)

    def test_missing_duplicate_or_renamed_scene_refused(self):
        for frames in (self.completion["frames"][:-1], [self.completion["frames"][0]] * 4):
            value = copy.deepcopy(self.completion); value["frames"] = frames
            with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_unsafe_frame_path_refused(self):
        value = copy.deepcopy(self.completion); value["frames"][0]["file"] = "../frame.png"
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_false_dimensions_refused(self):
        value = copy.deepcopy(self.completion); value["frames"][0]["width"] = 1920
        with self.assertRaises(ValueError): q.verify_completion(self.root, value, True)

    def test_incomplete_process_set_refused(self):
        self.report["cases"] = self.report["cases"][:1]; self.save_report()
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_ramcache_process_is_required_with_complete_showcase_evidence(self):
        self.report["cases"] = [row for row in self.report["cases"] if row["name"] != "material_renaissance_ramcache_test"]
        self.save_report()
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_ramcache_fallback_and_other_runtime_are_refused(self):
        name = "material_renaissance_ramcache_test"
        for changed in ({"native_backend": False}, {"native_sha256": "f" * 64}):
            value = self.ramcache_completion | changed
            log = self.root / (name + ".log")
            log.write_text(q.RAMCACHE_MARKER + " " + json.dumps(value) + "\n")
            receipt = {"status": "passed", "exit_code": 0, "log_sha256": q.custody.sha(log), "completion": value}
            q.custody.write(self.root / (name + ".receipt.json"), receipt)
            self.report["cases"][1] = {"name": name, **receipt}
            self.save_report()
            with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_receipt_disagreement_refused_even_with_new_inventory(self):
        p = self.root / "import.receipt.json"
        receipt = json.loads(p.read_text()); receipt["exit_code"] = 1
        q.custody.write(p, receipt); self.save_report()
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True)

    def test_engine_digest_is_bound(self):
        with self.assertRaises(ValueError): q.verify_execution(self.root, self.candidate, True, "e" * 64)

    def test_unsafe_inventory_refused(self):
        with self.assertRaises(ValueError): q.verify_inventory(self.root, {"../outside": "0" * 64})


class PresentationDeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name); (self.root / "frames").mkdir()
        self.candidate = dict(platform="windows", source_commit="a" * 40, source_tree="b" * 40, native_sha256="c" * 64)
        self.atlas = self.root / "frames" / q.PRESENTATION_ATLAS
        self.atlas.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 576, 336))
        self.log = self.root / "material-presentation.log"
        self.positive = "MATERIAL_PRESENTATION_RENDER: actual pixels passed (synthetic receipt only, all 161 ID slots, bounds)\n"
        self.log.write_text(self.positive)
        self.report = dict(schema="cybersand.material-renaissance.presentation", status="passed", graphical=True,
            godot_version=q.custody.VERSION, godot_sha256="d" * 64, **self.candidate,
            candidate_sha256=hashlib.sha256(q.custody.canonical(self.candidate)).hexdigest())
        self.save()

    def save(self):
        process = dict(status="passed", exit_code=0, log_sha256=q.custody.sha(self.log))
        q.custody.write(self.root / "material-presentation.receipt.json", process)
        self.report.update(process=process, atlas=dict(file="frames/"+q.PRESENTATION_ATLAS,
            sha256=q.custody.sha(self.atlas), width=576, height=336),
            files_sha256=q.inventory(self.root, ("presentation.json",)))
        q.custody.write(self.root / "presentation.json", self.report)

    def test_complete_source_and_engine_bound_presentation_record(self):
        self.assertEqual(q.verify_presentation(self.root, self.candidate, "d" * 64)["status"], "passed")

    def test_zero_exit_headless_skip_duplicate_or_shader_error_is_not_pixels(self):
        for text in ("MATERIAL_PRESENTATION_RENDER: headless skip\n", self.positive * 2,
                     self.positive + "SHADER ERROR: invalid output\n"):
            self.log.write_text(text); self.save()
            with self.subTest(text=text), self.assertRaises(ValueError): q.verify_presentation(self.root, self.candidate)

    def test_old_132_slot_atlas_is_refused_even_with_matching_rehashed_inventory(self):
        self.atlas.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 576, 264))
        self.save()
        with self.assertRaises(ValueError): q.verify_presentation(self.root, self.candidate)

    def test_different_source_engine_or_headless_report_refuses(self):
        with self.assertRaises(ValueError): q.verify_presentation(self.root, self.candidate | {"source_commit": "f" * 40})
        with self.assertRaises(ValueError): q.verify_presentation(self.root, self.candidate, "e" * 64)
        self.report["graphical"] = False; self.save()
        with self.assertRaises(ValueError): q.verify_presentation(self.root, self.candidate)


class NamedProfileDeliveryGuards(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name); (self.root / "profiles").mkdir()
        self.candidate = dict(source_commit="a" * 40, source_tree="b" * 40, native_sha256="c" * 64)
        for value, name in zip(evaluator.PROFILE_VISCOSITIES, evaluator.PROFILE_NAMES):
            profile = dict(schema_version=1, profile_id=name[:-5], reactions=[],
                           materials=[dict(material_id=identity, viscosity=value) for identity in evaluator.PROFILE_MATERIALS])
            envelope = dict(payload=dict(schema_id="cybersand.material-audition.profile", schema_version=1,
                name=name, description="Synthetic envelope; not runtime evidence", profile=profile,
                source_identity="native-file-sha256:" + self.candidate["native_sha256"], native_compatibility="synthetic-compatibility"),
                sha256="d" * 64)
            q.custody.write(self.root / "profiles" / name, envelope)
        self.report = dict(self.candidate, files_sha256=q.inventory(self.root))

    def test_exact_original_profiles_and_identical_owner_copies(self):
        import shutil
        hashes = evaluator.qualified_profiles(self.root, self.report, self.candidate)
        self.assertEqual(set(hashes), set(evaluator.PROFILE_NAMES))
        owner = self.root / "owner-package"
        shutil.copytree(self.root / "profiles", owner / "Profiles")
        evaluator.verify_profile_copies(owner, hashes)
        for name in evaluator.PROFILE_NAMES:
            self.assertEqual((self.root / "profiles" / name).read_bytes(), (owner / "Profiles" / name).read_bytes())

    def test_missing_extra_uninventoried_and_changed_profiles_refuse(self):
        path = self.root / "profiles" / evaluator.PROFILE_NAMES[0]; original = path.read_bytes()
        for mutation in ("missing", "extra", "uninventoried", "changed"):
            with self.subTest(mutation=mutation):
                report = copy.deepcopy(self.report)
                if mutation == "missing": path.unlink()
                elif mutation == "extra": (self.root / "profiles/extra.json").write_text("{}")
                elif mutation == "uninventoried": del report["files_sha256"]["profiles/" + path.name]
                else: path.write_bytes(original + b" ")
                with self.assertRaises(ValueError): evaluator.qualified_profiles(self.root, report, self.candidate)
                path.write_bytes(original); (self.root / "profiles/extra.json").unlink(missing_ok=True)

    def test_different_native_runtime_source_or_property_scope_refuse(self):
        path = self.root / "profiles" / evaluator.PROFILE_NAMES[0]; original = json.loads(path.read_text())
        for mutation in ("runtime", "source", "property", "value"):
            envelope = copy.deepcopy(original); report = copy.deepcopy(self.report)
            if mutation == "runtime": envelope["payload"]["source_identity"] = "native-file-sha256:" + "e" * 64
            elif mutation == "source": report["source_commit"] = "f" * 40
            elif mutation == "property": envelope["payload"]["profile"]["materials"][0]["density"] = 7
            else: envelope["payload"]["profile"]["materials"][0]["viscosity"] = 128
            q.custody.write(path, envelope); report["files_sha256"] = q.inventory(self.root)
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                evaluator.qualified_profiles(self.root, report, self.candidate)

    def test_owner_copy_missing_extra_or_tampered_refuses(self):
        import shutil
        hashes = evaluator.qualified_profiles(self.root, self.report, self.candidate)
        owner = self.root / "owner-package"
        shutil.copytree(self.root / "profiles", owner / "Profiles")
        path = owner / "Profiles" / evaluator.PROFILE_NAMES[0]; original = path.read_bytes()
        for mutation in ("missing", "extra", "changed"):
            if mutation == "missing": path.unlink()
            elif mutation == "extra": (owner / "Profiles/extra.json").write_text("{}")
            else: path.write_bytes(original + b" ")
            with self.subTest(mutation=mutation), self.assertRaises(ValueError): evaluator.verify_profile_copies(owner, hashes)
            path.write_bytes(original); (owner / "Profiles/extra.json").unlink(missing_ok=True)


if __name__ == "__main__":
    unittest.main()
