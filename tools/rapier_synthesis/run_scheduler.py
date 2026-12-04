#!/usr/bin/env python3
"""Source-bound scheduler qualification; negative controls run in bounded children."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import platform
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = ROOT / "research" / "rapier-synthesis-001"
SCHEDULER = FIXTURE / "scheduler"
CONTROLS = FIXTURE / "r01-controls"

def sha256(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def decode(value):
    return value.decode("utf-8", "replace") if isinstance(value, bytes) else (value or "")

def run(command, timeout, env=None):
    start = time.monotonic()
    try:
        process = subprocess.run([str(item) for item in command], cwd=ROOT, env=env,
                                 capture_output=True, timeout=timeout)
        return dict(command=[str(x) for x in command], returncode=process.returncode,
                    timed_out=False, elapsed_seconds=time.monotonic() - start,
                    stdout=decode(process.stdout), stderr=decode(process.stderr))
    except subprocess.TimeoutExpired as error:
        return dict(command=[str(x) for x in command], returncode=None, timed_out=True,
                    elapsed_seconds=time.monotonic() - start,
                    stdout=decode(error.stdout), stderr=decode(error.stderr))

def persist(path, result):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + ".partial")
    temporary.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cargo", default="cargo")
    parser.add_argument("--target-dir", type=Path, default=SCHEDULER / "target")
    parser.add_argument("--backend", choices=("baseline", "modern"), default="baseline")
    parser.add_argument("--skip-build", action="store_true")
    args = parser.parse_args()
    target = args.target_dir.resolve()
    target.mkdir(parents=True, exist_ok=True)
    environment = dict(os.environ)
    environment["CARGO_BUILD_JOBS"] = "2"
    environment["CARGO_INCREMENTAL"] = "0"
    source = run(["git", "rev-parse", "HEAD"], 10)
    inputs = sorted([*SCHEDULER.rglob("*.rs"), SCHEDULER / "Cargo.toml",
                     SCHEDULER / "Cargo.lock", *CONTROLS.rglob("*.rs"),
                     CONTROLS / "Cargo.toml", CONTROLS / "Cargo.lock",
                     CONTROLS / "ownership_run.py", Path(__file__).resolve()])
    # Never include generated target contents in the input manifest.
    inputs = [p for p in inputs if not p.is_relative_to(target)]
    result = dict(schema="cybersand-rapier-synthesis-scheduler-v1",
                  scope="Actual Parry BVH alternative and unchanged R01 scheduler controls; no production backend replacement or Godot lifecycle claim",
                  platform=platform.platform(), python=sys.version,
                  source_revision=source["stdout"].strip() if source["returncode"] == 0 else None,
                  backend=args.backend,
                  source_files={p.relative_to(ROOT).as_posix(): sha256(p) for p in inputs},
                  build_records=[], cases=[], all_passed=False)
    persist(args.output, result)
    if not args.skip_build:
        commands = [
            [args.cargo, "build", "--release", "--locked", "--manifest-path",
             SCHEDULER / "Cargo.toml", "--target-dir", target,
             "--no-default-features", "--features", args.backend],
            [args.cargo, "build", "--release", "--locked", "--manifest-path",
             CONTROLS / "Cargo.toml", "--target-dir", target, "--bin", "ownership_witness"],
        ]
        for command in commands:
            record = run(command, 1200, environment)
            result["build_records"].append(record)
            persist(args.output, result)
            if record["returncode"] != 0 or record["timed_out"]:
                print(record["stderr"], file=sys.stderr, flush=True)
                return 1
    suffix = ".exe" if os.name == "nt" else ""
    binary = target / "release" / ("cybersand-rapier-synthesis-scheduler" + suffix)
    control = target / "release" / ("ownership_witness" + suffix)
    if not binary.is_file() or not control.is_file():
        raise SystemExit("Expected compiled binaries are missing; --skip-build needs both binaries")
    result["binaries"] = {binary.name: sha256(binary), control.name: sha256(control)}
    cases = [("equivalence", n, workers) for workers in (1, 2, 4, 6)
             for n in (0, 1, 32, 64, 512, 2048, 2049, 8192, 32768)]
    cases += [("pending-contamination", n, workers)
              for workers in (1, 2, 4, 6) for n in (512, 8192)]
    cases += [(name, n, 2) for name in ("running-contamination", "identities-cancellation",
                                       "failure-drop") for n in (512, 8192)]
    cases += [("serial-worlds", 64, workers) for workers in (1, 2, 6)]
    for name, n, workers in cases:
        record = run([binary, name, n, workers], 45, environment)
        record.update(case=name, leaves=n, workers=workers, timeout_seconds=45,
                      expected="pass")
        lines = record["stdout"].splitlines()
        payloads = [line[7:] for line in lines if line.startswith("RESULT ")]
        payload = None
        if len(payloads) == 1:
            try:
                payload = json.loads(payloads[0])
            except json.JSONDecodeError:
                pass
        stderr_ok = "INJECTED_KERNEL_FAILURE" in record["stderr"] if name == "failure-drop" else not record["stderr"]
        record["oracle_pass"] = bool(record["returncode"] == 0 and not record["timed_out"]
                                     and lines and lines[-1] == "RETURNED"
                                     and payload and payload.get("case") == name
                                     and payload.get("backend") == {
                                         "baseline": "rapier2d-0.35.1/parry2d-0.30.2",
                                         "modern": "rapier2d-0.36.1/parry2d-0.31.1",
                                     }[args.backend]
                                     and stderr_ok)
        record["measurement"] = payload
        result["cases"].append(record)
        persist(args.output, result)
        print("SYNTHESIS_SCHEDULER " + json.dumps(
            {k: record[k] for k in ("case", "leaves", "workers", "elapsed_seconds", "oracle_pass")}),
            flush=True)
    control_output = args.output.with_name(args.output.stem + "-r01-controls.json")
    control_record = run([sys.executable, CONTROLS / "ownership_run.py",
                          "--binary", control, "--output", control_output], 120, environment)
    result["r01_execution"] = control_record
    result["r01_controls"] = json.loads(control_output.read_text(encoding="utf-8")) if control_output.is_file() else None
    result["r01_original_source"] = {
        "repository": "techrote/cybersand",
        "commit": "36676c8747808c64746dc234f3754534adb296fd",
        "original_prefix": "research/rapier-renaissance-r01",
        "copied_files_unchanged": ["Cargo.toml", "Cargo.lock", "src/bin/ownership_witness.rs", "ownership_run.py"],
        "scope": "Original 19-case exact Rayon/Crossbeam dependency controls; four expected phase-verified child timeouts are negative evidence",
    }
    cross_worker = []
    for leaves in (0, 1, 32, 64, 512, 2048, 2049, 8192, 32768):
        rows = [r for r in result["cases"] if r["case"] == "equivalence" and r["leaves"] == leaves]
        states = [tuple(r["measurement"].get("state_sha256", [])) for r in rows if r["oracle_pass"]]
        cross_worker.append(dict(leaves=leaves, workers=[1, 2, 4, 6],
                                 oracle_pass=len(states) == 4 and len(set(states)) == 1))
    claim_results = []
    for leaves in (512, 8192):
        rows = [r for r in result["cases"] if r["case"] in
                ("pending-contamination", "running-contamination") and r["leaves"] == leaves]
        hashes = [r["measurement"].get("state_sha256") for r in rows if r["oracle_pass"]]
        claim_results.append(dict(leaves=leaves, forced_winners=["joiner", "worker"],
                                  oracle_pass=len(hashes) == 5 and len(set(hashes)) == 1))
    result["cross_worker_equivalence"] = cross_worker
    result["claim_result_equivalence"] = claim_results
    result["all_passed"] = (all(r["oracle_pass"] for r in result["cases"])
                            and all(r["oracle_pass"] for r in cross_worker + claim_results)
                            and control_record["returncode"] == 0
                            and bool(result["r01_controls"])
                            and all(r["oracle_pass"] for r in result["r01_controls"]["records"]))
    result["limits"] = [
        "Parry tree equality is complete same-version Debug-state equality plus independent leaf AABB checks; not full Rapier trajectory or event equality.",
        "The alternative preserves flags and uses actual optimize_incremental/refit_without_resolve. It is not wired into the selected addon.",
        "Claimed serial execution assumes OS progress and bounded input; a running kernel is not forcibly cancellable.",
        "Result routing excludes stale World/generation/target values; this fixture does not create Godot Worlds.",
        "Kernel timings exclude application stepping and publication, run serial first, and do not establish whole-application speedup.",
        "R01 controls preserve their original lock. The BVH graph is separately pinned from #808 core laboratory, including its later Crossbeam patch versions.",
    ]
    persist(args.output, result)
    print(json.dumps(dict(all_passed=result["all_passed"], bvh_cases=len(result["cases"]),
                          r01_cases=len(result["r01_controls"]["records"]) if result["r01_controls"] else 0)))
    return 0 if result["all_passed"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
