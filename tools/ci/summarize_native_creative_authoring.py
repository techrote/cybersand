"""Exact receipt aggregation; never equate hosted software rendering with owner acceptance."""
import json
import pathlib
import statistics
import sys


def main(root: pathlib.Path) -> None:
    modes = ("scalar", "native-single", "native-burst")
    expected = {"16k": 16384, "65k": 65536, "262k": 262144}
    sequence = [0,1,2,2,1,0,0,1,2,2,1,0]
    summary = {}
    for size, count in expected.items():
        groups = {m: [] for m in modes}
        for i, mode_idx in enumerate(sequence, 1):
            path = root / f"fill-{size}-{i}.log"
            marker = "NATIVE_CREATIVE_VISIBLE "
            rows = [json.loads(line[len(marker):]) for line in path.read_text(errors="replace").splitlines()
                    if line.startswith(marker)]
            assert len(rows) == 1, (path, len(rows))
            r = rows[0]
            mode = modes[mode_idx]
            assert r["schema"] == "native-creative-authoring-visible-v1", r
            assert r["mode"] == mode and r["scenario"] == size and r["requested_cells"] == count, r
            assert r["status"] == "passed" and not r["failures"] and r["applied"] == count, r
            assert r["rendered"] and r["image_pixel_changed"] and r["changed_world_screen_samples"] >= 32, r
            assert r["active_graphics_adapter"] and r["rendering_driver"] and r["display_server"], r
            assert r["request_to_draw_usec"] > 0 and 0 < r["frame_gap_p95_usec"] <= r["frame_gap_p99_usec"] <= r["frame_gap_max_usec"], r
            assert r["native_slice_enabled"] == (mode != "scalar"), r
            assert r["native_slice_calls"] == (0 if mode == "scalar" else r["edit_slice_count"]), r
            assert r["edit_slice_count"] == 2 * ((count + 4095) // 4096), r
            assert 1 <= r["maximum_apply_steps_per_cycle"] <= r["maximum_steps_per_cycle"] <= (4 if mode == "native-burst" else 1), r
            groups[mode].append(r)
        fields = ("request_to_draw_usec","edit_native_executor_usec","frame_gap_p95_usec","frame_gap_p99_usec","frame_gap_max_usec","edit_worker_cycles")
        medians = {mode: {key: statistics.median(r[key] for r in rows) for key in fields}
                   for mode, rows in groups.items()}
        base, candidate = medians["scalar"], medians["native-burst"]
        gain = 1-candidate["request_to_draw_usec"]/base["request_to_draw_usec"]
        p95 = candidate["frame_gap_p95_usec"]/base["frame_gap_p95_usec"]
        p99 = candidate["frame_gap_p99_usec"]/base["frame_gap_p99_usec"]
        summary[size] = {"medians": medians, "candidate_total_reduction": gain,
                         "candidate_p95_ratio": p95, "candidate_p99_ratio": p99,
                         "same_cycle_multiple_apply_observed": any(r["maximum_apply_steps_per_cycle"] >= 2 for r in groups["native-burst"]),
                         "target_25_percent_observed": gain >= .25, "pacing_ratio_within_10_percent": p95 <= 1.10 and p99 <= 1.10,
                         "raw_trials": groups}
    out = {"qualification_scope": "hosted software-rendered source-matched comparison, not owner acceptance",
           "performance_target_is_advisory_not_automatically_admitted": True,
           "same_cycle_injected_fence_witness": "NOT_RUN", "sizes": summary}
    (root/"summary.json").write_text(json.dumps(out,indent=2)+"\n")
    print("NATIVE_CREATIVE_VISIBLE_SUMMARY",json.dumps({s:{k:v for k,v in row.items() if k!="raw_trials"} for s,row in summary.items()}))


if __name__ == "__main__":
    main(pathlib.Path(sys.argv[1]))
