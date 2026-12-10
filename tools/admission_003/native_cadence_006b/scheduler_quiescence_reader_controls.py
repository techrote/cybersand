#!/usr/bin/env python3
"""Discriminating additive metadata reader controls; raw observations stay intact."""
from __future__ import annotations
import argparse
from copy import deepcopy
import hashlib
import importlib.util
import json
from pathlib import Path


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--reference", type=Path, required=True)
    p.add_argument("--reader", type=Path, required=True)
    p.add_argument("--step-reader", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    spec = importlib.util.spec_from_file_location("quiescence_reader_controls_target", args.reader)
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    step = m.load_reader(args.step_reader)
    candidate = step.strict_json(args.candidate.read_text())
    reference = step.strict_json(args.reference.read_text())
    m.validate(candidate, True, step, candidate["source_revision"])
    m.validate(reference, False, step, reference["source_revision"])
    phase_index, row_index = next((pi, ri) for pi, ph in enumerate(candidate["phases"])
                                  for ri, row in enumerate(ph["rows"])
                                  if row["observed"]["gallery_boundary"]["quiescence"])
    results = []
    def adverse(label, mutation, source=candidate, enabled=True):
        doc = deepcopy(source)
        mutation(doc)
        # Keep the old reader's request-history equality intact. Every new
        # metadata mutation must reach the new guard rather than be rejected
        # merely because the next row copied the original previous observation.
        for phase in doc["phases"]:
            for index in range(1, len(phase["rows"])):
                phase["rows"][index]["before"] = deepcopy(phase["rows"][index-1]["observed"])
        step.validate(doc, doc["source_revision"])
        try:
            m.validate(doc, enabled, step, doc["source_revision"])
        except ValueError as exc:
            results.append({"control": label, "rejected": True, "reason": str(exc)})
            return
        raise AssertionError("New quiescence reader accepted " + label)
    def boundary(doc):
        return doc["phases"][phase_index]["rows"][row_index]["observed"]["gallery_boundary"]
    adverse("unknown_boundary_key", lambda d: boundary(d).__setitem__("unknown", 1))
    for key in sorted(m.BOUNDARY_KEYS):
        adverse("missing_boundary_"+key, lambda d, k=key: boundary(d).pop(k))
    for key in ("host_paused", "paint_paused", "snapshot_paused", "snapshot_lab_paused", "step_pending"):
        adverse("boolean_integer_"+key, lambda d, k=key: boundary(d).__setitem__(k, 1))
    for key in m.BOUNDARY_KEYS - {"host_paused", "paint_paused", "snapshot_paused", "snapshot_lab_paused",
                                    "step_pending", "paint_error", "completion_ticket", "quiescence"}:
        for value, suffix in [(True, "bool"), (0.5, "float"), (-1, "negative")]:
            adverse("invalid_"+key+"_"+suffix, lambda d, k=key, v=value: boundary(d).__setitem__(k, v))
    for key in ("paint_paused", "snapshot_paused", "snapshot_lab_paused"):
        adverse("ticking_"+key, lambda d, k=key: boundary(d).__setitem__(k, False))
    adverse("error_boundary", lambda d: boundary(d).__setitem__("paint_error", "current refusal"))
    adverse("nontext_error", lambda d: boundary(d).__setitem__("paint_error", False))
    adverse("false_pending", lambda d: boundary(d).__setitem__("step_pending", True))
    adverse("unknown_proof_key", lambda d: boundary(d)["quiescence"].__setitem__("unknown", 1))
    for key in sorted(m.PROOF_KEYS):
        adverse("missing_proof_"+key, lambda d, k=key: boundary(d)["quiescence"].pop(k))
        adverse("proof_bool_"+key, lambda d, k=key: boundary(d)["quiescence"].__setitem__(k, True))
    for key in ("publication_serial", "completed_publication", "generation", "tick", "serial", "world_revision",
                "control_revision", "pause_ack", "quiescent_usec"):
        adverse("wrong_proof_"+key, lambda d, k=key: boundary(d)["quiescence"].__setitem__(k, boundary(d)["quiescence"][k]+1))
    adverse("pause_request_after_ack", lambda d: boundary(d)["quiescence"].__setitem__("pause_request", boundary(d)["pause_ack"]+1))
    for key in ("native_started_usec", "native_completed_usec", "native_generation", "paint_generation", "paint_tick",
                "paint_revision", "snapshot_serial", "generation", "tick", "simulation_revision", "step_serial"):
        adverse("wrong_boundary_"+key, lambda d, k=key: boundary(d).__setitem__(k, boundary(d)[k]+1))
    ticket = {k: boundary(candidate)["quiescence"][k] for k in m.TICKET_KEYS}
    adverse("retained_predecessor_ticket", lambda d: boundary(d).__setitem__("completion_ticket", deepcopy(ticket)))
    def erase_proofs(doc):
        for ph in doc["phases"]:
            for row in ph["rows"]:
                row["observed"]["gallery_boundary"]["quiescence"] = {}
    adverse("no_actual_successor_witness", erase_proofs)
    adverse("disabled_reference_claims_successor",
            lambda d: d["phases"][0]["rows"][0]["observed"]["gallery_boundary"].__setitem__("quiescence", deepcopy(boundary(candidate)["quiescence"])),
            source=reference, enabled=False)
    for name, text in [("duplicate_json", '{"x":1,"x":2}'), ("nan_json", '{"x":NaN}'),
                       ("infinite_json", '{"x":Infinity}')]:
        try:
            step.strict_json(text)
        except ValueError as exc:
            results.append({"control": name, "rejected": True, "reason": str(exc)})
        else:
            raise AssertionError("Strict JSON accepted " + name)
    report = {"schema": "cybersand.006b.quiescence-reader-controls.v1", "status": "passed",
              "reader_sha256": hashlib.sha256(args.reader.read_bytes()).hexdigest(),
              "step_reader_sha256": hashlib.sha256(args.step_reader.read_bytes()).hexdigest(),
              "controls_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "positive_raw_sha256": [hashlib.sha256(x.read_bytes()).hexdigest() for x in (args.candidate, args.reference)],
              "positive_cases": 2, "adverse_rejections": len(results), "controls": results,
              "scope": "All metadata controls retain the original Step-reader physical/image/history acceptance before the new guard rejects them; no process or native execution"}
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k: report[k] for k in ("status", "positive_cases", "adverse_rejections")}))


if __name__ == "__main__":
    main()
