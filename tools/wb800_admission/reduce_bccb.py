#!/usr/bin/env python3
"""Reduce a WB800 B-C-C-B spawn campaign (run_bccb.sh output) to phase medians.

Usage: reduce_bccb.py <work-dir> [--json results.json]

B = arms B1+B2, C = arms C1+C2; medians are over all cases of a scene and recording
mode. Phase values come from the typed diagnostic fields of the terrain_packet and
physical_adopted spawn rows (recording on). Prints per-case and all-case tables plus
the absolute-mark timeline, and optionally writes compact machine-readable results.
"""
import argparse, json, os, statistics

ARMS = {"B": ["B1", "B2"], "C": ["C1", "C2"]}
SCENES = ("mixed2048", "wave512")
MODES = ("on", "off")
KIND = {"first-air-fire-off": "Place", "warm-air-fire-off": "Reset", "warm-air-fire-on": "Reset",
        "near-material-fire-on": "Place", "scene-replacement": "Restore", "post-replacement-spawn": "Place"}
RELEASE = ("candidate_storage", "render_exchange", "world", "workbench")


def detail(row, key):
    return None if row is None else row["details"].get(key)


def span(row, a, b):
    if row is None or row["details"].get(a) is None or row["details"].get(b) is None:
        return None
    return row["details"][b] - row["details"][a]


def metrics(case):
    row = {}
    for p in case["phases"]:
        row.setdefault(p["phase"], p)
    asm, pk, ad = row.get("workbench_request_assembly"), row.get("terrain_packet"), row.get("physical_adopted")
    gaps = case.get("observed_draw_callback_gaps") or {}
    post = case.get("post_admission") or {}
    m = {
        "owner_admission": case["owner_admission_observed_usec"],
        "first_coherent_draw": case["first_coherent_draw_observed_usec"],
        "main_request_sync": case["request_latency_usec"],
        "request_assembly": asm["duration_usec"] if asm else None,
        "native_prepare_total": detail(pk, "native_total_duration_usec"),
        "candidate_facts_capture": detail(pk, "native_candidate_capture_duration_usec"),
        "retained_prepare_hash": detail(pk, "native_retained_hash_duration_usec"),
        "builder": detail(pk, "native_builder_duration_usec"),
        "builder_install": detail(pk, "native_builder_install_duration_usec"),
        "input": detail(pk, "native_input_duration_usec"),
        "candidate_owner_sample": detail(pk, "native_candidate_owner_duration_usec"),
        "host_evidence_prepare_turn": span(pk, "host_observation_started_at_usec", "host_observed_at_usec"),
        "host_evidence_commit_turn": span(ad, "commit_host_observation_started_at_usec", "commit_host_observed_at_usec"),
        "commit_turn_observe_to_snapshot": span(ad, "commit_host_observation_started_at_usec", "worker_snapshot_published_at_usec"),
        "main_terrain_install": (None if pk is None or ad is None or detail(pk, "worker_values_at_usec") is None
                                 or detail(ad, "main_ready_at_usec") is None
                                 else detail(ad, "main_ready_at_usec") - detail(pk, "worker_values_at_usec")),
        "native_commit_total": detail(ad, "native_commit_total_duration_usec"),
        "commit_guard": detail(ad, "native_commit_retained_guard_duration_usec"),
        "retired_release": detail(ad, "native_commit_retired_release_duration_usec"),
        "first_snapshot": span(ad, "worker_snapshot_started_at_usec", "worker_snapshot_published_at_usec"),
        "draw_gap_p50": gaps.get("p50_usec"), "draw_gap_p95": gaps.get("p95_usec"),
        "draw_gap_p99": gaps.get("p99_usec"), "worst_draw_gap": gaps.get("maximum_usec"),
        "physical_gap_max": (case.get("physical_gaps") or {}).get("maximum_usec"),
        "post_physical_steps_per_s_x1000": None if post.get("physical_steps_per_second") is None else post["physical_steps_per_second"] * 1000,
        "post_native_ticks_per_s_x1000": None if post.get("native_ticks_per_second") is None else post["native_ticks_per_second"] * 1000,
    }
    for part in RELEASE:
        m["retired_release_" + part] = detail(ad, f"native_commit_retired_release_{part}_duration_usec")
    if pk is not None and ad is not None:
        m["token_match_x1000"] = 1000 * int(detail(pk, "preparation_token_id") == detail(ad, "preparation_token_id"))
        values = [m["retired_release_" + p] for p in RELEASE]
        if None not in values and m["retired_release"] is not None:
            m["release_nested_x1000"] = 1000 * int(sum(values) <= m["retired_release"])
    return m


