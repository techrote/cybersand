"""Replay original measurement traces and mutate copies to verify semantic refusal.

Headless focus is an observer control only; graphical cohort qualification remains
owned by run_performance.py. Originals are read without modification.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
import tempfile
from pathlib import Path
from measurement_observer import adapt_trace, EvidenceError
from measurement_custody import admit_capture, registered_sources


def refusal_controls(data, events, role):
    """Mutations target genuine rows after digest custody has independently passed."""
    cases = {}
    def case(name, change):
        receipt, rows = copy.deepcopy(data), copy.deepcopy(events)
        change(receipt, rows)
        try:
            adapt_trace(receipt, rows, source_role=role)
        except EvidenceError as error:
            cases[name] = str(error)
        else:
            raise EvidenceError("Mutation was accepted: " + name)
    def step(rows):
        return next(row for row in rows if row.get("event")=="rapier_step" and row.get("response_accepted"))
    case("foreign_world", lambda d,e: step(e).__setitem__("world_generation",999999))
    case("stale_session", lambda d,e: step(e).__setitem__("session",999999))
    case("stale_epoch", lambda d,e: step(e).__setitem__("epoch",999999))
    case("pending_terrain", lambda d,e: step(e).__setitem__("pending_hard_chunks",1))
    case("lease_changed", lambda d,e: step(e).__setitem__("command_deadline_tick",-1))
    case("command_changed", lambda d,e: step(e)["measurement_input"].__setitem__("sequence",-1))
    case("execution_outside_callback", lambda d,e: step(e)["measurement_execution"].__setitem__("start_usec",1))
    case("missing_first_step", lambda d,e: e.remove(next(r for r in e if r.get("event")=="rapier_step")))
    case("missing_tape_transition", lambda d,e: d["input_events"].pop())
    case("false_terminal", lambda d,e: d["measurement_terminal"].__setitem__("step",-1))
    if role != "M":
        case("invented_material_presence", lambda d,e: step(e)["measurement_material"].__setitem__("publication_present",True))
        case("foreign_native_completion", lambda d,e: step(e).__setitem__("native_completion_world_generation",999999))
    held=next((r for r in events if r.get("event")=="held_service_execution"),None)
    if held:
        case("held_ticket_changed", lambda d,e: next(r for r in e if r.get("event")=="held_service_execution")["executed_ticket_identity"].__setitem__("tick",-1))
        case("held_origin_changed", lambda d,e: next(r for r in e if r.get("event")=="held_service_execution").__setitem__("origin_callback_id",999999))
    witnessed=next((r for r in events if r.get("event")=="held_service_execution" and r.get("ticket_bindings")),None)
    if witnessed:
        case("held_bindings_removed", lambda d,e: next(r for r in e if r.get("event")=="held_service_execution" and r.get("ticket_bindings"))["ticket_bindings"].clear())
        case("held_binding_world_changed", lambda d,e: next(r for r in e if r.get("event")=="held_service_execution" and r.get("ticket_bindings"))["ticket_bindings"][0]["ticket"].__setitem__("world_generation",999999))
        case("held_binding_commands_changed", lambda d,e: next(r for r in e if r.get("event")=="held_service_execution" and r.get("ticket_bindings"))["ticket_bindings"][0]["ticket"].__setitem__("commands",[]))
    renewed=next((r for r in events if r.get("event")=="held_service_execution" and len(r.get("ticket_bindings",[]))>1),None)
    if renewed:
        def renewal(rows):
            return next(r for r in rows if r.get("event")=="held_service_execution" and len(r.get("ticket_bindings",[]))>1)
        case("held_renewal_witness_omitted", lambda d,e: renewal(e)["ticket_bindings"].pop(0))
        case("held_renewal_control_generation_changed", lambda d,e: renewal(e)["ticket_bindings"][-1]["ticket"]["identity"].__setitem__("generations",[999]))
        case("held_renewal_lease_changed", lambda d,e: renewal(e)["ticket_bindings"][-1]["ticket"]["identity"].__setitem__("deadlines",[-1]))
    successor=next((r for r in events if r.get("event")=="held_service_execution" and any(b.get("kind")=="service_successor" for b in r.get("ticket_bindings",[]))),None)
    if successor:
        def successor_binding(rows):
            return next(b for r in rows if r.get("event")=="held_service_execution" for b in r.get("ticket_bindings",[]) if b.get("kind")=="service_successor")
        case("held_successor_execution_changed", lambda d,e: successor_binding(e).__setitem__("execution_id",999999))
    return cases


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--driver",type=Path,default=Path(__file__).resolve().parents[2])
    parser.add_argument("--candidate-commit",required=True)
    parser.add_argument("--source-root",type=Path,required=True)
    parser.add_argument("--receipt",action="append",required=True,help="ROLE=original receipt.json")
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    if args.output.exists(): raise EvidenceError("Preserve existing replay report")
    registered=registered_sources(args.driver,args.candidate_commit)
    reports=[]
    for spec in args.receipt:
        role, path=spec.split("=",1)
        data,events,custody=admit_capture(Path(path),role=role,registered=registered,source_root=args.source_root)
        custody_refusals={}
        with tempfile.TemporaryDirectory(prefix="pubpres-measurement-custody-") as directory:
            original=Path(path)
            copied=Path(directory)/"receipt.json"
            copied.write_bytes(original.read_bytes())
            copied.with_name("receipt-events.jsonl").write_bytes(original.with_name(original.stem+"-events.jsonl").read_bytes()+b" ")
            try:
                admit_capture(copied,role=role,registered=registered,source_root=args.source_root)
            except EvidenceError as error:
                custody_refusals["original_raw_digest_changed"]=str(error)
            else:
                raise EvidenceError("Changed original raw trace was accepted")
        foreign_role=next(other for other in registered if other!=role)
        try:
            admit_capture(Path(path),role=foreign_role,registered=registered,source_root=args.source_root)
        except EvidenceError as error:
            custody_refusals["foreign_registered_source_role"]=str(error)
        else:
            raise EvidenceError("Foreign registered source role was accepted")
        reports.append({"custody":custody,"custody_refusals":custody_refusals,
                        "observation":adapt_trace(data,events,source_role=role),
                        "refusals":refusal_controls(data,events,role)})
    if set(r["custody"]["role"] for r in reports)!={"M","P","C"}: raise EvidenceError("All three original application roles required")
    report={"schema":"pubpres-measurement-raw-replay-v1","complete":True,"roles":reports,
            "scope":"Original headless observer control and semantic mutation refusals; no graphical or performance acceptance"}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2)+"\n")
    print(json.dumps(report,indent=2))

if __name__=="__main__": main()
