#!/usr/bin/env python3
"""Read-only accounting of the already completed original Windows four-arm run.

No row is removed, reweighted, extrapolated or used to change the original verdict.
The input ZIP and original log identities are authenticated before arithmetic.
"""
from __future__ import annotations

import hashlib
import json
from decimal import Decimal
from pathlib import Path
import sys
import zipfile

ROOT = Path(sys.argv[1])
ARCHIVE_SHA = "ef9679da8045c4e8a3477bd2e58ffa8e63a005a4711e66d5f10f97e4fa998f8b"
REDUCTION_SHA = "0273592382733ca6fdebdb93308a9fcbed378dc780d063b26b56cdc854417786"
SOURCE = "fdeaa353aa019c051f385111dea1f028a7e89961"
OBSERVER = "dabb036364f1e9fd6d7a79b58a585acac304a2a8"
ORDER = ["on", "off", "off", "on"]
WORK = ("visited_cells", "eligible_cores", "scheduled_jobs", "moves")
PHASES = ("mature-before-cut", "damage-response", "mature-after-cut")


def digest(raw: bytes) -> str:
    return hashlib.sha256(raw).hexdigest()


def number(value: object) -> Decimal:
    if isinstance(value, bool) or not isinstance(value, (int, float, Decimal)):
        raise ValueError("Non-numeric clock")
    result = Decimal(str(value))
    if not result.is_finite() or result < 0:
        raise ValueError("Invalid clock")
    return result


def integer(value: object) -> int:
    if type(value) is not int or value < 0:
        raise ValueError("Invalid native work counter")
    return value


def balanced(values: list[Decimal | int]) -> dict:
    on = (Decimal(values[0]) + Decimal(values[3])) / 2
    off = (Decimal(values[1]) + Decimal(values[2])) / 2
    return {"on_mean": on, "off_mean": off, "off_minus_on": off - on}


def json_default(value: object):
    if isinstance(value, Decimal):
        return float(value)
    raise TypeError(type(value).__name__)


original = (ROOT / "original.zip").read_bytes()
reduction_raw = (ROOT / "independent-terminal-reduction.json").read_bytes()
assert digest(original) == ARCHIVE_SHA
assert digest(reduction_raw) == REDUCTION_SHA
reduction = json.loads(reduction_raw, parse_float=Decimal)
assert reduction["source"] == SOURCE and reduction["observer"]["source"] == OBSERVER
assert reduction["observer"]["tree"] == "588ff59baa39b2ba58f1840e2421f61db848a4a0"
assert reduction["all_original_complete_readers_pass"] is True
assert reduction["causal_gain_qualified"] is False
assert [arm["state"] for arm in reduction["arms"]] == ORDER

