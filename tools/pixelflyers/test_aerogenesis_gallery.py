"""Synthetic missing/substituted evidence tests; these never qualify an application."""
from __future__ import annotations

import copy
import hashlib
from pathlib import Path
import struct
import tempfile
import unittest
import zlib

import run_aerogenesis_gallery as subject


def png(width=1280, height=720, varied=True, invalid_filter=False):
    def chunk(kind, payload):
        return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xffffffff)
    pixels = b"".join(bytes(((x // 12) % 32 if varied else 0, 64, 128)) for x in range(width))
    row = bytes((5 if invalid_filter else 0,)) + pixels
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) +
            chunk(b"IDAT", zlib.compress(row * height)) + chunk(b"IEND", b""))


def publication():
    transform = {"x": [1.0, 0.0], "y": [0.0, 1.0], "origin": [250.0, 100.0]}
    return {
        "valid": True, "terrain_ready": True, "actor_authority": "completed_physics",
        "extent": [8192, 1024], "cpu_image_extent": [8192, 1024], "texture_extent": [8192, 1024],
        "session": 1, "epoch": 2, "physical_epoch": 2, "world_generation": 3, "native_world_generation": 3,
        "material_revision": 64, "upload_serial": 64, "instance_id": 1, "body_index": 0, "part_count": 20,
        "selected_step": 60, "physical_step": 60, "native_tick": 61, "native_snapshot_serial": 100,
        "pose": copy.deepcopy(transform), "camera_mapping": copy.deepcopy(transform),
        "screen_transform": copy.deepcopy(transform), "camera_origin": [200.0, 0.0],
        "aircraft_screen": [400.0, 200.0], "content_rect": [0.0, 0.0, 1920.0, 1080.0], "view_size": [960, 540],
    }


def probe():
    return {"valid": True, "samples": [
        {"cell": [x, y], "expected_material": material, "cpu_material": material, "gpu_material": material}
        for x in (4, 4096, 8187) for y, material in ((4, 0), (1022, 58))]}


class GalleryEvidenceTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.directory = Path(temporary.name)
        self.source = "b" * 40
        self.identity = {
            "native_sha256": "a" * 64, "engine_sha256": "c" * 64,
            "launcher_sha256": "f" * 64,
            "rapier_sha256": "d" * 64, "atmosphere_test_sha256": "e" * 64,
            "source_files_sha256": {"res://" + path: hashlib.sha256(path.encode()).hexdigest()
                                    for path in subject.DESTRUCTION_SOURCES},
            "water_sources_sha256": {"res://" + path: hashlib.sha256(path.encode()).hexdigest()
                                      for path in subject.WATER_SOURCES},
            "water_capture_sources_sha256": {"res://" + path: hashlib.sha256(path.encode()).hexdigest()
                                              for path in ("tests/pixelflyers/" + subject.WATER_SUITE,
                                                           *subject.DESTRUCTION_SOURCES[1:])},
        }

    def atmosphere(self):
        captures, runs = [], []
        for name, (environment, aircraft, extent) in subject.ATMOSPHERE_SPECIMENS.items():
            glider = aircraft == "pxf_zephyr"
            captures.append({"name": name, "publication": publication(), "material_probe": probe()})
            runs.append({
                "label": name, "environment": environment, "aircraft": aircraft, "extent": list(extent),
                "physical_steps": 60, "native_steps": 61, "cloud_cells_over_002": 20,
                "wall_seconds": 2.0, "weather_seconds": 1.0, "wind": [8.0, -5.0],
                "actual_thrust": [0.0, 0.0] if glider else [1000.0, 0.0],
                "engine_puffs": 0 if glider else 20, "matching_puff_motion": 0.0 if glider else 15.0,
                "weather_pixels": {"changed_pixels": 1000, "sampled_pixels": 2000, "maximum_rgb_delta": 0.3,
                                   "letterbox_changed_pixels": 0, "particle_changed_pixels": 0 if glider else 30,
                                   "particle_maximum_rgb_delta": 0.0 if glider else 0.04},
            })
        return {
            "schema": "aerogenesis-atmosphere-rendered-v1", "passed": True, "failures": [],
            "source_commit": self.source, "native_sha256": self.identity["native_sha256"],
            "native_sha256_at_end": self.identity["native_sha256"], "engine_sha256": self.identity["engine_sha256"],
            "test_source_sha256": self.identity["atmosphere_test_sha256"], "context": {"display": "X11"},
            "captures": captures, "weather_runs": runs,
        }

    def destruction(self):
        captures = []
        for name in ("coherent-engine-separation", "fragment-after-second-impact"):
            captures.append({
                "name": name, "file": name + ".png", "source_commit_declared": self.source,
                "native_runtime_sha256": self.identity["native_sha256"],
                "engine_binary_sha256": self.identity["engine_sha256"],
                "rapier_binary_sha256": self.identity["rapier_sha256"],
                "source_files_sha256": dict(self.identity["source_files_sha256"]),
                "actor_authority": "completed_physics", "all_bodies_in_view": True, "display": "X11",
                "physical_epoch": 3, "physical_tick": 60, "native_tick": 61,
                "world_generation": 4, "material_revision": 10, "upload_serial": 11,
                "camera_origin": [100.0, 100.0], "view_size": [240, 135],
                "actors": [{"instance_id": 1, "occupied_cells": 200, "model": "pxf_kestrel"},
                           {"instance_id": 2, "occupied_cells": 20, "model": "pxf_fragment"}],
            })
        receipt = {
            "complete": True, "failures": [], "checks": 123, "wall_seconds": 6.5,
            "native_sha256": self.identity["native_sha256"], "native_sha256_start": self.identity["native_sha256"],
            "stages": [{"stage": name} for name in sorted(subject.DESTRUCTION_STAGES)], "rendered_captures": captures,
        }
        terminal = {key: receipt[key] for key in ("complete", "failures", "checks", "wall_seconds", "native_sha256")}
        terminal["stages"] = len(receipt["stages"])
        return receipt, terminal

    def verify_atmosphere(self, receipt):
        return subject.atmosphere_receipt(receipt, copy.deepcopy(receipt), self.identity, self.source)

    def water(self):
        receipt, terminal = self.destruction()
        receipt.update({
            "suite": "aerogenesis_ordinary_water_and_cargo", "source_commit_declared": self.source,
            "native_runtime_sha256": self.identity["native_sha256"],
            "source_files_sha256": dict(self.identity["water_sources_sha256"]),
            "stages": [
                {"stage": "ordinary_pelican_native_water", "physical_steps": 120, "native_steps": 121,
                 "unique_native_samples": 100, "wet_samples": 80, "maximum_wet_area": 20.0,
                 "maximum_upward_buoyancy_impulse": 1.0, "maximum_total_hydro_impulse": 2.0},
                {"stage": "ordinary_actual_water_cargo", "released_units": 68, "stock_debit": 68,
                 "world_water_cell_increase": 60, "expected_body_mass_debit": 0.1, "observed_body_mass_debit": 0.1,
                 "last_native_transfer": {"operation": "release", "material": 3, "accepted": 4,
                                          "native_water_quantity": 4, "ledger_closed": True}},
            ],
        })
        for capture, (name, model) in zip(receipt["rendered_captures"],
                                         (("pelican-native-water-contact", "pxf_pelican"),
                                          ("nimbus-actual-water-delivery", "pxf_nimbus"))):
            capture.update({"name": name, "file": name + ".png",
                            "source_files_sha256": dict(self.identity["water_capture_sources_sha256"]),
                            "actors": [{"instance_id": 1, "model": model, "occupied_cells": 100}],
                            "water_proof": {"qualification_sources_sha256": dict(self.identity["water_sources_sha256"])}})
        terminal.update({"stages": 2, "captures": 2})
        return receipt, terminal

    def image(self, data):
        path = self.directory / "frame.png"
        path.write_bytes(data)
        receipt = {"name": "synthetic-image", "width": 1280, "height": 720, "sampled_colors": 32,
                   "sha256": subject.sha(path)}
        return path, receipt

    def windows_executables(self):
        launcher = self.directory / subject.WINDOWS_CONSOLE_LAUNCHER
        engine = self.directory / subject.WINDOWS_ENGINE_PAYLOAD
        launcher.write_bytes(b"synthetic official-name console forwarder")
        engine.write_bytes(b"synthetic distinct executed Godot payload")
        return launcher, engine

    def test_linux_invocation_and_executed_engine_are_the_same_file(self):
        engine = self.directory / "Godot_v4.7-stable_linux.x86_64"
        engine.write_bytes(b"synthetic direct Linux engine")
        identity = subject.executable_identities(engine, platform="posix")
        self.assertEqual(identity["launcher_path"], identity["engine_path"])
        self.assertEqual(identity["launcher_sha256"], identity["engine_sha256"])
        self.assertEqual(identity["engine_sha256"], subject.sha(engine))

    def test_pinned_windows_console_binds_both_distinct_executables(self):
        launcher, engine = self.windows_executables()
        identity = subject.executable_identities(launcher, platform="nt")
        self.assertEqual(identity["launcher_path"], str(launcher))
        self.assertEqual(identity["engine_path"], str(engine))
        self.assertEqual(identity["launcher_sha256"], subject.sha(launcher))
        self.assertEqual(identity["engine_sha256"], subject.sha(engine))
        self.assertNotEqual(identity["launcher_sha256"], identity["engine_sha256"])
        direct = subject.executable_identities(engine, platform="nt")
        self.assertEqual(direct["launcher_sha256"], direct["engine_sha256"])
        self.assertEqual(direct["engine_sha256"], identity["engine_sha256"])

    def test_windows_launcher_and_engine_must_both_be_regular_files(self):
        launcher, engine = self.windows_executables()
        for path in (launcher, engine):
            saved = path.read_bytes()
            path.unlink()
            with self.subTest(path=path.name, replacement="missing"), self.assertRaisesRegex(ValueError, "regular file"):
                subject.executable_identities(launcher, platform="nt")
            path.mkdir()
            with self.subTest(path=path.name, replacement="directory"), self.assertRaisesRegex(ValueError, "regular file"):
                subject.executable_identities(launcher, platform="nt")
            path.rmdir()
            path.write_bytes(saved)

    def test_unknown_windows_console_name_cannot_invent_an_engine_pair(self):
        launcher = self.directory / "Unqualified_console.exe"
        launcher.write_bytes(b"unknown launcher")
        launcher.with_name("Unqualified.exe").write_bytes(b"unknown payload")
        with self.assertRaisesRegex(ValueError, "pinned executable contract"):
            subject.executable_identities(launcher, platform="nt")

    def test_either_windows_executable_mutation_changes_the_full_identity_fence(self):
        launcher, engine = self.windows_executables()
        project = self.directory / "project"
        paths = {*subject.DESTRUCTION_SOURCES, *subject.WATER_SOURCES,
                 "tests/pixelflyers/" + subject.ATMOSPHERE_SUITE,
                 "addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
                 "addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"}
        for name in paths:
            path = project / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(name.encode())
        before = subject.identities(launcher, project, platform="nt")
        for path, changed_key, retained_key in ((launcher, "launcher_sha256", "engine_sha256"),
                                               (engine, "engine_sha256", "launcher_sha256")):
            saved = path.read_bytes()
            path.write_bytes(saved + b" mutation")
            after = subject.identities(launcher, project, platform="nt")
            with self.subTest(path=path.name):
                self.assertNotEqual(after, before)
                self.assertNotEqual(after[changed_key], before[changed_key])
                self.assertEqual(after[retained_key], before[retained_key])
                self.assertEqual(after["source_files_sha256"], before["source_files_sha256"])
                self.assertEqual(after["native_sha256"], before["native_sha256"])
            path.write_bytes(saved)
        self.assertEqual(subject.identities(launcher, project, platform="nt"), before)

    def test_all_producers_must_report_executed_engine_not_console_launcher(self):
        receipt = self.atmosphere()
        self.assertEqual(len(self.verify_atmosphere(receipt)), 3)
        receipt["engine_sha256"] = self.identity["launcher_sha256"]
        with self.assertRaises(ValueError):
            self.verify_atmosphere(receipt)
        for make, verify in ((self.destruction, subject.destruction_receipt), (self.water, subject.water_receipt)):
            receipt, terminal = make()
            self.assertEqual(len(verify(receipt, terminal, self.identity, self.source)), 2)
            receipt["rendered_captures"][0]["engine_binary_sha256"] = self.identity["launcher_sha256"]
            with self.subTest(producer=make.__name__), self.assertRaises(ValueError):
                verify(receipt, terminal, self.identity, self.source)

    def test_valid_png_decodes_actual_sampled_colours(self):
        path, receipt = self.image(png())
        self.assertEqual(subject.frame(path, receipt)["decoded_sampled_colors"], 32)

    def test_matching_hash_does_not_admit_non_png(self):
        with self.assertRaisesRegex(ValueError, "PNG"):
            subject.frame(*self.image(b"not a PNG image\n"))

    def test_receipt_cannot_invent_dimensions_or_colours(self):
        for label, data in (("wrong dimensions", png(640, 360)), ("flat image", png(varied=False))):
            with self.subTest(label=label), self.assertRaises(ValueError):
                subject.frame(*self.image(data))

    def test_png_truncation_bad_crc_and_invalid_filter_are_rejected(self):
        data = png()
        corrupt = bytearray(data)
        corrupt[30] ^= 1
        for label, value in (("truncated", data[:-10]), ("crc", bytes(corrupt)), ("filter", png(invalid_filter=True))):
            with self.subTest(label=label), self.assertRaises(ValueError):
                subject.frame(*self.image(value))

    def test_substituted_frame_hash_and_boolean_dimensions_are_rejected(self):
        for key, value in (("sha256", "f" * 64), ("width", True), ("sampled_colors", True)):
            path, receipt = self.image(png())
            receipt[key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.frame(path, receipt)

    def test_complete_synthetic_atmosphere_contract(self):
        self.assertEqual(len(self.verify_atmosphere(self.atmosphere())), 3)

    def test_atmosphere_source_runtime_or_terminal_substitution_is_rejected(self):
        for key in ("source_commit", "native_sha256", "native_sha256_at_end", "engine_sha256", "test_source_sha256"):
            receipt = self.atmosphere()
            receipt[key] = "f" * 64
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)
        receipt = self.atmosphere()
        terminal = copy.deepcopy(receipt)
        terminal["passed"] = False
        with self.assertRaises(ValueError):
            subject.atmosphere_receipt(receipt, terminal, self.identity, self.source)

    def test_atmosphere_inventory_and_scenario_substitution_are_rejected(self):
        for key, value in (("environment", "aerolab"), ("aircraft", "pxf_helix"), ("extent", [512, 512]),
                           ("physical_steps", 59), ("physical_steps", True), ("native_steps", 0),
                           ("cloud_cells_over_002", 8), ("wall_seconds", float("nan"))):
            receipt = self.atmosphere()
            receipt["weather_runs"][0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)
        for collection in ("weather_runs", "captures"):
            receipt = self.atmosphere()
            receipt[collection][1] = copy.deepcopy(receipt[collection][0])
            with self.subTest(collection=collection), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)

    def test_missing_completed_owner_and_gpu_witnesses_are_rejected(self):
        for key, value in (("valid", False), ("actor_authority", "staged"), ("physical_epoch", 1),
                           ("texture_extent", [512, 512]), ("native_world_generation", 8), ("physical_step", 1)):
            receipt = self.atmosphere()
            receipt["captures"][0]["publication"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)
        for bad in ("missing", "duplicate", "different"):
            receipt = self.atmosphere()
            samples = receipt["captures"][0]["material_probe"]["samples"]
            if bad == "missing":
                samples.pop()
            elif bad == "duplicate":
                samples[1] = copy.deepcopy(samples[0])
            else:
                samples[0]["gpu_material"] = 58
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)

    def test_missing_thermal_and_transport_witnesses_are_rejected(self):
        for name, key, value in (("thermal-frontier-glide", "actual_thrust", [1.0, 0.0]),
                                 ("thermal-frontier-glide", "wind", [2.0, 0.0]),
                                 ("skyline-cloud-bank", "actual_thrust", [0.0, 0.0]),
                                 ("skyline-cloud-bank", "engine_puffs", 0),
                                 ("skyline-cloud-bank", "matching_puff_motion", 0.0),
                                 ("skyline-cloud-bank", "wind", [float("inf"), 0.0])):
            receipt = self.atmosphere()
            next(row for row in receipt["weather_runs"] if row["label"] == name)[key] = value
            with self.subTest(name=name, key=key), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)
        for key, value in (("changed_pixels", 64), ("maximum_rgb_delta", 0.0), ("letterbox_changed_pixels", 1),
                           ("particle_changed_pixels", 0), ("particle_maximum_rgb_delta", float("nan"))):
            receipt = self.atmosphere()
            receipt["weather_runs"][0]["weather_pixels"][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                self.verify_atmosphere(receipt)

    def test_complete_synthetic_destruction_contract(self):
        receipt, terminal = self.destruction()
        self.assertEqual(len(subject.destruction_receipt(receipt, terminal, self.identity, self.source)), 2)

    def test_destruction_requires_every_physical_stage_once(self):
        for bad in ("missing", "duplicate", "failed", "extra"):
            receipt, terminal = self.destruction()
            if bad == "missing":
                receipt["stages"].pop()
            elif bad == "duplicate":
                receipt["stages"][1] = copy.deepcopy(receipt["stages"][0])
            elif bad == "failed":
                receipt["stages"][1]["stage"] = "fragment_second_impact_failure"
            else:
                receipt["stages"].append({"stage": "extra"})
            terminal["stages"] = len(receipt["stages"])
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                subject.destruction_receipt(receipt, terminal, self.identity, self.source)

    def test_destruction_terminal_summary_must_match_full_receipt(self):
        for key, value in (("complete", False), ("checks", 1), ("stages", 3), ("stages", True),
                           ("wall_seconds", 7.0), ("wall_seconds", float("nan")),
                           ("native_sha256", "f" * 64), ("failures", ["missing second impact"])):
            receipt, terminal = self.destruction()
            terminal[key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.destruction_receipt(receipt, terminal, self.identity, self.source)

    def test_destruction_capture_source_runtime_substitution_is_rejected(self):
        for key in ("source_commit_declared", "native_runtime_sha256", "engine_binary_sha256", "rapier_binary_sha256"):
            receipt, terminal = self.destruction()
            receipt["rendered_captures"][0][key] = "f" * 64
            with self.subTest(key=key), self.assertRaises(ValueError):
                subject.destruction_receipt(receipt, terminal, self.identity, self.source)
        for bad in ("missing", "substituted", "extra"):
            receipt, terminal = self.destruction()
            sources = receipt["rendered_captures"][0]["source_files_sha256"]
            key = next(iter(sources))
            if bad == "missing":
                sources.pop(key)
            elif bad == "substituted":
                sources[key] = "f" * 64
            else:
                sources["res://unqualified.gd"] = "f" * 64
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                subject.destruction_receipt(receipt, terminal, self.identity, self.source)

    def test_destruction_requires_actual_distinct_aircraft_and_fragment_owners(self):
        for bad in ("missing", "duplicate", "no_fragment", "no_matter", "headless"):
            receipt, terminal = self.destruction()
            capture = receipt["rendered_captures"][0]
            if bad == "missing":
                capture["actors"].pop()
            elif bad == "duplicate":
                capture["actors"][1]["instance_id"] = 1
            elif bad == "no_fragment":
                capture["actors"][1]["model"] = "pxf_kestrel"
            elif bad == "no_matter":
                capture["actors"][1]["occupied_cells"] = 0
            else:
                capture["display"] = "headless"
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                subject.destruction_receipt(receipt, terminal, self.identity, self.source)

    def test_complete_synthetic_water_contract(self):
        receipt, terminal = self.water()
        self.assertEqual(len(subject.water_receipt(receipt, terminal, self.identity, self.source)), 2)

    def test_water_physical_progress_cannot_use_nonfinite_or_noninteger_counts(self):
        for key, minimum in (("physical_steps", 120), ("native_steps", 118),
                             ("unique_native_samples", 60), ("wet_samples", 20)):
            for value in (float("inf"), float("nan"), float(minimum), True, minimum - 1):
                receipt, terminal = self.water()
                receipt["stages"][0][key] = value
                with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                    subject.water_receipt(receipt, terminal, self.identity, self.source)
        receipt, terminal = self.water()
        receipt["stages"][0].update({"physical_steps": 150, "native_steps": 121})
        with self.assertRaises(ValueError):
            subject.water_receipt(receipt, terminal, self.identity, self.source)

    def test_water_requires_finite_measured_wet_area_and_fluid_impulses(self):
        for key in ("maximum_wet_area", "maximum_upward_buoyancy_impulse", "maximum_total_hydro_impulse"):
            for value in (float("inf"), float("nan"), True, 0.0, None):
                receipt, terminal = self.water()
                receipt["stages"][0][key] = value
                with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                    subject.water_receipt(receipt, terminal, self.identity, self.source)

    def test_water_transfer_cannot_invent_counts_or_disagree_with_mass_debit(self):
        for key, value in (("released_units", 68.0), ("stock_debit", 68.0), ("stock_debit", 67),
                           ("world_water_cell_increase", True), ("world_water_cell_increase", float("inf")),
                           ("observed_body_mass_debit", 0.2), ("expected_body_mass_debit", 0.0),
                           ("observed_body_mass_debit", float("nan"))):
            receipt, terminal = self.water()
            receipt["stages"][1][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)
        for key, value in (("accepted", True), ("accepted", float("inf")), ("native_water_quantity", True),
                           ("native_water_quantity", 0), ("material", 3.0), ("material", 2),
                           ("operation", "collect"), ("ledger_closed", False)):
            receipt, terminal = self.water()
            receipt["stages"][1]["last_native_transfer"][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)

    def test_water_terminal_and_both_stage_and_capture_inventories_are_required(self):
        for key, value in (("checks", 123.0), ("stages", 2.0), ("captures", 2.0), ("captures", 0),
                           ("complete", False), ("wall_seconds", 7.0)):
            receipt, terminal = self.water()
            terminal[key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)
        for collection in ("stages", "rendered_captures"):
            for bad in ("missing", "duplicate"):
                receipt, terminal = self.water()
                if bad == "missing":
                    receipt[collection].pop()
                else:
                    receipt[collection][1] = copy.deepcopy(receipt[collection][0])
                with self.subTest(collection=collection, bad=bad), self.assertRaises(ValueError):
                    subject.water_receipt(receipt, terminal, self.identity, self.source)

    def test_water_capture_requires_real_owner_identity_and_positive_finite_view(self):
        for key, value in (("display", True), ("display", "headless"), ("view_size", [240, 0]),
                           ("view_size", [-240, 135]), ("camera_origin", [float("nan"), 0]),
                           ("actors", [None]), ("actors", {}), ("water_proof", None)):
            receipt, terminal = self.water()
            receipt["rendered_captures"][0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)
        for key, value in (("instance_id", None), ("instance_id", True), ("instance_id", 0),
                           ("occupied_cells", True), ("occupied_cells", float("inf")), ("model", "pxf_wisp")):
            receipt, terminal = self.water()
            receipt["rendered_captures"][0]["actors"][0][key] = value
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)

    def test_water_source_custody_cannot_be_replaced_by_other_campaign_sources(self):
        for bad in ("campaign", "capture", "capture-proof", "native", "rapier"):
            receipt, terminal = self.water()
            capture = receipt["rendered_captures"][0]
            if bad == "campaign":
                receipt["source_files_sha256"] = dict(self.identity["source_files_sha256"])
            elif bad == "capture":
                capture["source_files_sha256"] = dict(self.identity["source_files_sha256"])
            elif bad == "capture-proof":
                capture["water_proof"]["qualification_sources_sha256"] = {}
            elif bad == "native":
                receipt["native_runtime_sha256"] = "f" * 64
            else:
                capture["rapier_binary_sha256"] = "f" * 64
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                subject.water_receipt(receipt, terminal, self.identity, self.source)


if __name__ == "__main__":
    unittest.main()
