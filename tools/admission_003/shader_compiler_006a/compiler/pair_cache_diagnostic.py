#!/usr/bin/env python3
"""Read the observed conditional-discard pair cache without altering its bytes.

This is an additive, read-only standalone diagnostic. It is not the original
angle_program_probe producer/extractor and cannot grant Main, cold, numerical,
compiler-flags or rendering qualification. The original parser continues to
refuse nondefault workarounds. This reader supports exactly its original layout
plus the observed [1, 0, 0] conditional-discard metadata, preserving and reporting
the raw triplet. It never clears the flag or rewrites input cache bytes.

Pinned ANGLE aaebda1c5a40c15340d7a01a935a7c5398443272 ShaderD3D.h declares
skipOptimization, useMaxOptimization, enableIEEEStrictness in that order.
ShaderD3D.cpp maps conditional-discard rewriting to skipOptimization for a D3D9
compiler workaround. Renderer11.cpp's default path uses O2 and reads only the
IEEE field; metadata is not an actual D3DCompile invocation/flags observation.
Exact original-O2 reproduction of each captured complete DXBC remains required.
"""
from __future__ import annotations

import argparse
import gzip
import io
import json
from pathlib import Path
import re
import struct
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(ROOT / "tools/admission_003/material_domain"),
               str(ROOT / "tools/ci")]
import angle_program_probe as original

ANGLE_COMMIT = "aaebda1c5a40c15340d7a01a935a7c5398443272"
WORKAROUND_FIELDS = ("skipOptimization", "useMaxOptimization", "enableIEEEStrictness")
PRIMARY_BLOBS = {
    "src/libANGLE/renderer/d3d/ShaderD3D.h": "c4bb1864a9e23462753bf3b651ca0c6685d0c185",
    "src/libANGLE/renderer/d3d/ShaderD3D.cpp": "67d573d7775e12e4b43d5335346faa018cd5399c",
    "src/libANGLE/renderer/d3d/d3d11/Renderer11.cpp": "9a1ba6f4a8eaa88e0996aae0ec527e98c9e55664",
}


def palette_program(data: bytes, offset: int, template: bytes) -> dict:
    """Preserve every original layout assertion; add one typed metadata form."""
    reader = original.Reader(data, offset + len(template))
    raw_workarounds = reader.take(3)
    original.require(raw_workarounds in (b"\0\0\0", b"\1\0\0"),
                     "Unregistered standalone fragment workaround triplet")
    has_discard_marker = b"#define ANGLE_USES_DISCARD_REWRITING\n" in template
    original.require(bool(raw_workarounds[0]) == has_discard_marker,
                     "Conditional-discard metadata and translated-source marker differ")
    original.require(reader.string() == b"" and reader.take(3) == b"\0\0\0",
                     "Unexpected compute shader")
    frag_depth = reader.integer()
    flags = [reader.integer() for _ in range(6)]
    original.require(frag_depth == 0 and flags[0] == 0 and all(flag in (0, 1) for flag in flags),
                     "Depth/sample-mask output unsupported")
    original.require(reader.count() == 1, "Only actual single output-key layout supported")
    value_type, name, source = reader.integer(), reader.string(), reader.string()
    location, index = reader.integer(8), reader.integer(8)
    original.require(value_type == 0x8B52 and name == source == b"out_frag_color"
                     and location == index == 0,
                     "Actual palette output key differs from pinned single float4")
    reader.string()
    vertices = []
    for _ in range(reader.count(64)):
        inputs = [reader.integer() for _ in range(reader.count(64))]
        binary = reader.take(reader.count(original.MAX_FILE))
        parsed = original.dxbc(binary)
        original.require(parsed["stage"] == "vertex", "Vertex executable stage mismatch")
        vertices.append({"inputs": inputs, "binary": binary, "identity": parsed})
    pixels = []
    for _ in range(reader.count(64)):
        outputs = [reader.integer() for _ in range(reader.count(16))]
        original.require(outputs == [0x8CE0], "Pixel output signature is not actual COLOR_ATTACHMENT0")
        original.require(reader.count() == 0, "Image2D dynamic binding is unsupported")
        binary = reader.take(reader.count(original.MAX_FILE))
        parsed = original.dxbc(binary)
        original.require(parsed["stage"] == "pixel", "Pixel executable stage mismatch")
        pixels.append({"outputs": outputs, "binary": binary, "identity": parsed})
    original.require(vertices and pixels, "Program has no complete vertex/pixel executables")
    original.require(template.count(original.OUTPUT_STUB) == 1,
                     "Output substitution marker is absent or ambiguous")
    output = (b"struct PS_OUTPUT\n{\n    float4 out_frag_color : SV_TARGET0;\n};\n\n"
              b"PS_OUTPUT generateOutput()\n{\n    PS_OUTPUT output;\n"
              b"    output.out_frag_color = out_frag_color;\n    return output;\n}\n")
    reconstructed = template.replace(original.OUTPUT_STUB, output)
    original.require(b"@@" not in reconstructed, "Other dynamic HLSL stubs remain unresolved")
    return {"template": template, "reconstructed": reconstructed,
            "vertices": vertices, "pixels": pixels, "fragment_flags": flags,
            "fragment_workarounds_raw": list(raw_workarounds),
            "fragment_workarounds": dict(zip(WORKAROUND_FIELDS, map(bool, raw_workarounds))),
            "conditional_discard_marker": has_discard_marker,
            "actual_compile_flags_observed": False,
            "application_admission": False, "rendering_qualification": False}