arms = []
with zipfile.ZipFile(ROOT / "original.zip") as archive:
    for arm in reduction["arms"]:
        raw = archive.read(arm["log_path"])
        assert digest(raw) == arm["log_sha256"]
        terminal = [json.loads(line.split("MEGAFLORA_PERFORMANCE_APP_RESULT ", 1)[1],
                               parse_float=Decimal)
                    for line in raw.decode("utf-8").splitlines()
                    if "MEGAFLORA_PERFORMANCE_APP_RESULT " in line]
        assert len(terminal) == 1 and terminal[0]["ok"] is True
        terminal = terminal[0]
        assert terminal["failures"] == []
        process = arm["process"]
        assert process["natural_completion"] is True
        seconds = number(process["seconds"])
        assert seconds <= 1200
        phases = {}
        for phase in PHASES:
            rows = [row for row in terminal["samples"] if row["phase"] == phase]
            expected = (terminal["performance"]["response_steps"]
                        if phase == "damage-response" else 257)
            assert len(rows) == expected
            ticks = [integer(row["tick"]) for row in rows]
            assert ticks == list(range(ticks[0], ticks[0] + len(rows)))
            assert {row["world_generation"] for row in rows} == {3}
            work_rows = [[integer(row[key]) for key in WORK] for row in rows]
            ack = [number(row["acknowledgement_ms"]) for row in rows]
            native = [number(row["native_ms"]) for row in rows]
            original_phase = arm["sampled_phases"][phase]
            assert sum(ack) == number(original_phase["literal_step_acknowledgement_ms"]["sum"])
            phases[phase] = {
                "rows": len(rows),
                "active_work_rows": sum(any(row) for row in work_rows),
                "all_reported_work_counters_zero": not any(any(row) for row in work_rows),
                "native_work_counter_sums": {
                    key: sum(row[index] for row in work_rows)
                    for index, key in enumerate(WORK)
                },
                "ordered_native_work_counter_rows_sha256": digest(json.dumps(
                    work_rows, separators=(",", ":")).encode()),
                "ack_sum_seconds": sum(ack) / 1000,
                "native_elapsed_sum_seconds": sum(native) / 1000,
                "ack_mean_ms": sum(ack) / len(ack),
                "ack_p95_ms_original_reader": original_phase["literal_step_acknowledgement_ms"]["p95"],
                "ack_over_250_ms_count": sum(value > 250 for value in ack),
                "ack_over_300_ms_count": sum(value > 300 for value in ack),
                "sparse_observed_trace": next({
                    "observed_span_seconds": segment["observed_span_seconds"],
                    "trace_row_count": segment["trace_rows_within_observed_same_generation_serial_interval"],
                    "reasons": segment["sampled_trace_reason_histogram"],
                    "counter_endpoints": segment["sampled_trace_counter_endpoints"],
                } for segment in arm["progress_segments"] if segment["phase"] == phase),
            }
        assert phases["mature-before-cut"]["all_reported_work_counters_zero"]
        assert phases["mature-after-cut"]["all_reported_work_counters_zero"]
        assert terminal["performance"]["response_rest_steps"] == 32
        growth = terminal["play_windows"]
        assert len(growth) == 1 and growth[0]["phase"] == "growth"
        pieces = {
            "growth_play_window_seconds": number(growth[0]["elapsed_seconds"]),
            "precut_257_ack_seconds": phases["mature-before-cut"]["ack_sum_seconds"],
            "response_ack_seconds": phases["damage-response"]["ack_sum_seconds"],
            "postcut_257_ack_seconds": phases["mature-after-cut"]["ack_sum_seconds"],
            "cut_ack_seconds": number(terminal["performance"]["cut_acknowledgement_ms"]) / 1000,
            "live_edit_ack_seconds": number(terminal["performance"]["live_edit_acknowledgement_ms"]) / 1000,
        }
        pieces["unattributed_clock_remainder_seconds"] = seconds - sum(pieces.values())
        assert pieces["unattributed_clock_remainder_seconds"] > 0
        assert sum(pieces.values()) == seconds
        arms.append({
            "ordinal": arm["ordinal"], "state": arm["state"],
            "log_path": arm["log_path"], "log_sha256": digest(raw),
            "original_whole_case_seconds": seconds,
            "checks": terminal["checks"],
            "growth_completed_ticks": growth[0]["completed_ticks"],
            "cut_cells": terminal["performance"]["cut_cells"],
            "regrown_cut_cells": terminal["performance"]["regrown_cut_cells"],
            "phases": phases, "clock_accounting": pieces,
        })

whole = balanced([arm["original_whole_case_seconds"] for arm in arms])
accounting = {key: balanced([arm["clock_accounting"][key] for arm in arms])
              for key in arms[0]["clock_accounting"]}
assert sum(row["off_minus_on"] for row in accounting.values()) == whole["off_minus_on"]
fixed = balanced([sum(arm["phases"][phase]["ack_sum_seconds"]
                      for phase in ("mature-before-cut", "mature-after-cut")) for arm in arms])
native_response = balanced([arm["phases"]["damage-response"]["native_elapsed_sum_seconds"] for arm in arms])
response_work = {key: balanced([arm["phases"]["damage-response"]["native_work_counter_sums"][key]
                              for arm in arms]) for key in WORK}
for value in response_work.values():
    value["on_minus_off_percent_of_off"] = -100 * value["off_minus_on"] / value["off_mean"]