def timeline(case):
    marks = {}
    for p in case["phases"]:
        if p["phase"] in ("terrain_packet", "physical_adopted"):
            marks.update({k: v for k, v in p["details"].items() if k.endswith("_at_usec")})
    ordered = sorted(marks.items(), key=lambda kv: kv[1])
    return {f"{a} -> {b}": tb - ta for (a, ta), (b, tb) in zip(ordered, ordered[1:])}


def median(values):
    values = [v for v in values if v is not None]
    return None if not values else statistics.median(values)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("work")
    parser.add_argument("--json")
    args = parser.parse_args()
    results = {"schema": "wb800-bccb-reduction-v1", "units": "microseconds unless suffixed", "blocks": {}}
    fmt = lambda v: "-" if v is None else f"{v / 1000:.1f}"
    for scene in SCENES:
        for mode in MODES:
            per_case, all_case, memory, lines = {}, {}, {}, {}
            for side, arms in ARMS.items():
                for arm in arms:
                    folder = os.path.join(args.work, arm, f"{scene}-{mode}")
                    red = json.load(open(os.path.join(folder, "REDUCED.json"), encoding="utf-8"))
                    mem = json.load(open(os.path.join(folder, "process-memory.json"), encoding="utf-8"))
                    commits = [s["commit_bytes"] for s in mem if s.get("commit_bytes")]
                    memory.setdefault(side, []).append({
                        "arm": arm, "peak_rss_mb": round(max(s["peak_rss_bytes"] for s in mem) / 2**20),
                        "max_commit_mb": round(max(commits) / 2**20)})
                    for case in red["cases"]:
                        label = f"{KIND[case['label']]} {case['label']}"
                        for name, value in metrics(case).items():
                            per_case.setdefault(label, {}).setdefault(name, {}).setdefault(side, []).append(value)
                            all_case.setdefault(name, {}).setdefault(side, []).append(value)
                        if mode == "on":
                            for name, value in timeline(case).items():
                                lines.setdefault(name, {}).setdefault(side, []).append(value)
            block = {"all_cases": {}, "per_case_owner_admission": {}, "memory": memory, "timeline_median": {}}
            print(f"\n### {scene} recording {mode}: all-case medians (ms) B | C | change")
            for name, sides in all_case.items():
                b, c = median(sides.get("B", [])), median(sides.get("C", []))
                if b is None and c is None:
                    continue
                block["all_cases"][name] = {"B": b, "C": c,
                                            "B_range": [min(v for v in sides["B"] if v is not None), max(v for v in sides["B"] if v is not None)] if b is not None else None,
                                            "C_range": [min(v for v in sides["C"] if v is not None), max(v for v in sides["C"] if v is not None)] if c is not None else None}
                change = "-" if b is None or c is None else f"{(c - b) / 1000:+.1f}"
                print(f"  {name:34} {fmt(b):>8} | {fmt(c):>8} | {change}")
            for label, names in per_case.items():
                block["per_case_owner_admission"][label] = names["owner_admission"]
            for name, sides in lines.items():
                b, c = median(sides.get("B", [])), median(sides.get("C", []))
                if max(b or 0, c or 0) >= 1000:
                    block["timeline_median"][name] = {"B": b, "C": c}
            print("  memory: " + json.dumps(memory))
            results["blocks"][f"{scene}-{mode}"] = block
    if args.json:
        with open(args.json, "w", encoding="utf-8") as out:
            json.dump(results, out, indent=1, sort_keys=True)
            out.write("\n")


if __name__ == "__main__":
    main()
