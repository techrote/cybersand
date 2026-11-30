#!/usr/bin/env python3
"""Run registered normal-completion Rayon checks and retain every actual outcome."""

from __future__ import annotations

import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import itertools
import json
import os
from pathlib import Path
import platform
import signal
import subprocess
import sys
import time
import tomllib

LAB = Path(__file__).resolve().parent
ROOT = LAB.parents[2]
POLICIES = {"blocking", "exact_cooperative", "instrumented_cooperative", "cooperative_backoff"}
EXPECTATIONS = {"success", "timeout", "panic", "process_failure", "panic_or_process_failure", "observe"}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def source_fingerprints() -> dict[str, str]:
    paths = set(LAB.glob("*.py")) | set(LAB.glob("Cargo.*"))
    paths |= set(LAB.glob("src/**/*.rs")) | set(LAB.glob("requests/*.json"))
    paths |= {ROOT / "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch", ROOT / "third_party/rapier-bvh-build.lock.json"}
    return {str(p.relative_to(ROOT)).replace(os.sep, "/"): sha256(p) for p in sorted(paths)}


def exact_helper_preflight() -> dict:
    lock = json.loads((ROOT / "third_party/rapier-bvh-build.lock.json").read_text())
    patch = ROOT / lock["patch"]
    if sha256(patch) != lock["patch_sha256"]:
        raise ValueError("Qualified historical patch does not match its registered hash")
    added = "\n".join(line[1:] for line in patch.read_text().splitlines() if line.startswith("+") and not line.startswith("+++")) + "\n"
    start = added.index("// CYBERSAND_BVH_JOIN_BEGIN")
    end = added.index("// CYBERSAND_BVH_JOIN_END") + len("// CYBERSAND_BVH_JOIN_END")
    expected = added[start:end] + "\n"
    actual = (LAB / "src/qualified_helper.rs").read_text()
    if actual != expected:
        raise ValueError("Exact helper differs from the historical qualified patch")
    dependency_lock = tomllib.loads((LAB / "Cargo.lock").read_text())
    versions = {p["name"]: p["version"] for p in dependency_lock["package"]}
    if versions.get("rayon") != "1.12.0" or versions.get("rayon-core") != "1.13.0":
        raise ValueError("Scheduler versions drifted")
    return {"patch_sha256": sha256(patch), "helper_sha256": sha256(LAB / "src/qualified_helper.rs"), "dependencies": versions}


def enumerate_trials(request: dict) -> list[dict]:
    if request.get("schema_version") != 1 or not request.get("request_id"):
        raise ValueError("Request needs schema_version=1 and a nonempty request_id")
    trials = []
    case_ids = set()
    for case in request["cases"]:
        case_id = case["id"]
        if case_id in case_ids:
            raise ValueError(f"Duplicate case identity: {case_id}")
        case_ids.add(case_id)
        if not 0 < case["timeout_seconds"] <= 120:
            raise ValueError("Each process requires a positive deadline at most 120 seconds")
        if not 0 < case.get("repetitions", 1) <= 100:
            raise ValueError("Repetitions must be in 1..100")
        if len(case["policies"]) != len(set(case["policies"])) or len(case["workers"]) != len(set(case["workers"])):
            raise ValueError("Duplicate policy/worker identity in a case")
        for policy, workers, repeat in itertools.product(case["policies"], case["workers"], range(case.get("repetitions", 1))):
            if policy not in POLICIES or not 1 <= workers <= 32:
                raise ValueError("Unrecognized policy or invalid worker count")
            expected = case["expected"].get(policy, case["expected"].get("default"))
            if expected not in EXPECTATIONS:
                raise ValueError("Every variant requires an explicit expected disposition")
            trial = {k: v for k, v in case.items() if k not in {"policies", "workers", "repetitions", "expected"}}
            trial.update({"case_id": case_id, "policy": policy, "workers": workers, "repetition": repeat, "expected": expected})
            trial["trial_id"] = f"{case_id}--{policy}--w{workers}--r{repeat:03d}"
            trials.append(trial)
    if not trials or len({t["trial_id"] for t in trials}) != len(trials):
        raise ValueError("Empty or nonunique registered trial population")
    return trials


def enumerate_normal_completion_trials(request: dict) -> list[dict]:
    """Keep the active execution path inside the revised owner scope.

    Historical requests and outcome parsing remain available for evidence review.
    They are not executable through this runner after the scope revision.
    """
    if request.get("execution_scope") != "normal_completion_only":
        raise ValueError("Only normal-completion requests are currently executable")
    allowed = {
        "churn": {"exact_cooperative", "instrumented_cooperative"},
        "outside_delayed": {"blocking", "exact_cooperative", "instrumented_cooperative"},
        "inside_delayed": {"exact_cooperative", "instrumented_cooperative"},
        "inline_branch": {"exact_cooperative"},
    }
    trials = enumerate_trials(request)
    for trial in trials:
        if trial["expected"] != "success":
            raise ValueError("Normal-completion requests require success for every trial")
        if trial["policy"] not in allowed.get(trial["scenario"], set()):
            raise ValueError("Scenario/policy is outside the normal-completion scope")
        if trial["workers"] not in {1, 2, 4}:
            raise ValueError("Normal-completion checks use at most four workers")
        if trial["scenario"] == "churn":
            if trial["workers"] == 1 or not 1 <= trial.get("amount", 0) <= 2000:
                raise ValueError("Cooperative churn requires 2/4 workers and 1..2000 iterations")
        elif trial["scenario"] == "inline_branch":
            if trial["workers"] != 1 or "amount" in trial:
                raise ValueError("The supported inline selection uses one worker")
        elif not 0 <= trial.get("amount", -1) <= 50:
            raise ValueError("Successful external producers use a delay of 0..50 ms")
    return trials


