#!/usr/bin/env python3
"""Read an immutable hosted botanical artifact; never execute a benchmark.

Derived tables are independent of the apparatus' final status. Failed processes,
partial CSVs and absent summaries remain explicit. Original data are retained
verbatim or in verified lossless gzip files; images and binaries stay in the
authenticated original Actions ZIP.
"""
from __future__ import annotations

import argparse
import csv
import gzip
import hashlib
import io
import json
import math
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile

PREDECESSOR = "19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d"
EXTENTS = ((512, 512), (1024, 512), (1024, 1024), (2048, 1024),
           (4096, 1024), (8192, 1024))
COMPARISONS = ("isolated-2048x1024", "grove-2048x1024",
               "wide-forest-8192x1024", "rested-cut-recovery-2048x1024")


def digest(data):
    return hashlib.sha256(data).hexdigest()


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")


def table(path, rows):
    if not rows:
        return
    columns = list(dict.fromkeys(k for row in rows for k in row))
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns)
        writer.writeheader()
        writer.writerows(rows)


def window(rows):
    times = sorted(row["native_ns"] for row in rows)
    if not times:
        return dict(ticks=0, seconds=0, ticks_per_second=None, p50_ms=None,
                    p95_ms=None, p99_ms=None, max_ms=None, visits=0,
                    max_active_blocks=0)
    ns = sum(times)
    return dict(ticks=len(times), seconds=ns / 1e9,
                ticks_per_second=len(times) * 1e9 / ns if ns else None,
                **{name: times[math.ceil(len(times) * fraction)-1] / 1e6
                   for name, fraction in (("p50_ms", .5), ("p95_ms", .95), ("p99_ms", .99))},
                max_ms=times[-1] / 1e6,
                visits=sum(row["visited_cells"] for row in rows),
                max_active_blocks=max(row["active_blocks_after"] for row in rows))


def rest(row):
    return row["visited_cells"] == 0 and row["active_blocks_after"] == 0


def json_lines(raw):
    rows, errors = [], []
    for index, line in enumerate(raw.decode().splitlines(), 1):
        if not line.strip():
            continue
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            errors.append(index)
    return rows, errors


def csv_rows(raw):
    rows, rejected = [], []
    for index, row in enumerate(csv.DictReader(io.StringIO(raw.decode())), 2):
        try:
            if None in row or any(v is None for v in row.values()):
                raise ValueError("partial CSV record")
            rows.append({key: int(value) for key, value in row.items()})
        except (ValueError, TypeError):
            rejected.append(index)
    return rows, rejected


def planned(case):
    if case == "botanical-rested-cut-recovery-2048x1024":
        return 49152
    if case == "rested-cut-recovery-2048x1024":
        return 16384
    if case.startswith(("botanical-monument-", "botanical-forest-")):
        return 32768
    if case.startswith("botanical-fungal-"):
        return 8192
    return 2048


