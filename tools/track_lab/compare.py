#!/usr/bin/env python3
"""Review saved TRACK-LAB-001 artifacts without running physics or ranking by fiat."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
import sys

ARCHITECTURES = ("raycast", "wheels", "bogie", "continuous", "articulated")
TIMINGS = ("mechanics_us", "solver_us", "total_tick_us")
ENVELOPE = {"pitch_degrees": 15.0, "angular_speed_radians_per_second": 0.5,
            "sustained_seconds": 0.5, "departure_search_seconds": 1.0}
CAVEATS = [
    "Incomplete traversal is an outcome, not a mechanism or qualification failure.",
    "Baseline counts exclude wall, wide-gap and engine-limited challenges, controls, damage and sensitivities.",
    "Cleared means the chassis crossed the goal; pitch, exposure and recovery remain separate evidence.",
    "Model slip uses architecture-specific belt semantics; common command error is listed separately.",
    "Contact rows and nominal areas differ by sampling/manifold definition; raw counts are not quality scores.",
    "Damage concepts differ in severity and mechanism; fractional brake behavior is not commonly qualified.",
    "Physical tangential contact force is unavailable from this Rapier getter; motor demand is not measured traction.",
    "Timing is host-sensitive. Repeated case p50 values are not pooled percentiles or production budgets.",
    "Sampled recovery can miss events between samples; it is not an internal solver-state or 3D stability proof.",
    "Planar steering is a separate primitive; physical Windows feel and production integration remain unqualified.",
]


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False)


def read_json(path):
    def reject(value):
        raise ValueError("Nonfinite JSON: " + value)
    value = json.loads(path.read_text(encoding="utf-8"), parse_constant=reject)
    # Also rejects overflow literals such as 1e999, which parse_constant misses.
    canonical(value)
    return value


def median(values):
    present = [v for v in values if v is not None]
    return statistics.median(present) if present else None


def group(row):
    scenario = row["scenario"]
    name = row["case"]
    if scenario.get("damage"):
        return "damage_probe"
    if scenario.get("profile") != "drive":
        return "control_probe"
    if name.startswith("beveled_"):
        return "geometry_sensitivity"
    if name.startswith("traction_"):
        return "material_sensitivity"
    if scenario.get("overrides"):
        return "suspension_sensitivity"
    expected = row.get("terrain_geometry", {}).get("expected", "traversal")
    if expected != "traversal" or name in {"wall", "wide_gap", "steep_slope"}:
        return "negative_challenge"
    return "baseline_terrain" if name == scenario.get("course") else "other_probe"


def wrapped_pitch(sample):
    value = float(sample["pitch"])
    return abs(math.degrees(math.atan2(math.sin(value), math.cos(value))))


def recovered(sample):
    return (not sample.get("fault") and sample["footprint_contacts"] > 0
            and wrapped_pitch(sample) <= ENVELOPE["pitch_degrees"]
            and abs(sample["angular_velocity"]) <= ENVELOPE["angular_speed_radians_per_second"])


def stable_window(trace, start, resolution):
    first = None
    previous = None
    for sample in trace:
        if sample["time"] < start:
            continue
        if (previous is not None and sample["time"] - previous > resolution * 1.5
                or not recovered(sample)):
            first = None
        if recovered(sample):
            if first is None:
                first = sample["time"]
            if sample["time"] - first + 1e-8 >= ENVELOPE["sustained_seconds"]:
                return {"window_start_seconds": first, "confirmed_seconds": sample["time"]}
        previous = sample["time"]
    return None


def recovery_metrics(row, dt):
    trace = row.get("trace", [])
    resolution = float(row.get("trace_stride_ticks", 6)) * dt
    result = {"nominal_sample_seconds": resolution, "envelope": ENVELOPE.copy(),
              "scripted_disturbances": [], "support_loss": None}
    for event in row.get("scripted_events", []):
        event_time = (row["scenario"]["settle_ticks"] + event["at_tick"]) * dt
        observed = [s for s in trace if event_time <= s["time"] <=
                    event_time + ENVELOPE["departure_search_seconds"]]
        first_bad = next((s for s in observed if not recovered(s)), None)
        record = {"input_tick": event["at_tick"], "event_time_seconds": event_time,
                  "impulse": event.get("impulse"), "spin": event.get("spin"),
                  "status": "no_sampled_departure" if observed else "event_not_observed"}
        if first_bad:
            window = stable_window(trace, first_bad["time"], resolution)
            record["first_departure_seconds"] = first_bad["time"]
            record["status"] = "sampled_recovery" if window else "not_recovered_in_record"
            if window:
                record.update(window)
                record["recovery_start_delay_seconds"] = window["window_start_seconds"] - event_time
                record["recovery_confirmed_delay_seconds"] = window["confirmed_seconds"] - event_time
        result["scripted_disturbances"].append(record)
    if row["scenario"].get("course") in {"drop", "small_drop", "ditch", "wide_gap"}:
        polygons = row.get("terrain_geometry", {}).get("polygons", [])
        edge = max(p[0] for p in polygons[0]) if polygons and polygons[0] else None
        half_hull = float(row.get("config", {}).get("chassis_size", [40, 10])[0]) * 0.5
        exposed = [s for s in trace if edge is None or s["position"][0] + half_hull >= edge]
        lost = next((s for s in exposed if s["footprint_contacts"] == 0), None)
        record = {"status": "no_sampled_support_loss", "first_platform_edge_x": edge,
                  "loss_scope": "after chassis front reaches first platform edge",
                  "chassis_front_reached_first_edge": None if edge is None else bool(exposed),
                  "chassis_center_crossed_first_edge": None if edge is None else
                  any(s["position"][0] >= edge for s in trace)}
        if lost:
            window = stable_window(trace, lost["time"], resolution)
            record["first_loss_seconds"] = lost["time"]
            record["status"] = "sampled_recovery" if window else "not_recovered_in_record"
            if window:
                record.update(window)
                record["recovery_start_delay_seconds"] = window["window_start_seconds"] - lost["time"]
                record["recovery_confirmed_delay_seconds"] = window["confirmed_seconds"] - lost["time"]
        result["support_loss"] = record
    return result


def micro_position(row, dt):
    if row["scenario"].get("profile") != "micro":
        return None
    if row["scenario"]["ticks"] != 600:
        return {"status": "unsupported_micro_duration"}
    trace = row.get("trace", [])
    settle = row["scenario"]["settle_ticks"]
    before_reverse = row.get("checkpoints", {}).get("299")
    if not before_reverse:
        before_reverse = next((sample for sample in reversed(trace)
                               if sample["tick"] - settle - 1 <= 299), None)
    final_x = row["final"]["position"][0]
    origin_x = final_x - row["distance"]
    last_stop = [sample for sample in trace if 540 <= sample["tick"] - settle - 1 <= 599]
    result = {"status": "complete" if row["completed_ticks"] == 600 else "partial_record",
        "units": "cells", "origin_x": origin_x,
        "origin_source": "final x minus recorded experiment displacement",
        "held_forward_displacement_cells": None if before_reverse is None else before_reverse["position"][0] - origin_x,
        "forward_observation_control_tick": None if before_reverse is None else before_reverse["tick"] - settle - 1,
        "final_return_error_cells": row["distance"], "last_stop": None}
    if last_stop:
        xs = [sample["position"][0] for sample in last_stop]
        result["last_stop"] = {"observed_control_tick_range": [last_stop[0]["tick"] - settle - 1, last_stop[-1]["tick"] - settle - 1],
            "observed_seconds": last_stop[-1]["time"] - last_stop[0]["time"],
            "net_drift_cells": xs[-1] - xs[0], "position_range_cells": max(xs) - min(xs),
            "nominal_sample_seconds": row.get("trace_stride_ticks", 6) * dt}
    return result


def position_interval(row, start, end):
    """Endpoint displacement only; never imply an unobserved path was stationary."""
    elapsed = end["time"] - start["time"]
    delta = [end["position"][i] - start["position"][i] for i in (0, 1)]
    settle = row["scenario"]["settle_ticks"]
    origin_x = row["final"]["position"][0] - row["distance"]
    return {"observed_control_tick_range": [start["tick"] - settle - 1, end["tick"] - settle - 1],
        "observed_seconds": elapsed, "position_delta_cells": delta,
        "horizontal_net_drift_cells": delta[0],
        "endpoint_displacement_from_settled_origin_cells": end["position"][0] - origin_x,
        "endpoint_solver_velocity_cells_per_second": end.get("velocity")}


def checkpoint_interval(row, start_tick, end_tick):
    checkpoints = row.get("checkpoints", {})
    start, end = checkpoints.get(str(start_tick)), checkpoints.get(str(end_tick))
    if not start or not end:
        return {"status": "missing_checkpoint", "requested_checkpoint_ticks": [start_tick, end_tick]}
    result = position_interval(row, start, end)
    result.update({"status": "checkpoint_interval", "requested_checkpoint_ticks": [start_tick, end_tick],
                   "command_ticks_between_endpoints": end_tick - start_tick,
                   "interpretation": "Includes braking travel; a nonzero endpoint delta alone does not prove continuing hold drift."})
    return result


def sampled_control_phase(row, dt, start_tick, end_tick):
    settle = row["scenario"]["settle_ticks"]
    samples = [s for s in row.get("trace", []) if start_tick <= s["tick"] - settle - 1 <= end_tick]
    endpoint = row.get("checkpoints", {}).get(str(end_tick))
    endpoint_from_checkpoint = bool(endpoint and
        (not samples or endpoint["tick"] > samples[-1]["tick"]))
    if endpoint_from_checkpoint:
        samples.append(endpoint)
    result = {"status": "not_observed", "requested_control_tick_range": [start_tick, end_tick],
              "nominal_sample_seconds": row.get("trace_stride_ticks", 6) * dt}
    if not samples:
        return result
    result.update(position_interval(row, samples[0], samples[-1]))
    xs = [s["position"][0] for s in samples]
    result.update({"status": "sampled_interval", "sampled_position_range_cells": max(xs) - min(xs),
                   "endpoint_source": "checkpoint" if endpoint_from_checkpoint else "trace"})
    return result


def control_phase_metrics(row, dt):
    profile = row["scenario"].get("profile")
    if profile not in {"hold", "reverse", "micro"}:
        return None
    result = {"profile": profile, "units": "cells",
        "final_solver_velocity_cells_per_second": row.get("final", {}).get("velocity"),
        "solver_velocity_scope": "Raw recorded endpoint velocity; sampled displacement is reported independently.",
        "final_displacement_cells": row["distance"]}
    if profile in {"reverse", "micro"}:
        result["final_return_error_cells"] = row["distance"]
    trace = row.get("trace", [])
    if len(trace) >= 2:
        elapsed = trace[-1]["time"] - trace[-2]["time"]
        if elapsed > 0:
            result["final_pose_velocity_cells_per_second"] = [
                (trace[-1]["position"][i] - trace[-2]["position"][i]) / elapsed for i in (0, 1)]
            result["final_pose_velocity_interval_seconds"] = elapsed
    if profile == "hold":
        result["held_brake"] = checkpoint_interval(row, 179, 539)
        result["held_brake_tail"] = sampled_control_phase(row, dt, 480, 539)
    elif profile == "reverse":
        result["initial_stop"] = checkpoint_interval(row, 359, 539)
        result["initial_stop_tail"] = sampled_control_phase(row, dt, 480, 539)
        result["final_stop_tail"] = sampled_control_phase(row, dt, 1020, 1079)
    else:
        result["brake_phases"] = [
            {"phase": name, **sampled_control_phase(row, dt, start, end)}
            for name, start, end in [("before_first_pulse", 0, 119),
                ("after_forward_pulse", 132, 299), ("after_reverse_pulse", 312, 599)]]
    return result


def case_record(row, repeat, dt):
    identity = row["initial_assembly"]
    final = row.get("final", {})
    return {
        "repeat": repeat, "outcome": row["outcome"], "fault": row.get("fault", ""),
        "completed_ticks": row["completed_ticks"], "distance_cells": row["distance"],
        "final_position": final.get("position"),
        "vertical_position_range": [row.get("minimum_y"), row.get("maximum_y")],
        "mean_absolute_x_speed": row["average_speed"],
        "traversal_seconds": row.get("traversal_seconds"),
        "model_slip_abs_mean": row["slip_abs_mean"],
        "model_slip_semantics": final.get("slip_semantics", "architecture-specific proxy"),
        "common_command_error_abs_mean": row["command_speed_error_abs_mean"],
        "max_pitch_degrees": row["max_pitch_degrees"],
        "max_angular_speed": row["max_angular_speed"],
        "loaded_footprint_tick_fraction": row["contact_continuity"],
        "any_suspension_saturation_tick_fraction": row["suspension_saturation_fraction"],
        "reported_solver_contact_points_mean": row["solver_contacts_mean"],
        "reported_solver_contact_points_max": row["solver_contacts_max"],
        "initial_bodies": identity["body_count"], "initial_joints": identity["joint_count"],
        "initial_mass": identity["mass"], "initial_com_offset": identity["com_offset_from_spawn"],
        "initial_inertia": identity["explicit_assembly_inertia"],
        "final_bodies": final.get("body_count"), "final_joints": final.get("joint_count"),
        "body_nodes_surviving": row["body_nodes_surviving"],
        "derailment_ticks": row["derailment_ticks"], "joint_anchor_gap_max": row["joint_gap_max"],
        "timing_us": {key: row[key] for key in TIMINGS},
        "construction_us": row["construction_us"], "destruction_us": row["destruction_us"],
        "trace_sha256": row["trace_sha256"],
        "canonical_trace_sha256": hashlib.sha256(canonical(row["trace"]).encode()).hexdigest(),
        "recovery": recovery_metrics(row, dt),
        "micro_position": micro_position(row, dt),
        "control_phases": control_phase_metrics(row, dt),
    }

def analyze_cases(reports):
    """Pure analysis seam; reports are [(architecture, repeat, raw_report), ...]."""
    groups = {row["case"]: group(row) for _, _, raw in reports for row in raw["results"]
              if "scenario" in row}
    cases = {}
    for architecture, repeat, raw in reports:
        for row in raw["results"]:
            key = (architecture, row["case"])
            item = cases.setdefault(key, {"architecture": architecture, "case": row["case"],
                "group": groups.get(row["case"], "admission_failure"), "repeats": []})
            if "initial_assembly" not in row:
                item["repeats"].append({"repeat": repeat, "outcome": row.get("outcome"),
                    "fault": row.get("fault", "admission_error"), "error": row.get("error"),
                    "measurements_available": False})
            else:
                item["repeats"].append(case_record(row, repeat, raw["dt"]))
    case_rows = []
    architecture_rows = []
    for key in sorted(cases, key=lambda k: (ARCHITECTURES.index(k[0]), k[1])):
        item = cases[key]
        item["repeats"].sort(key=lambda r: r["repeat"])
        hashes = [r.get("canonical_trace_sha256") for r in item["repeats"]]
        item["same_sampled_trace"] = len(hashes) == 2 and None not in hashes and hashes[0] == hashes[1]
        case_rows.append(item)
    for architecture in ARCHITECTURES:
        selected = [c for c in case_rows if c["architecture"] == architecture]
        if not selected:
            continue
        baseline = [c for c in selected if c["group"] == "baseline_terrain"]
        summaries = []
        for repeat in sorted({r["repeat"] for c in selected for r in c["repeats"]}):
            values = [r for c in baseline for r in c["repeats"] if r["repeat"] == repeat]
            flat = next((r for c in selected if c["case"] == "flat" for r in c["repeats"]
                         if r["repeat"] == repeat), {})
            summaries.append({"repeat": repeat, "baseline_cases": len(values),
                "baseline_cleared": sum(r["outcome"] == "cleared" for r in values),
                "baseline_runtime_faults": sum(bool(r.get("fault")) for r in values),
                "initial_bodies": flat.get("initial_bodies"), "initial_joints": flat.get("initial_joints"),
                "flat_timing_p50_us": {k: flat.get("timing_us", {}).get(k, {}).get("p50") for k in TIMINGS},
                "baseline_median_of_case_p50_us": {k: median([
                    r.get("timing_us", {}).get(k, {}).get("p50") for r in values]) for k in TIMINGS}})
        faults = [{"case": c["case"], "repeat": r["repeat"], "fault": r.get("fault"),
                   "surviving_nodes": r.get("body_nodes_surviving")}
                  for c in selected for r in c["repeats"]
                  if r.get("fault") or r.get("body_nodes_surviving", 0)]
        derailments = [{"case": c["case"], "repeat": r["repeat"],
                       "ticks": r.get("derailment_ticks"), "anchor_gap": r.get("joint_anchor_gap_max")}
                      for c in selected for r in c["repeats"] if r.get("derailment_ticks", 0)]
        architecture_rows.append({"architecture": architecture, "repeats": summaries,
            "case_groups": dict(Counter(c["group"] for c in selected)), "runtime_faults": faults,
            "derailments": derailments,
            "sampled_trace_mismatches": [c["case"] for c in selected if not c["same_sampled_trace"]]})
    return architecture_rows, case_rows


def summarize(directory):
    qualification_path = directory / "qualification.json"
    source_path = directory / "source-manifest.json"
    qualification = read_json(qualification_path)
    source = read_json(source_path)
    sha = source.get("source_sha")
    if not isinstance(sha, str) or not re.fullmatch("[0-9a-f]{40}", sha) or qualification.get("source_sha") != sha:
        raise ValueError("Qualification and source manifest must identify one exact source")
    if qualification.get("source_manifest_sha256") != digest(source_path):
        raise ValueError("Qualification source-manifest hash differs")
    platform = {"linux": "Linux", "win32": "Windows", "windows": "Windows"}.get(qualification.get("platform"))
    if platform is None or qualification.get("repeats") != 2:
        raise ValueError("Expected one Linux/Windows qualification with two repeats")
    admitted = {(c["architecture"], c["repeat"]): c for c in qualification.get("campaigns", [])}
    reports, hashes, reference, case_names = [], {}, {}, None
    runtime_identity = None
    for architecture in ARCHITECTURES:
        for repeat in (1, 2):
            name = architecture + "-repeat-" + str(repeat) + ".json"
            path = directory / name
            raw = read_json(path)
            if (raw.get("schema") != "cybersand-track-lab-v1" or raw.get("architecture") != architecture
                    or raw.get("source_sha") != sha or raw.get("platform") != platform
                    or raw.get("backend") != "Rapier2D" or raw.get("suite") != "full"):
                raise ValueError("Report source/platform/architecture mismatch: " + name)
            runtime_key = canonical([raw.get("godot"), raw.get("dt")])
            runtime_identity = runtime_identity or runtime_key
            if runtime_key != runtime_identity or not isinstance(raw.get("dt"), (int, float)) or raw["dt"] <= 0:
                raise ValueError("Runtime or fixed step differs: " + name)
            rows = raw.get("results", [])
            names = [row["case"] for row in rows]
            if len(set(names)) != len(names) or len(names) != qualification.get("expected_cases_per_architecture"):
                raise ValueError("Duplicate or missing case coverage: " + name)
            case_names = case_names or set(names)
            if set(names) != case_names:
                raise ValueError("Case sets differ: " + name)
            info = admitted.get((architecture, repeat))
            file_hash = digest(path)
            if info and (info.get("report") != name or info.get("sha256") != file_hash):
                raise ValueError("Qualification report hash differs: " + name)
            if not info and qualification.get("status") == "passed":
                raise ValueError("Passed qualification omitted campaign: " + name)
            hashes[name] = {"sha256": file_hash, "admitted_by_qualification": bool(info),
                            "reported_failures": raw.get("failures", [])}
            for row in rows:
                if "scenario" not in row:
                    continue  # Preserve failed admission without inventing measurements.
                comparable = canonical({k: row.get(k) for k in
                    ("scenario", "config", "terrain_geometry", "input_schedule", "scripted_events")})
                previous = reference.setdefault(row["case"], comparable)
                if comparable != previous:
                    raise ValueError("Chassis/terrain/input definitions differ for case " + row["case"])
                trace = row.get("trace", [])
                ticks = [sample["tick"] for sample in trace]
                if ticks != sorted(set(ticks)):
                    raise ValueError("Nonmonotone trace: " + name + "/" + row["case"])
                expected_ticks = row["scenario"]["ticks"]
                if not row.get("fault") and row.get("completed_ticks") != expected_ticks:
                    raise ValueError("Truncated nonfaulted experiment: " + name)
                stride = row.get("trace_stride_ticks")
                if stride != 6:
                    raise ValueError("Unknown trace cadence: " + name)
                if not row.get("fault") and len(trace) != (expected_ticks - 1) // stride + 1 + int((expected_ticks - 1) % stride != 0):
                    raise ValueError("Truncated nonfaulted sampled trace: " + name)
                sample_ticks = [row["scenario"]["settle_ticks"] + offset + 1
                                for offset in range(0, row["completed_ticks"], stride)]
                last_tick = row["scenario"]["settle_ticks"] + row["completed_ticks"]
                if row["completed_ticks"] == expected_ticks and sample_ticks[-1] != last_tick:
                    sample_ticks.append(last_tick)
                if ticks != sample_ticks or any(not math.isclose(sample["time"], sample["tick"] * raw["dt"], abs_tol=1e-7) for sample in trace):
                    raise ValueError("Trace timestamps/cadence differ from fixed step: " + name)
            reports.append((architecture, repeat, raw))
    architectures, cases = analyze_cases(reports)
    return {"schema": "cybersand-track-comparison-v1", "source_sha": sha, "platform": platform,
        "qualification_status": qualification.get("status"), "qualification_errors": qualification.get("errors", []),
        "qualification_sha256": digest(qualification_path), "source_manifest_sha256": digest(source_path),
        "report_files": hashes, "dt": reports[0][2]["dt"], "physical_owner_accepted": False,
        "baseline_definition": "Unmodified drive terrain; exclude explicit negative/engine-limited challenges and all control/damage/sensitivity probes.",
        "caveats": CAVEATS, "architectures": architectures, "cases": cases}

def focused_findings(directory, qualification):
    findings = []
    for entry in qualification.get("focused", []):
        path = directory / entry["report"]
        if not path.is_file():
            findings.append({"report": entry["report"], "status": "not_present_in_input"})
            continue
        if digest(path) != entry["sha256"]:
            raise ValueError("Focused report hash differs: " + entry["report"])
        raw = read_json(path)
        if raw.get("failures"):
            findings.append({"report": entry["report"], "failures": raw["failures"]})
        for record in raw.get("records", []):
            if record.get("reference_stability_pass") is False:
                findings.append({"report": entry["report"], "sha256": digest(path),
                    "kind": record.get("kind"), "reference_stability_pass": False,
                    "fault": record.get("after_damage", {}).get("fault"),
                    "damage_ticks": record.get("damage_ticks_executed"),
                    "anchor_gap": record.get("open_loop_peak_anchor_separation"),
                    "qualification_scope": record.get("qualification_scope")})
    return findings


def number(value):
    return "—" if value is None else format(value, ".3f").rstrip("0").rstrip(".")


def table(headers, rows):
    def cell(value):
        return str(value).replace("|", "\\|").replace("\n", " ")
    return ["| " + " | ".join(map(cell, headers)) + " |",
            "| " + " | ".join("---" for _ in headers) + " |",
            *["| " + " | ".join(map(cell, row)) + " |" for row in rows]]


def markdown(report):
    lines = ["# TRACK-LAB-001 comparative observations", "",
        "**Source:** " + report["source_sha"] + "  ",
        "**Platform:** " + report["platform"] + "  ",
        "**Qualification:** " + str(report["qualification_status"]), "",
        "This report supplies observations for the principal's ranking; it does not manufacture a weighted winner.",
        "Distances are cell units. Clearance means crossing the goal, separately from recovery or uprightness.",
        "Each case retains two independent runs in comparison.json. An incomplete probe is not a runtime failure.", "",
        "## Architecture and flat-course cost", "",
        "Costs are per-repeat p50 microseconds on flat terrain; body/joint inventory is initial. "
        "No cross-platform or host-independent timing claim is made.", ""]
    rows = []
    for architecture in report["architectures"]:
        for run in architecture["repeats"]:
            cost = run["flat_timing_p50_us"]
            rows.append([architecture["architecture"], run["repeat"],
                str(run["baseline_cleared"]) + "/" + str(run["baseline_cases"]),
                str(run["initial_bodies"]) + "/" + str(run["initial_joints"]),
                *[number(cost[key]) for key in TIMINGS]])
    lines += table(["Architecture", "Repeat", "Baseline cleared", "Bodies/joints",
                    "Mechanics µs", "Solver µs", "Total µs"], rows)
    for baseline in (True, False):
        lines += ["", "## " + ("Baseline terrain" if baseline else "Controls, challenges and sensitivities"), "",
            "Distance, command error and model slip are medians of the two runs; pitch is the worse recorded peak. "
            "Traversal time uses cleared runs only. Contact and suspension measures remain in the JSON.", ""]
        rows = []
        for item in report["cases"]:
            if (item["group"] == "baseline_terrain") != baseline:
                continue
            runs = item["repeats"]
            rows.append([item["architecture"], item["case"],
                "/".join(str(r["outcome"]) for r in runs),
                number(median([r.get("distance_cells") for r in runs])),
                number(median([r.get("traversal_seconds") for r in runs])),
                number(max((r.get("max_pitch_degrees", 0) for r in runs), default=0)),
                number(median([r.get("common_command_error_abs_mean") for r in runs])),
                number(median([r.get("model_slip_abs_mean") for r in runs]))])
        lines += table(["Architecture", "Case", "Outcomes", "Distance", "Time s",
                        "Peak pitch °", "Command error", "Model slip"], rows)
    lines += ["", "## Sampled recovery", "",
        "A loaded footprint, |pitch| ≤15° and |angular speed| ≤0.5 rad/s must persist for 0.5 s. "
        "Nominal samples are 0.1 s apart. Start delay and confirmation delay are distinct. "
        "No sampled departure/loss is not a successful-landing claim; first-edge exposure is reported separately.", ""]
    rows = []
    for item in report["cases"]:
        for run in item["repeats"]:
            recovery = run.get("recovery", {})
            observations = list(recovery.get("scripted_disturbances", []))
            if recovery.get("support_loss"):
                observations.append(recovery["support_loss"])
            for observed in observations:
                rows.append([item["architecture"], item["case"], run["repeat"], observed["status"],
                    number(observed.get("recovery_start_delay_seconds")),
                    number(observed.get("recovery_confirmed_delay_seconds")),
                    observed.get("chassis_center_crossed_first_edge", "n/a")])
    lines += table(["Architecture", "Case", "Repeat", "Observation", "Start s", "Confirmed s", "Edge crossed"], rows)
    lines += ["", "## Micro-positioning", "",
        "Held forward position uses checkpoint299, or the explicitly identified preceding trace sample. "
        "Return error is relative to the settled experiment origin. Last-stop drift spans observed samples "
        "within control ticks540–599; it is not a metre or centimetre conversion.", ""]
    rows = []
    for item in report["cases"]:
        for run in item["repeats"]:
            micro = run.get("micro_position")
            if micro and "final_return_error_cells" in micro:
                rows.append([item["architecture"], run["repeat"], micro["status"],
                    number(micro["held_forward_displacement_cells"]), number(micro["final_return_error_cells"]),
                    number((micro.get("last_stop") or {}).get("net_drift_cells")),
                    number((micro.get("last_stop") or {}).get("position_range_cells"))])
    lines += table(["Architecture", "Repeat", "Record", "Forward held", "Return error", "Last drift", "Last range"], rows)
    lines += ["", "## Hold and stop phases", "",
        "Hill hold uses checkpoint539 minus checkpoint179 (360 brake ticks); the reverse initial stop uses "
        "checkpoint539 minus checkpoint359 (180 brake ticks). These deltas include braking travel; "
        "the sampled final-second tails distinguish continuing drift. Micro phases use the recorded trace, plus an "
        "end checkpoint when available. Their displayed tick endpoints expose sampling gaps. "
        "Endpoint displacement from origin includes the movement preceding that phase. "
        "Raw final solver velocity and displacement-derived final velocity remain separate fields in JSON.", ""]
    rows = []
    for item in report["cases"]:
        for run in item["repeats"]:
            controls = run.get("control_phases") or {}
            phases = list(controls.get("brake_phases", []))
            for key in ("held_brake", "held_brake_tail", "initial_stop", "initial_stop_tail", "final_stop_tail"):
                if controls.get(key):
                    phases.append({"phase": key, **controls[key]})
            for phase in phases:
                rows.append([item["architecture"], item["case"], run["repeat"], phase["phase"],
                    phase.get("observed_control_tick_range", phase.get("requested_checkpoint_ticks", [])),
                    number(phase.get("horizontal_net_drift_cells")),
                    number(phase.get("endpoint_displacement_from_settled_origin_cells")),
                    number(phase.get("observed_seconds"))])
    lines += table(["Architecture", "Case", "Repeat", "Phase", "Recorded ticks", "Interval Δx",
                    "Endpoint Δx from origin", "Seconds"], rows)
    lines += ["", "## Retained faults and derailment", ""]
    for architecture in report["architectures"]:
        for fault in architecture["runtime_faults"] + architecture["derailments"]:
            lines.append("- " + architecture["architecture"] + ": " + canonical(fault))
        if architecture["sampled_trace_mismatches"]:
            lines.append("- " + architecture["architecture"] + " sampled trace mismatch: " +
                         ", ".join(architecture["sampled_trace_mismatches"]))
    for finding in report.get("focused_findings", []):
        lines.append("- Focused evidence: " + canonical(finding))
    if report.get("qualification_errors"):
        lines += ["", "Qualification errors: " + canonical(report["qualification_errors"])]
    lines += ["", "## Interpretation limits", "", *["- " + c for c in report["caveats"]],
              "", "Report, source-manifest and qualification hashes are preserved in comparison.json.", ""]
    return "\n".join(lines)


def console_receipt(report):
    """Compact, lossless selected measurements; no raw motion trace duplication."""
    repeat_columns = ["repeat", "outcome", "fault", "completed_ticks", "distance_cells",
        "traversal_seconds", "max_pitch_degrees", "common_command_error_abs_mean",
        "model_slip_abs_mean", "loaded_footprint_tick_fraction",
        "any_suspension_saturation_tick_fraction", "derailment_ticks", "joint_anchor_gap_max",
        "body_nodes_surviving"]
    case_rows, observations = [], []
    for item in report["cases"]:
        case_rows.append([item["architecture"], item["case"], item["group"],
            item["same_sampled_trace"], [[run.get(key) for key in repeat_columns]
                                       for run in item["repeats"]]])
        for run in item["repeats"]:
            observed = {"architecture": item["architecture"], "case": item["case"],
                        "repeat": run["repeat"]}
            recovery = run.get("recovery") or {}
            if recovery.get("scripted_disturbances") or recovery.get("support_loss"):
                observed["recovery"] = {key: value for key, value in recovery.items() if key != "envelope"}
            for key in ("micro_position", "control_phases"):
                if run.get(key) is not None:
                    observed[key] = run[key]
            if len(observed) > 3:
                observations.append(observed)
    return {"schema": "cybersand-track-comparison-receipt-v1",
        "source_sha": report["source_sha"], "platform": report["platform"], "dt": report["dt"],
        "qualification_status": report["qualification_status"],
        "qualification_errors": report.get("qualification_errors", []),
        "qualification_sha256": report["qualification_sha256"],
        "source_manifest_sha256": report["source_manifest_sha256"],
        "analysis_tool_sha256": report["analysis_tool_sha256"], "report_files": report["report_files"],
        "physical_owner_accepted": False, "case_count": len(case_rows),
        "baseline_definition": report["baseline_definition"], "architectures": report["architectures"],
        "case_columns": ["architecture", "case", "group", "same_sampled_trace", "repeats"],
        "repeat_columns": repeat_columns, "case_rows": case_rows,
        "recovery_envelope": ENVELOPE.copy(), "control_observations": observations,
        "focused_findings": report.get("focused_findings", []), "caveats": report["caveats"]}


def emit_console_receipt(receipt):
    """Keep each scientific log record bounded and independently identifiable."""
    header = {key: value for key, value in receipt.items()
              if key not in {"case_rows", "control_observations", "architectures"}}
    header["architectures"] = [
        {key: value for key, value in architecture.items() if key not in {"runtime_faults", "derailments"}}
        for architecture in receipt["architectures"]]
    header["case_line_prefix"] = "TRACK_LAB_COMPARISON_CASE"
    print("TRACK_LAB_COMPARISON_RECEIPT " + canonical(header), flush=True)
    observations = {}
    for observed in receipt["control_observations"]:
        observations.setdefault((observed["architecture"], observed["case"]), []).append(observed)
    for row in receipt["case_rows"]:
        architecture, case, group_name, same_trace, repeats = row
        record = {"schema": "cybersand-track-comparison-case-v1",
            "source_sha": receipt["source_sha"], "platform": receipt["platform"],
            "comparison_json_sha256": receipt["comparison_json_sha256"],
            "architecture": architecture, "case": case, "group": group_name,
            "same_sampled_trace": same_trace,
            "repeats": [dict(zip(receipt["repeat_columns"], values)) for values in repeats]}
        if (architecture, case) in observations:
            record["control_observations"] = observations[(architecture, case)]
        print("TRACK_LAB_COMPARISON_CASE " + canonical(record), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="One platform's qualification artifact directory")
    parser.add_argument("--output", type=Path, help="Output directory; defaults to input")
    parser.add_argument("--console-receipt", action="store_true",
                        help="Print compact validated measurements as TRACK_LAB_COMPARISON_RECEIPT JSON")
    args = parser.parse_args()
    try:
        report = summarize(args.input)
        report["focused_findings"] = focused_findings(args.input, read_json(args.input / "qualification.json"))
        report["analysis_tool_sha256"] = digest(Path(__file__))
        output = args.output or args.input
        output.mkdir(parents=True, exist_ok=True)
        (output / "comparison.json").write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
        (output / "comparison.md").write_text(markdown(report), encoding="utf-8")
        receipt = console_receipt(report)
        receipt["comparison_json_sha256"] = digest(output / "comparison.json")
        (output / "comparison-receipt.json").write_text(canonical(receipt) + "\n", encoding="utf-8")
        if args.console_receipt:
            emit_console_receipt(receipt)
        print(json.dumps({"comparison": str(output / "comparison.json"), "cases": len(report["cases"]),
                          "source_sha": report["source_sha"], "qualification_status": report["qualification_status"]}))
        return 0
    except (OSError, ValueError, KeyError, TypeError) as error:
        print("Comparison rejected: " + str(error), file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