def extract_cache(data: bytes) -> list[dict]:
    programs = []
    for match in re.finditer(rb"struct PS_INPUT\n", data):
        offset = match.start()
        if offset < 8:
            continue
        length = struct.unpack_from("<Q", data, offset - 8)[0]
        if length > original.MAX_FILE or offset + length > len(data):
            continue
        template = data[offset:offset + length]
        if b"f_m_material_colour" not in template:
            continue
        programs.append(palette_program(data, offset, template))
    original.require(len(programs) <= 1, "Multiple palette templates in one cache entry")
    return programs


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--archive-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    archive = args.archive.read_bytes()
    original.require(original.sha(archive) == args.archive_sha256, "Provider archive bytes changed")
    args.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.006a.standalone-pair-cache-diagnostic.v1",
              "status": "running", "archive_sha256": args.archive_sha256,
              "archive_bytes": len(archive), "angle_commit": ANGLE_COMMIT,
              "primary_blobs": PRIMARY_BLOBS, "entries": [], "programs": [],
              "scope": "Unqualified raw-cache analysis; input producer success is not asserted",
              "application_admission": False, "rendering_qualification": False,
              "actual_compile_flags_observed": False}
    expanded_total = 0
    with zipfile.ZipFile(io.BytesIO(archive)) as bundle:
        names = bundle.namelist()
        original.require(len(names) == len(set(names)), "Duplicate archive members")
        for item in bundle.infolist():
            if not item.filename.endswith(".cache") or "/EGL/" not in item.filename:
                continue
            original.require(item.file_size <= original.MAX_FILE, "Compressed cache exceeded bound")
            compressed = bundle.read(item)
            with gzip.GzipFile(fileobj=io.BytesIO(compressed)) as stream:
                raw = stream.read(original.MAX_EXPANDED + 1)
            original.require(len(raw) <= original.MAX_EXPANDED, "Expanded cache exceeded bound")
            expanded_total += len(raw)
            original.require(expanded_total <= original.MAX_TOTAL, "Expanded archive caches exceeded bound")
            entry = {"member": item.filename, "compressed_sha256": original.sha(compressed),
                     "compressed_bytes": len(compressed), "expanded_sha256": original.sha(raw),
                     "expanded_bytes": len(raw)}
            programs = extract_cache(raw)
            entry["palette_programs"] = len(programs)
            report["entries"].append(entry)
            for program in programs:
                directory = args.output / ("program-%03d" % len(report["programs"]))
                directory.mkdir()
                row = {key: value for key, value in program.items()
                       if key not in ("template", "reconstructed", "vertices", "pixels")}
                row.update(cache_member=item.filename, directory=directory.name)
                for key, name in (("template", "template.hlsl"), ("reconstructed", "input.hlsl")):
                    path = directory / name
                    path.write_bytes(program[key])
                    row[key] = original.identity(path)
                for kind in ("vertices", "pixels"):
                    row[kind] = []
                    for index, part in enumerate(program[kind]):
                        path = directory / (kind + "-%d.dxbc" % index)
                        path.write_bytes(part["binary"])
                        row[kind].append({**part["identity"], "file": path.name,
                                          "layout": part.get("inputs", part.get("outputs"))})
                report["programs"].append(row)
    report.update(status="decoded standalone raw caches; unqualified",
                  expanded_total_bytes=expanded_total,
                  program_count=len(report["programs"]))
    (args.output / "diagnostic.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"status": report["status"], "program_count": report["program_count"],
                      "receipt": str(args.output / "diagnostic.json")}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