report = {
    "schema": "cybersand.windows-original-mature-fixed-phase-accounting.v1",
    "source": SOURCE, "tree": "2b18586f759f61e62e3c5a30c4bfef1a2a7b0dd5",
    "observer": OBSERVER,
    "artifact": {"run": 48210500648, "attempt": 1, "job": 147985610711,
                 "artifact_id": 16244228753, "bytes": len(original), "sha256": ARCHIVE_SHA},
    "original_terminal_reduction_sha256": REDUCTION_SHA,
    "script_sha256": digest(Path(__file__).read_bytes()),
    "all_four_original_natural_passes": True,
    "original_causal_gain_qualified": False,
    "original_selection_unchanged": "Principal P and production defaults remain unchanged; fdeaa remains experimental.",
    "readback_setup_history": "Two initial attribution-script invocations refused before arithmetic: the existing observer is a nested record, and terminal failures is an empty list, not a count. The script now uses those exact original shapes. No raw data, original reader, fixture, application or verdict changed.",
    "order": ORDER, "arms": arms,
    "balanced_whole_case": whole,
    "balanced_disjoint_observed_clock_accounting": accounting,
    "balanced_fixed_514_step_ack_sum": fixed,
    "fixed_ack_difference_share_of_observed_whole_gap_percent": 100 * fixed["off_minus_on"] / whole["off_minus_on"],
    "response_ack_difference_share_of_observed_whole_gap_percent": 100 * accounting["response_ack_seconds"]["off_minus_on"] / whole["off_minus_on"],
    "balanced_response_step_count": balanced([arm["phases"]["damage-response"]["rows"] for arm in arms]),
    "balanced_response_native_work_counters": response_work,
    "balanced_response_reported_native_elapsed_seconds": native_response,
    "response_native_elapsed_difference_share_of_response_ack_gap_percent": 100 * native_response["off_minus_on"] / accounting["response_ack_seconds"]["off_minus_on"],
    "conclusions": [
        "ON did not perform fewer response Steps or fewer reported native operations. Its response counts and each aggregate work counter are greater than OFF's balanced values.",
        "Most of the observed whole-case clock difference is present in the two complete fixed257-Step ACK populations. Neither population performs reported native work.",
        "The complete observed response native elapsed difference is much smaller than the response ACK difference. This separates the reported native elapsed contribution, not all worker or rendering cost.",
        "Unequal scientific work, recovered census and unobserved spatial/history byte equality still prohibit the original whole-case causal claim. No trimming, normalization, extrapolation or reclassification is made.",
        "The postcut ON ACK tail is worse: the p95 and >250ms counts must accompany the lower mean. Sparse interior ON traces have constant fill counts and increasing accepted returned-reuse counters; they do not identify a refill storm.",
        "The existing observations do not isolate the cause of those tail delays or establish a further helper correctness/performance defect. No additional source correction or application run follows from this accounting alone.",
    ],
    "clock_scope_limits": [
        "Accounting is an identity over disjoint recorded fixture intervals, not a fitted performance model or causal attribution.",
        "The remainder includes startup, replacement, pause acknowledgement, checks/readbacks/screenshots, gaps between Steps, reopen and shutdown. Its components are not individually timed.",
        "Growth elapsed ends before pause acknowledgement while completed_ticks is read after it; no per-tick normalization is performed.",
        "Literal Step ACK includes admission, owner/publication and process-frame polling; it is not an isolated GPU or Main-frame timer.",
        "Native milliseconds are the reported native adapter elapsed, not summed CPU or all worker activity.",
        "Sparse trace intervals do not cover exact whole phase boundaries and cannot pair an individual ACK tail with a helper callback.",
        "Returned-reuse counters count accepted returned boundaries; they do not measure GPU time or the number of eliminated GPU draws.",
    ],
    "source_interpretation_receipts": [
        {"git_blob": "ac3cbc47b0e620f50b92e35dbe79a8d3c7904783", "sha256": "354158666ad8d28779081a52bd01f446b497d31b66e085ee583abb87e83fbfc1"},
        {"git_blob": "de2d34b3ecdbd45f37ecaab386fe3af7e315a713", "sha256": "e4924d4951ca0d15223f8c8ca94fedf215ec1f55f8c00570777f8b48d512c289"},
    ],
}
destination = ROOT / "fixed-phase-accounting.json"
destination.write_text(json.dumps(report, sort_keys=True, indent=2, default=json_default) + "\n")
print(json.dumps({"report": str(destination), "bytes": destination.stat().st_size,
                  "sha256": digest(destination.read_bytes()),
                  "whole": whole, "accounting": accounting, "fixed": fixed,
                  "native_response": native_response, "response_work": response_work},
                 default=json_default))