def parse_output(stdout: str) -> tuple[list[dict], list[dict]]:
    events, results = [], []
    for line in stdout.splitlines():
        if line.startswith("EVENT "):
            events.append(json.loads(line[6:]))
        elif line.startswith("RESULT "):
            results.append(json.loads(line[7:]))
    return events, results


def adjudicate(trial: dict, timed_out: bool, exit_code: int | None, stdout: str, stderr: str) -> dict:
    try:
        events, results = parse_output(stdout)
    except (ValueError, TypeError) as error:
        return {"outcome": "apparatus_error", "expectation_met": False, "reason": f"Malformed child JSON: {error}", "events": [], "results": []}
    names = {e.get("event") for e in events}
    required = set(trial.get("required_events", []))
    missing = sorted(required - names)
    if timed_out:
        outcome = "timeout"
    elif exit_code == 0 and len(results) == 1 and "process_complete" in names:
        outcome = "success"
    elif exit_code == 101 and "the deferred BVH optimization task died" in stderr:
        outcome = "panic"
    elif exit_code not in {None, 0}:
        outcome = "process_failure"
    else:
        outcome = "apparatus_error"
    met = not missing and (outcome == trial["expected"] or (trial["expected"] == "observe" and outcome in {"success", "timeout"}))
    if trial["expected"] == "panic_or_process_failure":
        met = not missing and outcome in {"panic", "process_failure"}
    if trial["expected"] in {"process_failure", "panic_or_process_failure"}:
        met = met and "RESEARCH_PRODUCER_PANIC" in stderr
    if trial["scenario"] in {"saturated", "fifo_saturated", "nested", "fairness_lifo", "fairness_fifo"}:
        occupied = sum(e.get("event") == "other_worker_occupied" for e in events)
        met = met and occupied == trial["workers"] - 1
    return {"outcome": outcome, "expectation_met": met, "missing_required_events": missing, "events": events, "results": results}


def cpu_children_seconds() -> float | None:
    if os.name == "nt":
        return None
    import resource
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    return usage.ru_utime + usage.ru_stime


