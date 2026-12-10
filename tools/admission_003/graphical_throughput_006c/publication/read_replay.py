#!/usr/bin/env python3
"""Read raw 006C Main replay evidence without treating it as original admission."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import statistics
from collections import Counter
from pathlib import Path

ENGINE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
INPUT = "5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
SELECTORS = ["ExactMaterialUpload.enabled",
             "PaletteMaterialDomainCertificate.exact_upload_enabled",
             "VapourSourceCertificate._native_scan_requested"]
FACTORIAL_ORDER = ["literal", "scan", "both", "upload", "scan", "upload", "literal", "both",
                   "upload", "both", "scan", "literal", "both", "literal", "upload", "scan"]


def distribution(values: list[float]) -> dict:
    ordered = sorted(values)
    assert ordered and all(math.isfinite(value) and value >= 0 for value in ordered)
    return {"n": len(ordered), "mean": statistics.mean(ordered),
            "p50": statistics.median(ordered),
            "p95": ordered[math.ceil(len(ordered) * .95) - 1],
            "p99": ordered[math.ceil(len(ordered) * .99) - 1], "worst": ordered[-1]}


def read(directory: Path, input_path: Path | None = None) -> dict:
    path = directory / "main-publication-replay.json"
    encoded = path.read_bytes()
    data = json.loads(encoded)
    errors: list[str] = []

    def require(condition: bool, why: str) -> None:
        if not condition:
            errors.append(why)

    require(data["schema"] == "cybersand.006c.main-publication-replay.v1", "schema")
    require(data["failures"] == [] and data["checks"] > 0, "all executed assertions")
    require(data["engine"]["hash"] == ENGINE, "exact inspected engine")
    require(data["input_sha256"] == INPUT, "authentic complete projected input")
    require(data.get("selectors_changed") == SELECTORS, "recognized publication selector schema")
    observer = directory / "observer-source.gd"
    require(observer.is_file() and hashlib.sha256(observer.read_bytes()).hexdigest()
            == data["source_identity"]["probe_sha256"], "independent executed observer source")
    for filename in ("main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
                     "vapour_source_certificate.gd"):
        source = directory / "source" / filename
        require(source.is_file() and hashlib.sha256(source.read_bytes()).hexdigest()
                == data["source_identity"]["res://scripts/" + filename], f"executed source {filename}")
    require(data["original_acceptance"] is False and data["physical_acceptance"] is False
            and data["mature_native_reconstruction"] is False and data["gpu_timing"] is False,
            "scope boundaries")
    if input_path is not None:
        payload = input_path.read_bytes()
        require(len(payload) == 4194304 and hashlib.sha256(payload).hexdigest() == INPUT,
                "independent original input bytes")
    before, after = data["native_before"], data["native_after"]
    require(data["census_before"] == data["census_after"], "complete native material census")
    require(before["paused"] and after["paused"] and data["native_ticks_in_replay"] == 0,
            "paused zero-native-work population")
    for key in ("tick", "generation", "revision", "uploaded_serial"):
        require(before[key] == after[key], f"native/ACK conservation: {key}")
    rows, blocks = data["rows"], data["blocks"]
    names = [row.get("arm", "both" if row["candidate"] else "literal") for row in rows]
    factorial = set(names) == {"literal", "scan", "upload", "both"}
    require(set(names) in ({"literal", "both"}, {"literal", "scan", "upload", "both"}),
            "recognized complete arm population")
    require(len(rows) == (512 if factorial else 256), "complete measured population")
    require(len(blocks) == (16 if factorial else 8), "complete block population")
    require([block["block"] for block in blocks] == list(range(16 if factorial else 8)),
            "unique ordered block identities")
    expected_order = FACTORIAL_ORDER if factorial else ["literal", "both", "both", "literal"] * 2
    require([block.get("arm", "both" if block["candidate"] else "literal") for block in blocks]
            == expected_order, "balanced fixed arm order")
    require(set(row["block"] for row in rows) == set(range(len(blocks))), "every sample has a block")
    require(all(count == 128 for count in Counter(names).values()), "equal per-arm publication count")
    require(len({(row["block"], row["index"]) for row in rows}) == len(rows), "unique measurements")
    previous_process = previous_rendered = -1
    for index, row in enumerate(rows):
        arm = names[index]
        for key, native_key in (("native_tick", "tick"), ("world_generation", "generation"),
                                ("native_revision", "revision")):
            require(row[key] == before[native_key], f"fixed native identity at sample {index}")
        require(row["process_frame"] > previous_process and row["rendered_frame"] > previous_rendered,
                f"actual process/render progression at sample {index}")
        previous_process, previous_rendered = row["process_frame"], row["rendered_frame"]
        exact = arm in {"upload", "both"}
        require(row["publication"].get("exact_upload_reused", False) == exact,
                f"actual transfer route at sample {index}")
        require(row["publication"]["submitted_bytes"] == (0 if exact else 4194304),
                f"complete submitted byte count at sample {index}")
        require(row["native_scan"]["native_requested"] == (arm in {"scan", "both"}),
                f"actual scanner route at sample {index}")
    for block in blocks:
        for boundary in (block["before"], block["after"]):
            require(boundary["paused"], f"paused native owner at block {block['block']}")
            for key in ("tick", "generation", "revision", "uploaded_serial"):
                require(boundary[key] == before[key], f"block native/ACK conservation: {block['block']} {key}")
        selected = [row for row in rows if row["block"] == block["block"]]
        require(all(row.get("arm", "both" if row["candidate"] else "literal")
                    == block.get("arm", "both" if block["candidate"] else "literal") for row in selected),
                f"block arm custody {block['block']}")
        require(sorted(row["index"] for row in selected) == list(range(32)),
                f"complete ordered block {block['block']}")
        for kind in ("frame", "emission"):
            resource = block[kind]
            extent = resource["size"]
            require(resource["format"] == 11 and len(extent) == 2
                    and all(isinstance(value, int) and value > 0 for value in extent)
                    and resource["bytes"] == extent[0] * extent[1] * 16,
                    f"complete RGBAF raw {kind} {block['block']}")
            require(extent == blocks[0][kind]["size"], f"fixed raw {kind} extent {block['block']}")
            if kind == "frame":
                require(extent == [1600, 900], f"authored Main viewport {block['block']}")
            relative = Path(resource["file"])
            bounded = (not relative.is_absolute() and ".." not in relative.parts
                       and (directory / relative).resolve().is_relative_to(directory.resolve()))
            require(bounded, "bounded evidence path")
            if not bounded:
                continue
            raw = (directory / relative).read_bytes()
            require(len(raw) == resource["bytes"] and hashlib.sha256(raw).hexdigest() == resource["sha256"],
                    f"independent raw {kind} {block['block']}")
    report = {"schema": "cybersand.006c.main-replay-independent-reader.v1",
              "evidence_sha256": hashlib.sha256(encoded).hexdigest(), "errors": errors,
              "passed": not errors, "scope": data["scope"], "original_acceptance": False,
              "gpu_timing": False, "physical_gpu": False, "native_ticks_in_replay": 0,
              "same_native_census": data["census_before"] == data["census_after"],
              "all_emission_raw_equal": len({block["emission"]["sha256"] for block in blocks}) == 1,
              "all_final_main_raw_equal": len({block["frame"]["sha256"] for block in blocks}) == 1,
              "percentiles": "p50 median; p95/p99 nearest rank ceil(n*p)-1; elapsed times not GPU durations",
              "arms": {}}
    units_file = directory / "process-units.json"
    units = json.loads(units_file.read_text()) if units_file.exists() else {}
    for name in dict.fromkeys(names):
        selected = [row for row, arm in zip(rows, names) if arm == name]
        arm = {key: distribution([row[key] for row in selected])
               for key in ("publication_usec", "frame_interval_usec", "memory_bytes")}
        for key in ("image_patch_usec", "content_cache_usec", "backend_submit_usec"):
            arm[key] = distribution([row["publication"][key] for row in selected])
        arm["submitted_bytes_total"] = sum(row["publication"]["submitted_bytes"] for row in selected)
        arm_blocks = [block for block in blocks
                      if block.get("arm", "both" if block["candidate"] else "literal") == name]
        if units and all(block["before"].get("process_resources") and block["after"].get("process_resources")
                         for block in arm_blocks):
            cpu = []
            resident = []
            for block in arm_blocks:
                first, last = block["before"]["process_resources"], block["after"]["process_resources"]
                ticks = sum(last[key] - first[key] for key in ("user_cpu_ticks", "system_cpu_ticks"))
                require(ticks >= 0, "monotone process CPU accounting")
                cpu.append(ticks / units["clock_ticks_per_second"])
                resident.extend(row["resident_pages"] * units["page_bytes"] for row in (first, last))
            arm["process_cpu_seconds_per_block"] = distribution(cpu)
            arm["observed_boundary_resident_bytes"] = distribution(resident)
            arm["cpu_scope"] = "all process threads, each block's 4 warmup + 32 measured publications + two full material readbacks; excludes final/emission file capture"
        else:
            arm["cpu_scope"] = "not measured"
        report["arms"][name] = arm
    report["passed"] = not errors
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--input", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = read(args.directory, args.input)
    text = json.dumps(result, indent=2) + "\n"
    if args.output:
        args.output.write_text(text)
    print(text)
    raise SystemExit(0 if result["passed"] else 1)
