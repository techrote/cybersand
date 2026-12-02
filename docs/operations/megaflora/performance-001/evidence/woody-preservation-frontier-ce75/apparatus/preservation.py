#!/usr/bin/env python3
"""Preserve original colony fixtures with exact capture-time state snapshots.

Both native implementations execute the original colony recipes, ticks and
damage actions. The sole apparatus addition writes read-only physical/cell
snapshots immediately after each existing image capture. Observer-bearing
durations are never used as optimization speed claims.
"""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

import compare

BASE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
ORIGINAL = "native/tests/test_megaflora_colonies.cpp"
APPARATUS = Path("native/bench/megaflora_preservation_colonies.cpp")
GROUPS = ("surface-hanging", "wet", "kelp", "recovery")
ANCHOR = ' check(bool(out),"native colony capture write failed");'
OBSERVE = r'''
 // Read-only observation after the original native pixel capture. No tick,
 // material edit, resource injection or altered native configuration is added.
 const auto physical=w.save_physical_state();
 std::ofstream saved(dir/(name+".cyps"),std::ios::binary);
 saved.write(reinterpret_cast<const char*>(physical.data()),static_cast<std::streamsize>(physical.size()));
 if(!saved)throw std::runtime_error("preservation physical capture write failed");
 std::ofstream cells(dir/(name+".cells"),std::ios::binary);
 cells.write("CYMP1",5);
 for(const auto value:{width,height})for(unsigned byte=0;byte<4;++byte)cells.put(static_cast<char>((static_cast<unsigned>(value)>>(byte*8U))&255U));
 for(int y=0;y<height;++y)for(int x=0;x<width;++x){
  cells.put(static_cast<char>(w.stored_material(x,y)));
  const auto a=w.stored_state_a(x,y);cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));
  cells.put(static_cast<char>(w.stored_state_b(x,y)));
  const auto t=static_cast<std::uint16_t>(w.stored_temperature(x,y));
  cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
 }
 if(!cells)throw std::runtime_error("preservation canonical cell capture write failed");
'''


def observer_apparatus(original: bytes) -> bytes:
    text = original.decode()
    if text.count(ANCHOR) != 1:
        raise ValueError("Original capture observer seam changed; explicit apparatus review required")
    return text.replace(ANCHOR, ANCHOR + OBSERVE).encode()


def snapshots(directory):
    inventory = json.loads((directory / "snapshot-inventory.json").read_text())
    if not inventory:
        raise ValueError("Preservation requires original captures and physical snapshots")
    for name, row in inventory.items():
        path = directory / row["retained_as"]
        if path.parent != directory or compare.digest(path) != row["retained_sha256"]:
            raise ValueError("Retained preservation input differs: " + name)
        original = gzip.decompress(path.read_bytes())
        if len(original) != row["bytes"] or hashlib.sha256(original).hexdigest() != row["sha256"]:
            raise ValueError("Original preservation snapshot differs: " + name)
    pixels = {Path(name).stem for name in inventory if name.endswith(".ppm")}
    if not pixels or set(inventory) != {name + suffix for name in pixels for suffix in (".ppm", ".cells", ".cyps")}:
        raise ValueError("Every original capture requires physical and canonical cell snapshots")
    return inventory


def compare_captures(control, candidate):
    left, right = snapshots(control), snapshots(candidate)
    different = []
    for name in sorted(set(left) | set(right)):
        if name not in left or name not in right:
            different.append(name); continue
        if gzip.decompress((control / left[name]["retained_as"]).read_bytes()) != gzip.decompress(
                (candidate / right[name]["retained_as"]).read_bytes()):
            different.append(name)
    return dict(passed=not different, snapshot_files=len(left), mismatches=different,
                captures=[Path(name).stem for name in sorted(left) if name.endswith(".ppm")])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control-ref", default=BASE)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--candidate-root", type=Path, default=compare.ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--group", choices=GROUPS, action="append")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error("Preservation evidence is immutable; choose a new output directory")
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("Compiler was not found")
    original = subprocess.check_output(["git", "show", args.control_ref + ":" + ORIGINAL], cwd=compare.ROOT)
    candidate_original = subprocess.check_output(["git", "show", args.candidate_ref + ":" + ORIGINAL], cwd=args.candidate_root)
    if original != candidate_original:
        parser.error("Original fixture source changed between control and candidate")
    output.mkdir(parents=True)
    apparatus = output / "apparatus.cpp"; apparatus.write_bytes(observer_apparatus(original))
    (output / "original-colony-fixture.cpp").write_bytes(original)
    report = dict(schema="cybersand.megaflora-performance.preservation.v1", status="running",
        original_fixture=ORIGINAL, original_fixture_sha256=hashlib.sha256(original).hexdigest(),
        observer_apparatus_sha256=compare.digest(apparatus), physical_owner_acceptance=False,
        scope="Original native colony morphology and exact capture-time physical/cell bytes; no timing claims",
        selected_groups=args.group or list(GROUPS), builds={}, groups=[])
    try:
        sources = compare.stage_sources(output, args.control_ref, args.candidate_root, apparatus,
                                        candidate_ref=args.candidate_ref, apparatus_path=APPARATUS)
        report["source_inputs"] = sources
        binaries = {}
        for role in ("control", "candidate"):
            binaries[role], report["builds"][role] = compare.build(output, role, compiler, False, [], sources[role],
                                                                  apparatus=APPARATUS, binary_name="preservation")
            compare.write(output / "report.json", report)
        for group in report["selected_groups"]:
            row = dict(group=group, processes={}); report["groups"].append(row)
            directories = {}
            for role in ("control", "candidate"):
                directory = output / "runs" / group / role; directory.parent.mkdir(parents=True, exist_ok=True)
                log = output / (group + "-" + role + ".log")
                process = compare.execute([str(binaries[role]), str(directory), group], log, output, timeout=1800)
                row["processes"][role] = process; compare.write(output / "report.json", report)
                if process["returncode"] != 0 or not re.search(r"MEGAFLORA_COLONIES PASS checks=[1-9][0-9]*", log.read_text()):
                    raise ValueError("Original native colony fixture failed: " + group + "/" + role)
                compare.seal(directory); directories[role] = directory
            row["comparison"] = compare_captures(directories["control"], directories["candidate"])
            compare.write(output / "report.json", report)
            print(group, row["comparison"], flush=True)
        report["status"] = "passed" if all(row["comparison"]["passed"] for row in report["groups"]) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error)); raise
    finally:
        compare.write(output / "report.json", report)
    raise SystemExit(0 if report["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