def inspect(archive, output, source, root):
    report = json.loads(archive.read("execution.json"))
    if report["source_commit"] != source or report["predecessor_commit"] != PREDECESSOR:
        raise ValueError("Artifact source differs from the declared run")
    build = json.loads(archive.read("candidate-build-inputs.json"))
    if build["source"] != source or build["binary_sha256"] != report["candidate_binary_sha256"]:
        raise ValueError("Candidate build receipt differs from campaign")
    process_checks = {}
    for process in report["processes"]:
        if "log_sha256" in process:
            name = process["name"] + ".log"
            process_checks[name] = digest(archive.read(name)) == process["log_sha256"]
    if not all(process_checks.values()):
        raise ValueError("A final process receipt differs from its original log")
    for result in report.get("results", []):
        prefix = str(PurePosixPath(result["path"]).parent)
        if result["summary"] != json.loads(archive.read(result["path"])) or \
            result["recipe_sha256"] != digest(archive.read(prefix + "/seed-recipe.rects")) or \
            result["ticks_sha256"] != digest(archive.read(prefix + "/ticks.csv")):
            raise ValueError("Campaign result differs from its original raw record")
    source_checks = {}
    for name, expected in {**build["inputs"], build["target"]: build["target_sha256"]}.items():
        raw = subprocess.check_output(["git", "-C", str(root), "show", source + ":" + name])
        source_checks[name] = digest(raw) == expected
    if not all(source_checks.values()):
        raise ValueError("Candidate inputs differ from the original commit")

    inventory = []
    names = set(archive.namelist())
    for item in sorted(archive.infolist(), key=lambda item: item.filename):
        if item.is_dir():
            continue
        name = item.filename
        path = PurePosixPath(name)
        if path.is_absolute() or ".." in path.parts or "\\" in name:
            raise ValueError("Unsafe artifact path")
        raw = archive.read(name)
        row = dict(path=name, bytes=len(raw), sha256=digest(raw))
        keep = path.suffix in (".json", ".jsonl", ".csv", ".rects", ".log", ".txt")
        if keep and not name.startswith("predecessor-source/"):
            destination = output / "original" / name
            destination.parent.mkdir(parents=True, exist_ok=True)
            if path.suffix in (".csv", ".jsonl"):
                compressed = gzip.compress(raw, mtime=0)
                if gzip.decompress(compressed) != raw:
                    raise ValueError("Lossless evidence compression failed")
                destination = destination.with_name(destination.name + ".gz")
                destination.write_bytes(compressed)
                row.update(retained_as=destination.relative_to(output).as_posix(),
                           retained_sha256=digest(compressed), lossless_gzip=True)
            else:
                destination.write_bytes(raw)
                row.update(retained_as=destination.relative_to(output).as_posix(),
                           retained_sha256=row["sha256"], lossless_gzip=False)
        else:
            row["retained_in_authenticated_actions_zip_only"] = True
        inventory.append(row)
    save(output / "original-inventory.json", inventory)

    records, concise, failures, damage = [], [], [], []
    for name in sorted(n for n in names if n.endswith("/ticks.csv")):
        prefix = name.removesuffix("/ticks.csv")
        case = prefix.rsplit("/", 1)[-1]
        rows, partial_lines = csv_rows(archive.read(name))
        summary_name = prefix + "/summary.json"
        summary = json.loads(archive.read(summary_name)) if summary_name in names else None
        snapshots, snapshot_errors = json_lines(archive.read(prefix + "/snapshots.jsonl"))
        events, event_errors = json_lines(archive.read(prefix + "/events.jsonl"))
        recipe = archive.read(prefix + "/seed-recipe.rects")
        width, height, rectangle_count = map(int, recipe.splitlines()[0].split())
        workers_match = re.search(r"/w(\d+)/", "/" + prefix)
        workers = int(workers_match[1]) if workers_match else 1
        version = "predecessor" if prefix.startswith("comparisons/predecessor/") else "candidate"
        expected_source = PREDECESSOR if version == "predecessor" else source
        ticks = planned(case)
        active, resting = [row for row in rows if not rest(row)], [row for row in rows if rest(row)]
        final_rest = 0
        for row in reversed(rows):
            if not rest(row):
                break
            final_rest += 1
        consistent = not partial_lines and all(row["tick"] == index for index, row in enumerate(rows, 1))
        if summary:
            consistent = consistent and summary["source_label"] == expected_source and \
                summary["completed_ticks"] == len(rows) and summary["planned_ticks"] == ticks
        complete = bool(summary and summary["completed_window"] and len(rows) == ticks and consistent)
        final = snapshots[-1] if snapshots else {}
        first = snapshots[0] if snapshots else {}
        record = dict(path=prefix, case=case, version=version, source_commit=expected_source,
            width=width, height=height, configured_workers=workers,
            planned_ticks=ticks, observed_ticks=len(rows), complete=complete,
            has_summary=summary is not None, sequential_complete_rows=consistent,
            rejected_csv_lines=partial_lines, invalid_snapshot_lines=snapshot_errors,
            invalid_event_lines=event_errors, recipe_sha256=digest(recipe), rectangles=rectangle_count,
            summary=summary, all_window=window(rows), active_window=window(active),
            rest_window=window(resting), final_consecutive_rest_ticks=final_rest,
            final_snapshot=final, initial_snapshot=first, events=events,
            observed_workers=max((row["observed_workers"] for row in rows), default=0),
            replay=json.loads(archive.read(prefix + "/replay.json")) if prefix + "/replay.json" in names else None)
        records.append(record)
        row = dict(case=case, version=version, workers=workers, extent=f"{width}x{height}",
            complete=complete, observed_ticks=len(rows), planned_ticks=ticks,
            active_ticks=len(active), active_tps=record["active_window"]["ticks_per_second"],
            active_p50_ms=record["active_window"]["p50_ms"], active_p95_ms=record["active_window"]["p95_ms"],
            active_p99_ms=record["active_window"]["p99_ms"], active_max_ms=record["active_window"]["max_ms"],
            active_visits=record["active_window"]["visits"], rest_ticks=len(resting),
            rest_tps=record["rest_window"]["ticks_per_second"], rest_p50_ms=record["rest_window"]["p50_ms"],
            rest_p95_ms=record["rest_window"]["p95_ms"], rest_p99_ms=record["rest_window"]["p99_ms"],
            rest_max_ms=record["rest_window"]["max_ms"], final_rest_ticks=final_rest,
            final_flora=summary.get("final_flora") if summary else None,
            last_snapshot_tick=final.get("tick"), last_snapshot_flora=final.get("flora_cells"),
            final_active_blocks=summary.get("final_active_blocks") if summary else None,
            max_active_blocks=record["all_window"]["max_active_blocks"],
            observed_workers=record["observed_workers"],
            owned_storage_estimate_bytes=summary.get("owned_storage_estimate_bytes") if summary else None,
            resident_cell_bytes=summary.get("resident_cell_bytes") if summary else None,
            pre_growth_owned_storage_estimate_bytes=summary.get("pre_growth_owned_storage_estimate_bytes") if summary else None)
        concise.append(row)
        if not complete:
            failures.append(dict(path=prefix, has_summary=bool(summary), observed_ticks=len(rows),
                                 planned_ticks=ticks, process_status="see original execution.json and log"))
        for event in events:
            cut_tick = event["before_tick"]
            before = [r for r in rows if cut_tick-128 <= r["tick"] < cut_tick]
            after = [r for r in rows if cut_tick <= r["tick"] < cut_tick+128]
            damage.append(dict(path=prefix, complete=complete, cut_tick=cut_tick,
                cut_cells=event["changed_flora_cells"], active_blocks_before_cut=event["active_blocks_before_cut"],
                direct_edit_block_wakes=event.get("direct_edit_block_wakes"),
                before_128_ticks=len(before), before_128_rest_ticks=sum(map(rest, before)),
                before_128_visits=sum(r["visited_cells"] for r in before),
                after_128_ticks=len(after), after_128_visits=sum(r["visited_cells"] for r in after),
                final_consecutive_rest_ticks=final_rest,
                total_block_wakes=summary.get("block_wakes_excluding_setup") if summary else None,
                total_block_sleeps=summary.get("block_sleeps_excluding_setup") if summary else None,
                instrumentation_enabled=prefix.startswith("wake-observer/")))

    comparisons = []
    for case in COMPARISONS:
        for workers in (1, 4):
            pair = [r for r in records if r["path"].startswith("comparisons/") and r["case"] == case
                    and r["configured_workers"] == workers]
            a = next((r for r in pair if r["version"] == "predecessor"), None)
            b = next((r for r in pair if r["version"] == "candidate"), None)
            equal = bool(a and b and a["recipe_sha256"] == b["recipe_sha256"] and a["planned_ticks"] == b["planned_ticks"])
            complete = bool(equal and a["complete"] and b["complete"])
            comparisons.append(dict(case=case, workers=workers, both_present=bool(a and b),
                equal_authored_recipe_and_requested_window=equal, complete_both=complete,
                predecessor_active_tps=a["active_window"]["ticks_per_second"] if a else None,
                candidate_active_tps=b["active_window"]["ticks_per_second"] if b else None,
                candidate_over_predecessor_active_tps=(b["active_window"]["ticks_per_second"] / a["active_window"]["ticks_per_second"])
                    if complete and a["active_window"]["ticks_per_second"] and b["active_window"]["ticks_per_second"] else None,
                predecessor_flora=a["summary"].get("final_flora") if a and a["summary"] else None,
                candidate_flora=b["summary"].get("final_flora") if b and b["summary"] else None))

    scaling = []
    for case in ("botanical-forest-2048x1024", "botanical-forest-8192x1024", "botanical-fungal-8192x1024"):
        variants = [r for r in records if r["path"].startswith("scale/") and r["case"] == case]
        base = next((r for r in variants if r["configured_workers"] == 1), None)
        for workers in (1, 2, 4):
            row = next((r for r in variants if r["configured_workers"] == workers), None)
            complete = bool(base and row and base["complete"] and row["complete"])
            parity = bool(complete and base["summary"]["content_hash"] == row["summary"]["content_hash"])
            scaling.append(dict(case=case, workers=workers, present=bool(row), comparison_complete=complete,
                window_complete=bool(row and row["complete"]), complete_content_equal=parity,
                observed_workers=row["observed_workers"] if row else None,
                active_tps=row["active_window"]["ticks_per_second"] if row else None,
                active_speedup_over_w1=row["active_window"]["ticks_per_second"] / base["active_window"]["ticks_per_second"]
                    if parity and row["active_window"]["ticks_per_second"] and base["active_window"]["ticks_per_second"] else None))

    table(output / "all-windows.csv", concise)
    table(output / "predecessor-comparisons.csv", comparisons)
    table(output / "worker-scaling.csv", scaling)
    table(output / "damage-wake.csv", damage)
    coverage = []
    for width, height in EXTENTS:
        for kind in ("monument", "forest", "fungal"):
            case = f"botanical-{kind}-{width}x{height}"
            row = next((r for r in records if r["case"] == case and r["path"].startswith("scale/w1/")), None)
            coverage.append(dict(case=case, present=bool(row), complete=bool(row and row["complete"])))
    save(output / "analysis.json", dict(schema="cybersand.megaflora002.botanical-cost-analysis.v1",
        source_commit=source, predecessor_commit=PREDECESSOR, original_campaign_status=report["status"],
        original_full_campaign_requested=report["full_campaign"], candidate_source_inputs_verified=source_checks,
        original_process_log_hashes_verified=process_checks,
        original_processes=report["processes"], windows=records, incomplete_windows=failures,
        extent_coverage=coverage, predecessor_comparisons=comparisons, worker_scaling=scaling,
        damage_wake=damage, registered_95_percent_gate_evaluated=False,
        physical_owner_acceptance=False, measured_process_rss=False,
        semantics="Active/rest are recomputed from CSV; rest requires zero visits and zero remaining active blocks. Missing and truncated windows cannot establish completion."))
    return dict(source_commit=source, campaign_status=report["status"], windows=len(records),
                complete_windows=sum(r["complete"] for r in records),
                incomplete_windows=len(failures), extent_windows_complete=sum(r["complete"] for r in coverage))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", required=True, type=Path)
    parser.add_argument("--archive-sha256", required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--repository", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if digest(args.archive.read_bytes()) != args.archive_sha256:
        raise ValueError("Original Actions ZIP hash differs from supplied artifact identity")
    if args.output.exists():
        raise ValueError("Derived evidence is immutable; choose a new output directory")
    args.output.mkdir(parents=True)
    with zipfile.ZipFile(args.archive) as archive:
        result = inspect(archive, args.output, args.source, args.repository)
    save(args.output / "archive-identity.json", dict(file=args.archive.name,
        sha256=args.archive_sha256, bytes=args.archive.stat().st_size,
        source_commit=args.source, analyzer_sha256=digest(Path(__file__).read_bytes())))
    print(json.dumps(result))


if __name__ == "__main__":
    main()
