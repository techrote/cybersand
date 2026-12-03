#!/usr/bin/env python3
"""Auxiliary GCC13 comparison of the unchanged original forest512 fixture.

This does not change the selected architecture, the registered pinned-control
campaign, any native window or threshold, or production admission.
"""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SELECTED = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
OUTLINES = {
    "full": "fd79cd34e85d243d6f8a74206ed54ef21a0695d5",
    "miss": "6a1bc90879eeeb3e7f29f0c3b33af857f622c1b3",
}
HELPER_SOURCE = "4b442c2cef94cd9b9cfb892ac838e5eaf7965203"
CASE = "botanical-forest-512x512"
APPARATUS = "native/bench/megaflora_scale.cpp"
APPARATUS_SHA256 = "c67ef016aa2474f53a66c606816de9505355a437674690ffe49988889dc0320c"
WORKFLOW = ".github/workflows/material-outline-forest.yml"
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import atlas
import compare
import delivery_contract as custody
import review
import timing
import tail_causality as execution

if not __debug__:
    raise RuntimeError("The auxiliary observer requires assertions enabled")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git_bytes(*args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=ROOT)


def git(*args: str) -> str:
    return git_bytes(*args).decode().strip()


def now() -> str:
    return datetime.now(timezone.utc).isoformat()


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def validate_sources(report: dict, candidate: str, matched: Path) -> dict:
    sources, builds = report["source_inputs"], report["builds"]
    apparatus = git_bytes("show", SELECTED + ":" + APPARATUS)
    if sha(apparatus) != APPARATUS_SHA256 or apparatus != git_bytes("show", candidate + ":" + APPARATUS):
        raise ValueError("The fixed original scale apparatus changed")
    if sources["apparatus_path"] != APPARATUS or sources["apparatus_sha256"] != APPARATUS_SHA256:
        raise ValueError("The retained apparatus receipt changed")
    for role, source in (("control", SELECTED), ("candidate", candidate)):
        receipt, build = sources[role], builds[role]
        inputs = custody.committed_inputs(ROOT, source)
        if (receipt["commit"] != source or receipt["dirty"] is not False
                or receipt["tree"] != git("rev-parse", source + "^{tree}")
                or receipt["inputs"] != inputs
                or receipt["native_inputs_sha256"] != sha(json.dumps(inputs, sort_keys=True).encode())):
            raise ValueError("Auxiliary native source custody differs: " + role)
        if (build["source"] != receipt or build["apparatus"] != APPARATUS
                or build["apparatus_sha256"] != APPARATUS_SHA256
                or build["sanitizers"] is not False
                or build["flags"] != compare.compiler_flags(False, False, [])
                or len(build["processes"]) != len(compare.CORE) + 1
                or not all(custody.successful(p) for p in build["processes"])):
            raise ValueError("Auxiliary native build custody differs: " + role)
        for process in build["processes"]:
            path = matched / "build" / role / Path(process["log"]).name
            if compare.digest(path) != process["log_sha256"]:
                raise ValueError("Original build log changed: " + role)
    for field in ("compiler", "flags", "sanitizers", "static_msvc_runtime"):
        if builds["control"][field] != builds["candidate"][field]:
            raise ValueError("The roles use different compiler configurations")
    return sources


