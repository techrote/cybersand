#!/usr/bin/env python3
"""Read native late-cut science from the authenticated original AMD ZIP.

This consumes the independently reexecuted original review, then checks actual
event, tick, census and image members. It launches no native simulation and
does not infer an erased-site birth or regrowth counter that was not recorded.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import zipfile

CASE = "botanical-rested-cut-recovery-2048x1024"
SOURCE = "58186571629d0eba0cd9616b14b04b60921c77a5"
CONTROL = "867b31fcb3bee9a7b092e74641e30053fe1bb27a"
ARCHIVE_SHA = "ab920b5833189596cd376e486a8f96b013db84509e6c3ed1e3b354d9939e71d8"
REVIEW_SHA = "419fa9cae3aef849a105132164ffc343b24291d738e5a157c1d2edfd2e2b3cc2"


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--original-review", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    assert not args.output.exists(), "choose a new immutable output"
    assert args.archive.stat().st_size == 11982818 and sha(args.archive.read_bytes()) == ARCHIVE_SHA
    assert sha(args.original_review.read_bytes()) == REVIEW_SHA
    review = json.loads(args.original_review.read_text())
    assert review["qualification_status"] == "passed" and review["source"] == SOURCE
    assert review["execution_source"] == "a82aee095d4ed79167e7469ddce22b6a349d2725"
    assert review["hardware"]["cpu_model"] == "AMD EPYC 7763 64-Core Processor"
    runs = []
    biology = None
    with zipfile.ZipFile(args.archive) as z:
        original = json.loads(z.read("matched/report.json"))
        assert original["source_inputs"]["control"]["commit"] == CONTROL
        assert original["source_inputs"]["candidate"]["commit"] == SOURCE
        assert [g["workers"] for g in original["groups"]] == [1, 2, 4, 6]
        for group in original["groups"]:
            for run in group["runs"]:
                prefix = f"matched/runs/{CASE}-w{group['workers']}/{run['sequence']}-{run['role']}/{CASE}/"
                raw_ticks = gzip.decompress(z.read(prefix + "ticks.csv.gz"))
                rows = list(csv.DictReader(io.StringIO(raw_ticks.decode())))
                assert [int(r["tick"]) for r in rows] == list(range(1, 49153))
                events = [json.loads(s) for s in gzip.decompress(z.read(prefix + "events.jsonl.gz")).decode().splitlines()]
                assert len(events) == 1
                event = events[0]
                assert event == {"before_tick": 32768, "kind": "cut", "changed_flora_cells": 2670,
                                 "active_blocks_before_cut": 0, "direct_edit_block_wakes": None,
                                 "rect": [256, 789, 1536, 3]}
                def active(r):
                    return int(r["visited_cells"]) != 0 or int(r["active_blocks_after"]) != 0
                before = [r for r in rows if int(r["tick"]) < 32768]
                after = [r for r in rows if int(r["tick"]) >= 32768]
                quiet_before = 0
                for row in reversed(before):
                    if active(row):
                        break
                    quiet_before += 1
                response = [r for r in after if active(r)]
                assert quiet_before == 24474 and len(after) == 16385 and len(response) == 691
                assert [int(r["tick"]) for r in response] == list(range(32768, 33459))
                assert all(not active(r) for r in rows[33458:])
                snapshots = [json.loads(s) for s in gzip.decompress(z.read(prefix + "snapshots.jsonl.gz")).decode().splitlines()]
                final = snapshots[-1]
                assert final["tick"] == 49152 and final["flora_cells"] == 58227
                assert final["stored_resource"] == 1215245 and final["funded_tissue"] == 47156
                assert final["candidate_frontier_cells"] == 920 and final["funded_candidate_frontier_cells"] == 0
                assert final["soil_credit_potential"] == 2678272 and final["feed_credit_potential"] == 0
                assert final["resource_contact_cells"] == 0 and final["potential_relay_sources"] == 335
                assert final["content_hash"] == "28e225130487df24"
                fields = ("flora_cells", "funded_tissue", "zero_energy_tissue", "stored_resource", "planned_cells",
                          "candidate_frontier_cells", "funded_candidate_frontier_cells", "candidate_frontier_ports",
                          "raw_candidate_frontier_ports", "soil_candidate_ports", "water_candidate_ports",
                          "inhibited_cells", "potential_relay_sources", "resource_contact_cells", "water_quantity",
                          "soil_credit_potential", "feed_credit_potential", "active_chunks", "active_blocks",
                          "last_tick_visits", "bounds", "aerial_bounds", "root_bounds", "species", "roles", "content_hash")
                measured = {k: final[k] for k in fields}
                if biology is None:
                    biology = measured
                assert measured == biology
                summary = json.loads(z.read(prefix + "summary.json"))
                assert summary["completed_window"] and summary["completed_ticks"] == 49152
                assert not any("regrow" in k or "recolon" in k or "erased_site" in k for k in summary)
                image = gzip.decompress(z.read(prefix + "tick-49152.ppm.gz"))
                assert image.startswith(b"P6\n2048 1024\n255\n")
                runs.append({
                    "role": run["role"], "sequence": run["sequence"], "requested_workers": group["workers"],
                    "native_seconds": sum(int(r["native_ns"]) for r in rows) / 1e9,
                    "complete_ticks": len(rows), "cut_before_tick": 32768, "removed_flora": 2670,
                    "consecutive_pre_cut_quiet_ticks": quiet_before,
                    "cut_label_to_final_tick_span": 16384,
                    "post_mutation_inclusive_update_rows": len(after),
                    "active_response_rows": len(response), "first_final_rest_tick": 33459,
                    "final_consecutive_zero_work_rows": 15694,
                    "post_cut_visited_cells": sum(int(r["visited_cells"]) for r in after),
                    "post_cut_moved_cells": sum(int(r["moved_cells"]) for r in after),
                    "raw_ticks_sha256": sha(raw_ticks), "final_native_image_sha256": sha(image),
                    "raw_summary_sha256": sha(z.read(prefix + "summary.json")),
                    "final_census": measured,
                })
    assert len(runs) == 16
    assert len({r["final_native_image_sha256"] for r in runs}) == 1
    result = {
        "schema": "cybersand.material-closure-003.independent-amd-late-cut-science.v1",
        "status": "reviewed-with-regrowth-measurement-limit",
        "source_commit": SOURCE, "control_commit": CONTROL,
        "run_id": 47075696474, "run_attempt": 1, "artifact_id": 15705426562,
        "artifact_sha256": ARCHIVE_SHA, "artifact_bytes": 11982818,
        "independently_reexecuted_original_review_sha256": REVIEW_SHA,
        "original_review_exactly_matches_retained_A_review": True,
        "original_native_population_passed": True, "native_processes": 16,
        "raw_tick_rows_rechecked": sum(r["complete_ticks"] for r in runs),
        "final_biological_census_equal_across_all_sources_and_workers": True,
        "final_native_image_equal_across_all_sources_and_workers": True,
        "runs": runs,
        "scientific_limits": {
            "erased_site_list_emitted_by_original_native_apparatus": False,
            "erased_site_regrowth_counter_emitted": False,
            "dense_before_and_after_cut_material_tuples_emitted": False,
            "actual_erased_site_regrowth_count_established_by_this_review": None,
            "zero_erased_site_regrowth_renewed_by_this_review": False,
            "near_rest_2010_site_result_transferred": False,
            "global_resource_exhaustion_observed": False,
            "final_zero_funded_geometric_frontier_cells": True,
            "local_birth_event_ledger_available": False,
            "whole_forest_regeneration_established": False,
            "historical_zero_regrowth_record_replaced": False,
            "interpretation": "The original native artifacts establish structural/damage response, resettling and exact final censuses. Positive globally stored resource and soil potential do not prove locally eligible repair. A zero funded planner frontier is not a measured zero erased-site regrowth count; no missing positional birth metric is inferred from activity, images or total biomass. Historical zero-regrowth statements retain their original evidence scope and are not relabelled as this fresh population's measurement.",
        },
        "execution_repeated": False, "admission_changed": False, "physical_owner_acceptance": False,
    }
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"status": result["status"], "native_processes": 16,
                      "raw_tick_rows": result["raw_tick_rows_rechecked"],
                      "post_cut_updates": 16385, "response": 691, "final_rest_rows": 15694,
                      "erased_site_regrowth_count": None}))


if __name__ == "__main__":
    main()