def run_trial(executable: Path, trial: dict, destination: Path) -> dict:
    destination.mkdir()
    args = [str(executable), trial["scenario"], trial["policy"], str(trial["workers"])]
    if "amount" in trial:
        args.append(str(trial["amount"]))
    kwargs = {"stdout": subprocess.PIPE, "stderr": subprocess.PIPE, "text": True, "encoding": "utf-8", "errors": "replace"}
    if os.name == "nt":
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True
    cpu_before = cpu_children_seconds()
    started_at = utc_now()
    start = time.monotonic()
    process = subprocess.Popen(args, **kwargs)
    timed_out = False
    cleanup = None
    try:
        stdout, stderr = process.communicate(timeout=trial["timeout_seconds"])
    except subprocess.TimeoutExpired:
        timed_out = True
        cleanup_start = time.monotonic()
        if os.name == "nt":
            killed = subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True, text=True, timeout=10)
            cleanup = {"returncode": killed.returncode, "stdout": killed.stdout, "stderr": killed.stderr}
            if process.poll() is None:
                process.kill()
        else:
            os.killpg(process.pid, signal.SIGKILL)
        stdout, stderr = process.communicate(timeout=10)
        cleanup = {**(cleanup or {}), "seconds": time.monotonic() - cleanup_start}
    elapsed = time.monotonic() - start
    cpu_after = cpu_children_seconds()
    (destination / "stdout.log").write_text(stdout, encoding="utf-8")
    (destination / "stderr.log").write_text(stderr, encoding="utf-8")
    record = {
        **trial, "started_at": started_at, "command": args, "process_id": process.pid,
        "wall_seconds": elapsed, "process_cpu_seconds": None if cpu_before is None else cpu_after - cpu_before,
        "exit_code": process.returncode, "timed_out": timed_out, "cleanup": cleanup,
        "stdout_sha256": sha256(destination / "stdout.log"), "stderr_sha256": sha256(destination / "stderr.log"),
        **adjudicate(trial, timed_out, process.returncode, stdout, stderr),
    }
    (destination / "receipt.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    return record


def capture(args: list[str], output: Path, timeout: float, env: dict) -> dict:
    started_at = utc_now()
    timed_out = False
    try:
        completed = subprocess.run(args, cwd=LAB, env=env, capture_output=True, text=True, timeout=timeout)
        text = completed.stdout + completed.stderr
        returncode = completed.returncode
    except subprocess.TimeoutExpired as error:
        timed_out = True
        stdout = error.stdout or b""
        stderr = error.stderr or b""
        text = (stdout.decode(errors="replace") if isinstance(stdout, bytes) else stdout) + (stderr.decode(errors="replace") if isinstance(stderr, bytes) else stderr)
        returncode = 124
    output.write_text(text, encoding="utf-8")
    return {"command": args, "started_at": started_at, "returncode": returncode, "timed_out": timed_out, "log_sha256": sha256(output), "text": text}


def main() -> int:
    if os.name != "nt":
        import resource
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--request", type=Path, default=LAB / "requests/normal-completion-v1.json")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--toolchain-bin", type=Path)
    parser.add_argument("--target-dir", type=Path)
    args = parser.parse_args()
    request = json.loads(args.request.read_text())
    trials = enumerate_normal_completion_trials(request)
    args.output.mkdir(parents=True, exist_ok=False)
    (args.output / "request.json").write_bytes(args.request.read_bytes())
    env = os.environ.copy()
    if args.toolchain_bin:
        env["PATH"] = str(args.toolchain_bin.resolve()) + os.pathsep + env.get("PATH", "")
    target = (args.target_dir or Path(env.get("CARGO_TARGET_DIR", LAB / "target"))).resolve()
    env["CARGO_TARGET_DIR"] = str(target)
    preflight = exact_helper_preflight()
    before = source_fingerprints()
    sha = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    if env.get("GITHUB_ACTIONS") == "true" and env.get("GITHUB_SHA") != sha:
        raise ValueError("Hosted checkout does not match the invoking source commit")
    dirty = subprocess.check_output(["git", "status", "--porcelain", "--", str(LAB)], cwd=ROOT, text=True)
    report = {
        "schema_version": 1, "request_id": request["request_id"], "request_sha256": sha256(args.request),
        "started_at": utc_now(), "source_sha": sha, "local_source_delta": dirty, "source_fingerprints": before,
        "host": {"platform": platform.platform(), "machine": platform.machine(), "processor": platform.processor(), "logical_cpu_count": os.cpu_count(), "python": sys.version},
        "github": {key: env.get(key) for key in ["GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_SHA", "RUNNER_OS", "RUNNER_ARCH", "ImageOS", "ImageVersion"]},
        "build_environment": {key: env.get(key) for key in ["CARGO_BUILD_JOBS", "RUSTFLAGS", "CARGO_ENCODED_RUSTFLAGS", "RUSTC_WRAPPER"]},
        "preflight": preflight, "registered_trials": len(trials), "completed": False,
        "final_input_verification_complete": False, "observations": [],
    }

    def save() -> None:
        report["observed_trials"] = len(report["observations"])
        report["outcomes"] = dict(Counter(r["outcome"] for r in report["observations"]))
        report["unexpected_trials"] = [r["trial_id"] for r in report["observations"] if not r["expectation_met"]]
        temporary = args.output / "matrix.json.tmp"
        temporary.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        temporary.replace(args.output / "matrix.json")

    save()
    report["rustc"] = capture(["rustc", "-Vv"], args.output / "rustc-version.log", 20, env)
    report["cargo"] = capture(["cargo", "-V"], args.output / "cargo-version.log", 20, env)
    if report["rustc"]["returncode"] or report["cargo"]["returncode"] or not report["rustc"]["text"].startswith(f"rustc {request['toolchain']} "):
        report["toolchain_error"] = "The required exact research compiler is unavailable"
        save()
        return 1
    report["build"] = capture(["cargo", "build", "--locked", "--release", "--manifest-path", str(LAB / "Cargo.toml")], args.output / "build.log", 600, env)
    save()
    if report["build"]["returncode"]:
        return report["build"]["returncode"]
    executable = target / "release" / ("rapier-renaissance-concurrency.exe" if os.name == "nt" else "rapier-renaissance-concurrency")
    report["executable_sha256"] = sha256(executable)
    for index, trial in enumerate(trials):
        destination = args.output / f"trial-{index:04d}"
        record = run_trial(executable, trial, destination)
        report["observations"].append(record)
        with (args.output / "observations.jsonl").open("a", encoding="utf-8") as stream:
            stream.write(json.dumps(record, sort_keys=True) + "\n")
            stream.flush()
        save()
        print(f"[{index + 1}/{len(trials)}] {trial['trial_id']}: {record['outcome']} expected={record['expectation_met']}", flush=True)
    after = source_fingerprints()
    report["input_drift"] = sorted(key for key in set(before) | set(after) if before.get(key) != after.get(key))
    report["final_input_verification_complete"] = True
    report["completed"] = len(report["observations"]) == len(trials) and not report["input_drift"]
    report["completed_at"] = utc_now()
    save()
    return 0 if report["completed"] and not report["unexpected_trials"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
