#!/usr/bin/env python3
"""Execute source-matched Water contacts, solvers and continuation comparisons."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import timing

APPARATUS = Path("native/bench/water_dispatch_compare.cpp")
SOLVERS = ("default", "serial", "yield", "pressure", "inertial", "wave")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--control-ref", default="58186571629d0eba0cd9616b14b04b60921c77a5")
    parser.add_argument("--candidate-ref", required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--sanitizers", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error("output must be new")
    output.mkdir(parents=True)
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("compiler unavailable")
    cases = [(solver, workers, chunk) for solver in SOLVERS for workers in (1, 4)
             for chunk in ((32, 48, 128) if args.full else (128,))
             if solver != "serial" or workers == 1]
    if not args.full:
        cases += [("default", workers, chunk) for workers in (1, 4) for chunk in (32, 48)]
    report = {"schema": "cybersand.material-closure-004.water-dispatch-exact.v1", "status": "registered",
              "hardware": timing.cpu(), "cases": cases, "builds": {}, "runs": [],
              "literal_pairs": 0, "trace_rows": 0, "passed_comparisons": 0,
              "physical_owner_acceptance": False, "production_timing": False,
              "scope": "All197 material contacts, native solver dispatch, signed seams, masks, coverage, epoch and supported literal restore; Wave live restore unclaimed"}
    compare.write(output / "registration.json", report)
    try:
        sources = compare.stage_sources(output, args.control_ref, ROOT, ROOT / APPARATUS,
                                         candidate_ref=args.candidate_ref, apparatus_path=APPARATUS)
        report["source_inputs"] = sources
        binaries = {}
        for role in ("control", "candidate"):
            binaries[role], receipt = compare.build(output, role, compiler, args.sanitizers, [], sources[role],
                                                     apparatus=APPARATUS, binary_name="water-dispatch-exact")
            report["builds"][role] = receipt
            compare.write(output / "report.json", report)
        for solver, workers, chunk in cases:
            group = {"solver": solver, "workers": workers, "chunk_size": chunk, "processes": {}}
            directories = {}
            for role in ("control", "candidate"):
                directory = output / "runs" / f"{solver}-w{workers}-c{chunk}-{role}"
                directory.parent.mkdir(parents=True, exist_ok=True)
                command = [str(binaries[role]), str(directory), solver, str(workers), str(chunk)]
                process = compare.execute(command, output / f"{directory.name}.log", output, timeout=600)
                group["processes"][role] = process
                directories[role] = directory
                if process["returncode"]:
                    group["status"] = "failed"
                    report["runs"].append(group)
                    raise ValueError("native fixture failed; original process retained")
            control = {p.name: p for p in directories["control"].iterdir() if p.is_file()}
            candidate = {p.name: p for p in directories["candidate"].iterdir() if p.is_file()}
            if control.keys() != candidate.keys():
                raise ValueError("source observations have different completeness")
            differences = [name for name in control if control[name].read_bytes() != candidate[name].read_bytes()]
            group.update(status="passed" if not differences else "failed", differing_files=differences,
                         literal_pairs=sum(name.endswith((".cells", ".cyps")) for name in control),
                         trace_rows=512, original_files={name: compare.digest(path) for name, path in control.items()})
            report["runs"].append(group)
            if differences:
                raise ValueError("literal source differential failed: " + ",".join(differences))
            for directory in directories.values():
                compare.seal(directory)
            report["literal_pairs"] += group["literal_pairs"]
            report["trace_rows"] += 512
            report["passed_comparisons"] += 1
            compare.write(output / "report.json", report)
            print(f"passed {solver} workers={workers} chunk={chunk} literal_pairs={group['literal_pairs']}", flush=True)
        report["status"] = "passed"
        return 0
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)


if __name__ == "__main__":
    raise SystemExit(main())
