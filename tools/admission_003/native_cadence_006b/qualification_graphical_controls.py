#!/usr/bin/env python3
"""Independent adverse controls against retained original graphical custody.

All mutations occur in memory. No source, PNG, raw log or original receipt is
changed, and no application process executes. Existing original scope controls
remain separate from these outer source/launch/capture tests.
"""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

import qualification_graphical_originals as primary
import qualification_quiescence_focused as focused
import qualification_graphical_captures as captures


def main(args):
    require,sha,load=primary.require,primary.sha,primary.load
    require(not args.output.exists(),"Refusing to overwrite adverse-control evidence")
    workspace=args.workspace.resolve();repo=workspace/"cybersand";meta=workspace/"evidence/qualification"
    receipt={"schema":"cybersand.006b.original-graphical-outer-controls.v1","kind":args.kind,"status":"PASSED",
        "positive_controls":[],"adverse_controls":[],"original_records_modified":False,"new_application_processes_run":False,
        "reader_sha256":sha(Path(__file__)),"primary_reader_sha256":sha(Path(primary.__file__)),
        "focused_reader_sha256":sha(Path(focused.__file__)),"capture_reader_sha256":sha(Path(captures.__file__))}
    def reject(label,value,mutation,evaluator):
        changed=copy.deepcopy(value);mutation(changed)
        try:evaluator(changed)
        except (ValueError,KeyError,TypeError,FileNotFoundError) as error:
            receipt["adverse_controls"].append({"name":label,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Adverse control admitted: "+label)
    if args.kind=="primary":
        application=workspace/"evidence/hosted/graphical-source-02ee"
        fixed,original,_=primary.frozen_helpers(repo,application)
        base=workspace/"evidence/hosted/graphical-48586115226/16432030951/original-policy-abba"
        report=original.strict_json((base/"original-policy-abba.json").read_text())
        evaluate=lambda r:primary.outer(r,"focused-megaflora",original,fixed,application,repo)
        case,project,checkout=evaluate(report);receipt["positive_controls"].append("actual primary outer")
        changes={"source":lambda r:r.update(source="0"*40),"route":lambda r:r.update(route="explicit-domain-off"),
            "reordered sequence":lambda r:r.update(sequence=["owner_plus_one","normal","normal","owner_plus_one"]),
            "failed status":lambda r:r.update(status="completed_with_original_failures"),"errors hidden":lambda r:r.update(errors=["failure"]),
            "wrong run":lambda r:r.update(run_id="1"),"wrong attempt":lambda r:r.update(run_attempt="2"),
            "unmodified B credit":lambda r:r.update(unmodified_B_pass=True),"equal work credit":lambda r:r.update(equal_physical_work_claim=True),
            "watchdog changed":lambda r:r.update(original_watchdog_seconds=1201),"bool watchdog":lambda r:r.update(original_watchdog_seconds=True),
            "missing arm":lambda r:r["executions"].pop(),"wrong reader":lambda r:r.update(driver_sha256="0"*64),
            "different context":lambda r:r.update(context_uniform_across_observed_scopes=False),
            "case flag altered":lambda r:r["case"]["flags"].append("--headless"),
            "case watchdog altered":lambda r:r["case"].update(timeout_seconds=1201),
            "fixture replaced":lambda r:r["fixture_sha256"].update({next(iter(r["fixture_sha256"])):"0"*64}),
            "import extra argv":lambda r:r["import"]["command"].append("--verbose"),
            "import launcher replaced":lambda r:r["import"]["command"].__setitem__(0,"D:\\other.exe"),
            "native outside project":lambda r:r["binary_identity"]["native"].update(path="D:\\other.dll")}
        for name,mutation in changes.items():reject(name,report,mutation,evaluate)
        row=report["executions"][0]
        evaluate_row=lambda r:primary.row_values(report,r,0,case,project,checkout,base,original,fixed)
        evaluate_row(row);receipt["positive_controls"].append("actual primary arm/terminal/captures")
        changes={"arm reordered":lambda r:r.update(order=1),"bool order":lambda r:r.update(order=False),
            "policy assignment changed":lambda r:r.update(owner_policy="owner_plus_one"),
            "directory traversal":lambda r:r.update(directory="../01-normal"),"failed arm relabeled":lambda r:r.update(failed=True),
            "late runtime changed":lambda r:r["binary_after"]["native"].update(sha256="0"*64),
            "hidden quiescence":lambda r:r["selected_environment"].update(CYBERSAND_NATIVE_STEP_QUIESCENCE="1"),
            "remaining wait substituted":lambda r:r["selected_environment"].update(CYBERSAND_NATIVE_CADENCE_MODE="interruptible_remaining_deadline"),
            "command project changed":lambda r:r["process"]["command"].__setitem__(r["process"]["command"].index("--path")+1,"D:\\other\\godot"),
            "log traversal":lambda r:r["process"].update(log="../case.log"),"log bytes changed":lambda r:r.update(log_sha256="0"*64),
            "process deadline extended":lambda r:r["process"].update(timeout_seconds=1201),
            "natural exit false":lambda r:r["process"].update(natural_completion=False),
            "scope missing":lambda r:r.update(owner_scope_trace={}),"terminal checks forged":lambda r:r["original_mature_terminal"].update(checks=1)}
        for name,mutation in changes.items():reject(name,row,mutation,evaluate_row)
        raw=(base/row["directory"]/row["process"]["log"]).read_text()
        result=captures.terminal(raw,original.strict_json)
        evaluate_identity=lambda r:captures.source_identity(r,report["source_identity"]["inputs"],primary.SOURCE,report["binary_identity"]["native"]["sha256"])
        evaluate_identity(result);receipt["positive_controls"].append("actual exported full source identity")
        for key in result["source_identity"]:
            reject("exported identity "+key,result,lambda r,k=key:r["source_identity"].update({k:"forged"}),evaluate_identity)
        directory=base/row["directory"]/"test_megaflora_performance_app-artifacts"
        evaluate_captures=lambda r:captures.captures(r,directory)
        evaluate_captures(result);receipt["positive_controls"].append("actual five PNG byte/publication joins")
        changes={"missing capture":lambda r:r["frames"].pop(),"reordered capture":lambda r:r["frames"].reverse(),
            "capture traversal":lambda r:r["frames"][0].update(file="../performance-settled.png"),
            "wrong PNG digest":lambda r:r["frames"][0].update(sha256="0"*64),
            "bool image width":lambda r:r["frames"][0].update(width=True),"wrong image height":lambda r:r["frames"][0].update(height=901),
            "extra capture field":lambda r:r["frames"][0].update(untrusted=True),
            "stale uploaded revision":lambda r:r["frames"][0]["publication_witness"].update(uploaded_revision=1),
            "stale uploaded generation":lambda r:r["frames"][0]["publication_witness"].update(uploaded_world_generation=1),
            "bool native tick":lambda r:r["frames"][0]["publication_witness"].update(native_tick=True),
            "reused render serial":lambda r:r["frames"][1]["publication_witness"].update(render_serial=r["frames"][0]["publication_witness"]["render_serial"]),
            "negative native tick":lambda r:r["frames"][0]["publication_witness"].update(native_tick=-1),
            "extra witness field":lambda r:r["frames"][0]["publication_witness"].update(untrusted=0),
            "capture tick regressed":lambda r:r["frames"][1]["publication_witness"].update(native_tick=0),
            "reopen generation reused":lambda r:r["frames"][-1]["publication_witness"].update(world_generation=3,uploaded_world_generation=3,native_tick=99999)}
        for name,mutation in changes.items():reject(name,result,mutation,evaluate_captures)
    else:
        application=workspace/"wt-quiescence-replay-33617";observer=workspace/"evidence/hosted/quiescence-observer-source-87be"
        driver,qualification,fixed,reader,step,identities=focused.gates.helpers(repo,application,observer)
        probes={n:focused.gates.digest(repo,focused.gates.APPLICATION,n) for n in (driver.PROBE,driver.CONTRACT,driver.BASE_PROBE,driver.WORKER)}
        base=workspace/"evidence/hosted/quiescence-48596112930/16430997029/quiescence-focused"
        report=step.strict_json((base/"quiescence-campaign.json").read_text())
        evaluate=lambda r:focused.outer(r,identities,probes)
        evaluate(report);receipt["positive_controls"].append("actual separate-application focused outer")
        changes={"wrong task":lambda r:r.update(task="step"),"headless substitution":lambda r:r.update(graphical=False),
            "wrong run":lambda r:r.update(run_id="1"),"failed status":lambda r:r.update(status="failed"),
            "default selection credit":lambda r:r.update(default_selection=True),"new producer credit":lambda r:r.update(native_build_performed=True),
            "equal-work credit":lambda r:r.update(equal_physical_work_comparison_claimed=True),"unmodified B credit":lambda r:r.update(unmodified_B_pass=True),
            "observer source changed":lambda r:r["observer"].update(commit="0"*40),
            "observer helper replaced":lambda r:r["observer"]["files"].update({next(iter(r["observer"]["files"])):"0"*64}),
            "wrong evidence root":lambda r:r.update(evidence_root=r["evidence_root"]+"-other"),
            "wrong application":lambda r:r.update(project_path="D:\\other\\godot"),
            "larger execution budget":lambda r:r["execution_budget"].update(execution_seconds=9999),
            "unexpected extra population":lambda r:r["executions"].append({}),
            "bool host width":lambda r:r["host"].update(cpu_count=True)}
        for name,mutation in changes.items():reject(name,report,mutation,evaluate)
        evaluate_values=lambda r:focused.values(r,base,driver,fixed,repo,application)
        evaluate_values(report);receipt["positive_controls"].append("actual separate focused original terminal/scope/PNG")
        changes={"wrong selected native mode":lambda r:r["focused"]["selected_environment"].update(CYBERSAND_NATIVE_CADENCE_MODE="native_inner_poll"),
            "quiescence disabled":lambda r:r["focused"]["selected_environment"].update(CYBERSAND_NATIVE_STEP_QUIESCENCE="0"),
            "wrong compiled source label":lambda r:r["focused"]["selected_environment"].update(CYBERSAND_006B_COMPILED_SOURCE_REVISION=focused.gates.APPLICATION),
            "fixture watchdog extended":lambda r:r["focused_case"].update(timeout_seconds=1201),
            "failed process hidden":lambda r:r["focused"].update(failed=True),
            "fourth binary changed":lambda r:r["focused"]["binary_after"]["godot_engine"].update(sha256="0"*64),
            "actual process watchdog extended":lambda r:r["focused"]["process"].update(timeout_seconds=1201),
            "actual launch changed":lambda r:r["focused"]["process"]["command"].append("--headless"),
            "owner scope omitted":lambda r:r["focused"].update(owner_scope_trace={}),
            "terminal altered":lambda r:r["focused"]["original_mature_terminal"].update(checks=1)}
        for name,mutation in changes.items():reject(name,report,mutation,evaluate_values)
    receipt.update(positive_count=len(receipt["positive_controls"]),adverse_count=len(receipt["adverse_controls"]))
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(receipt,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":receipt["status"],"positive":receipt["positive_count"],"rejected":receipt["adverse_count"],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace",type=Path,required=True)
    parser.add_argument("--kind",choices=("primary","quiescence"),required=True)
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