def reread(matched: Path, candidate: str) -> dict:
    report, groups = atlas.matched_report(matched / "report.json")
    validate_sources(report, candidate, matched)
    if (report["cases"] != [CASE] or report["workers"] != [1]
            or report["abba_blocks"] != 1 or report["native_budget_seconds"] != 600
            or len(groups) != 1):
        raise ValueError("Original fixture, budget or bounded comparison scope changed")
    group = groups[0]
    if group["case"] != CASE or group["workers"] != 1:
        raise ValueError("Unexpected native comparison group")
    if ([r["role"] for r in group["runs"]] != ["control", "candidate", "candidate", "control"]
            or [r["sequence"] for r in group["runs"]] != list(range(4))):
        raise ValueError("Original ABBA order is incomplete or changed")
    ledgers = []
    for run in group["runs"]:
        role, sequence, process = run["role"], run["sequence"], run["process"]
        log = matched / f"{CASE}-w1-{sequence}-{role}.log"
        if compare.digest(log) != process["log_sha256"]:
            raise ValueError("Original native process log changed")
        source = SELECTED if role == "control" else candidate
        expected = ["--case", CASE, "--workers", "1", "--seconds", "600",
                    "--source-label", source, "--profile", "botanical"]
        if process["command"][2:] != expected:
            raise ValueError("Executed original fixture arguments changed")
        directory = matched / "runs" / f"{CASE}-w1" / f"{sequence}-{role}" / CASE
        if directory.is_dir():
            ledgers.append(review.work_ledger(directory))
            run["observed_worker_distribution"] = review.worker_participation(directory)
        result = run["result"]
        if "summary" in result:
            s = result["summary"]
            if (s["width"] != 512 or s["height"] != 512 or s["planned_ticks"] != 32768
                    or s["native_budget_seconds"] != 600 or s["configured_workers"] != 1):
                raise ValueError("Native summary does not describe the original fixture")
        if result.get("complete") and result["all"]["observed_workers_maximum"] != 1:
            raise ValueError("Actual one-worker participation was not observed")
    all_work_equal = (len(ledgers) == 4 and all(x == ledgers[0] for x in ledgers[1:]))
    if group["qualified_comparison"] and not all_work_equal:
        raise ValueError("Complete windows change biological or scheduled work")
    group["all_tick_biological_scheduling_work_equal"] = all_work_equal
    return {
        "schema": "cybersand.material-convergence.outline-forest-reread.v1",
        "comparison_reference_source": SELECTED, "candidate_source": candidate,
        "original_status": report["status"], "source_inputs": report["source_inputs"],
        "builds": report["builds"], "hardware": report["hardware"],
        "groups": groups, "source_build_log_raw_and_work_custody_verified": True,
        "registered_control_campaign_replaced": False, "primary_source_changed": False,
        "physical_owner_acceptance": False,
        "scope": "Auxiliary selected-versus-outline comparison only. The registered pinned867 campaign and all previous negative evidence remain unchanged.",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--variant", choices=tuple(OUTLINES), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        raise ValueError("Use a fresh output directory; prior evidence must not be overwritten")
    output.mkdir(parents=True)
    candidate = OUTLINES[args.variant]
    summary = {
        "schema": "cybersand.material-convergence.outline-forest-compiler-comparison.v1",
        "status": "running", "started_utc": now(), "variant": args.variant,
        "execution_source": git("rev-parse", "HEAD"),
        "execution_tree": git("rev-parse", "HEAD^{tree}"),
        "comparison_reference_source": SELECTED, "candidate_source": candidate,
        "primary_source_changed": False, "alternative_selected": False,
        "registered_original_campaign_replaced": False,
        "hardware": timing.cpu(), "python": sys.version,
        "workflow": {key: os.environ.get(key) for key in
                     ("GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_SHA", "GITHUB_JOB", "RUNNER_NAME")},
        "scope": "One original forest512/w1 ABBA block under GCC13. No primary promotion, AMD inference, ordinary-material admission or physical-owner qualification follows.",
        "applied_native_budget_seconds": 600, "native_tick_target": 32768,
    }
    write(output / "summary.json", summary)
    try:
        inputs = {}
        for path in ("tools/megaflora_performance/timing.py", "tools/megaflora_performance/compare.py",
                     "tools/megaflora_performance/atlas.py", "tools/megaflora_performance/review.py",
                     "tools/megaflora_performance/delivery_contract.py", APPARATUS):
            data = (ROOT / path).read_bytes()
            if data != git_bytes("show", SELECTED + ":" + path):
                raise ValueError("Existing observer or fixture changed: " + path)
            inputs[path] = sha(data)
        helper = "tools/material_convergence/tail_causality.py"
        if (ROOT / helper).read_bytes() != git_bytes("show", HELPER_SOURCE + ":" + helper):
            raise ValueError("Reviewed process-custody helper changed")
        inputs[helper] = sha((ROOT / helper).read_bytes())
        inputs[str(Path(__file__).relative_to(ROOT))] = sha(Path(__file__).read_bytes())
        inputs[WORKFLOW] = sha((ROOT / WORKFLOW).read_bytes())
        summary["observer_inputs_sha256"] = inputs
        version = subprocess.check_output(["g++-13", "-dumpfullversion"], text=True).strip()
        if version.split(".")[0] != "13":
            raise ValueError("Expected the registered GCC13 compiler family")
        summary["compiler_version"] = version
        write(output / "summary.json", summary)
        matched = output / "matched"
        command = [sys.executable, str(ROOT / "tools/megaflora_performance/timing.py"),
                   "--control-ref", SELECTED, "--candidate-ref", candidate, "--compiler", "g++-13",
                   "--case", CASE, "--workers", "1", "--blocks", "1", "--captures", "--output", str(matched)]
        try:
            execution.execute(command, output, "original-matched", 3000,
                              {"kind": "unchanged-native-comparison", "variant": args.variant,
                               "reference_source": SELECTED, "candidate_source": candidate})
        except RuntimeError:
            process = json.loads((output / "original-matched-process.json").read_text())
            if process["status"] != "natural_exit" or process["returncode"] != 1:
                raise
            summary["original_driver_failed"] = True
        reviewed = reread(matched, candidate)
        write(output / "independent-reread.json", reviewed)
        group = reviewed["groups"][0]
        summary.update(
            status="complete-comparison" if group["qualified_comparison"] else "incomplete-or-failed-original-window",
            original_status=reviewed["original_status"],
            qualified_comparison=group["qualified_comparison"],
            failures=group["failures"],
            all_tick_biological_scheduling_work_equal=group["all_tick_biological_scheduling_work_equal"],
            speedups=group["speedups"],
            windows=[{
                "role": row["role"], "sequence": row["sequence"],
                "exit_code": row["process"]["returncode"], "complete": row["result"]["complete"],
                "native": row["result"].get("summary"),
                "observed_workers": row.get("observed_worker_distribution"),
            } for row in group["runs"]],
            independent_reread_sha256=compare.digest(output / "independent-reread.json"),
        )
        return 0 if group["qualified_comparison"] else 1
    except BaseException as error:
        summary.update(status="incomplete" if isinstance(error, (TimeoutError, KeyboardInterrupt)) else "observer-or-native-failure",
                       error_type=type(error).__name__, error=repr(error))
        raise
    finally:
        summary["completed_utc"] = now()
        write(output / "summary.json", summary)
        print("OUTLINE_FOREST_SUMMARY_BEGIN")
        print(json.dumps(summary, sort_keys=True))
        print("OUTLINE_FOREST_SUMMARY_END")


if __name__ == "__main__":
    raise SystemExit(main())
