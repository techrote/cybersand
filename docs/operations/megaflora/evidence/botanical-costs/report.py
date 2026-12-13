#!/usr/bin/env python3
"""Render the derived CSV/JSON audit as compact source-scoped Markdown tables."""
import argparse
import csv
import json
from pathlib import Path


def num(value, places=2):
    return "—" if value in (None, "") else f"{float(value):,.{places}f}"


def yes(value):
    return "Yes" if value else "No"


def table(headers, rows):
    return ["| " + " | ".join(headers) + " |",
            "| " + " | ".join("---" for _ in headers) + " |", *[
                "| " + " | ".join(str(value) for value in row) + " |" for row in rows]]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    directory = args.directory
    a = json.loads((directory / "analysis.json").read_text())
    hosted = json.loads((directory / "hosted-provenance.json").read_text())
    original = json.loads((directory / "original/execution.json").read_text())
    rows = list(csv.DictReader((directory / "all-windows.csv").open()))
    by_case = {row["case"]: row for row in rows if row["version"] == "candidate" and row["workers"] == "1"}
    run = hosted["run_id"]
    lines = ["# Hosted botanical cost campaign", "",
        f"**Original campaign: {original['status'].upper()}.** Source `{a['source_commit']}`; "
        f"[Actions run {run}](https://github.com/techrote/cybersand/actions/runs/{run}), "
        f"[complete artifact](https://github.com/techrote/cybersand/actions/runs/{run}/artifacts/{hosted['artifact']['id']}).",
        "", "This is advisory Linux native timing on the recorded hosted runner. It does not evaluate or change the separately registered 95% Material Renaissance gate. Older sources remain identified as older sources. Physical Windows acceptance remains pending.",
        "", f"The audit found {len(a['windows'])} raw runtime windows, "
        f"{sum(row['complete'] for row in a['windows'])} complete summaries, and "
        f"{sum(row['complete'] for row in a['extent_coverage'])}/18 complete one-worker extent/family windows. "
        "The original full campaign requested 42 runtime windows. Its failures are retained below.",
        "", "## Incomplete windows and original failures", ""]
    lines += table(["Window", "Observed / requested ticks", "Summary"], [
        [f"`{r['path']}`", f"{r['observed_ticks']:,} / {r['planned_ticks']:,}",
         "Present, incomplete" if r["has_summary"] else "Absent after refusal"] for r in a["incomplete_windows"]])
    for p in original["processes"]:
        if p.get("returncode", 0) != 0 or "returncode" not in p:
            lines += ["", f"- `{p['name']}`: original return code `{p.get('returncode', 'not recorded')}`; "
                f"process timeout flag `{p.get('timed_out', False)}`. [Original log](original/{p['name']}.log)."]
    lines += ["", "A native-time budget stop has return code 2 and is not a full growth or maturity pass. The historical rested-cut case requires sleep before tick 8,192; a refusal there remains a failure even if the separately declared 32,768-tick pre-cut experiment later succeeds.",
        "", "## Active growth and measured rest at all six extents", "",
        "A resting tick has both zero kernel visits and zero remaining active blocks. Active and resting distributions are calculated separately from original CSV rows. Native tick timing excludes seed setup, CSV output, census, captures, hashing and save/restore. The host's scheduling is uncontrolled. Partial rows describe only the measured prefix.", ""]
    entries = []
    for c in a["extent_coverage"]:
        r = by_case.get(c["case"])
        if r:
            entries.append([c["case"].removeprefix("botanical-"),
                f"{int(r['observed_ticks']):,}/{int(r['planned_ticks']):,}" + (" partial" if not c["complete"] else ""),
                num(r["active_tps"]), num(r["active_p95_ms"], 3), num(r["rest_ticks"], 0),
                num(r["rest_p95_ms"], 3), num(r["final_flora"], 0)])
        else:
            entries.append([c["case"], "Missing", "—", "—", "—", "—", "—"])
    lines += table(["Family / extent", "Ticks", "Active ticks/s", "Active p95 ms", "Rest ticks", "Rest p95 ms", "Flora"], entries)
    lines += ["", "Full p50/p95/p99/max, semantic throughput, visited-cell and active-block totals are in [all-windows.csv](all-windows.csv). `visited_cells` counts kernel visits across every material; it is not a count of unique living cells. Zero energy, a late time window or completed playback alone does not establish dormancy.",
        "", "## Predecessor comparisons", "",
        f"Predecessor authority: `{a['predecessor_commit']}`. Recipe hashes and requested tick windows are checked independently. Only complete matched pairs receive a throughput ratio. New morphology changes the amount of cellular work, so these are equivalent-start comparisons rather than equal-work kernel timings.", ""]
    lines += table(["Case", "Workers", "Same recipe / complete", "Predecessor active ticks/s", "Candidate active ticks/s", "Ratio", "Flora predecessor → candidate"], [
        [r["case"], r["workers"], f"{yes(r['equal_authored_recipe_and_requested_window'])} / {yes(r['complete_both'])}",
         num(r["predecessor_active_tps"]), num(r["candidate_active_tps"]), num(r["candidate_over_predecessor_active_tps"], 3),
         f"{num(r['predecessor_flora'], 0)} → {num(r['candidate_flora'], 0)}"] for r in a["predecessor_comparisons"]])
    lines += ["", "## Worker participation and scaling", "",
        "Configured workers and observed participation are distinct. A full four-worker window can complete even when its one-worker comparison cannot. Speedup and complete content parity are withheld for such incomplete pairs. Content parity is not a scheduler-state or timing identity claim.", ""]
    lines += table(["Case", "Configured / observed", "Own window complete", "Complete content parity", "Active ticks/s", "Speedup over w1"], [
        [r["case"], f"{r['workers']} / {r['observed_workers']}", yes(r["window_complete"]),
         yes(r["complete_content_equal"]), num(r["active_tps"]), num(r["active_speedup_over_w1"], 3)] for r in a["worker_scaling"]])
    lines += ["", "## Damage-triggered reactivation", "",
        "The pre-cut 128-tick observations distinguish sustained quiet from an immediately sleeping block. Subsequent visits demonstrate reactivation, including support-loss processing. They do not alone establish regrowth or replacement of lost tissue. The explicit wake observer includes instrumentation overhead and remains separate from ordinary timing.", ""]
    lines += table(["Window", "Cut cells", "Quiet ticks / preceding 128", "Visits in following 128", "Final consecutive rest", "Direct edit block wakes"], [
        [f"`{r['path']}`", num(r["cut_cells"], 0), f"{r['before_128_rest_ticks']}/{r['before_128_ticks']}",
         num(r["after_128_visits"], 0), num(r["final_consecutive_rest_ticks"], 0), num(r["direct_edit_block_wakes"], 0)] for r in a["damage_wake"]])
    lines += ["", "## Storage estimates and evidence custody", "",
        "Owned-storage estimates include fixed reserves for 2,048 chunks and 8,192 scheduling cores. They exclude allocator metadata, OS stacks and unsupported extensions, and are not measured process RSS. One-worker monumental cases show the fixed baseline clearly:", ""]
    lines += table(["Extent", "Pre-growth owned MiB", "Final owned MiB", "Resident cells MiB"], [
        [r["extent"], num(float(r["pre_growth_owned_storage_estimate_bytes"])/(1024**2)),
         num(float(r["owned_storage_estimate_bytes"])/(1024**2)), num(float(r["resident_cell_bytes"])/(1024**2))]
        for r in rows if r["version"] == "candidate" and r["workers"] == "1" and r["case"].startswith("botanical-monument-")])
    lines += ["", f"All {len(a['candidate_source_inputs_verified'])} recorded candidate inputs match their original Git commit. "
        f"All {len(a['original_process_log_hashes_verified'])} final process log hashes match their original receipts. "
        "The original campaign report, summaries, finite seed recipes, logs and continuation receipts are retained under `original/`. CSV and JSONL use verified lossless gzip; [original-inventory.json](original-inventory.json) records original and compressed hashes. Native PPMs, object files and executable bytes remain in the complete hosted ZIP; [archive-identity.json](archive-identity.json) binds that ZIP. No failed record is rewritten into a pass.",
        "", "The complete [analysis.json](analysis.json) also retains final population, root/crown bounds, resource and Water census, continuation checks, observed-worker totals and the exact original process status. Per-cell sleep and wake counters are unavailable; block event counts must not be relabelled as per-cell measurements.", ""]
    (directory / "README.md").write_text("\n".join(lines))
    print(directory / "README.md")


if __name__ == "__main__":
    main()
