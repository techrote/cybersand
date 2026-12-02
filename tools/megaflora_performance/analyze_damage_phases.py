#!/usr/bin/env python3
"""Derive complete growth/rest/damage phases from original scale receipts.

This observer reads existing raw output; it never reruns or changes the native
fixture. It keeps the original whole window and does not turn the later
rest-qualified cutting route into a pass for the historical 8192-tick refusal.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import json
from pathlib import Path
import statistics


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def active(row: dict) -> bool:
    return int(row["visited_cells"]) != 0 or int(row["active_blocks_after"]) != 0


def metrics(rows: list[dict]) -> dict:
    if not rows:
        raise ValueError("A registered damage phase is empty")
    durations = sorted(int(row["native_ns"]) for row in rows)
    quantile = lambda p: durations[int(p * (len(durations) - 1))] / 1e6
    return dict(first_tick=int(rows[0]["tick"]), last_tick=int(rows[-1]["tick"]),
                ticks=len(rows), active_ticks=sum(active(row) for row in rows),
                native_seconds=sum(durations) / 1e9,
                visited_cells=sum(int(row["visited_cells"]) for row in rows),
                moved_cells=sum(int(row["moved_cells"]) for row in rows),
                max_active_blocks=max(int(row["active_blocks_after"]) for row in rows),
                max_dirty_chunks=max(int(row["dirty_chunks"]) for row in rows),
                max_observed_workers=max(int(row["observed_workers"]) for row in rows),
                p50_ms=quantile(.5), p95_ms=quantile(.95), p99_ms=quantile(.99),
                maximum_ms=durations[-1] / 1e6)


def analyze(path: Path, root: Path) -> dict:
    summary_path = path.parent / "summary.json"
    events_path = path.parent / "events.jsonl.gz"
    summary = json.loads(summary_path.read_text())
    with gzip.open(path, "rt", newline="") as stream:
        rows = list(csv.DictReader(stream))
    events = [json.loads(line) for line in gzip.decompress(events_path.read_bytes()).decode().splitlines()]
    if not summary["completed_window"] or len(rows) != summary["planned_ticks"]:
        raise ValueError("Incomplete original window: " + str(path))
    if [int(row["tick"]) for row in rows] != list(range(1, len(rows) + 1)):
        raise ValueError("Non-contiguous original trace: " + str(path))
    if len(events) != 1 or events[0]["kind"] != "cut":
        raise ValueError("Expected exactly one registered cut: " + str(path))
    event = events[0]
    cut = event["before_tick"]
    if event["active_blocks_before_cut"] != 0 or event["changed_flora_cells"] <= 0:
        raise ValueError("Cut did not begin from rest with actual removal: " + str(path))
    pre = [row for row in rows if int(row["tick"]) < cut]
    post = [row for row in rows if int(row["tick"]) >= cut]
    first_rest = max(int(row["tick"]) for row in pre if active(row)) + 1
    return_rest = max(int(row["tick"]) for row in post if active(row)) + 1
    spans = (("growth", 1, first_rest - 1), ("precut_rest", first_rest, cut - 1),
             ("damage_response", cut, return_rest - 1), ("returned_rest", return_rest, len(rows)))
    phases = {name: metrics([row for row in rows if begin <= int(row["tick"]) <= end])
              for name, begin, end in spans}
    if sum(value["ticks"] for value in phases.values()) != len(rows):
        raise ValueError("Phase decomposition omitted original ticks")
    semantic = [{key: value for key, value in row.items()
                 if key not in ("native_ns", "observed_workers")} for row in rows]
    relative = path.relative_to(root).as_posix()
    return dict(case=summary["case"], run=path.parent.parent.name,
                workers=summary["configured_workers"], source=summary["source_label"],
                first_continuous_rest_tick=first_rest, cut_tick=cut,
                return_to_rest_tick=return_rest, event=event, phases=phases,
                whole_native_seconds=summary["native_seconds"], final_flora=summary["final_flora"],
                final_content_hash=summary["content_hash"], trace=relative,
                trace_sha256=sha(path), summary_sha256=sha(summary_path), events_sha256=sha(events_path),
                nontiming_excluding_worker_sha256=hashlib.sha256(
                    json.dumps(semantic, separators=(",", ":")).encode()).hexdigest())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifact-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--case", default="botanical-rested-cut-recovery-2048x1024")
    parser.add_argument("--actions-run", type=int, required=True)
    parser.add_argument("--artifact-id", type=int, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Derived evidence is immutable; choose a fresh output path")
    root = args.artifact_root.resolve()
    paths = sorted(root.glob("runs/*/*/" + args.case + "/ticks.csv.gz"))
    if not paths:
        parser.error("No registered cutting traces were found")
    rows = [analyze(path, root) for path in paths]
    producer_path = root / "report.json"
    producer = json.loads(producer_path.read_text())
    sources = {role: producer["source_inputs"][role]["commit"] for role in ("control", "candidate")}
    for row in rows:
        role = row["run"].rsplit("-", 1)[-1]
        if role not in sources or row["source"] != sources[role]:
            raise ValueError("Trace source differs from frozen producer inputs")
    comparisons = []
    for workers in sorted(set(row["workers"] for row in rows)):
        group = [row for row in rows if row["workers"] == workers]
        control = [row for row in group if row["run"].endswith("-control")]
        candidate = [row for row in group if row["run"].endswith("-candidate")]
        if len(control) != 2 or len(candidate) != 2:
            raise ValueError("Expected complete two-control/two-candidate campaign")
        if len(set(row["nontiming_excluding_worker_sha256"] for row in group)) != 1:
            raise ValueError("Non-timing work changed across a matched campaign")
        if any(row["event"] != group[0]["event"] for row in group):
            raise ValueError("Registered cutting intervention changed")
        phases = {}
        for phase in group[0]["phases"]:
            a = statistics.mean(row["phases"][phase]["native_seconds"] for row in control)
            b = statistics.mean(row["phases"][phase]["native_seconds"] for row in candidate)
            phases[phase] = dict(control_mean_seconds=a, candidate_mean_seconds=b, ratio=a / b)
        comparisons.append(dict(workers=workers, runs=len(group), phases=phases,
                                nontiming_work_equal=True))
    result = dict(schema="cybersand.megaflora-performance.damage-phase-analysis.v1",
                  scope="Secondary analysis of complete original native receipts; no new biological trajectory or acceptance gate",
                  actions_run=args.actions_run, artifact_id=args.artifact_id,
                  analyzer_sha256=sha(Path(__file__)),
                  producer_report_sha256=sha(producer_path), sources=sources,
                  hardware=producer["hardware"],
                  builds={role: {key: producer["builds"][role][key]
                                 for key in ("compiler", "flags", "binary_sha256", "apparatus_sha256")}
                          for role in sources},
                  all_worker_nontiming_work_equal=len(set(row["nontiming_excluding_worker_sha256"] for row in rows)) == 1,
                  comparisons=comparisons, rows=rows)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps(dict(rows=len(rows), workers=[row["workers"] for row in comparisons],
                         all_worker_nontiming_work_equal=result["all_worker_nontiming_work_equal"])))


if __name__ == "__main__":
    main()
