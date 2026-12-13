#!/usr/bin/env python3
"""Run original monumental woody specimens with exact capture-time state.

The original authored recipes, dimensions, single seeds, finite soil and
32,768-tick horizon remain unchanged. The sole apparatus insertion observes
physical/canonical bytes after each existing native image capture. Its elapsed
times are observer-bearing and are never optimisation speed evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

import compare
import preservation

BASE = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
ORIGINAL = "native/bench/megaflora002_woody.cpp"
APPARATUS = Path("native/bench/megaflora_preservation_woody.cpp")
SPECIMENS = {
    "oak": dict(material=167, width=256, height=768, ground=640, cells=18799, aerial_height=249),
    "redwood": dict(material=186, width=512, height=1024, ground=880, cells=58323, aerial_height=744),
    "banyan": dict(material=187, width=512, height=1024, ground=880, cells=36214, aerial_height=210),
    "willow": dict(material=188, width=512, height=1024, ground=880, cells=17950, aerial_height=146),
}
ANCHOR = '    if(!f) throw std::runtime_error("native capture write failed");'
OBSERVE = r'''
    // Read-only observation after the original native image. No extra tick,
    // edit, resource, altered seed or changed simulation configuration.
    const auto physical=world.save_physical_state();
    auto physical_path=path;physical_path.replace_extension(".cyps");
    std::ofstream saved(physical_path,std::ios::binary);
    saved.write(reinterpret_cast<const char*>(physical.data()),static_cast<std::streamsize>(physical.size()));
    if(!saved)throw std::runtime_error("woody preservation physical write failed");
    auto cells_path=path;cells_path.replace_extension(".cells");
    std::ofstream cells(cells_path,std::ios::binary);
    cells.write("CYMP1",5);
    for(const auto value:{w,h})for(unsigned byte=0;byte<4;++byte)
        cells.put(static_cast<char>((static_cast<unsigned>(value)>>(byte*8U))&255U));
    for(int y=0;y<h;++y)for(int x=0;x<w;++x){
        cells.put(static_cast<char>(world.stored_material(x,y)));
        const auto a=world.stored_state_a(x,y);cells.put(static_cast<char>(a&255U));cells.put(static_cast<char>(a>>8U));
        cells.put(static_cast<char>(world.stored_state_b(x,y)));
        const auto t=static_cast<std::uint16_t>(world.stored_temperature(x,y));
        cells.put(static_cast<char>(t&255U));cells.put(static_cast<char>(t>>8U));
    }
    if(!cells)throw std::runtime_error("woody preservation canonical write failed");
'''


def observer_apparatus(original: bytes) -> bytes:
    source = original.decode()
    if source.count(ANCHOR) != 1:
        raise ValueError("Original woody capture seam changed; explicit apparatus review required")
    return source.replace(ANCHOR, ANCHOR + OBSERVE).encode()


def measurements(log: Path, material: int) -> list[dict]:
    rows = [json.loads(line.split(" ", 1)[1]) for line in log.read_text().splitlines()
            if line.startswith("MEGAFLORA002_WOODY ")]
    if len(rows) != 6 or [row["tick"] for row in rows] != [128, 512, 2048, 4096, 8192, 32768]:
        raise ValueError("Original woody observation horizon was incomplete")
    if any(row["id"] != material for row in rows):
        raise ValueError("Original woody specimen material changed")
    return rows


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control-ref", default=BASE)
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--candidate-root", type=Path, default=compare.ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--specimen", choices=SPECIMENS, action="append")
    parser.add_argument("--workers", type=int, default=1)
    args = parser.parse_args()
    if not 1 <= args.workers <= 16:
        parser.error("Original woody worker range is one to sixteen")
    output = args.output.resolve()
    if output.exists():
        parser.error("Preservation evidence is immutable; choose a fresh output directory")
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("Compiler was not found")
    original = subprocess.check_output(["git", "show", args.control_ref + ":" + ORIGINAL], cwd=compare.ROOT)
    candidate_original = subprocess.check_output(["git", "show", args.candidate_ref + ":" + ORIGINAL], cwd=args.candidate_root)
    if candidate_original != original:
        parser.error("Original woody fixture differs between source checkpoints")
    output.mkdir(parents=True)
    apparatus = output / "apparatus.cpp"
    apparatus.write_bytes(observer_apparatus(original))
    (output / "original-woody-fixture.cpp").write_bytes(original)
    report = dict(schema="cybersand.megaflora-performance.woody-preservation.v1", status="running",
        original_fixture=ORIGINAL, original_fixture_sha256=hashlib.sha256(original).hexdigest(),
        observer_apparatus_sha256=compare.digest(apparatus),
        driver_sha256=compare.digest(Path(__file__)),
        shared_compare_sha256=compare.digest(Path(compare.__file__)),
        shared_preservation_sha256=compare.digest(Path(preservation.__file__)),
        physical_owner_acceptance=False,
        scope="Original long-horizon woody morphology and exact physical/canonical bytes; observer timings are not speed claims",
        workers=args.workers, ticks=32768, selected_specimens=args.specimen or list(SPECIMENS),
        builds={}, specimens=[])
    try:
        sources = compare.stage_sources(output, args.control_ref, args.candidate_root, apparatus,
                                        candidate_ref=args.candidate_ref, apparatus_path=APPARATUS)
        report["source_inputs"] = sources
        binaries = {}
        for role in ("control", "candidate"):
            binaries[role], report["builds"][role] = compare.build(output, role, compiler, False, [], sources[role],
                                                                  apparatus=APPARATUS, binary_name="woody-preservation")
            compare.write(output / "report.json", report)
        for name in report["selected_specimens"]:
            specimen = SPECIMENS[name]
            row = dict(name=name, original_fixture=specimen, processes={}, observations={})
            report["specimens"].append(row)
            directories = {}
            for role in ("control", "candidate"):
                directory = output / "runs" / name / role
                directory.parent.mkdir(parents=True, exist_ok=True)
                log = output / (name + "-" + role + ".log")
                command = [str(binaries[role]), str(directory), "32768", str(specimen["width"]),
                           str(specimen["height"]), str(specimen["ground"]), str(specimen["material"]),
                           "0", str(args.workers)]
                row["processes"][role] = compare.execute(command, log, output, timeout=1800)
                compare.write(output / "report.json", report)
                if row["processes"][role]["returncode"] != 0:
                    raise ValueError("Original woody fixture failed: " + name + "/" + role)
                row["observations"][role] = measurements(log, specimen["material"])
                compare.seal(directory)
                directories[role] = directory
            row["comparison"] = preservation.compare_captures(directories["control"], directories["candidate"])
            row["historical_morphology_retained"] = all(
                row["observations"][role][-1]["cells"] == specimen["cells"] and
                row["observations"][role][-1]["aerial_height"] == specimen["aerial_height"]
                for role in ("control", "candidate"))
            compare.write(output / "report.json", report)
            print(name, row["comparison"], "historical morphology", row["historical_morphology_retained"], flush=True)
        report["status"] = "passed" if all(row["comparison"]["passed"] for row in report["specimens"]) else "failed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)
    raise SystemExit(0 if report["status"] == "passed" else 1)


if __name__ == "__main__":
    main()
