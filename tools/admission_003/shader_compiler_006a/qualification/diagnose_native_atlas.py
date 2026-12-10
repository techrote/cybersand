#!/usr/bin/env python3
"""Locate the first raw native framebuffer mismatch after original validation.

Native means the retained framebuffer representation, not the driver name.
The unchanged original comparator remains the acceptance authority. PNG parity
cannot override raw-byte differences. This diagnostic never renders a frame.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re

import numpy as np

ROOT = Path(__file__).resolve().parents[4]
COMPARATOR = ROOT / "tools/play/compare_pace003_palette_atlas.py"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def compare_and_locate(baseline, candidate):
    registration = json.loads((Path(__file__).parent / "original-registration.json").read_text())
    expected = registration["inputs"]["tools/play/compare_pace003_palette_atlas.py"]
    if sha(COMPARATOR.read_bytes()) != expected:
        raise ValueError("Original atlas comparator changed")
    spec = importlib.util.spec_from_file_location("original_atlas", COMPARATOR)
    original = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(original)
    comparison = original.compare(baseline, candidate)
    left, right = original.load(baseline), original.load(candidate)
    declarations = (ROOT / "native/include/cybersand/material.hpp").read_text()
    names = {int(value): name for name, value in re.findall(r"(?m)^\s*([A-Za-z][A-Za-z0-9_]*)\s*=\s*(\d+)\s*,", declarations)}
    rows = []
    for a, b in zip(left["frames"], right["frames"]):
        old_bytes = (baseline / a["raw_filename"]).read_bytes()
        new_bytes = (candidate / b["raw_filename"]).read_bytes()
        differing = np.flatnonzero(np.frombuffer(old_bytes, dtype="u1") != np.frombuffer(new_bytes, dtype="u1"))
        if not len(differing):
            continue
        dtype = original.RAW_RGBA_FORMATS[a["raw_format"]]
        itemsize = dtype.itemsize
        offset = int(differing[0])
        component = offset // itemsize
        pixel = component // 4
        y, x = divmod(pixel, 640)
        channel = component % 4
        component_start = component * itemsize
        old_word, new_word = old_bytes[component_start:component_start + itemsize], new_bytes[component_start:component_start + itemsize]
        old_values = np.frombuffer(old_bytes, dtype=dtype)
        new_values = np.frombuffer(new_bytes, dtype=dtype)
        tile = y // 40 * 16 + x // 40
        changed_components = np.unique(differing // itemsize)
        changed_pixels = np.unique(changed_components // 4)
        changed_tiles = sorted({(int(value) // 640 // 40) * 16 + (int(value) % 640 // 40) for value in changed_pixels})
        rows.append({"frame": a["index"], "phase": a["phase"], "time": a["time"], "blend": a["blend"],
                     "smoke_previous": a["smoke_previous"], "raw_format": a["raw_format"], "dtype": str(dtype),
                     "first_differing_byte_offset": offset, "pixel": {"x": x, "y": y}, "channel": "RGBA"[channel],
                     "component_little_endian_bits": {"baseline": "0x" + old_word[::-1].hex(), "candidate": "0x" + new_word[::-1].hex()},
                     "component_value": {"baseline": old_values[component].item(), "candidate": new_values[component].item()},
                     "atlas_tile": {"material_id": tile if tile < 132 else None,
                                    "material_name": names.get(tile) if tile < 132 else None,
                                    "local_x": x % 40, "local_y": y % 40,
                                    "scope": "Original fixture tile; shaded texel can be Empty or sample neighbouring material"},
                     "changed_bytes": len(differing), "changed_components": len(changed_components),
                     "changed_pixels": len(changed_pixels), "changed_material_tiles": changed_tiles,
                     "raw_sha256": {"baseline": a["raw_sha256"], "candidate": b["raw_sha256"]}})
    return {"schema": "cybersand.006a.native-framebuffer-diagnostic.v1", "original_comparison_passed": comparison["passed"],
            "comparator_sha256": expected, "material_name_source_sha256": sha(declarations.encode()),
            "actual_platform": left["platform"], "actual_adapter": left["video_adapter"],
            "framebuffer_scope": "Original native representation bytes, independent of whether driver is ANGLE or OpenGL",
            "first_raw_difference": rows[0] if rows else None, "differing_frames": rows,
            "original_comparison": comparison, "application_admission": False,
            "numerical_exception_granted": False}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    report = compare_and_locate(args.baseline.resolve(), args.candidate.resolve())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"original_comparison_passed": report["original_comparison_passed"],
                      "differing_frames": len(report["differing_frames"]), "first_raw_difference": report["first_raw_difference"]}))
    return int(not report["original_comparison_passed"])


if __name__ == "__main__":
    raise SystemExit(main())
