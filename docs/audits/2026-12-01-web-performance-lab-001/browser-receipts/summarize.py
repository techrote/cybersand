#!/usr/bin/env python3
"""Project retained original browser receipts; never launch a workload."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path

SOURCE = "7aa12f4393c093304c96c2404069780439c3de67"
RUN = 46559615117
REFERENCE_RUN = 46562598488
REFERENCE_ARTIFACTS = {
    "firefox-compat": (15446712174, "0db53b7b56633435f807e9012e02f22149cbd9926a9ad3b285064992aaed5519"),
    "firefox-threaded": (15446847129, "af3e8f92dacdfd502f318bcf8dd971fbd3dba6ab1a82cf260190e9f57de93e88"),
    "chromium-threaded": (15447152609, "a96d83ecb9a1336e5f135235bc9bc5fbc40c100fd12bf485a8a630284e5ec566"),
}
RAW_ARRAYS = {"samples_ms", "sample_elapsed_ms"}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def read(path):
    def refuse(value):
        raise ValueError("Non-finite value " + value)
    return json.loads(path.read_text(encoding="utf-8"), parse_constant=refuse)

def select(value, keys):
    if not isinstance(value, dict):
        return None
    return {key: value[key] for key in keys if key in value}

def no_raw(value):
    if isinstance(value, dict):
        return {key: no_raw(item) for key, item in value.items() if key not in RAW_ARRAYS}
    if isinstance(value, list):
        return [no_raw(item) for item in value]
    return value

def wave(value):
    return select(value, (
        "active_chunks", "capacity_refusals", "chunks", "completed_tick", "enabled",
        "extent", "healthy", "last_solved_chunks", "last_tasks", "maximum_participants",
        "native_tick_ms", "physical_save_supported", "resident_cell_bytes", "rounds",
        "scheduling_core_size", "session_generation", "storage_bytes", "substeps", "ticks",
        "transport_configured", "version", "water_cells", "water_quantity",
        "workers_observed", "workers_requested"))

def snapshot(value):
    if not value:
        return None
    app = value.get("application", value if "native" in value else {})
    actors = app.get("actors") or {}
    physical = actors.get("physics_observation") or {}
    return {
        "browser": select(value.get("browser"), ("canvas_pixels", "canvas_css",
            "device_pixel_ratio", "visibility", "wasm_linear_memory_capacity_bytes",
            "javascript_heap")),
        "application": {
            **(select(app, ("scene", "extent", "main_paused", "uptime_ms",
                "process_frames", "physics_frames", "frames_drawn", "viewport",
                "physics_ticks_per_second", "max_physics_steps_per_frame",
                "last_uploaded_render_snapshot_serial", "last_uploaded_revision",
                "godot_static_memory_bytes", "material_presentation_quality",
                "glow_enabled", "vapour_trail_enabled")) or {}),
            "native": select(app.get("native"), ("active_blocks", "backend", "error",
                "failed", "generation", "moves", "parallel_phases", "paused",
                "render_revision", "render_tick", "scanned_cells", "scheduler_jobs",
                "simulation_revision", "tick", "worker_capacity", "worker_participation",
                "workers_requested")),
            "owner_status": select(app.get("owner_status"), (
                "generation", "synchronous_turn_last_ms", "synchronous_turn_max_ms",
                "synchronous_turn_count", "mode", "state", "tick", "turns", "paused")),
            "observation_clock": select(app.get("observation_clock"),
                ("sequence", "nominal_sample_interval_ms", "previous_sample_cost_ms",
                 "sample_interval_ms", "sample_lateness_ms")),
            "observation_phase_costs": app.get("observation_phase_costs"),
            "actors": {**(select(actors, ("actor_session_id", "actor_epoch", "body_publication",
                "physics_steps", "physics_tick", "physical_tick", "total_bodies")) or {}),
                "physics_observation": {k: v for k, v in physical.items()
                    if k not in ("parts", "scope")}},
            "wave_flow": wave(app.get("wave_flow")),
        },
    }

def scheduling(clock):
    if clock is None:
        return None
    result = no_raw({key: value for key, value in clock.items()
        if key not in {"pool_samples", "subsampled_completed_phases", "scopes", "unavailable"}})
    pools = clock.get("pool_samples") or []
    unique = {}
    for row in pools:
        state = {key: value for key, value in row.items() if key != "elapsed_ms"}
        canonical = json.dumps(state, sort_keys=True)
        if canonical not in unique:
            unique[canonical] = {"state": state, "observations": 0,
                "first_elapsed_ms": row.get("elapsed_ms"),
                "last_elapsed_ms": row.get("elapsed_ms")}
        unique[canonical]["observations"] += 1
        unique[canonical]["last_elapsed_ms"] = row.get("elapsed_ms")
    result["pool_metadata"] = {
        "sample_count": len(pools),
        "states": list(unique.values()),
    }
    phase = clock.get("subsampled_completed_phases") or {}
    result["phase_sample_contract"] = {key: phase.get(key) for key in (
        "nominal_sample_interval_ms", "samples_dropped")}
    result["phase_sample_contract"]["count"] = len(phase.get("samples") or [])
    return result

def condition(row):
    result = {key: row[key] for key in ("label", "mode", "viewport",
        "host_resize_and_settle_ms", "subsampled_phase_summary", "all_retained_observations_sleeping",
        "sleep_scope") if key in row}
    result["before"], result["after"] = snapshot(row.get("before")), snapshot(row.get("after"))
    result["scheduling"] = scheduling(row.get("scheduling"))
    if "subsampled_phase_summary" in result:
        result["subsampled_phase_summary"] = {
            key: {name: value for name, value in phase.items() if name != "scope"}
            for key, phase in result["subsampled_phase_summary"].items()}
    if "actor_activity" in row:
        # Every bounded copied sleep/contact observation is retained.
        result["actor_activity"] = row["actor_activity"]
    if "wave_activity" in row:
        activity = row["wave_activity"]
        result["wave_activity"] = {key: wave(value) if key in ("before", "after") else value
            for key, value in activity.items()}
    return result

def input_latency(value):
    if not value:
        return value
    return {**select(value, ("status", "scope")),
        "before": snapshot(value.get("before")), "after": snapshot(value.get("after")),
        "scheduling": scheduling(value.get("scheduling"))}

def overhead(value):
    if not value:
        return value
    rows = []
    for row in value.get("conditions", []):
        rows.append({**{key: item for key, item in row.items()
            if key not in ("before", "after", "scheduling")},
            "before": snapshot(row.get("before")), "after": snapshot(row.get("after")),
            "scheduling": scheduling(row.get("scheduling"))})
    return {**{key: item for key, item in value.items() if key != "conditions"}, "conditions": rows}

def actors(value):
    if not value:
        return value
    result = {key: value[key] for key in ("schema", "status", "recipes", "requested_window_ms",
        "scope", "recipe_sources", "sleep_contract", "original", "waits") if key in value}
    result["conditions"] = [condition(row) for row in value.get("conditions", [])]
    result["adoptions"] = []
    for row in value.get("adoptions", []):
        first = row.get("first_progress") or {}
        result["adoptions"].append({
            **select(row, ("label", "wall_ms", "physical")),
            "observation": snapshot(row.get("observation")),
            "first_progress": {**select(first, ("request_to_observed_progress_ms", "scope")),
                "observation": snapshot(first.get("observation"))}})
    return result

def workload(value):
    if not value:
        return value
    result = {key: snapshot(item) if key in ("imported", "acknowledged") else item
        for key, item in value.items()}
    acknowledged = value.get("acknowledged") or {}
    app = acknowledged.get("application", acknowledged)
    result["accepted_solver_configuration"] = select(app.get("wave_flow"),
        ("parameters", "construction_options"))
    return result

def build_info(value):
    result = dict(value)
    runtime = result.get("water_runtime") or {}
    result["water_runtime"] = {key: item for key, item in runtime.items()
        if key != "native_inputs"}
    result["water_runtime"]["native_inputs_scope"] = (
        "Complete input manifest remains in the hash-bound original report and served source seal.")
    return result

def report(path, root, custody):
    d = read(path)
    assert d["build_info"]["source_commit"] == SOURCE, path
    assert d["status"] == "completed", (path, d["status"])
    artifact = next(row for row in custody if row["name"] == path.relative_to(root).parts[0])
    warm = d.get("running_warmup") or {}
    startup = d.get("startup") or {}
    return {
        "artifact": {**artifact, "run_id": RUN,
            "url": f"https://github.com/techrote/cybersand/actions/runs/{RUN}/artifacts/{artifact['id']}"},
        "original": {"path": str(path.relative_to(root)), "sha256": sha(path.read_bytes()),
            "bytes": path.stat().st_size},
        **select(d, ("schema", "status", "browser", "browser_version",
            "source_scope", "scope", "host_start", "host_end", "harness_sources",
            "options", "launch_options", "response_headers", "total_wall_ms", "page_errors")),
        "build_info": build_info(d["build_info"]),
        "observed_browser": d["conditions"][0]["before"]["browser"],
        "clock_scopes": d["conditions"][0]["scheduling"].get("scopes"),
        "unavailable": d["conditions"][0]["scheduling"].get("unavailable"),
        "cold": {**select(startup, ("cold_launcher_ms", "first_world_ms")),
            "launcher": snapshot(startup.get("launcher")),
            "first_world": snapshot(startup.get("first_world")),
            "scope": "Launcher and first-world intervals are recorded separately; warm measurements exclude them. These are not isolated engine, compile, download or GPU costs."},
        "running_warmup": {**select(warm, ("requested_ticks", "wall_ms")),
            "start": snapshot(warm.get("start")), "end": snapshot(warm.get("end"))},
        "workload": workload(d.get("workload")),
        "conditions": [condition(row) for row in d.get("conditions", [])],
        "observer_overhead": overhead(d.get("observer_overhead")),
        "input_latency": input_latency(d.get("input_latency")),
        "actor_lab": actors(d.get("actor_lab")),
    }

def reference(path):
    d = read(path)
    label = path.parent.name
    artifact_id, expected = REFERENCE_ARTIFACTS[label]
    zip_path = path.parent / "artifact.zip"
    assert sha(zip_path.read_bytes()) == expected, label
    assert d["build_info"]["source_commit"] == SOURCE, path
    result = {
        "artifact": {"id": artifact_id, "zip_sha256": expected, "run_id": REFERENCE_RUN,
            "url": f"https://github.com/techrote/cybersand/actions/runs/{REFERENCE_RUN}/artifacts/{artifact_id}"},
        "original": {"path": str(path.relative_to(path.parent.parent)),
            "sha256": sha(path.read_bytes()), "bytes": path.stat().st_size},
        **select(d, ("status", "browser", "browser_version", "host", "headless",
            "harness_sources", "launch_options", "qualification_scope",
            "cold_launcher_ms", "launcher_to_workbench_ms", "warm_launcher_ms", "elapsed_ms",
            "web_reference_contract", "failure", "failures", "page_errors",
            "request_failures", "browser_process_events")),
        "build_info": build_info(d["build_info"]),
    }
    private = d.get("web_reference_performance")
    result["private_reference"] = None if not private else {
        **{key: item for key, item in private.items() if key != "rows"},
        "rows": [{key: item for key, item in row.items() if key != "tick_samples"}
            for row in private.get("rows", [])],
        "omitted": "Per-tick samples remain in the original receipt; recorded statistics are copied exactly.",
    }
    if private is None:
        result["web_reference_progress"] = d.get("web_reference_progress")
        result["completed_partial_rows"] = len(d.get("web_reference_partial") or [])
    pacing = d.get("web_performance")
    result["pacing"] = None if not pacing else {
        **{key: item for key, item in pacing.items() if key != "conditions"},
        "conditions": [{**{key: item for key, item in row.items()
            if key not in ("samples", "process_cpu_ms")},
            "process_elapsed_ms": row.get("process_cpu_ms"),
            "legacy_field_correction": "Original process_cpu_ms stores elapsed process-section wall time, including preemption; this projection names it process_elapsed_ms."}
            for row in pacing.get("conditions", [])],
    }
    return result

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--input", type=Path, required=True)
    ap.add_argument("--reference-input", type=Path, required=True)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    paths = sorted(args.input.glob("web-performance-browser-*/browser-lab*/report.json"))
    assert len(paths) == 8, len(paths)
    refs = sorted(args.reference_input.glob("*/report.json"))
    assert {p.parent.name for p in refs} == set(REFERENCE_ARTIFACTS)
    custody = read(args.input / "artifact-custody.json")
    result = {
        "schema": "cybersand-web-performance-lab-hosted-browser-summary-v1",
        "application_source": SOURCE,
        "runs": {"main": RUN, "reference": REFERENCE_RUN},
        "scope": "Exact projections of retained original receipts. This analysis launches no workload. Phase quantiles and scheduling distributions are copied, not recomputed; raw arrays remain in hash-bound originals. Every actor classification observation is retained.",
        "cloud_only": True,
        "cautions": [
            "Distinct main browser/profile jobs used different cloud hosts; no cross-profile causal worker comparison.",
            "WASM linear capacity is neither live used memory nor browser-process RSS.",
            "RAF callbacks, engine drawn-frame counts, semantic ticks, engine physics callbacks and actual actor physics steps remain distinct.",
            "Subsampled last-completed phase distributions can overlap and have different ages; they cannot be added or subtracted as a disjoint CPU budget.",
            "Empty-world upload serial remains unchanged; last upload time is historical, not repeated upload work.",
            "Wave512 ordinary walls use material58 ReinforcedConcrete; native corpus walls use legacy material1. Geometry similarity does not establish equal simulation work.",
            "Long Tasks API unsupported in Firefox is unavailable, not zero blocking.",
            "Input proxy includes copied-observer cadence and two RAF opportunities; no GPU fence or physical input-to-photon measurement.",
            "Reference worker requests6 andauto resolve to4; only actual1,2,4 are measured.",
        ],
        "summarizer_sha256": sha(Path(__file__).read_bytes()),
        "reports": [report(path, args.input, custody) for path in paths],
        "reference_reports": [reference(path) for path in refs],
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({"path": str(args.output), "sha256": sha(args.output.read_bytes()),
        "bytes": args.output.stat().st_size, "original_reports": len(paths),
        "reference_reports": len(refs), "conditions": sum(len(r["conditions"]) +
        len((r.get("actor_lab") or {}).get("conditions", [])) for r in result["reports"])}))

if __name__ == "__main__":
    main()

