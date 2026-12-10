#!/usr/bin/env python3
"""Read the external same-owner quiescent-helper cost witness."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import scheduler_read_quiescence as quiescence

KEYS = {"step_serial", "generation", "tick", "started_usec", "completed_usec", "elapsed_usec",
        "published_successor", "completed_publication", "returned_publication", "completed_native_started_usec",
        "completed_native_completed_usec", "returned_native_started_usec", "returned_native_completed_usec",
        "completed_pause_ack", "returned_pause_ack", "completed_render_serial", "returned_render_serial",
        "completed_world_revision", "returned_world_revision", "returned_paused", "returned_proof", "sidecar_copy_usec"}


def validate(document, enabled, step_reader, expected_source=None):
    result = quiescence.validate(document, enabled, step_reader, expected_source)
    summaries = []
    for phase in document["phases"]:
        costs = phase.get("quiescence_helper_costs")
        quiescence.require(type(costs) is dict and set(costs) == {"rows", "errors", "scope"}
                           and costs["errors"] == [] and type(costs["scope"]) is str, "Helper-cost witness refused/incomplete")
        quiescence.require(len(costs["rows"]) == len(phase["rows"]), "Helper costs do not cover every real Step")
        elapsed, packing = [], []
        for cost, row in zip(costs["rows"], phase["rows"]):
            quiescence.require(type(cost) is dict and set(cost) == KEYS, "Unknown/incomplete helper-cost row")
            for key in KEYS - {"published_successor", "returned_paused", "returned_proof"}:
                quiescence.integer(cost[key], key)
            for key in ("published_successor", "returned_paused"):
                quiescence.require(type(cost[key]) is bool and cost[key] is enabled, "Actual helper mode differs: " + key)
            pub = row["publication"]
            for key in ("step_serial", "generation", "tick"):
                quiescence.require(cost[key] == pub[key], "Helper belongs to another physical Step")
            quiescence.require(cost["completed_publication"] == pub["snapshot_serial"]
                               and cost["returned_publication"] == pub["snapshot_serial"] + int(enabled), "Helper publication identity changed")
            quiescence.require(pub["worker_handoff_usec"] <= cost["started_usec"] <= cost["completed_usec"]
                               <= row["ui_ack_upper_observed_usec"]
                               and cost["elapsed_usec"] == cost["completed_usec"]-cost["started_usec"], "Impossible helper elapsed window")
            quiescence.require(cost["completed_native_started_usec"] == cost["returned_native_started_usec"] == pub["native_start_usec"]
                               and cost["completed_native_completed_usec"] == cost["returned_native_completed_usec"] == pub["native_completed_usec"], "Helper changed native work timestamps")
            quiescence.require(cost["completed_pause_ack"] == cost["returned_pause_ack"] == row["before"]["gallery_boundary"]["pause_ack"], "Helper advanced pause ACK")
            quiescence.require(cost["completed_render_serial"] == cost["returned_render_serial"] == pub["render_serial"]
                               and cost["completed_world_revision"] == cost["returned_world_revision"] == pub["simulation_revision"], "Helper changed completed image identity")
            proof = cost["returned_proof"]
            quiescence.require(type(proof) is dict, "Helper proof must be a copied object")
            if enabled:
                quiescence.require(set(proof) == quiescence.PROOF_KEYS, "Helper has no complete successor proof")
                for key, value in proof.items():
                    quiescence.integer(value, "helper proof " + key)
                quiescence.require(proof["publication_serial"] == cost["returned_publication"]
                                   and proof["completed_publication"] == cost["completed_publication"]
                                   and proof["generation"] == cost["generation"] and proof["tick"] == cost["tick"]
                                   and proof["serial"] == cost["step_serial"]
                                   and proof["control_revision"] == pub["disposition"]["token"]
                                   and proof["world_revision"] == cost["completed_world_revision"]
                                   and proof["pause_request"] <= proof["pause_ack"] == cost["completed_pause_ack"]
                                   and cost["started_usec"] <= proof["quiescent_usec"] <= cost["completed_usec"], "Helper proof does not join its actual completed values")
                observed_proof = row["observed"]["gallery_boundary"]["quiescence"]
                quiescence.require(not observed_proof or proof == observed_proof, "Main observed a different quiescent successor")
            else:
                quiescence.require(proof == {}, "Disabled helper returned a quiescent proof")
            elapsed.append(cost["elapsed_usec"]/1000)
            packing.append(cost["sidecar_copy_usec"]/1000)
        summaries.append({"fixture": phase["fixture"], "actual_steps": len(elapsed),
                          "helper_wall_ms": step_reader.distribution(elapsed),
                          "added_sidecar_copy_ms": step_reader.distribution(packing),
                          "scope": "Actual same-owner entry/return elapsed while mailbox mutex held, including preemption; excludes final caller store/unlock and separately measured observer packing. This is wall time, not isolated CPU time."})
    result["schema"] = "cybersand.006b.step-quiescence-helper-cost.v1"
    result["helper_costs"] = summaries
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw", type=Path)
    p.add_argument("--step-reader", type=Path, required=True)
    p.add_argument("--enabled", type=int, choices=(0, 1), required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    step = quiescence.load_reader(args.step_reader)
    result = validate(step.strict_json(args.raw.read_text()), args.enabled == 1, step, args.expected_source)
    result["cost_reader_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({"status": result["status"], "helper_costs": result["helper_costs"]}))


if __name__ == "__main__":
    main()
