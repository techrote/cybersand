#!/usr/bin/env python3
"""Synthetic refusal fixtures for delivery custody, never graphical evidence."""
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import struct
import tempfile
import unittest
import zlib
import qualification as q

_package_spec = importlib.util.spec_from_file_location("botanical_package_under_test", Path(__file__).with_name("package.py"))
package = importlib.util.module_from_spec(_package_spec)
_package_spec.loader.exec_module(package)


def png(variant):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    pixels = b"".join(b"\0" + b"".join(bytes((x % 256, y % 256, (x ^ y ^ variant) % 256))
                       for x in range(400)) for y in range(300))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 400, 300, 8, 2, 0, 0, 0)) + \
        chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")


def fixture(directory):
    candidate = dict(source_commit="a" * 40, source_tree="b" * 40, native_sha256="c" * 64, platform="linux",
                     execution_inputs={path: hashlib.sha256(path.encode()).hexdigest() for path in q.SCRIPT_INPUTS.values()})
    identity = dict(source_sha=candidate["source_commit"], native_sha256=candidate["native_sha256"],
                    expected_native_sha256=candidate["native_sha256"], selected_scenes="", godot="4.7-stable (official)",
                    os="Linux", display="X11", **{key: candidate["execution_inputs"][path] for key, path in q.SCRIPT_INPUTS.items()})
    before, after = [0] * 198, [0] * 198
    before[167:] = [1] * 31; after[167:] = [2] * 31
    value = dict(ok=True, checks=1000, failures=[], native_backend=True, physical_owner_acceptance=False,
        disposition="Draft/HOLD", source_identity=identity, godot=identity["godot"], display="X11",
        direct_native_smoke=dict(ticks=96, before=before, after=after, water_before=500, water_after=500,
                                 native_backend="CyberNativeCellWorld"),
        landscapes=[], authored_transitions=[], frames=[], comparison_frames=[], workbench_frame_observations=[])
    images = [png(0), png(1)]
    for index, scene in enumerate(q.SCENES):
        a, b = [0] * 198, [0] * 198
        extent = list(q.EXTENTS[scene]); area = extent[0] * extent[1]
        a[0], a[167] = area - 1, 1; b[0], b[167] = area - 100, 100
        ticks, generation = q.TARGETS[scene], index + 3
        value["landscapes"].append(dict(scene=scene, ordinary_workbench=True, native_backend="CyberNativeCellWorld",
            first_tick=0, last_tick=ticks, target_semantic_ticks=ticks, world_generation=generation, seed_edits=1,
            extent=extent, counts_before=dict(extent=extent, counts=a, megaflora_cells=1),
            counts_after=dict(extent=extent, counts=b, megaflora_cells=100)))
        value["authored_transitions"].append(dict(scene=scene, previous_generation=generation-1,
            world_generation=generation, request_serial=generation, applied_request_serial=generation,
            request_applied=True, native_tick=0))
        for phase, data in enumerate(images):
            name = scene + ("-before" if phase == 0 else "")
            path = directory / (name + ".png"); path.write_bytes(data)
            receipt = dict(name=name, file=path.name, width=400, height=300, sha256=q.custody.sha(path),
                publication_witness=dict(world_generation=generation, uploaded_world_generation=generation,
                    native_tick=ticks if phase else 0, native_revision=20 + phase, uploaded_revision=20 + phase, render_serial=1))
            value["comparison_frames" if phase == 0 else "frames"].append(receipt)
        value["workbench_frame_observations"].append(dict(scene=scene, completed_window=True,
            target_semantic_ticks=ticks, timeout_seconds=q.TIMEOUTS[scene],
            physical_owner_acceptance=False, semantic_ticks=ticks, frames=100, elapsed_seconds=10,
            semantic_ticks_per_second=ticks/10, frame_ms_p50=20, frame_ms_p95=30, frame_ms_max=50))
    value["authored_transitions"].append(dict(scene="megaflora-authored-reopen", previous_generation=1,
        world_generation=2, request_serial=2, applied_request_serial=2, request_applied=True, native_tick=0))
    return candidate, value


