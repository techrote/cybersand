#!/usr/bin/env python3
"""Qualify additional real cloud-flight and continuing-fragment screenshots."""
from __future__ import annotations
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
import zlib
from gate_records import _live_publication, application_result, json_record, need, reject_errors

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from world_art_capture_support import inspect_png


ATMOSPHERE_SUITE = "test_aerogenesis_atmosphere_rendered.gd"
DESTRUCTION_SUITE = "test_airframe_coupled_destruction.gd"
WATER_SUITE = "test_aerogenesis_water_rendered.gd"
WINDOWS_CONSOLE_LAUNCHER = "Godot_v4.7-stable_win64_console.exe"
WINDOWS_ENGINE_PAYLOAD = "Godot_v4.7-stable_win64.exe"
ATMOSPHERE_SPECIMENS = {
    "skyline-cloud-bank": ("skyline", "pxf_kestrel", [8192, 1024]),
    "thermal-frontier-glide": ("thermal_frontier", "pxf_zephyr", [8192, 1024]),
    "canyon-air-corridor": ("canyon_run", "pxf_kestrel", [8192, 1024]),
}
DESTRUCTION_STAGES = {
    "ordinary_native_wall_impact", "ordinary_refused_native_return",
    "ordinary_reserved_separation", "ordinary_continuing_fragment_impacts",
}
DESTRUCTION_SOURCES = (
    "tests/pixelflyers/" + DESTRUCTION_SUITE,
    "scripts/pixelflyers/aircraft_structure.gd",
    "scripts/pixelflyers/aircraft_rig.gd",
    "scripts/pixelflyers/workbench_flight.gd",
    "scripts/shared_workbench.gd",
    "scripts/physical_actor_session.gd",
)
WATER_SOURCES = (
    "tests/pixelflyers/" + WATER_SUITE,
    "tests/pixelflyers/" + DESTRUCTION_SUITE,
    "tests/pixelflyers/test_flight_workbench.gd",
    "scripts/pixelflyers/catalogue.gd", "authoring/pixelflyers/catalogue.json",
    "scripts/pixelflyers/aircraft_rig.gd", "scripts/pixelflyers/payload.gd",
    "scripts/pixelflyers/payload_owner.gd", "scripts/physical_actor_session.gd",
    "scripts/workbench_physics_bridge.gd",
)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def finite(value) -> bool:
    return type(value) in (int, float) and math.isfinite(value)


def vector(value, length=2) -> bool:
    return isinstance(value, list) and len(value) == length and all(finite(item) for item in value)


def inventory(rows, key: str, names, label: str) -> dict:
    need(isinstance(rows, list) and len(rows) == len(names) and
         all(isinstance(row, dict) and isinstance(row.get(key), str) for row in rows) and
         {row[key] for row in rows} == set(names), label + " is missing, repeated or substituted")
    return {row[key]: row for row in rows}


def executable_identities(godot: Path, *, platform: str | None = None) -> dict:
    """Bind the invoked launcher and the executable reported by the actual engine.

    The pinned official Windows console executable forwards to its sibling GUI
    payload. Godot's OS.get_executable_path() identifies that payload. Both files
    remain in the before/after identity fence; arbitrary console-name rewrites
    are not an accepted substitute for this pinned package contract.
    """
    platform = os.name if platform is None else platform
    launcher = godot.resolve()
    need(launcher.is_file(), "Godot invocation launcher is not a regular file")
    engine = launcher
    if platform == "nt" and launcher.name.casefold().endswith("_console.exe"):
        need(launcher.name.casefold() == WINDOWS_CONSOLE_LAUNCHER.casefold(),
             "Windows console launcher differs from the pinned executable contract")
        engine = launcher.with_name(WINDOWS_ENGINE_PAYLOAD)
    need(engine.is_file(), "Godot executed-engine payload is not a regular file")
    return {"launcher_path": str(launcher), "launcher_sha256": sha(launcher),
            "engine_path": str(engine), "engine_sha256": sha(engine)}


