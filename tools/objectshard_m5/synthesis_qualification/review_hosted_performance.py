"""Independent raw-log check and complete-stratum performance review.

Consumes a published matched comparison and all sibling raw process logs.
Does not import the campaign reducer or use its PASS flags as an oracle.
Requires the complete decomposition and preparation fields published by the
second and later campaigns. The first campaign retains its original reader.
"""
from __future__ import annotations
import argparse
import collections
import hashlib
import json
import math
import re
import statistics
from pathlib import Path

PROFILES = {
    "empty": (602, 192, 0, 0, 0),
    "intact16": (922, 192, 0, 0, 304),
    "single_cut": (1009, 192, 1, 9, 18),
    "same_parent": (1561, 192, 3, 192, 541),
    "multiple_parents": (1324, 192, 6, 54, 298),
    "mixed_compact_native": (1324, 192, 6, 18, 298),
    "dense4096": (10296, 400, 16, 4096, 8192),
}
FIELDS = {"owner_usec": "owner_interval_usec", "status_usec": "status_observation_usec",
          "native_tick_usec": "native_tick_usec", "native_motion_usec": "motion_ns",
          "native_publication_usec": "publication_ns",
          "last_mechanical_segment_usec": "last_mechanical_segment_usec"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def quantiles(values):
    ordered = sorted(values)
    require(all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in ordered),
            "Nonfinite or negative raw measurement")
    return {"count": len(ordered), **{key: ordered[math.ceil(len(ordered) * fraction)-1] if ordered else None
            for key, fraction in (("p50", .5), ("p95", .95), ("p99", .99))},
            "max": ordered[-1] if ordered else None}


def read_raw(path):
    lines = path.read_text(encoding="utf-8-sig").splitlines()
    require(not any(re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line) for line in lines),
            "Actual engine diagnostics cannot be hidden by a later terminal")
    texts = [line.split(" ", 1)[1] for line in lines
             if line.startswith("M5_RENAISSANCE_BENCHMARK ")]
    memory = [line.split(" ", 1)[1] for line in lines
              if line.startswith("M5_BENCHMARK_PROCESS_MEMORY ")]
    require(len(texts) == 1, "Missing or duplicate raw execution terminal: " + str(path))
    require(len(memory) == 1, "Missing or duplicate actual process-memory terminal")
    return json.loads(texts[0]), json.loads(memory[0])