class GraphicalRefusal(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory(prefix="botanical-synthetic-guards-")
        cls.directory = Path(cls.temporary.name)
        cls.candidate, cls.complete = fixture(cls.directory)

    @classmethod
    def tearDownClass(cls): cls.temporary.cleanup()

    def setUp(self): self.value = copy.deepcopy(self.complete)
    def check(self): q.validate_readback(self.directory, self.value, self.candidate)
    def refuse(self):
        with self.assertRaises(ValueError): self.check()

    def test_complete_synthetic_contract(self): self.check()
    def test_headless_and_other_engine_refused(self):
        for key, value in (("display", "headless"), ("godot", "4.7.2-stable (official)")):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete); self.value[key] = value; self.refuse()
    def test_partial_selection_refused(self):
        self.value["source_identity"]["selected_scenes"] = "authoring-only"; self.refuse()
    def test_other_source_or_runtime_refused(self):
        for key in ("source_sha", "native_sha256", "megaflora002_app_sha256", "megaflora002_starts.gd"):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete); self.value["source_identity"][key] = "0" * 64; self.refuse()
    def test_missing_and_duplicate_landscape_refused(self):
        self.value["landscapes"].pop(); self.refuse()
        self.value = copy.deepcopy(self.complete); self.value["landscapes"][-1] = self.value["landscapes"][0]; self.refuse()
    def test_short_window_cannot_be_pass(self):
        self.value["landscapes"][0]["last_tick"] -= 1; self.refuse()
    def test_coherent_smaller_world_cannot_impersonate_declared_landscape(self):
        for scene in q.SCENES:
            with self.subTest(scene=scene):
                self.value = copy.deepcopy(self.complete)
                row = next(w for w in self.value["landscapes"] if w["scene"] == scene)
                row["extent"] = [512,512]
                for key in ("counts_before", "counts_after"):
                    row[key]["extent"] = [512,512]
                    row[key]["counts"][0] = 512*512 - row[key]["megaflora_cells"]
                self.refuse()
    def test_prepainted_final_population_refused(self):
        self.value["landscapes"][0]["seed_edits"] = 0; self.refuse()
    def test_actual_census_and_invalid_hole_required(self):
        for kind in ("truncated", "invalid", "wrong_total", "unchanged"):
            with self.subTest(kind=kind):
                self.value = copy.deepcopy(self.complete); row = self.value["landscapes"][0]
                if kind == "truncated": row["counts_after"]["counts"].pop()
                elif kind == "invalid": row["counts_after"]["counts"][10] = 1
                elif kind == "wrong_total": row["counts_after"]["counts"][0] += 1
                else: row["counts_after"] = row["counts_before"]
                self.refuse()
    def test_water_change_refused(self):
        self.value["direct_native_smoke"]["water_after"] += 1; self.refuse()
    def test_all_thirty_one_native_endpoints_required(self):
        self.value["direct_native_smoke"]["after"][197] = 1; self.refuse()
    def test_stale_generation_revision_or_tick_refused(self):
        for key in ("uploaded_world_generation", "uploaded_revision", "native_tick"):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete)
                self.value["frames"][0]["publication_witness"][key] -= 1; self.refuse()
    def test_authored_reopen_receipt_cannot_be_omitted(self):
        self.value["authored_transitions"].pop(); self.refuse()
    def test_failed_acknowledgement_refused(self):
        self.value["authored_transitions"][0]["applied_request_serial"] += 1; self.refuse()
    def test_frame_path_digest_dimensions_and_pixels_are_bound(self):
        for key, value in (("file", "../outside.png"), ("sha256", "0" * 64), ("width", 401)):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete); self.value["frames"][0][key] = value; self.refuse()
    def test_fake_rest_or_invalid_performance_refused(self):
        for key, value in (("completed_window", False), ("elapsed_seconds", float("nan")), ("frames", 0)):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete); self.value["workbench_frame_observations"][0][key] = value; self.refuse()
    def test_owner_acceptance_cannot_be_inferred(self):
        self.value["physical_owner_acceptance"] = True; self.refuse()
    def test_capture_watchdog_and_tick_targets_cannot_be_relabelled(self):
        for key, value in (("timeout_seconds", 999999), ("target_semantic_ticks", 1),
                           ("elapsed_seconds", q.TIMEOUTS[q.SCENES[0]] + 31)):
            with self.subTest(key=key):
                self.value = copy.deepcopy(self.complete)
                self.value["workbench_frame_observations"][0][key] = value; self.refuse()


class OwnerGuidePackageGuards(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="botanical-owner-wrapper-")
        self.addCleanup(self.temporary.cleanup)
        self.directory = Path(self.temporary.name)
        self.guide = self.directory / "source" / package.OWNER_GUIDE
        self.guide.parent.mkdir(parents=True)
        self.owner_bytes = b"# Owner guide\n\n[Gallery](botanical-renaissance-gallery.md)\n"
        self.guide.write_bytes(self.owner_bytes)
        self.gallery = self.guide.with_name("botanical-renaissance-gallery.md")
        self.gallery.write_text("# Gallery\n\n![Retained specimen](images/specimen.png)\n")
        image = self.guide.parent / "images/specimen.png"
        image.parent.mkdir()
        image.write_bytes(png(2))

    def test_staged_wrapper_owner_and_gallery_links_resolve(self):
        package.prepare_owner_guide(self.directory, self.owner_bytes)
        package.verify_owner_guide(self.directory, self.owner_bytes)
        wrapper = self.directory / "Botanical-evaluation.md"
        for document in (wrapper, self.guide, self.gallery):
            links = re.findall(r"!?\[[^\]]*\]\(([^)]+)\)", document.read_text())
            self.assertTrue(links, document)
            for link in links:
                self.assertTrue((document.parent / link).is_file(), (document, link))
        self.assertEqual(self.guide.read_bytes(), self.owner_bytes)
        self.assertNotEqual(wrapper.read_bytes(), self.owner_bytes)

    def test_missing_preserved_owner_refused_before_wrapper_creation(self):
        self.guide.unlink()
        with self.assertRaises(ValueError):
            package.prepare_owner_guide(self.directory, self.owner_bytes)
        self.assertFalse((self.directory / "Botanical-evaluation.md").exists())

    def test_mismatched_preserved_owner_refused_before_wrapper_creation(self):
        self.guide.write_bytes(self.owner_bytes + b"changed\n")
        with self.assertRaises(ValueError):
            package.prepare_owner_guide(self.directory, self.owner_bytes)
        self.assertFalse((self.directory / "Botanical-evaluation.md").exists())

    def test_old_top_level_copy_cannot_replace_wrapper(self):
        package.prepare_owner_guide(self.directory, self.owner_bytes)
        (self.directory / "Botanical-evaluation.md").write_bytes(self.owner_bytes)
        with self.assertRaises(ValueError):
            package.verify_owner_guide(self.directory, self.owner_bytes)

    def test_preserved_owner_mutation_after_preparation_refused(self):
        package.prepare_owner_guide(self.directory, self.owner_bytes)
        self.guide.write_bytes(self.owner_bytes + b"changed\n")
        with self.assertRaises(ValueError):
            package.verify_owner_guide(self.directory, self.owner_bytes)


if __name__ == "__main__": unittest.main()