def identities(godot: Path, project: Path, *, platform: str | None = None) -> dict:
    platform = os.name if platform is None else platform
    native_name = "cybersand_native.windows.x86_64.dll" if platform == "nt" else "libcybersand_native.linux.x86_64.so"
    rapier_name = "libgodot_rapier." + ("windows.x86_64-pc-windows-msvc.dll" if platform == "nt" else "linux.x86_64-unknown-linux-gnu.so")
    return {
        **executable_identities(godot, platform=platform),
        "native_sha256": sha(project / "addons/cybersand_native/bin" / native_name),
        "rapier_sha256": sha(project / "addons/godot-rapier2d/bin" / rapier_name),
        "atmosphere_test_sha256": sha(project / "tests/pixelflyers" / ATMOSPHERE_SUITE),
        "source_files_sha256": {"res://" + path: sha(project / path) for path in DESTRUCTION_SOURCES},
        "water_sources_sha256": {"res://" + path: sha(project / path) for path in WATER_SOURCES},
        "water_capture_sources_sha256": {"res://" + path: sha(project / path)
                                          for path in ("tests/pixelflyers/" + WATER_SUITE, *DESTRUCTION_SOURCES[1:])},
    }


def decoded_sampled_colors(path: Path, metadata: dict) -> int:
    """Decode the already validated direct-colour PNG at the producer's 12px stride.

    The shared inspector owns chunk, CRC, layout and bounded deflate validation.
    These scanline filters follow the existing offline PNG decoder in
    tools/play/pace004_contract.py; no image-library dependency is needed by CI.
    """
    data = path.read_bytes()
    need(hashlib.sha256(data).hexdigest() == metadata["sha256"], "PNG changed during validation")
    offset = 8
    payload = bytearray()
    while offset < len(data):
        size = struct.unpack_from(">I", data, offset)[0]
        if data[offset + 4:offset + 8] == b"IDAT":
            payload.extend(data[offset + 8:offset + 8 + size])
        offset += size + 12
    channels = {0: 1, 2: 3, 4: 2, 6: 4}[metadata["colour_type"]]
    stride = metadata["width"] * channels
    expected = (stride + 1) * metadata["height"]
    decoder = zlib.decompressobj()
    raw = decoder.decompress(payload, expected + 1)
    need(len(raw) == expected and decoder.eof and not decoder.unused_data,
         "Gallery PNG decoded length differs from its dimensions")
    previous = bytearray(stride)
    colors = set()
    for y in range(metadata["height"]):
        start = y * (stride + 1)
        mode = raw[start]
        scan = bytearray(raw[start + 1:start + stride + 1])
        for x in range(stride) if mode else ():
            left = scan[x - channels] if x >= channels else 0
            up = previous[x]
            upper_left = previous[x - channels] if x >= channels else 0
            if mode == 1:
                predictor = left
            elif mode == 2:
                predictor = up
            elif mode == 3:
                predictor = (left + up) // 2
            else:
                estimate = left + up - upper_left
                a, b, c = abs(estimate - left), abs(estimate - up), abs(estimate - upper_left)
                predictor = left if a <= b and a <= c else up if b <= c else upper_left
            scan[x] = (scan[x] + predictor) & 255
        if y % 12 == 0:
            colors.update(bytes(scan[x:x + channels]) for x in range(0, stride, 12 * channels))
        previous = scan
    return len(colors)


def frame(path: Path, record: dict) -> dict:
    need(isinstance(record, dict) and type(record.get("width")) is int and record["width"] >= 1280 and
         type(record.get("height")) is int and record["height"] >= 720 and
         type(record.get("sampled_colors")) is int and record["sampled_colors"] >= 16,
         "Gallery frame receipt is malformed or insufficient")
    need(path.stat().st_size <= 64 * 1024 * 1024 and record["width"] * record["height"] <= 16777216,
         "Gallery PNG exceeds the bounded framebuffer budget")
    metadata = inspect_png(path)
    need((metadata["width"], metadata["height"]) == (record["width"], record["height"]) and
         metadata["sha256"] == record.get("sha256"), "Actual PNG dimensions or bytes differ from the receipt")
    colors = decoded_sampled_colors(path, metadata)
    need(colors >= 16, "Actual gallery PNG has insufficient sampled pixel colours")
    return {"name": record["name"], "sha256": metadata["sha256"], "width": metadata["width"],
            "height": metadata["height"], "decoded_sampled_colors": colors}


