#!/usr/bin/env python3
"""Compare one bounded and one retained-observer lifecycle run.

This is a descriptive attribution aid, not a leak or production acceptance gate.
It consumes standard laboratory case directories, checks matching physical
traces and source identities, and reads JSONL incrementally. No Godot process is
started and no physics policy is changed.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import math
from pathlib import Path
from typing import Any


IDENTITY_KEYS = (
    "target_source", "godot_version", "godot_sha256", "runtimes", "lab_files",
    "runner_sha256", "policy_sha256", "project_inputs",
)
PHYSICAL_ROW_KEYS = (
    "generation", "bodies", "dynamic_bodies", "static_bodies", "shapes",
    "joints", "sleeping", "reported_contact_points", "max_speed", "finite",
    "semantic_step_executed", "state_digest", "trace_digest",
)
TREATMENT_KEYS = {
    "request", "receipt", "sample_path", "events_path", "sample_retention_limit",
    "success_check_retention_limit",
}
WARMUP_STEPS = 360
CYCLE_STEPS = 60


def _reject_constant(value: str) -> None:
    raise ValueError("Non-finite JSON value: " + value)


def read_json(path: Path) -> Any:
    return json.loads(path.read_text(), parse_constant=_reject_constant)


def _nonnegative_int(value: Any) -> bool:
    return type(value) is int and value >= 0


def _configuration_integer(value: Any) -> bool:
    # Godot's JSON request parser turns otherwise valid integer configuration
    # numbers into doubles unless run.gd explicitly normalizes that field.
    # Resource/sample accounting remains strict JSON integer data below.
    return type(value) is int or (type(value) is float and math.isfinite(value) and int(value) == value)


def _digest(value: Any) -> bool:
    return isinstance(value, str) and len(value) == 64 and all(c in "0123456789abcdef" for c in value)


class OnlineFit:
    """Constant-space centered least-squares sufficient statistics."""

    def __init__(self) -> None:
        self.n = 0
        self.mean_x = self.mean_y = self.sxx = self.sxy = 0.0
        self.minimum = self.maximum = None
        self.first = self.last = None

    def add(self, step: int, value: int) -> None:
        self.n += 1
        dx, dy = step - self.mean_x, value - self.mean_y
        self.mean_x += dx / self.n
        self.mean_y += dy / self.n
        self.sxx += dx * (step - self.mean_x)
        self.sxy += dx * (value - self.mean_y)
        self.minimum = value if self.minimum is None else min(self.minimum, value)
        self.maximum = value if self.maximum is None else max(self.maximum, value)
        if self.first is None:
            self.first = {"step": step, "bytes": value}
        self.last = {"step": step, "bytes": value}

    def result(self) -> dict[str, Any]:
        return {"observations": self.n, "first": self.first, "last": self.last,
                "minimum_bytes": self.minimum, "maximum_bytes": self.maximum,
                "slope_bytes_per_1000_steps": 1000 * self.sxy / self.sxx if self.sxx else None}


def _receipt(case: Path, retained: bool) -> dict[str, Any]:
    receipt = read_json(case / "receipt.json")
    process = read_json(case / "process.json")
    evaluation = read_json(case / "evaluation.json")
    if not isinstance(receipt, dict) or not isinstance(process, dict) or not isinstance(evaluation, dict):
        raise ValueError("Expected object receipts")
    if type(process.get("returncode")) is not int or process["returncode"] != 0 or process.get("timed_out") is not False:
        raise ValueError("Incomplete or failed child process")
    if receipt.get("completed") is not True or receipt.get("physics_outcome") != "PASS" or type(receipt.get("failures")) is not int or receipt["failures"] != 0:
        raise ValueError("Physical workload did not complete cleanly")
    if evaluation.get("errors") != [] or evaluation.get("failed_check_codes") != []:
        raise ValueError("Shared evidence reader rejected the workload")
    cfg = receipt.get("configuration")
    if not isinstance(cfg, dict) or cfg.get("id") != "lifecycle_memory_soak" or cfg.get("streaming_observer") is not True:
        raise ValueError("Expected the declared lifecycle memory workload")
    steps = receipt.get("steps_completed")
    if not _nonnegative_int(steps) or steps < 720 or receipt.get("semantic_steps") != steps or cfg.get("steps") != steps:
        raise ValueError("Insufficient or inconsistent workload duration")
    expected_limit = -1 if retained else 0
    if not _configuration_integer(cfg.get("sample_retention_limit")) or cfg["sample_retention_limit"] != expected_limit:
        raise ValueError("Wrong observer treatment")
    sample = receipt.get("sample_accounting")
    if not isinstance(sample, dict) or any(not _nonnegative_int(sample.get(k)) for k in ("total", "retained", "dropped")):
        raise ValueError("Missing sample retention accounting")
    expected = {"total": steps, "retained": steps if retained else 0, "dropped": 0 if retained else steps}
    if any(sample[k] != v for k, v in expected.items()):
        raise ValueError("Sample retention accounting contradicts treatment")
    checks = receipt.get("check_accounting")
    check_limit = cfg.get("success_check_retention_limit")
    if not isinstance(checks, dict) or not _configuration_integer(check_limit) or check_limit < 0 or any(not _nonnegative_int(checks.get(k)) for k in ("total", "retained", "successes_dropped", "failures_retained")):
        raise ValueError("Missing bounded successful-check accounting")
    if check_limit > 64:
        raise ValueError("Successful-check retention exceeds the registered constant observer bound")
    if checks["retained"] > check_limit or checks["failures_retained"] != 0 or checks["retained"] + checks["successes_dropped"] != checks["total"]:
        raise ValueError("Successful-check retention is not bounded")
    return receipt


def _rows(path: Path):
    with path.open() as handle:
        for number, line in enumerate(handle, 1):
            if not line.strip():
                raise ValueError(f"Blank sample record at line {number}")
            row = json.loads(line, parse_constant=_reject_constant)
            if not isinstance(row, dict) or type(row.get("step")) is not int or row["step"] != number:
                raise ValueError(f"Nonconsecutive sample at line {number}")
            if row.get("finite") is not True or row.get("semantic_step_executed") is not True:
                raise ValueError(f"Incomplete physical sample at line {number}")
            if not _nonnegative_int(row.get("godot_static_memory_bytes")) or not _digest(row.get("state_digest")) or not _digest(row.get("trace_digest")):
                raise ValueError(f"Invalid sample at line {number}")
            yield row


def _rss(case: Path) -> dict[str, Any]:
    values = read_json(case / "rss.json")
    if not isinstance(values, list) or any(not isinstance(r, dict) or not _nonnegative_int(r.get("rss_bytes")) or isinstance(r.get("elapsed_sec"), bool) or not isinstance(r.get("elapsed_sec"), (int, float)) or not math.isfinite(r["elapsed_sec"]) or r["elapsed_sec"] < 0 for r in values):
        raise ValueError("Malformed RSS observations")
    return {"samples": len(values), "peak_bytes": max((r["rss_bytes"] for r in values), default=None),
            "last_observed_bytes": values[-1]["rss_bytes"] if values else None,
            "scope": "Whole child process; wall-time observations are not aligned to a specific physics phase."}


def _frame_drains(receipt: dict[str, Any], enabled: bool) -> dict[str, Any]:
    cfg = receipt["configuration"]
    if cfg.get("allow_frame_drains") is not True or cfg.get("lifecycle_drain_world_boundaries") is not enabled:
        raise ValueError("Wrong frame-drain treatment")
    timing = receipt.get("timing")
    expected = receipt["steps_completed"] // CYCLE_STEPS if enabled else 0
    if not isinstance(timing, dict) or type(timing.get("process_frame_drains")) is not int or timing["process_frame_drains"] != expected:
        raise ValueError("Missing or incomplete boundary frame drains")
    elapsed = timing.get("process_frame_drain_usec")
    opportunities = timing.get("drain_physics_frame_opportunities")
    if type(elapsed) not in (int, float) or not math.isfinite(elapsed) or elapsed < 0 or not _nonnegative_int(opportunities):
        raise ValueError("Invalid frame-drain timing")
    if not enabled and (elapsed != 0 or opportunities != 0):
        raise ValueError("Undeclared frame-drain work")
    if enabled:
        counts = receipt.get("check_counts")
        witness = counts.get("drain_preserves_physical_state") if isinstance(counts, dict) else None
        if not isinstance(witness, dict) or type(witness.get("passed")) is not int or witness["passed"] != expected or type(witness.get("failed")) is not int or witness["failed"] != 0:
            raise ValueError("Every frame drain must preserve the physical state")
    return {"count": expected, "elapsed_usec": elapsed, "physics_frame_opportunities": opportunities}


def compare(bounded: Path, retained: Path, bounded_identity: dict[str, Any], retained_identity: dict[str, Any], mode: str = "retention") -> dict[str, Any]:
    if mode not in ("retention", "frame-drain"):
        raise ValueError("Unknown comparison treatment")
    for identity in (bounded_identity, retained_identity):
        if not isinstance(identity, dict) or identity.get("schema") != "cybersand.rapier-adversarial.identity.v1":
            raise ValueError("Invalid source/runtime identity schema")
        commit = identity.get("target_source")
        if not isinstance(commit, str) or len(commit) != 40 or any(c not in "0123456789abcdef" for c in commit):
            raise ValueError("Invalid target source commit")
        if not isinstance(identity.get("godot_version"), str) or not identity["godot_version"]:
            raise ValueError("Missing Godot version")
        if any(not _digest(identity.get(key)) for key in ("godot_sha256", "runner_sha256", "policy_sha256")):
            raise ValueError("Invalid runtime/runner/policy hash")
        for key in ("lab_files", "project_inputs"):
            if not isinstance(identity.get(key), dict) or not identity[key] or any(not isinstance(k, str) or not k or not _digest(v) for k, v in identity[key].items()):
                raise ValueError("Invalid source inventory: " + key)
        runtimes = identity.get("runtimes")
        if not isinstance(runtimes, dict) or not runtimes or any(not isinstance(v, dict) or not _digest(v.get("sha256")) or not _nonnegative_int(v.get("size")) for v in runtimes.values()):
            raise ValueError("Invalid native runtime identity")
    for key in IDENTITY_KEYS:
        if key not in bounded_identity or key not in retained_identity or bounded_identity[key] != retained_identity[key]:
            raise ValueError("Source/runtime identity differs or is absent: " + key)
    left, right = _receipt(bounded, False), _receipt(retained, mode == "retention")
    ignored = TREATMENT_KEYS | ({"lifecycle_drain_world_boundaries"} if mode == "frame-drain" else set())
    normalized = lambda cfg: {k: v for k, v in cfg.items() if k not in ignored}
    if normalized(left["configuration"]) != normalized(right["configuration"]):
        raise ValueError("Physical configuration differs")
    # Keep check retention fixed; otherwise two observer variables changed.
    if left["configuration"]["success_check_retention_limit"] != right["configuration"]["success_check_retention_limit"]:
        raise ValueError("Successful-check treatment differs")
    drain_observations = [_frame_drains(left, False), _frame_drains(right, True)] if mode == "frame-drain" else None
    fits = [OnlineFit(), OnlineFit()]
    chain = ["", ""]
    count = 0
    for pair in itertools.zip_longest(_rows(bounded / "samples.jsonl"), _rows(retained / "samples.jsonl")):
        count += 1
        if any(row is None for row in pair):
            raise ValueError("Sample streams have different lengths")
        for key in PHYSICAL_ROW_KEYS:
            if key not in pair[0] or key not in pair[1] or pair[0][key] != pair[1][key]:
                raise ValueError(f"Physical trace differs at step {count}: {key}")
        for index, row in enumerate(pair):
            chain[index] = hashlib.sha256((chain[index] + row["state_digest"]).encode()).hexdigest()
            if chain[index] != row["trace_digest"]:
                raise ValueError(f"Broken trace chain at step {count}")
            if count > WARMUP_STEPS and count % CYCLE_STEPS == 0:
                fits[index].add(count, row["godot_static_memory_bytes"])
    if count != left["steps_completed"] or count != right["steps_completed"] or any(chain[i] != r.get("trace_digest") for i, r in enumerate((left, right))):
        raise ValueError("Truncated sample stream or inconsistent terminal digest")
    if min(f.n for f in fits) < 6:
        raise ValueError("Insufficient matched steady-world memory observations")
    summaries = [f.result() for f in fits]
    result = {"schema": "cybersand.rapier-adversarial.memory-comparison.v1", "eligible_for_comparison": True, "comparison_mode": mode,
            "production_acceptance": False, "leak_verdict": "NOT_ESTABLISHED",
            "physical_trace_identical": True, "semantic_steps_each": count, "trace_digest": chain[0],
            "warmup_steps": WARMUP_STEPS, "observation_phase": "End of each 60-step World lifetime",
            "bounded": {"sample_accounting": left["sample_accounting"], "check_accounting": left["check_accounting"], "static_allocator": summaries[0], "rss": _rss(bounded)},
            "retained": {"sample_accounting": right["sample_accounting"], "check_accounting": right["check_accounting"], "static_allocator": summaries[1], "rss": _rss(retained)},
            "interpretation_limit": "Paired same-source observations can expose retained-observer growth. Allocator retention, backend allocations and uncontrolled host scheduling prevent attributing every remaining RSS increase to a leak."}
    difference = summaries[1]["slope_bytes_per_1000_steps"] - summaries[0]["slope_bytes_per_1000_steps"]
    if mode == "retention":
        result["retained_minus_bounded_slope_bytes_per_1000_steps"] = difference
    else:
        result["no_drain"] = result.pop("bounded")
        result["frame_drain"] = result.pop("retained")
        result["no_drain"]["process_frames"] = drain_observations[0]
        result["frame_drain"]["process_frames"] = drain_observations[1]
        result["drain_minus_no_drain_slope_bytes_per_1000_steps"] = difference
        result["interpretation_limit"] = "A matched bounded-observer pair tests sensitivity to real process-frame opportunities. A change in allocator growth is evidence about lifecycle scheduling; unchanged growth does not identify a native leak or prove its absence."
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mode", choices=("retention", "frame-drain"), default="retention")
    parser.add_argument("--bounded", "--first", dest="bounded", type=Path, required=True, help="Standard completed case directory; first/no-drain arm in frame-drain mode")
    parser.add_argument("--retained", "--second", dest="retained", type=Path, required=True)
    parser.add_argument("--bounded-identity", "--first-identity", dest="bounded_identity", type=Path, required=True)
    parser.add_argument("--retained-identity", "--second-identity", dest="retained_identity", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        raise SystemExit("Refusing to overwrite comparison evidence")
    try:
        result = compare(args.bounded, args.retained, read_json(args.bounded_identity), read_json(args.retained_identity), args.mode)
    except (OSError, ValueError, TypeError, KeyError, OverflowError) as error:
        result = {"schema": "cybersand.rapier-adversarial.memory-comparison.v1", "eligible_for_comparison": False,
                  "production_acceptance": False, "leak_verdict": "NOT_ESTABLISHED", "error": str(error)}
    result["analysis_source_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    temporary = args.output.with_name(args.output.name + ".tmp")
    with temporary.open("x") as handle:
        handle.write(json.dumps(result, indent=2, allow_nan=False) + "\n")
    temporary.replace(args.output)
    print(json.dumps(result, allow_nan=False))
    return 0 if result["eligible_for_comparison"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
