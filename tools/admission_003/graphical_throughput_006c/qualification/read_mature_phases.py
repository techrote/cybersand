#!/usr/bin/env python3
"""Read the unchanged original Mature/Megaflora observations without inventing time.

Original Play samples observe the latest published tick once per frame; they
are not a complete native work ledger. Manual Steps have exact one-tick
acknowledgement observations. Neither gives GPU duration or isolates pacing.
This reader does not replace the original acceptance reader/supervisor.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import re
import statistics

FIXTURE = "329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40"
RECIPE = "3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864"
TERMINAL = "MEGAFLORA_PERFORMANCE_APP_RESULT "
PROGRESS = "MEGAFLORA_PERFORMANCE_PROGRESS "
PREFIX = re.compile(r"^(?:\d{4}-\d\d-\d\dT\S+Z )?")
PHASES = ("application_startup", "world_preparation", "installation", "growth",
          "mature_census", "pre_cut_rest", "cutting", "damage_response", "recovery",
          "post_cut_rest", "live_editing", "authored_reopening", "gallery_capture", "natural_shutdown")
COMPONENTS = ("native_pacing", "snapshot_construction", "projection", "texture_preparation",
              "actual_upload", "render_submission", "render_completion", "workbench_processing")
MANUAL = {"mature-before-cut": "pre_cut_rest", "damage-response": "damage_response",
          "mature-after-cut": "post_cut_rest"}
CAPTURES = ("performance-settled", "performance-cut", "performance-recovered",
            "performance-live-edit", "performance-reopened")


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def strict_json(raw):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            require(key not in result, "duplicate JSON key: " + key)
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=unique,
                      parse_constant=lambda token: (_ for _ in ()).throw(ValueError("nonfinite JSON: " + token)))


def digest(value):
    return sha(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode())


def number(value, label):
    require(type(value) in (int, float) and math.isfinite(value) and value >= 0, label + " must be finite/nonnegative")
    return value


def distribution(values):
    if not values:
        return None
    ordered = sorted(number(v, "duration") for v in values)
    return {"n": len(ordered), "mean_ms": statistics.fmean(ordered),
            **{f"p{q}_ms": ordered[math.ceil(len(ordered) * q / 100) - 1] for q in (50, 95, 99)},
            "worst_ms": ordered[-1], "sum_ms": math.fsum(ordered), "quantile": "nearest_rank"}


def observations(raw):
    require(len(raw) <= 32 * 1024 * 1024, "bounded source log required")
    terminal, progress = [], []
    for line in raw.decode("utf-8-sig").splitlines():
        line = PREFIX.sub("", line, count=1)
        if line.startswith(TERMINAL):
            terminal.append(strict_json(line[len(TERMINAL):]))
        elif line.startswith(PROGRESS):
            progress.append(strict_json(line[len(PROGRESS):]))
    require(len(terminal) <= 1, "duplicate terminal cannot establish completion")
    require(len(progress) <= 1024, "bounded raw progress population exceeded")
    for row in progress:
        require(isinstance(row, dict) and isinstance(row.get("phase"), str), "invalid progress row")
        for key in ("elapsed_msec", "phase_elapsed_msec", "tick", "publication_serial", "world_generation",
                    "process_frames", "rendered_frames"):
            number(row.get(key), key)
    # A failed original supervisor prints a diagnostic tail before replaying
    # the full captured stream. Keep that fact, count an exact JSON duplicate
    # once, and order sampled frontiers by their own engine uptime. Provider
    # console ordering/timestamps are not an additional execution witness.
    original_count = len(progress)
    unique = {digest(row): row for row in progress}
    progress = sorted(unique.values(), key=lambda row: row["elapsed_msec"])
    require(len(progress) <= 256, "original bounded unique progress population exceeded")
    return terminal[0] if terminal else None, progress, original_count


def reduce_log(raw, provenance=None):
    terminal, progress, raw_progress_count = observations(raw)
    grouped = defaultdict(list)
    for row in progress:
        grouped[row["phase"]].append(row)
    marker_spans = [{"phase": phase, "observations": len(rows),
                     "first_engine_elapsed_ms": rows[0]["elapsed_msec"],
                     "last_engine_elapsed_ms": rows[-1]["elapsed_msec"],
                     "last_observed_phase_elapsed_ms": rows[-1]["phase_elapsed_msec"],
                     "first": rows[0], "last": rows[-1]}
                    for phase, rows in grouped.items()]
    report = {"schema": "cybersand.006c.original-mature-phase-account.v1", "raw_log_sha256": sha(raw),
              "provenance": provenance or {}, "terminal_present": terminal is not None,
              "original_acceptance_claim": False, "physical_owner_acceptance": False,
              "progress": marker_spans, "raw_progress_rows": raw_progress_count,
              "unique_progress_rows": len(progress),
              "exact_duplicate_progress_rows": raw_progress_count - len(progress),
              "progress_clock_scope": "Engine uptime and bounded sampled frontiers; GitHub timestamps may be buffered and are not phase timings.",
              "last_observed_frontier": progress[-1] if progress else None,
              "phases": {name: {"wall_seconds": None, "native_reported_ms": None,
                                  "components_seconds": {key: None for key in COMPONENTS},
                                  "attribution": "unmeasured"} for name in PHASES},
              "unmeasured_components": list(COMPONENTS), "gpu_execution_timing_available": False,
              "sampling_caution": "Growth observes latest published tick once per frame; never sum it as all native work. Step acknowledgement includes pacing, image publication, draw/frame observation and other owner work; its residual is not GPU cost."}
    if terminal is None:
        report["status"] = "censored_or_incomplete_no_terminal"
        report["work"] = None
        return report
    require(terminal.get("schema") == "cybersand.megaflora-performance.app.v1", "wrong original terminal schema")
    source = terminal.get("source_identity", {})
    require(source.get("performance_app_sha256") == FIXTURE and source.get("performance_fixture_sha256") == RECIPE,
            "original fixture/recipe identity differs")
    performance = terminal["performance"]
    report.update(source_identity=source, checks=terminal["checks"], failures=terminal["failures"],
                  producer_ok=terminal.get("ok") is True, native_backend=terminal.get("native_backend") is True,
                  status="terminal_observed", natural_shutdown_observed=performance.get("natural_shutdown") is True)
    require(terminal.get("progress_observations") == progress, "terminal progress differs from raw progress rows")
    samples = terminal["samples"]
    require(isinstance(samples, list) and len(samples) <= 100000, "bounded original sample population")
    by_phase = defaultdict(list)
    for sample in samples:
        require(sample.get("phase") in (*MANUAL, "growth"), "unknown original work phase")
        for key in ("acknowledgement_ms", "native_ms", "visited_cells", "scheduled_jobs", "eligible_cores",
                    "moves", "tick", "world_generation"):
            number(sample.get(key), key)
        by_phase[sample["phase"]].append(sample)
    if terminal.get("ok") is not True or terminal["failures"]:
        # A genuine original assertion can terminate before later phases.
        # Preserve its actual observations rather than calling the evidence
        # malformed because future damage/recovery/captures never ran.
        report["status"] = "failed_terminal_observed"
        manual_work = {}
        for sample_phase, phase in MANUAL.items():
            rows = by_phase[sample_phase]
            if not rows:
                report["phases"][phase]["availability"] = "no observations before original failure"
                continue
            ack = distribution([row["acknowledgement_ms"] for row in rows])
            native = distribution([row["native_ms"] for row in rows])
            work = [{key:row[key] for key in ("tick","world_generation","visited_cells","scheduled_jobs","eligible_cores","moves")}
                    for row in rows]
            rest = all(all(row[key] == 0 for key in ("visited_cells","scheduled_jobs","eligible_cores","moves")) for row in rows)
            report["phases"][phase].update(wall_seconds=ack["sum_ms"]/1000,native_reported_ms=native["sum_ms"],
                acknowledgement_distribution=ack,native_tick_distribution=native,zero_native_work=rest,
                acknowledgement_minus_reported_native_ms=ack["sum_ms"]-native["sum_ms"],
                attribution="observed original one-tick intervals before failure; absent future phases remain unmeasured",
                residual_category="unattributed, includes native pacing and graphical/frame observation")
            manual_work[sample_phase] = {"steps":len(rows),"first_tick":rows[0]["tick"],"last_tick":rows[-1]["tick"],
                "counter_sequence_sha256":digest(work),"zero_native_work":rest,
                "consecutive_same_generation":all(b["tick"] == a["tick"]+1 and b["world_generation"] == a["world_generation"] for a,b in zip(rows,rows[1:]))}
        windows = terminal.get("play_windows",[])
        if windows:
            require(len(windows) == 1 and windows[0]["phase"] == "growth", "original observed growth window identity")
            growth = windows[0]
            require(growth["completed_ticks"] == growth["last_tick"]-growth["first_tick"] and
                    growth["requested_ticks"] == 32768,"original growth observations inconsistent")
            report["phases"]["growth"].update(wall_seconds=number(growth["elapsed_seconds"],"growth wall interval"),
                attribution="observed original Play interval before failure",actual_window=growth,
                latest_tick_samples=len(by_phase["growth"]),all_native_ticks_measured=False)
        report["phases"]["gallery_capture"].update(captures=terminal.get("frames",[]),timing_measured=False)
        report["phases"]["natural_shutdown"]["completion_observed"] = performance.get("natural_shutdown") is True
        report["work"] = {"manual":manual_work,"growth":windows,"population_complete":False,
                          "full_physical_state_identity":None,"future_work_not_inferred":True}
        report["sum_nonoverlapping_observed_wall_seconds"] = math.fsum(row["wall_seconds"] for row in report["phases"].values() if row["wall_seconds"] is not None)
        report["remaining_application_wall_seconds"] = None
        report["remaining_wall_reason"] = "Original assertion failure ended the exercise; only observed intervals are retained."
        return report
    manual_work = {}
    for sample_phase, phase in MANUAL.items():
        rows = by_phase[sample_phase]
        require(rows, "missing original manual phase: " + sample_phase)
        require(all(b["tick"] == a["tick"] + 1 and b["world_generation"] == a["world_generation"]
                    for a, b in zip(rows, rows[1:])), "manual Step population is not consecutive")
        ack = distribution([s["acknowledgement_ms"] for s in rows])
        native = distribution([s["native_ms"] for s in rows])
        require(all(s["acknowledgement_ms"] > 0 for s in rows), "manual Step must retain actual acknowledgement")
        rest = all(all(s[k] == 0 for k in ("visited_cells", "scheduled_jobs", "eligible_cores", "moves")) for s in rows)
        if sample_phase != "damage-response":
            require(len(rows) == 257 and rest, "unchanged original 257 zero-work rest Steps required")
        else:
            require(len(rows) == performance["response_steps"] <= 4096, "response Step count mismatch")
        report["phases"][phase].update(wall_seconds=ack["sum_ms"] / 1000, native_reported_ms=native["sum_ms"],
            attribution="sum of complete one-tick acknowledgement intervals; no component separation",
            acknowledgement_distribution=ack, native_tick_distribution=native,
            acknowledgement_minus_reported_native_ms=ack["sum_ms"] - native["sum_ms"],
            residual_category="unattributed, includes native pacing and graphical/frame observation", zero_native_work=rest)
        work = [{k: s[k] for k in ("tick", "world_generation", "visited_cells", "scheduled_jobs", "eligible_cores", "moves")}
                for s in rows]
        manual_work[sample_phase] = {"steps": len(rows), "first_tick": rows[0]["tick"], "last_tick": rows[-1]["tick"],
                                    "counter_sequence_sha256": digest(work), "zero_native_work": rest}
    windows = terminal["play_windows"]
    require(len(windows) == 1 and windows[0]["phase"] == "growth", "original single growth window required")
    growth = windows[0]
    require(growth["completed_ticks"] == growth["last_tick"] - growth["first_tick"] >= growth["requested_ticks"] == 32768,
            "original growth work reduced or inconsistent")
    number(growth["elapsed_seconds"], "growth wall interval")
    report["phases"]["growth"].update(wall_seconds=growth["elapsed_seconds"],
        attribution="original Play interval through requested tick frontier; following pause acknowledgement not included",
        frame_distribution={"n": growth["frames"], "p50_ms": growth.get("frame_ms_p50"),
                            "p95_ms": growth.get("frame_ms_p95"), "worst_ms": growth.get("frame_ms_max"),
                            "p99_ms": None, "mean_ms": None,
                            "missing_reason": "Original footer retains no complete raw frame-interval vector."},
        latest_tick_samples=len(by_phase["growth"]), all_native_ticks_measured=False)
    for phase, key in (("cutting", "cut_acknowledgement_ms"), ("live_editing", "live_edit_acknowledgement_ms")):
        report["phases"][phase].update(wall_seconds=number(performance[key], key) / 1000,
            attribution="original edit acknowledgement interval only; surrounding readbacks/census/play are unmeasured")
    frames = terminal["frames"]
    require(tuple(frame["name"] for frame in frames) == CAPTURES, "original five capture population differs")
    report["phases"]["gallery_capture"].update(captures=[{k: frame[k] for k in ("name", "sha256", "width", "height", "publication_witness")}
                                                               for frame in frames], timing_measured=False)
    report["phases"]["natural_shutdown"]["completion_observed"] = performance.get("natural_shutdown") is True
    report["phases"]["authored_reopening"].update(authored_transitions=terminal["authored_transitions"],
        scope=performance["persistence_scope"])
    report["work"] = {"growth": {k: growth[k] for k in ("first_tick", "last_tick", "completed_ticks", "requested_ticks")},
        "manual": manual_work, "cut_cells": performance["cut_cells"], "live_edit_cells": performance["live_edit_cells"],
        "cut_tick": performance["cut_tick"], "live_edit_tick": performance["live_edit_tick"],
        "capture_population": list(CAPTURES), "recipe_sha256": digest(performance["recipe"]),
        "physical_state_summary_sha256": digest({k: performance[k] for k in
            ("seed_census", "mature_census", "recovered_census", "live_edit_census", "reopened_census",
             "cut_before_materials", "cut_erased_materials", "cut_recovered_materials")}),
        "full_physical_state_identity": None,
        "identity_limit": "Material census/selected regions are summaries, not complete physical-state identity."}
    known = math.fsum(row["wall_seconds"] for row in report["phases"].values() if row["wall_seconds"] is not None)
    report["sum_nonoverlapping_observed_wall_seconds"] = known
    report["remaining_application_wall_seconds"] = None
    report["remaining_wall_reason"] = "No source-bound process receipt has been joined; initial/final work and gaps are unmeasured."
    return report


def compare(left, right):
    reasons = []
    if not left.get("terminal_present") or not right.get("terminal_present"):
        reasons.append("at least one original is censored or incomplete")
    host_a, host_b = left.get("provenance", {}).get("same_host_session_id"), right.get("provenance", {}).get("same_host_session_id")
    if not host_a or host_a != host_b:
        reasons.append("balanced same-host execution identity is absent or different")
    a, b = left.get("work"), right.get("work")
    if a != b:
        reasons.append("actual growth/Step/counter/physical-state summary populations differ")
    if not a or not b or not a.get("full_physical_state_identity") or not b.get("full_physical_state_identity"):
        reasons.append("the original fixture does not certify complete physical-state identity")
    return {"schema": "cybersand.006c.original-mature-comparability.v1", "equal_work_application_claim_allowed": False,
            "reasons": reasons, "left_log_sha256": left["raw_log_sha256"], "right_log_sha256": right["raw_log_sha256"],
            "comparison_scope": "Original acceptance observations remain useful; these records alone cannot prove a causal equal-work acceleration."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--log", type=Path, required=True)
    parser.add_argument("--provenance", type=Path)
    parser.add_argument("--compare", type=Path, help="Existing phase report, not a replacement input log")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    provenance = strict_json(args.provenance.read_bytes()) if args.provenance else {}
    report = reduce_log(args.log.read_bytes(), provenance)
    if args.compare:
        report["comparison"] = compare(strict_json(args.compare.read_bytes()), report)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "terminal": report["terminal_present"], "output": str(args.output)}))


if __name__ == "__main__":
    main()
