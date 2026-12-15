"""Phase budget and clock reconciliation for the MEGAFLORA mature-response case.

Reads one `test_megaflora_performance_app` process log (local or a hosted
case artifact) and, optionally, the runner's `<case>.process.json`. It reports
what the application observed; it never relabels a timeout, never fills in
unobserved phases and never treats a sparse progress sample as complete work.

* Progress rows are sparse (about every 10 s, plus forced phase boundaries).
  Identical rows repeated by duplicated log tails are counted and removed.
* Rows are ordered by the application's monotonic clock (`elapsed_msec`).
* When the outer case deadline fired, rows stamped after the observed deadline
  were emitted while the runner captured diagnostics before retiring the
  process. They are reported separately as post-deadline output, and the
  frontier at the deadline is the last row at or before it. The application
  clock starts after the runner's own clock, so this split is conservative.
* `MEGAFLORA_PERFORMANCE_PHASE` records (fixture revisions with a phase budget)
  give exact monotonic phase spans; older logs fall back to sampled bounds.
* Worker turn rate is the publication-serial rate. The Workbench worker
  publishes once per turn at a 60 Hz target, so a paused phase with zero
  native work should still show about 60 publications per second.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

PROGRESS = "MEGAFLORA_PERFORMANCE_PROGRESS "
PHASE = "MEGAFLORA_PERFORMANCE_PHASE "
RESULT = "MEGAFLORA_PERFORMANCE_APP_RESULT "
DEVICE = "Using Device:"
TARGET_HZ = 60.0


def _payload(line: str, marker: str) -> str | None:
    index = line.find(marker)
    return None if index < 0 else line[index + len(marker):].strip()


def parse_log(text: str) -> dict:
    rows: list[dict] = []
    seen: set[str] = set()
    duplicates = 0
    phases: list[dict] = []
    seen_phases: set[str] = set()
    result = None
    device = None
    for line in text.splitlines():
        if device is None and DEVICE in line:
            device = line.split(DEVICE, 1)[1].strip()
        payload = _payload(line, PROGRESS)
        if payload is not None:
            try:
                row = json.loads(payload)
            except json.JSONDecodeError:
                continue  # A truncated tail line is not an observation.
            key = json.dumps(row, sort_keys=True)
            if key in seen:
                duplicates += 1
                continue
            seen.add(key)
            rows.append(row)
            continue
        payload = _payload(line, PHASE)
        if payload is not None:
            try:
                phase = json.loads(payload)
            except json.JSONDecodeError:
                continue
            key = json.dumps(phase, sort_keys=True)
            if key not in seen_phases:
                seen_phases.add(key)
                phases.append(phase)
            continue
        payload = _payload(line, RESULT)
        if payload is not None and result is None:
            try:
                result = json.loads(payload)
            except json.JSONDecodeError:
                result = {"unparsed_result": True}
    rows.sort(key=lambda row: (row.get("elapsed_msec", 0), row.get("tick", 0)))
    return {"rows": rows, "duplicate_rows": duplicates, "phases": phases, "result": result, "device": device}


def _rate(rows: list[dict], key: str) -> float | None:
    if len(rows) < 2:
        return None
    seconds = (rows[-1]["elapsed_msec"] - rows[0]["elapsed_msec"]) / 1000.0
    if seconds <= 0:
        return None
    return (rows[-1][key] - rows[0][key]) / seconds


def sampled_phases(rows: list[dict]) -> list[dict]:
    order: list[str] = []
    grouped: dict[str, list[dict]] = {}
    for row in rows:
        if row["phase"] not in grouped:
            order.append(row["phase"])
            grouped[row["phase"]] = []
        grouped[row["phase"]].append(row)
    out = []
    for name in order:
        group = grouped[name]
        entry = {"phase": name, "samples": len(group),
                 "first_elapsed_s": group[0]["elapsed_msec"] / 1000.0,
                 "last_elapsed_s": group[-1]["elapsed_msec"] / 1000.0,
                 "first_tick": group[0]["tick"], "last_tick": group[-1]["tick"],
                 "ticks_per_second": _rate(group, "tick"),
                 "rendered_fps": _rate(group, "rendered_frames"),
                 "publications_per_second": _rate(group, "publication_serial")}
        if all("worker_overruns" in row for row in group):
            entry["worker_overruns"] = group[-1]["worker_overruns"] - group[0]["worker_overruns"]
        out.append(entry)
    return out


def exact_phases(phases: list[dict]) -> list[dict]:
    out = []
    for phase in phases:
        start, end = phase.get("start", {}), phase.get("end", {})
        seconds = phase.get("seconds")
        entry = {"phase": phase.get("phase"), "seconds": seconds}
        for key in ("tick", "rendered_frames", "publication_serial", "worker_overruns"):
            if key in end and key in start:
                entry[key] = end[key] - start[key]
        if seconds:
            if "rendered_frames" in entry:
                entry["rendered_fps"] = entry["rendered_frames"] / seconds
            if "publication_serial" in entry:
                entry["publications_per_second"] = entry["publication_serial"] / seconds
        out.append(entry)
    return out


def worker_cadence(rows: list[dict]) -> dict:
    """Worker turn rate where native work cannot explain a shortfall."""
    paused_rest = [row for row in rows if row.get("paused") and row.get("visited_cells") == 0
                   and row["phase"] in ("mature-before-cut", "mature-after-cut")]
    playing_rest = [row for row in rows if row["phase"] == "growth" and not row.get("paused")]
    # Only the tail of growth after the last visited work is a resting window.
    last_busy = max((i for i, row in enumerate(playing_rest) if row.get("visited_cells", 0) > 0), default=-1)
    playing_rest = playing_rest[last_busy + 1:]
    out = {"target_hz": TARGET_HZ}
    for label, group in (("paused_rest", paused_rest), ("growth_rest", playing_rest)):
        groups: dict[str, list[dict]] = {}
        for row in group:
            groups.setdefault(row["phase"], []).append(row)
        rates = [r for r in (_rate(g, "publication_serial") for g in groups.values()) if r is not None]
        ticks = [r for r in (_rate(g, "tick") for g in groups.values()) if r is not None]
        out[label] = {"samples": len(group), "publications_per_second": min(rates) if rates else None,
                      "ticks_per_second": min(ticks) if ticks and label == "growth_rest" else None}
    return out


def analyze(text: str, process: dict | None = None) -> dict:
    parsed = parse_log(text)
    rows = parsed["rows"]
    report = {"device": parsed["device"], "progress_rows": len(rows), "duplicate_rows_removed": parsed["duplicate_rows"],
              "result_present": parsed["result"] is not None,
              "result_ok": bool(parsed["result"].get("ok")) if isinstance(parsed["result"], dict) else None}
    deadline = None
    if process and process.get("timed_out"):
        deadline = float(process.get("timeout_observed") or process.get("timeout_seconds"))
        report["outer_deadline_seconds"] = deadline
        report["timeout_kind"] = process.get("timeout_kind")
        report["process_retirement"] = (process.get("process_retirement") or {}).get("status")
    elif process:
        report["outer_deadline_seconds"] = None
    before = [row for row in rows if deadline is None or row["elapsed_msec"] <= deadline * 1000.0]
    after = [row for row in rows if deadline is not None and row["elapsed_msec"] > deadline * 1000.0]
    report["post_deadline_rows"] = [{"phase": row["phase"], "elapsed_s": row["elapsed_msec"] / 1000.0, "tick": row["tick"]}
                                    for row in after]
    if before:
        last = before[-1]
        report["frontier"] = {"phase": last["phase"], "elapsed_s": last["elapsed_msec"] / 1000.0, "tick": last["tick"],
                              "rendered_frames": last.get("rendered_frames"), "paused": last.get("paused"),
                              "at_deadline": deadline is not None}
    report["sampled_phases"] = sampled_phases(before)
    if parsed["phases"]:
        report["exact_phases"] = exact_phases(parsed["phases"])
    report["worker_cadence"] = worker_cadence(before)
    growth = [row for row in before if row["phase"] == "growth"]
    readback = [row for row in before if row["phase"] == "damage-readback"]
    budget = deadline if deadline is not None else 1200.0
    if growth:
        report["growth_started_s"] = growth[0]["elapsed_msec"] / 1000.0
    if readback:
        report["damage_readback_s"] = readback[0]["elapsed_msec"] / 1000.0
        report["remaining_at_damage_readback_s"] = budget - readback[0]["elapsed_msec"] / 1000.0
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("log", type=Path)
    parser.add_argument("--process", type=Path, help="runner <case>.process.json, if retained")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    process = json.loads(args.process.read_text(encoding="utf-8")) if args.process else None
    report = analyze(args.log.read_text(encoding="utf-8", errors="replace"), process)
    text = json.dumps(report, indent=1, sort_keys=True)
    if args.output:
        args.output.write_text(text + "\n", encoding="utf-8")
    print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
