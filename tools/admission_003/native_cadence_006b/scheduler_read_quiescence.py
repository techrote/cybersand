#!/usr/bin/env python3
"""Strict additive quiescent-status joins on top of the existing Step reader.

This validates copied values only. Process, selected environment, executable,
application source and unchanged compiled-input custody remain campaign duties.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

STEP_READER_SHA256 = "0a897ed4502d43e76bce8cfa94a9da492d04fafb45483ef6de0782c896304ace"
BOUNDARY_KEYS = {"observed_usec", "host_paused", "paint_paused", "paint_error", "snapshot_paused",
                 "snapshot_lab_paused", "snapshot_serial", "generation", "tick", "paint_generation",
                 "paint_tick", "paint_revision", "simulation_revision", "step_pending", "step_serial",
                 "pause_ack", "completion_ticket", "quiescence", "native_started_usec", "native_completed_usec",
                 "native_generation", "publication_usec", "handoff_usec"}
TICKET_KEYS = {"publication_serial", "generation", "tick", "serial", "pause_request", "pause_ack",
               "control_revision", "paint_epoch", "authoring_generation", "settings_revision", "world_revision"}
PROOF_KEYS = TICKET_KEYS | {"completed_publication", "quiescent_usec"}


def require(value, message):
    if not value:
        raise ValueError(message)


def integer(value, label, minimum=0):
    require(type(value) is int and value >= minimum, "Invalid integer: " + label)
    return value


def load_reader(path: Path):
    require(hashlib.sha256(path.read_bytes()).hexdigest() == STEP_READER_SHA256, "Existing Step reader source changed")
    spec = importlib.util.spec_from_file_location("quiescence_existing_step_reader", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def validate(document, enabled, step_reader, expected_source=None):
    require(type(enabled) is bool, "Explicit selected quiescence mode required")
    base = step_reader.validate(document, expected_source)
    phases = []
    proofs = 0
    for phase in document["phases"]:
        rows = []
        for row in phase["rows"]:
            observed, publication = row["observed"], row["publication"]
            boundary = observed.get("gallery_boundary")
            require(type(boundary) is dict and set(boundary) == BOUNDARY_KEYS, "Incomplete/unknown gallery boundary")
            for key in ("host_paused", "paint_paused", "snapshot_paused", "snapshot_lab_paused", "step_pending"):
                require(type(boundary[key]) is bool, "Boundary boolean changed: " + key)
            require(type(boundary["paint_error"]) is str, "Paint error must be copied text")
            for key in BOUNDARY_KEYS - {"host_paused", "paint_paused", "snapshot_paused", "snapshot_lab_paused",
                                        "step_pending", "paint_error", "completion_ticket", "quiescence"}:
                integer(boundary[key], "boundary " + key)
            for key in ("snapshot_serial", "generation", "tick", "simulation_revision", "step_serial"):
                require(boundary[key] == observed[key], "Boundary is not the actual acknowledged image: " + key)
            require(boundary["paint_generation"] == boundary["generation"] == boundary["native_generation"]
                    and boundary["paint_tick"] == boundary["tick"]
                    and boundary["paint_revision"] == boundary["simulation_revision"], "Paint/native/image identity differs")
            require(boundary["host_paused"] and boundary["step_pending"] is False, "Original completed paused-Step request changed")
            require(boundary["native_started_usec"] == publication["native_start_usec"]
                    and boundary["native_completed_usec"] == publication["native_completed_usec"], "Quiescence changed native timestamps")
            require(boundary["native_completed_usec"] <= boundary["publication_usec"] <= boundary["handoff_usec"]
                    <= row["ui_ack_upper_observed_usec"] <= boundary["observed_usec"], "Impossible status/ACK clock order")
            ticket, proof = boundary["completion_ticket"], boundary["quiescence"]
            require(type(ticket) is dict and type(proof) is dict, "Copied completion metadata must be objects")
            if ticket:
                require(set(ticket) == TICKET_KEYS, "Unknown/incomplete predecessor ticket")
                for key, value in ticket.items():
                    integer(value, "ticket " + key)
                require(ticket["generation"] == boundary["generation"] and ticket["tick"] == boundary["tick"]
                        and ticket["serial"] == boundary["step_serial"]
                        and ticket["world_revision"] == boundary["simulation_revision"], "Ticket names different physical completion")
            if enabled:
                require(boundary["paint_paused"] and boundary["snapshot_paused"] and boundary["snapshot_lab_paused"]
                        and boundary["paint_error"] == "" and ticket == {}, "Quiescent candidate exposes a ticking/stale/error boundary")
            else:
                require(proof == {}, "Disabled reference claimed a quiescent successor")
            interval = None
            if proof:
                require(set(proof) == PROOF_KEYS, "Unknown/incomplete quiescence proof")
                for key, value in proof.items():
                    integer(value, "proof " + key)
                require(proof["publication_serial"] == boundary["snapshot_serial"]
                        == proof["completed_publication"] + 1
                        and proof["completed_publication"] == publication["snapshot_serial"], "Quiescence does not name exact predecessor/successor")
                require(proof["generation"] == boundary["generation"] and proof["tick"] == boundary["tick"]
                        and proof["serial"] == boundary["step_serial"]
                        and proof["world_revision"] == boundary["simulation_revision"], "Quiescence physical coordinates changed")
                require(proof["control_revision"] == publication["disposition"]["token"], "Quiescence changed completed owner token")
                require(proof["pause_request"] <= proof["pause_ack"] == boundary["pause_ack"]
                        == row["before"]["gallery_boundary"]["pause_ack"], "Quiescence advanced pause acknowledgement")
                require(proof["quiescent_usec"] == boundary["publication_usec"] == boundary["handoff_usec"]
                        and proof["quiescent_usec"] >= publication["worker_handoff_usec"], "Quiescent timestamp is not the new status boundary")
                interval = proof["quiescent_usec"] - publication["worker_handoff_usec"]
                proofs += 1
            rows.append({"step_serial": boundary["step_serial"], "gallery_predicate": boundary["host_paused"] and boundary["paint_paused"],
                         "snapshot_paused": boundary["snapshot_paused"] and boundary["snapshot_lab_paused"],
                         "direct_successor": bool(proof), "predecessor_to_post_clone_usec": interval})
        partial = [r["predecessor_to_post_clone_usec"]/1000 for r in rows if r["direct_successor"]]
        phases.append({"fixture": phase["fixture"], "steps": len(rows),
                       "false_gallery_predicates": sum(not r["gallery_predicate"] for r in rows),
                       "unpaused_snapshots": sum(not r["snapshot_paused"] for r in rows),
                       "direct_quiescent_successors": sum(r["direct_successor"] for r in rows),
                       "ordinary_paused_coalescences": sum(not r["direct_successor"] for r in rows) if enabled else None,
                       "partial_locked_tail_ms": step_reader.distribution(partial) if partial else None,
                       "partial_locked_tail_scope": "From predecessor handoff stamp through completed-ticket/trace/observer work and value clone to successor stamp; excludes some metadata work and mutex release afterward, so not full extra clone cost",
                       "rows": rows})
    require(not enabled or proofs > 0, "Candidate has no actual quiescent-successor witness")
    return {"schema": "cybersand.006b.step-quiescence-readback.v1", "status": "passed",
            "quiescence_enabled": enabled, "source_revision": document["source_revision"],
            "actual_work_identity_sha256": base["actual_work_identity_sha256"], "original_step_readback": base,
            "phases": phases, "original_mature_acceptance": False, "default_selection": False,
            "scope": "Actual copied status/native/image/value joins; copied epoch counters have source-policy checks but no independent epoch oracle; process/source/binary/environment custody remains external"}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw", type=Path)
    p.add_argument("--step-reader", type=Path, required=True)
    p.add_argument("--enabled", type=int, choices=(0, 1), required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    reader = load_reader(args.step_reader)
    document = reader.strict_json(args.raw.read_text())
    result = validate(document, args.enabled == 1, reader, args.expected_source)
    result["reader_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k: result[k] for k in ("status", "quiescence_enabled", "actual_work_identity_sha256")}))


if __name__ == "__main__":
    main()