def check_run(raw, reduced, profile, workers):
    checks, intervals, admissions, native, brick = PROFILES[profile]
    require(raw["ok"] is True and raw["failures"] == [] and raw["checks"] == checks and
            raw["profile"] == profile and raw["workers_requested"] == workers and
            raw["mechanical_segments"] == 4, "Raw workload or original assertions changed")
    require(raw["canonical_405_matched_cases"] == "NOT_RUN" and
            raw["physical_owner_acceptance"] is False, "Raw scope overstated")
    rows = raw["samples"]
    require(len(rows) == intervals and [r["interval"] for r in rows] == list(range(intervals)) and
            [r["tick"] for r in rows] == list(range(2, intervals+2)), "Raw interval population differs")
    require(raw["initial_motion_active"] == raw["peak_motion_active"] == native and
            raw["final_motion_active"] == 0 and raw["final_deposited"] == native,
            "Native population did not settle conservatively")
    prior = native
    for row in rows:
        require(row["motion_active_before"] == prior and
                0 <= row["motion_active"] <= prior and row["motion_active"] + row["deposited"] == native,
                "Raw continuing claim custody changed")
        prior = row["motion_active"]
        require(type(row["wave_workers_observed"]) is int and
                0 <= row["wave_workers_observed"] <= workers, "Impossible observed worker participation")
    expected_counts = [0] * 256
    expected_counts[1], expected_counts[43] = 2048, brick
    traces = raw["traces"]
    require([t["tick"] for t in traces] == list(range(1, intervals+2, 16)) and
            all(t["material_counts"] == expected_counts for t in traces),
            "Original exact full material census or sample schedule changed")
    for trace in traces:
        require(len(trace["sample_sha256"]) == 64 and len(trace["native_hash"]) == 16 and
                all(c in "0123456789abcdef" for c in trace["sample_sha256"] + trace["native_hash"]),
                "Malformed sampled semantic digest")
    require(reduced["traces"] == traces and reduced["checks"] == checks and
            reduced["intervals"] == intervals and reduced["workers_configured"] == workers and
            reduced["final_motion_active"] == 0 and reduced["final_deposited"] == native,
            "Published reduced observations differ from raw execution")
    derived = {}
    for target, source in FIELDS.items():
        divisor = 1000 if source in ("motion_ns", "publication_ns") else 1
        derived[target] = quantiles(row[source] / divisor for row in rows)
    derived["loaded_owner_usec"] = quantiles(row["owner_interval_usec"] for row in rows
                                            if row["motion_active_before"] > 0)
    require(len(raw["admissions"]) == admissions, "Original admission count changed")
    stages = collections.defaultdict(list)
    outside = []
    for admission in raw["admissions"]:
        require(admission["accepted"] is True, "Hidden refused admission")
        expected = (["prepare_micro", "micro_reserved", "frozen", "geometry", "micro_install"]
                    if admission["representation"] == "compact" else
                    ["prepare", "frozen", "geometry", "reserve_placement", "commit_placement", "terrain"])
        require([s["operation"] for s in admission["stages"]] == expected and
                all(s["accepted"] is True for s in admission["stages"]), "Raw admission stages changed")
        for stage in admission["stages"]:
            stages[stage["operation"]].append(stage["duration_usec"])
        outside.append(admission["whole_admission_usec"] - sum(s["duration_usec"] for s in admission["stages"]))
    derived["admission_usec"] = quantiles(a["whole_admission_usec"] for a in raw["admissions"])
    derived["cut_api_usec"] = quantiles(raw["cut_api_usec"])
    for field, expected in derived.items():
        require(reduced[field] == expected, "Published quantile differs from raw samples: " + field)
    require(reduced["wave_workers_observed"] == sorted({r["wave_workers_observed"] for r in rows}) and
            reduced["engine_static_memory_max_bytes"] == max(r["engine_static_memory_bytes"] for r in rows),
            "Published worker or engine-memory observation changed")
    require(reduced["process_memory"]["measured"] is True and
            reduced["process_memory"]["child_returncode"] == 0 and
            reduced["process_memory"]["peak_rss_bytes"] > 0, "Actual process memory unavailable or child failed")
    decomposition = {
        "bridge_by_operation_usec": {k: quantiles(v) for k, v in stages.items()},
        "owner_outside_bridge_usec": quantiles(outside),
        "longest_measured_bridge_usec": max((v for values in stages.values() for v in values), default=0),
    }
    for published, independent in (
            ("bridge_call_usec_by_operation", "bridge_by_operation_usec"),
            ("owner_work_outside_measured_bridge_calls_usec", "owner_outside_bridge_usec"),
            ("longest_measured_bridge_call_usec", "longest_measured_bridge_usec")):
        require(published in reduced and reduced[published] == decomposition[independent],
                "Published admission decomposition differs from raw samples: " + published)
    for field in ("preparation_usec", "shutdown_usec"):
        require(field in raw and field in reduced,
                "Missing measured preparation or shutdown duration: " + field)
        quantiles([raw[field]])  # Reuse exact finite, nonnegative numeric validation.
        require(reduced[field] == raw[field],
                "Published duration differs from raw execution: " + field)
    return decomposition


def ratio_summary(rows, metric, quantile="p50"):
    values = [r["candidate"][metric][quantile] / r["baseline"][metric][quantile] for r in rows
              if r["baseline"][metric][quantile] not in (None, 0)]
    return None if not values else {
        "median_delta_percent": 100 * (statistics.median(values)-1),
        "minimum_delta_percent": 100 * (min(values)-1),
        "maximum_delta_percent": 100 * (max(values)-1),
        "regressed_repeats": sum(v > 1 for v in values),
        "repeats": len(values)}


