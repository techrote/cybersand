"""Bind a source/owner repair to earlier timings without transferring results.

All functional, compiler, sanitizer, application and registered material gates
still execute. Botanical timing may remain at an explicitly identified earlier
campaign only when the complete native tree and measurement inputs are equal.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[2]
REQUEST = ".github/megaflora-performance-001-run.json"
WORKFLOW = (".github/workflows/material-performance-closure-004.yml"
            if os.environ.get("GITHUB_REF") == "refs/heads/integration/material-renaissance-performance-closure-004"
            else ".github/workflows/megaflora-performance-001.yml")
INPUTS = (
    "native", "materials/catalogue",
    "tools/megaflora002/build.py", "tools/megaflora002/performance.py",
    "tools/megaflora_performance/compare.py", "tools/megaflora_performance/timing.py",
    "docs/operations/megaflora/performance-001/registration.json",
)


def git(root: Path, *args: str) -> str:
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def job_contracts(text: str) -> dict[str, str]:
    result = {}
    for name in ("botanical-costs", "matched-timing"):
        match = re.search(r"(?ms)^  " + name + r":\n(.*?)(?=^  [A-Za-z0-9_-]+:\n|\Z)", text)
        if match is None:
            raise ValueError("Original botanical campaign job is missing: " + name)
        # Only the new job's routing may differ. Compiler commands, flags,
        # observation policy, matrix, watchdogs and retained paths stay exact.
        body = "\n".join(line for line in match[1].splitlines()
                         if not line.startswith(("    if:", "    needs:"))).strip()
        result["workflow-job:" + name] = hashlib.sha256(body.encode()).hexdigest()
    return result


def inventory(root: Path, source: str) -> dict[str, str]:
    result = {path: git(root, "rev-parse", source + ":" + path) for path in INPUTS}
    result.update(job_contracts(git(root, "show", source + ":" + WORKFLOW)))
    return result


def validate(root: Path, request: dict, source: str) -> dict:
    if request.get("mission") != "MEGAFLORA-PERFORMANCE-001":
        raise ValueError("The registered performance mission is required")
    if request.get("disposition") != "Draft/HOLD" or request.get("registered_thresholds_changed") is not False:
        raise ValueError("Draft/HOLD and unchanged thresholds are required")
    if request.get("owner_physical_acceptance") != "PENDING":
        raise ValueError("A hosted campaign cannot assert physical owner acceptance")
    mode = request.get("mode", "full")
    if mode not in ("full", "qualification-repair"):
        raise ValueError("Unknown campaign mode")
    current = inventory(root, source)
    result = {"schema": "cybersand.megaflora-performance.campaign-registration",
              "delivery_source": source, "mode": mode, "native_and_apparatus_inputs": current,
              "disposition": "Draft/HOLD", "owner_physical_acceptance": "PENDING",
              "run_native_timing": mode == "full", "transferred_performance_result": False}
    if mode == "qualification-repair":
        previous = request.get("native_timing_campaign")
        if not isinstance(previous, dict) or set(previous) != {"source_commit", "run_id"}:
            raise ValueError("An exact earlier native campaign must be named")
        prior = previous["source_commit"]
        if not isinstance(prior, str) or not re.fullmatch(r"[0-9a-f]{40}", prior):
            raise ValueError("A full earlier source commit is required")
        if type(previous["run_id"]) is not int or previous["run_id"] <= 0:
            raise ValueError("An explicit earlier workflow run is required")
        if prior == source or subprocess.run(
                ["git", "-C", str(root), "merge-base", "--is-ancestor", prior, source],
                capture_output=True).returncode:
            raise ValueError("The earlier native campaign must be retained in source ancestry")
        previous_inputs = inventory(root, prior)
        if current != previous_inputs:
            changed = [path for path in current.keys() | previous_inputs.keys()
                       if current.get(path) != previous_inputs.get(path)]
            raise ValueError("Native/apparatus inputs changed; a full campaign is required: " + ", ".join(changed))
        result["native_timing_campaign"] = dict(previous)
        result["execution_source"] = prior
        result["timing_scope"] = "Original run retains its source, compiler, hardware, arguments, completion, failures and raw observations. No result is transferred."
    elif "native_timing_campaign" in request:
        raise ValueError("A full campaign cannot substitute an earlier native campaign")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--github-output", type=Path)
    args = parser.parse_args()
    source = git(ROOT, "rev-parse", "HEAD")
    raw = (ROOT / REQUEST).read_bytes()
    if raw != subprocess.check_output(["git", "-C", str(ROOT), "show", source + ":" + REQUEST]):
        raise ValueError("Campaign request differs from the committed source")
    report = validate(ROOT, json.loads(raw), source)
    report["request_sha256"] = hashlib.sha256(raw).hexdigest()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    if args.github_output:
        with args.github_output.open("a", encoding="utf-8") as output:
            output.write("run_native_timing=" + str(report["run_native_timing"]).lower() + "\n")
    print(json.dumps({"status": "passed", "source": source, "mode": report["mode"],
                      "run_native_timing": report["run_native_timing"], "transferred_performance_result": False}))


if __name__ == "__main__":
    main()