def material_probe(capture: dict, extent: list) -> None:
    probe = capture.get("material_probe")
    samples = probe.get("samples") if isinstance(probe, dict) else None
    expected = {(x, y): material for x in (4, extent[0] // 2, extent[0] - 5)
                for y, material in ((4, 0), (extent[1] - 2, 58))}
    need(isinstance(probe, dict) and probe.get("valid") is True and
         isinstance(samples, list) and len(samples) == len(expected), "Atmospheric GPU material readback is incomplete")
    observed = set()
    for sample in samples:
        cell = sample.get("cell") if isinstance(sample, dict) else None
        need(isinstance(cell, list) and len(cell) == 2 and all(type(axis) is int for axis in cell),
             "Atmospheric material probe coordinate is invalid")
        key = tuple(cell)
        need(key in expected and key not in observed and all(type(sample.get(field)) is int and
             sample[field] == expected[key] for field in ("expected_material", "cpu_material", "gpu_material")),
             "Atmospheric CPU/GPU material identity differs or a probe repeats")
        observed.add(key)


def atmosphere_receipt(receipt: dict, terminal: dict, identity: dict, source: str) -> list:
    need(isinstance(receipt, dict) and terminal == receipt and receipt.get("passed") is True and
         receipt.get("failures") == [] and receipt.get("source_commit") == source and
         receipt.get("native_sha256") == identity["native_sha256"] and
         receipt.get("native_sha256_at_end") == identity["native_sha256"] and
         receipt.get("engine_sha256") == identity["engine_sha256"] and
         receipt.get("test_source_sha256") == identity["atmosphere_test_sha256"],
         "Atmospheric receipt lacks exact successful source/runtime identities")
    context = receipt.get("context")
    need(isinstance(context, dict) and isinstance(context.get("display"), str) and
         context["display"] not in ("", "headless"), "Atmospheric gallery did not use a graphical display")
    captures = inventory(receipt.get("captures"), "name", ATMOSPHERE_SPECIMENS, "Atmospheric capture inventory")
    runs = inventory(receipt.get("weather_runs"), "label", ATMOSPHERE_SPECIMENS, "Atmospheric flight inventory")
    for name, (environment, aircraft, extent) in ATMOSPHERE_SPECIMENS.items():
        row = runs[name]
        need(row.get("environment") == environment and row.get("aircraft") == aircraft and
             row.get("extent") == extent and all(type(side) is int for side in row["extent"]),
             "Atmospheric specimen uses the wrong environment, aircraft or extent")
        need(all(type(row.get(key)) is int and row[key] >= minimum for key, minimum in
                 (("physical_steps", 60), ("native_steps", 1), ("cloud_cells_over_002", 9))) and
             finite(row.get("wall_seconds")) and row["wall_seconds"] > 0 and
             finite(row.get("weather_seconds")) and row["weather_seconds"] > 0,
             "Atmospheric specimen lacks actual simulation progress or cloud residency")
        pixels = row.get("weather_pixels")
        need(isinstance(pixels, dict) and type(pixels.get("changed_pixels")) is int and
             type(pixels.get("sampled_pixels")) is int and pixels["sampled_pixels"] >= pixels["changed_pixels"] > 64 and
             finite(pixels.get("maximum_rgb_delta")) and pixels["maximum_rgb_delta"] > 0.01 and
             type(pixels.get("letterbox_changed_pixels")) is int and pixels["letterbox_changed_pixels"] == 0,
             "Atmospheric flight lacks actual weather pixel evidence or changed the letterbox")
        need(vector(row.get("wind")) and vector(row.get("actual_thrust")), "Atmospheric forces or wind are nonfinite")
        if aircraft == "pxf_zephyr":
            need(math.hypot(*row["actual_thrust"]) < 0.00001 and row["wind"][1] < -3.0,
                 "Thermal specimen lacks unpowered flight in actual rising air")
        else:
            need(math.hypot(*row["actual_thrust"]) > 0.5 and type(row.get("engine_puffs")) is int and row["engine_puffs"] > 0 and
                 finite(row.get("matching_puff_motion")) and row["matching_puff_motion"] > 0.1 and
                 type(pixels.get("particle_changed_pixels")) is int and pixels["particle_changed_pixels"] > 4 and
                 finite(pixels.get("particle_maximum_rgb_delta")) and pixels["particle_maximum_rgb_delta"] > 0.007,
                 "Powered atmospheric specimen lacks actual transported and visible exhaust")
        published = _live_publication(captures[name])
        need(published["extent"] == extent and published["physical_step"] >= row["physical_steps"] and
             published["native_tick"] >= row["native_steps"], "Atmospheric capture differs from its executed World")
        material_probe(captures[name], extent)
    return list(captures.values())


def destruction_receipt(receipt: dict, terminal: dict, identity: dict, source: str) -> list:
    need(isinstance(receipt, dict) and receipt.get("complete") is True and receipt.get("failures") == [] and
         type(receipt.get("checks")) is int and receipt["checks"] > 0 and
         receipt.get("native_sha256") == identity["native_sha256"] and
         receipt.get("native_sha256_start") == identity["native_sha256"] and
         finite(receipt.get("wall_seconds")) and receipt["wall_seconds"] > 0,
         "Destruction receipt lacks successful completion or a stable runtime")
    stages = inventory(receipt.get("stages"), "stage", DESTRUCTION_STAGES, "Destruction physical stage inventory")
    need(terminal.get("complete") is True and terminal.get("failures") == [] and
         type(terminal.get("checks")) is int and terminal["checks"] == receipt["checks"] and
         type(terminal.get("stages")) is int and terminal["stages"] == len(stages) and
         terminal.get("native_sha256") == identity["native_sha256"] and
         finite(terminal.get("wall_seconds")) and terminal["wall_seconds"] == receipt["wall_seconds"],
         "Destruction terminal summary differs from its complete retained receipt")
    captures = inventory(receipt.get("rendered_captures"), "name",
                         {"coherent-engine-separation", "fragment-after-second-impact"}, "Destruction capture inventory")
    for name, capture in captures.items():
        need(capture.get("file") == name + ".png" and capture.get("source_commit_declared") == source and
             capture.get("native_runtime_sha256") == identity["native_sha256"] and
             capture.get("engine_binary_sha256") == identity["engine_sha256"] and
             capture.get("rapier_binary_sha256") == identity["rapier_sha256"] and
             capture.get("source_files_sha256") == identity["source_files_sha256"],
             "Structural capture used different source, engine or physics runtime bytes")
        need(capture.get("actor_authority") == "completed_physics" and capture.get("all_bodies_in_view") is True and
             isinstance(capture.get("display"), str) and capture["display"] not in ("", "headless") and
             all(type(capture.get(key)) is int and capture[key] >= minimum for key, minimum in
                 (("physical_epoch", 1), ("physical_tick", 1), ("native_tick", 1),
                  ("world_generation", 0), ("material_revision", 0), ("upload_serial", 0))) and
             vector(capture.get("camera_origin")) and vector(capture.get("view_size")) and all(side > 0 for side in capture["view_size"]),
             "Structural capture lacks actual published body ownership and framing")
        actors = capture.get("actors")
        need(isinstance(actors, list) and len(actors) >= 2 and all(isinstance(actor, dict) and
             type(actor.get("instance_id")) is int and actor["instance_id"] > 0 and
             type(actor.get("occupied_cells")) is int and actor["occupied_cells"] > 0 for actor in actors) and
             len({actor["instance_id"] for actor in actors}) == len(actors) and
             any(actor.get("model") == "pxf_fragment" for actor in actors) and
             any(actor.get("model") == "pxf_kestrel" for actor in actors),
             "Structural capture must contain distinct nonempty surviving aircraft and fragment owners")
    return list(captures.values())


def water_receipt(receipt: dict, terminal: dict, identity: dict, source: str) -> list:
    need(isinstance(receipt, dict) and receipt.get("complete") is True and receipt.get("suite") == "aerogenesis_ordinary_water_and_cargo" and
         receipt.get("failures") == [] and type(receipt.get("checks")) is int and receipt["checks"] > 0 and
         receipt.get("source_commit_declared") == source and receipt.get("native_runtime_sha256") == identity["native_sha256"] and
         receipt.get("source_files_sha256") == identity["water_sources_sha256"],
         "Water/cargo report lacks actual successful source/runtime custody")
    stages = inventory(receipt.get("stages"), "stage", {"ordinary_pelican_native_water", "ordinary_actual_water_cargo"}, "Water stage inventory")
    need(terminal.get("complete") is True and type(terminal.get("checks")) is int and
         terminal["checks"] == receipt["checks"] and terminal.get("failures") == [] and
         type(terminal.get("stages")) is int and terminal["stages"] == 2 and
         type(terminal.get("captures")) is int and terminal["captures"] == 2 and
         finite(receipt.get("wall_seconds")) and receipt["wall_seconds"] > 0 and terminal.get("wall_seconds") == receipt["wall_seconds"],
         "Water/cargo terminal differs from its complete receipt")
    wet = stages["ordinary_pelican_native_water"]
    need(all(type(wet.get(key)) is int and wet[key] >= minimum for key, minimum in
             (("physical_steps", 120), ("native_steps", 118), ("unique_native_samples", 60), ("wet_samples", 20))) and
         wet["native_steps"] >= wet["physical_steps"] - 2 and
         finite(wet.get("maximum_wet_area")) and wet["maximum_wet_area"] > 5 and
         finite(wet.get("maximum_upward_buoyancy_impulse")) and wet["maximum_upward_buoyancy_impulse"] > 0.01 and
         finite(wet.get("maximum_total_hydro_impulse")) and wet["maximum_total_hydro_impulse"] > 0.01,
         "PELICAN lacks actual sustained native Water interaction")
    cargo = stages["ordinary_actual_water_cargo"]
    transfer = cargo.get("last_native_transfer", {})
    need(type(cargo.get("released_units")) is int and cargo["released_units"] >= 64 and
         type(cargo.get("stock_debit")) is int and cargo["stock_debit"] == cargo["released_units"] and
         type(cargo.get("world_water_cell_increase")) is int and cargo["world_water_cell_increase"] > 0 and
         isinstance(transfer, dict) and transfer.get("operation") == "release" and
         type(transfer.get("material")) is int and transfer["material"] == 3 and
         type(transfer.get("accepted")) is int and transfer["accepted"] > 0 and
         type(transfer.get("native_water_quantity")) is int and transfer["native_water_quantity"] > 0 and
         transfer.get("ledger_closed") is True and
         finite(cargo.get("expected_body_mass_debit")) and cargo["expected_body_mass_debit"] > 0 and
         finite(cargo.get("observed_body_mass_debit")) and
         abs(cargo["observed_body_mass_debit"] - cargo["expected_body_mass_debit"]) < 0.0001,
         "Water cargo lacks acknowledged source debit and actual physical consequences")
    captures = inventory(receipt.get("rendered_captures"), "name",
                         {"pelican-native-water-contact", "nimbus-actual-water-delivery"}, "Water capture inventory")
    for name, capture in captures.items():
        need(capture.get("file") == name + ".png" and capture.get("source_commit_declared") == source and
             capture.get("native_runtime_sha256") == identity["native_sha256"] and
             capture.get("engine_binary_sha256") == identity["engine_sha256"] and
             capture.get("rapier_binary_sha256") == identity["rapier_sha256"] and
             capture.get("source_files_sha256") == identity["water_capture_sources_sha256"] and
             capture.get("actor_authority") == "completed_physics" and capture.get("all_bodies_in_view") is True and
             isinstance(capture.get("display"), str) and capture["display"] not in ("", "headless") and
             all(type(capture.get(key)) is int and capture[key] >= lower for key, lower in
                 (("physical_epoch", 1), ("physical_tick", 1), ("native_tick", 1), ("world_generation", 0),
                  ("material_revision", 0), ("upload_serial", 0))),
             "Water screenshot differs from actual source/runtime/publication")
        actors = capture.get("actors")
        proof = capture.get("water_proof")
        expected_model = "pxf_pelican" if name.startswith("pelican") else "pxf_nimbus"
        need(isinstance(actors, list) and len(actors) == 1 and isinstance(actors[0], dict) and
             actors[0].get("model") == expected_model and type(actors[0].get("instance_id")) is int and
             actors[0]["instance_id"] > 0 and type(actors[0].get("occupied_cells")) is int and actors[0]["occupied_cells"] > 0 and
             vector(capture.get("camera_origin")) and vector(capture.get("view_size")) and
             all(side > 0 for side in capture["view_size"]) and isinstance(proof, dict) and
             proof.get("qualification_sources_sha256") == identity["water_sources_sha256"],
             "Water screenshot lacks the intended actual material owner")
    return list(captures.values())


def run(args: argparse.Namespace) -> dict:
    source = os.environ.get("CYBERSAND_SOURCE_REVISION", "")
    need(re.fullmatch(r"[0-9a-f]{40}", source) is not None, "Exact source identity is required")
    args.output.mkdir(parents=True, exist_ok=False)
    identity = identities(args.godot, args.project)
    receipts = []
    for suite, variable, label in [
        (ATMOSPHERE_SUITE, "PIXELFLYERS_ATMOSPHERE_EVIDENCE", "atmosphere"),
        (DESTRUCTION_SUITE, "PIXELFLYERS_DESTRUCTION_SCREENSHOTS", "destruction"),
        (WATER_SUITE, "PIXELFLYERS_WATER_SCREENSHOTS", "water"),
    ]:
        directory = args.output / label
        directory.mkdir()
        log = directory / "application.log"
        env = os.environ | {variable: str(directory.resolve()), "PIXELFLYERS_SOURCE_COMMIT": source,
                            "PIXELFLYERS_WATER_EVIDENCE": str((directory / "receipt.json").resolve()),
                            "PIXELFLYERS_COUPLED_DESTRUCTION_EVIDENCE": str((directory / "receipt.json").resolve())}
        command = [str(args.godot.resolve()), "--path", str(args.project.resolve()),
                   "--rendering-method", "gl_compatibility", "--rendering-driver",
                   "opengl3_angle" if os.name == "nt" else "opengl3", "--render-thread", "safe",
                   "--audio-driver", "Dummy", "--script", "res://tests/pixelflyers/" + suite,
                   "--", "--pixelflyers"]
        begun = time.monotonic()
        with log.open("w", encoding="utf-8") as stream:
            process = subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, env=env, timeout=600)
        text = log.read_text(encoding="utf-8", errors="replace")
        try:
            need(process.returncode == 0, "Actual gallery application failed")
            reject_errors(text)
            receipt = json.loads((directory / "receipt.json").read_text(encoding="utf-8"))
            if label == "atmosphere":
                terminal = json_record(text, ("AEROGENESIS_ATMOSPHERE_RENDERED_RESULT ", "schema", "aerogenesis-atmosphere-rendered-v1"))
                captures = atmosphere_receipt(receipt, terminal, identity, source)
            elif label == "destruction":
                terminal = application_result("pixelflyers/" + suite, text)
                captures = destruction_receipt(receipt, terminal, identity, source)
            else:
                terminal = application_result("pixelflyers/" + suite, text)
                captures = water_receipt(receipt, terminal, identity, source)
            frames = [frame(directory / (capture["name"] + ".png"), capture) for capture in captures]
            need(identities(args.godot, args.project) == identity, "Gallery source or runtime changed during execution")
            receipts.append({"suite": suite, "passed": True, "captures": len(captures),
                             "verified_frames": frames,
                             "wall_seconds": round(time.monotonic() - begun, 6),
                             "test_sha256": sha(args.project / "tests/pixelflyers" / suite),
                             "log_sha256": sha(log), "receipt_sha256": sha(directory / "receipt.json")})
        except (ValueError, KeyError, OSError, zlib.error):
            print(text[-131072:])
            raise
    result = {"schema": "aerogenesis-gallery-qualification-v1", "passed": True,
              "source_commit": source, "native_sha256": identity["native_sha256"], "engine_sha256": identity["engine_sha256"],
              "launcher_sha256": identity["launcher_sha256"],
              "runtime_source_identities": identity,
              "cases": receipts, "scope": "Actual additional application frames; original eight-frame and focused live UI gates remain required. Owner physical Windows acceptance is HOLD."}
    (args.output / "verified.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result))
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "project", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    run(parser.parse_args())
