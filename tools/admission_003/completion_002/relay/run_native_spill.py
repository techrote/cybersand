#!/usr/bin/env python3
"""Run original spill targets on honest source checkouts; publish no runtime."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time

import exact_source_relay as relay

BASELINE_SOURCE = "36edf675dbf1bc40699ca1bad50b011d1daefaab"
BASELINE_TREE = "0536bbfaebaf740d3ed291a019f71ddcabbffc92"
TARGETS = {"normal": "wave-spill-test", "asan-ubsan": "wave-spill-sanitize",
           "tsan": "wave-spill-thread-sanitize"}
INPUTS = ("native/include", "native/src", "native/tests", "Makefile",
          "tools/ci/execution_policy.py", "godot/tests/support/ci_execution_policy.json")


def snapshot(repo, source, tree):
    require = relay.require
    require(relay.git(repo, "rev-parse", "HEAD") == source
        and relay.git(repo, "rev-parse", "HEAD^{tree}") == tree, "Actual scientific checkout identity differs")
    require(not relay.git(repo, "status", "--porcelain", "--untracked-files=all"),
            "Scientific source checkout changed")
    paths = relay.call(["git", "ls-files", "-z", "--", *INPUTS], cwd=repo).split(b"\0")
    result = {}
    for name in paths:
        if not name:
            continue
        relative = name.decode()
        path = repo / relative
        require(path.is_file() and not path.is_symlink(), "Scientific input is absent or linked")
        raw = path.read_bytes()
        require(raw == relay.call(["git", "show", source + ":" + relative], cwd=repo),
                "Original scientific input changed: " + relative)
        result[relative] = hashlib.sha256(raw).hexdigest()
    require(result and "native/tests/test_wave_spill.cpp" in result and "Makefile" in result,
            "Original spill input population is incomplete")
    return result


def verdict(raw, returncode):
    """Preserve original failed golden assertions, compiler errors and deadlines."""
    text = raw.decode("utf-8", errors="replace")
    terminals = re.findall(r"(?m)^WAVE_SPILL: ([0-9]+) tests; ([0-9]+) failures \(([0-9]+) registered\)\r?$", text)
    failures = [line for line in text.splitlines() if line.startswith("FAIL ")]
    observed = [{"tests": int(tests), "failures": int(failed), "registered": int(registered)}
                for tests, failed, registered in terminals]
    passed = returncode == 0 and observed == [{"tests": 47, "failures": 0, "registered": 47}] and not failures
    return {"status": "passed" if passed else "failed", "returncode": returncode,
        "literal_terminal_rows": observed, "original_failed_assertions": failures,
        "timed_out": returncode == 124, "partial_population_accepted": False,
        "historical_failure_waived": False}



def validate_spill_scope(request, source_role):
    relay.validate_request(request)
    relay.require(request["phase"] in {"native-science", "candidate-spill"},
                  "Spill execution was not requested")
    relay.require(source_role in {"baseline", "candidate"}
        and (request["phase"] == "native-science" or source_role == "candidate"),
        "Candidate-only spill phase cannot rerun the frozen baseline")
    relay.require(request["source"] != BASELINE_SOURCE, "Candidate and historical baseline must be distinct")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--source-role", choices=("baseline", "candidate"), required=True)
    parser.add_argument("--mode", choices=TARGETS, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    request = relay.validate_request(relay.strict_json(args.request))
    validate_spill_scope(request, args.source_role)
    relay.require(os.environ.get("GITHUB_REPOSITORY") == relay.REPOSITORY
        and os.environ.get("GITHUB_REF") == "refs/heads/" + relay.RELAY_BRANCH
        and os.environ.get("GITHUB_EVENT_NAME") == "push", "Actual relay execution route differs")
    relay_source = os.environ.get("GITHUB_SHA", "")
    relay.require(re.fullmatch(r"[0-9a-f]{40}", relay_source), "Actual workflow head is missing")
    relay_root = Path(__file__).resolve().parents[4]
    relay.require(relay.git(relay_root, "rev-parse", "HEAD") == relay_source, "Relay helper checkout differs")
    source, tree = ((BASELINE_SOURCE, BASELINE_TREE) if args.source_role == "baseline"
                    else (request["source"], request["tree"]))
    repo = args.repo.resolve(strict=True)
    output = args.output.resolve()
    relay.require(not output.is_relative_to(repo), "Evidence must not modify the tested source tree")
    output.mkdir(parents=True, exist_ok=False)
    result = {"schema": "cybersand.admission003.original-native-spill.v1", "status": "running",
        "source_role": args.source_role, "source": source, "tree": tree, "requested_candidate": request,
        "workflow_head": relay_source, "workflow_run_id": os.environ.get("GITHUB_RUN_ID"),
        "workflow_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "workflow_job": os.environ.get("GITHUB_JOB"),
        "mode": args.mode, "target": TARGETS[args.mode], "physical_acceptance": False,
        "runtime_publication_performed": False,
        "scope": "Original spill47 scientific control; real relay workflow head and actual checked-out source are distinct identities, never substituted"}
    receipt = output / "original-native-spill.json"
    def save():
        relay.write(receipt, result)
    save()
    try:
        result["initial_principal_lease"] = relay.lease(request)
        relay.git(repo, "merge-base", "--is-ancestor", BASELINE_SOURCE, request["source"])
        before = snapshot(repo, source, tree)
        result["inputs_before"] = before
        compiler = relay.call(["g++-13", "--version"], cwd=repo).decode()
        relay.require(re.search(r"^g\+\+-13 .*\b13\.3\.0\b", compiler), "Pinned GCC13.3 compiler required")
        result["compiler"] = compiler
        (output / "compiler.txt").write_text(compiler)
        allowance = relay.call(["python3", "tools/ci/execution_policy.py", "seconds", "native_suite_seconds"], cwd=repo).decode().strip()
        relay.require(allowance == "7200", "Original native-suite allowance changed")
        command = ["timeout", allowance, "make", "CXX=g++-13", TARGETS[args.mode]]
        result.update(command=command, timeout_seconds=7200, timeout_scope="Unchanged original make target including compilation")
        save()
        start = time.monotonic()
        log = output / "native.log"
        with log.open("wb") as stream:
            # This is the literal original Makefile target and GNU timeout.
            # No filter, alternate flags, patched fixture or diagnostic grace.
            process = subprocess.run(command, cwd=repo, stdout=stream, stderr=subprocess.STDOUT, check=False)
        raw = log.read_bytes()
        result.update(seconds=time.monotonic() - start, log_sha256=hashlib.sha256(raw).hexdigest(),
                      log_bytes=len(raw), original_verdict=verdict(raw, process.returncode))
        result["inputs_after"] = snapshot(repo, source, tree)
        relay.require(result["inputs_after"] == before, "Scientific source changed during original target")
        result["status"] = result["original_verdict"]["status"]
    except Exception as error:
        result.update(status="failed", error=type(error).__name__ + ": " + str(error))
    save()
    print(json.dumps({key: result.get(key) for key in ("source_role", "source", "mode", "status", "original_verdict", "error")}, indent=2))
    return 0 if result["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())

