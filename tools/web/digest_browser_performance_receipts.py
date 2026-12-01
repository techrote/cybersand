#!/usr/bin/env python3
"""Read retained browser receipts without running a workload.

Output is an explicitly selected/bounded view of original JSON, authenticated by
the complete original file hash. No percentile or missing observation is invented.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path


def strict_json(path: Path):
    def refuse(value):
        raise ValueError("Non-finite JSON number: " + value)
    return json.loads(path.read_text(encoding="utf-8"), parse_constant=refuse)


def bounded(value):
    if isinstance(value, dict):
        return {key: bounded(item) for key, item in value.items()}
    if isinstance(value, list):
        if len(value) <= 4:
            return [bounded(item) for item in value]
        return {"selection": "first two and last two original entries; not a distribution",
                "original_length": len(value),
                "first": [bounded(item) for item in value[:2]],
                "last": [bounded(item) for item in value[-2:]]}
    return value


def selected(value, keys):
    if not isinstance(value, dict):
        return None
    return {key: bounded(value[key]) for key in keys if key in value}


def snapshot(value):
    if not isinstance(value, dict):
        return None
    app = value.get("application")
    return {"browser": value.get("browser"),
            "application_keys": sorted(app) if isinstance(app, dict) else None,
            "application": selected(app, (
                "scene", "extent", "native", "actors", "owner", "workbench",
                "physics_ticks_per_second", "observation_clock", "render_presentation",
                "wave_flow", "main_paused", "process_frames", "physics_frames",
                "frames_drawn", "uptime_ms", "viewport", "capabilities",
                "emscripten_threads", "worker_pool", "threads"))}


def condition(value):
    clock = value.get("scheduling") or {}
    result = {key: bounded(value[key]) for key in (
        "label", "status", "mode", "viewport", "actor_activity", "activity",
        "wave_activity", "all_retained_observations_sleeping", "sleep_scope",
        "subsampled_phase_summary", "resize_and_settle_ms") if key in value}
    result["condition_keys"] = sorted(value)
    result["scheduling_keys"] = sorted(clock)
    result["before"], result["after"] = snapshot(value.get("before")), snapshot(value.get("after"))
    result["scheduling"] = selected(clock, (
        "same_world", "same_actor_owner", "application_start", "application_end",
        "application_rates", "longtasks", "long_tasks", "raf_interval_ms",
        "raf_callback_hz", "timer_lateness_ms", "timer_interval_ms", "pool_samples",
        "pool_samples_dropped", "pool", "native_participation", "duration_ms",
        "elapsed_ms", "document_visibility_start", "document_visibility_end",
        "hidden_transitions", "probe_cost", "callback_cost_ms"))
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--expected-reports", type=int, default=8)
    args = parser.parse_args()
    root, output = args.input.resolve(), args.output.resolve()
    if output.exists():
        parser.error("Use a fresh output directory")
    originals = sorted(root.rglob("report.json"))
    if len(originals) != args.expected_reports:
        parser.error(f"Expected {args.expected_reports} original reports, found {len(originals)}")
    output.mkdir(parents=True)
    index = {"schema": "cybersand-retained-browser-receipt-index-v1",
             "application_source": args.source, "reports": []}
    for number, path in enumerate(originals, 1):
        data = path.read_bytes()
        receipt = strict_json(path)
        if receipt.get("build_info", {}).get("source_commit") != args.source:
            raise ValueError("Original application source differs: " + str(path))
        actor = receipt.get("actor_lab") or {}
        startup = receipt.get("startup") or {}
        result = {
            "schema": "cybersand-retained-browser-receipt-digest-v1",
            "scope": "Selected original fields; long arrays explicitly retain first/last entries. Original complete file hash binds the retained artifact. No workload rerun or fabricated missing data.",
            "original_path": str(path.relative_to(root)),
            "original_sha256": hashlib.sha256(data).hexdigest(),
            "original_bytes": len(data),
            "status": receipt.get("status"), "error": receipt.get("error"),
            "build_info": receipt.get("build_info"),
            "browser_version": receipt.get("browser_version"),
            "launch_options": receipt.get("launch_options"),
            "host_start": receipt.get("host_start"), "host_end": receipt.get("host_end"),
            "harness_sources": receipt.get("harness_sources"), "options": receipt.get("options"),
            "startup": {key: snapshot(value) if isinstance(value, dict) and "application" in value else bounded(value)
                        for key, value in startup.items()},
            "running_warmup": bounded(receipt.get("running_warmup")),
            "input_latency": bounded(receipt.get("input_latency")),
            "observer_overhead": bounded(receipt.get("observer_overhead")),
            "conditions": [condition(row) for row in receipt.get("conditions", [])],
            "actor_lab": {
                "status": actor.get("status"), "scope": actor.get("scope"),
                "sleep_contract": actor.get("sleep_contract"),
                "keys": sorted(actor),
                "waits": [bounded(row) for row in actor.get("waits", [])],
                "adoptions": [{key: snapshot(value) if key == "observation" else
                               {"request_to_observed_progress_ms": value.get("request_to_observed_progress_ms"),
                                "scope": value.get("scope"), "observation": snapshot(value.get("observation"))}
                               if key == "first_progress" else bounded(value)
                               for key, value in row.items()} for row in actor.get("adoptions", [])],
                "conditions": [condition(row) for row in actor.get("conditions", [])]},
            "top_level_keys": sorted(receipt)}
        destination = output / f"report-{number:02d}.json"
        destination.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n", encoding="utf-8")
        index["reports"].append({"path": destination.name, "original_path": result["original_path"],
                                 "original_sha256": result["original_sha256"],
                                 "digest_sha256": hashlib.sha256(destination.read_bytes()).hexdigest()})
        print("WEB_PERF_RECEIPT " + json.dumps(result, separators=(",", ":"), allow_nan=False), flush=True)
    (output / "index.json").write_text(json.dumps(index, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print("WEB_PERF_RECEIPT_INDEX " + json.dumps(index, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    main()