def review(path):
    source = json.loads(path.read_text())
    require(source["baseline_source"] == "caee385d5dc09e1f193d3db97b12d32a08be118b" and
            re.fullmatch(r"[0-9a-f]{40}", source["source"]) is not None and
            re.fullmatch(r"[0-9a-f]{40}", source["tree"]) is not None,
            "Missing exact authenticated reference or candidate identity")
    inputs = json.loads((path.parent / "inputs.json").read_text())
    identities, runtimes = inputs["sources"], inputs["runtimes"]
    require(identities["baseline"]["source"] == source["baseline_source"] and
            identities["candidate"]["source"] == source["source"] and
            identities["candidate"]["tree"] == source["tree"] and
            identities["baseline"]["apparatus_sha256"] == identities["candidate"]["apparatus_sha256"],
            "Comparative source/tree or identical apparatus custody differs")
    require(runtimes["baseline"]["engine_sha256"] == runtimes["candidate"]["engine_sha256"] and
            runtimes["baseline"]["rapier_sha256"] == runtimes["candidate"]["rapier_sha256"] and
            inputs["workers"] == [1, 2, 4, 6] and inputs["profiles"] == list(PROFILES) and
            inputs["repeats"] == 3 and inputs["warmup_discard"] == 0 and
            inputs["quantile"] == "nearest rank" and inputs["owner_acceptance"] is False,
            "Runtime, fixed comparative population or measurement scope differs")
    expected = {(p, w, r) for p in PROFILES for w in (1, 2, 4, 6) for r in range(3)}
    rows = source["pairs"]
    require(len(rows) == 84 and {(r["profile"], r["workers"], r["repeat"]) for r in rows} == expected and
            all(r["complete"] is True for r in rows), "Incomplete or duplicate matched process population")
    require(source["executed_processes"] == source["expected_processes"] == 168 and source["errors"] == [],
            "Campaign process custody incomplete")
    require(source["original_405_matched_trajectories"] == "NOT_RUN" and
            source["owner_physical_acceptance"] is False and source["general_representation_equivalence"] == "NOT_CLAIMED",
            "Campaign scientific scope overstated")
    groups = collections.defaultdict(list)
    raw_inputs, decompositions, mismatches = {}, {}, []
    for row in rows:
        identity = (row["profile"], row["workers"], row["repeat"])
        groups[identity[:2]].append(row)
        for side in ("baseline", "candidate"):
            name = "%s-%s-w%d-r%d.log" % (side, *identity)
            log = path.parent / name
            raw, memory = read_raw(log)
            require(row[side]["process_memory"] == memory,
                    "Published process memory differs from actual child observation")
            decompositions[name] = check_run(raw, row[side], identity[0], identity[1])
            raw_inputs[name] = sha(log)
        exact = row["baseline"]["traces"] == row["candidate"]["traces"]
        require(row["sampled_semantics_exact"] is exact, "Published sampled-equality flag differs from actual values")
        if not exact:
            mismatches.append({"profile": identity[0], "workers": identity[1], "repeat": identity[2]})
        for metric, quantiles_ in row["candidate_over_baseline"].items():
            for quantile, published in quantiles_.items():
                before, after = row["baseline"][metric][quantile], row["candidate"][metric][quantile]
                expected_ratio = after / before if before not in (None, 0) else None
                require(published == expected_ratio, "Published performance ratio differs")
    strata = []
    for (profile, workers), members in sorted(groups.items()):
        comparison = {metric: {q: ratio_summary(members, metric, q) for q in ("p50", "p95", "p99", "max")}
                      for metric in ("owner_usec", "loaded_owner_usec", "status_usec", "native_tick_usec",
                                     "native_motion_usec", "native_publication_usec", "last_mechanical_segment_usec",
                                     "admission_usec", "cut_api_usec")}
        largest_admission = {side: max((r[side]["admission_usec"]["max"] or 0) for r in members)
                             for side in ("baseline", "candidate")}
        memory_ratios = [r["candidate"]["process_memory"]["peak_rss_bytes"] /
                         r["baseline"]["process_memory"]["peak_rss_bytes"] for r in members]
        strata.append({"profile": profile, "workers_configured": workers, "repeats": 3,
                       "paired_quantile_deltas": comparison, "largest_admission_usec": largest_admission,
                       "largest_admission_delta_percent": 100*(largest_admission["candidate"]/largest_admission["baseline"]-1)
                           if largest_admission["baseline"] else None,
                       "observed_workers": {side: sorted({w for r in members for w in r[side]["wave_workers_observed"]})
                                            for side in ("baseline", "candidate")},
                       "process_peak_rss_median_delta_percent": 100*(statistics.median(memory_ratios)-1),
                       "exact_sampled_semantics_all_repeats": all(r["baseline"]["traces"] == r["candidate"]["traces"] for r in members)})
    return {"schema": "cybersand.m5.independent-hosted-performance-review.v1",
            "result": "PASS raw numeric, execution-population and sampled-custody consistency",
            "comparison_sha256": sha(path), "baseline_source": source["baseline_source"],
            "candidate_source": source["source"], "candidate_tree": source["tree"],
            "platform": source["platform"], "raw_processes_independently_recomputed": 168,
            "matched_pairs": 84, "strata": strata, "semantic_differences": mismatches,
            "raw_log_sha256": raw_inputs, "admission_decomposition": decompositions,
            "published_additional_timings_bound_to_raw": [
                "bridge_call_usec_by_operation", "owner_work_outside_measured_bridge_calls_usec",
                "longest_measured_bridge_call_usec", "preparation_usec", "shutdown_usec"],
            "statistic": "Each stratum uses median of its three paired candidate/baseline quantile ratios; positive delta is slower/higher. Ranges and all regressed repeat counts retained. Not pooled quantiles.",
            "limitations": ["This review applies only to the exact candidate source/tree and runtime inputs recorded above; other checkpoints need separate execution.",
                           "Runtime/source attribution remains a build/execution-manifest obligation; this reader independently verifies raw measurement and sampled-custody consistency.",
                           "Sampled semantic equality is limited to the registered workload and observations; original 405 remains NOT_RUN.",
                           "Hosted p99/maxima include scheduling noise; no physical owner FPS or indivisible 8 ms bound.",
                           "Configured workers and observed participating native workers are distinct.",
                           "Passing data reduction does not mean every performance objective passed."]}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("comparison", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.comparison)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("result", "raw_processes_independently_recomputed",
                                           "matched_pairs", "semantic_differences")}))


if __name__ == "__main__":
    main()
