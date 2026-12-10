#!/usr/bin/env python3
"""Retained actual campaign positives and in-memory outer-custody adversaries."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

import qualification_production_custody as producer_reader
import qualification_production_replay as production
import qualification_step_production_replay as steps


def main(args):
    load,require,sha=producer_reader.load,producer_reader.require,producer_reader.sha
    producer=producer_reader.producers(args.repo,args.production_artifacts,
        load(args.metadata/"production-02ee-github-run.json"),load(args.metadata/"production-02ee-github-jobs.json"),
        load(args.metadata/"production-02ee-github-artifacts.json"))
    fixed,identities=production.helpers(args.application_root,args.repo)
    inputs=production.application_inputs(args.repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    positives,negatives=[],[]
    def rejects(name,call):
        try: call()
        except (ValueError,KeyError,TypeError,IndexError) as error:
            negatives.append({"name":name,"status":"REJECTED","reason":str(error)})
        else:raise AssertionError("Adverse outer custody admitted: "+name)
    for platform,aid in (("windows",16426791676),("linux",16424867862)):
        original=load(args.production_artifacts/str(aid)/"cadence-fixed-work/fixed-work-campaign.json")
        production.validate_outer(original,platform,False,inputs,producer,identities)
        positives.append({"name":platform+"_actual_32process_source_plan_custody","status":"PASS"})
        def mutate(name,change):
            altered=copy.deepcopy(original);change(altered)
            rejects(platform+"_"+name,lambda:production.validate_outer(altered,platform,False,inputs,producer,identities))
        mutate("old_application_commit",lambda d:d["source"].__setitem__("commit","0"*40))
        mutate("old_application_tree",lambda d:d["source"].__setitem__("tree","0"*40))
        mutate("source_population_loss",lambda d:d["source"]["inputs"].pop("godot/scripts/main.gd"))
        mutate("changed_main",lambda d:d["source"]["inputs"].__setitem__("godot/scripts/main.gd","0"*64))
        mutate("native_header_changed",lambda d:d["source"]["inputs"].__setitem__(
            "godot/native_extension/worker_owner_priority_scope.hpp","0"*64))
        mutate("engine_version",lambda d:d["engine"].__setitem__("version","4.7.2"))
        mutate("engine_runtime_digest",lambda d:d["engine"].__setitem__("runtime_sha256","0"*64))
        mutate("binary_native_digest",lambda d:d["binary_identity"]["native"].__setitem__("sha256","0"*64))
        mutate("binary_boolean_size",lambda d:d["binary_identity"]["native"].__setitem__("bytes",True))
        mutate("binary_relative_path",lambda d:d["binary_identity"]["native"].__setitem__("path","native.dll"))
        mutate("extra_binary",lambda d:d["binary_identity"].__setitem__("other",d["binary_identity"]["native"]))
        mutate("failed_campaign",lambda d:d.__setitem__("status","failed"))
        mutate("recorded_error",lambda d:d.__setitem__("errors",["actual failure"]))
        mutate("full_campaign_claim",lambda d:d.__setitem__("full_qualification",True))
        mutate("production_selection_claim",lambda d:d.__setitem__("production_selection",True))
        mutate("mature_claim",lambda d:d.__setitem__("original_mature_qualification",True))
        mutate("wrong_producer_run",lambda d:d.__setitem__("run_id","48559922878"))
        mutate("wrong_attempt",lambda d:d.__setitem__("run_attempt","2"))
        mutate("wrong_display_route",lambda d:d.__setitem__("graphical_requested",True))
        mutate("reduced_measured_work",lambda d:d["plan"].__setitem__("ticks",599))
        mutate("changed_warmup",lambda d:d["plan"].__setitem__("warmup",0))
        mutate("boolean_workers",lambda d:d["plan"].__setitem__("workers",[True,4]))
        mutate("missing_experiment",lambda d:d["plan"]["modes"].pop())
        mutate("unbalanced_order",lambda d:d["plan"].__setitem__("order",["A","B","A","B"]))
        mutate("changed_driver",lambda d:d.__setitem__("driver_sha256","0"*64))
        mutate("changed_policy_reader",lambda d:d.__setitem__("policy_reader_sha256","0"*64))
        mutate("boolean_host_cpus",lambda d:d["host"].__setitem__("cpu_count",True))
        mutate("missing_host",lambda d:d["host"].__setitem__("hostname",""))
        mutate("reduced_watchdog_budget",lambda d:d["execution_budget"].__setitem__("execution_seconds",600))
        mutate("missing_group",lambda d:d["groups"].pop())
        mutate("changed_project",lambda d:d["groups"][0].__setitem__("project_path",str(Path("/other/godot"))))
        mutate("changed_group_evidence",lambda d:d["groups"][1].__setitem__("evidence_root","different"))
        mutate("group_wrong_width",lambda d:d["groups"][0].__setitem__("workers",2))
        mutate("group_boolean_index",lambda d:d["groups"][0].__setitem__("group_index",True))
        mutate("group_failed",lambda d:d["groups"][0].__setitem__("status","failed"))
        mutate("group_changed_work",lambda d:d["groups"][0].__setitem__("ticks",599))
        if platform=="windows":
            mutate("old_native_build",lambda d:d["runtime"].__setitem__("runtime_build_commit","0"*40))
            mutate("old_genuine_inventory",lambda d:d["runtime"]["native_source_inputs"].pop(
                "godot/native_extension/worker_owner_priority_scope.hpp"))
            mutate("old_native_provenance",lambda d:d["runtime"]["runtime_provenance"].__setitem__("sha256","0"*64))
        else:
            mutate("old_native_build",lambda d:d["runtime"].__setitem__("source_sha","0"*40))
            mutate("old_native_manifest",lambda d:d["runtime"].__setitem__("manifest_sha256","0"*64))
            mutate("unretained_native_authority",lambda d:d["runtime"].__setitem__("authority","working-tree"))
    for aid,graphical in ((16425947632,False),(16425858355,True)):
        original=load(args.step_artifacts/str(aid)/"step-policy/step-policy-campaign.json")
        steps.outer(original,graphical,inputs,producer)
        positives.append({"name":("angle" if graphical else "headless")+"_actual_Step_outer_custody","status":"PASS"})
        def mutate(name,change):
            altered=copy.deepcopy(original);change(altered)
            rejects(("angle" if graphical else "headless")+"_Step_"+name,
                lambda:steps.outer(altered,graphical,inputs,producer))
        mutate("wrong_observer_commit",lambda d:d["observer"].__setitem__("commit","0"*40))
        mutate("wrong_observer_tree",lambda d:d["observer"].__setitem__("tree","0"*40))
        mutate("missing_observer_worker",lambda d:d["observer"]["files"].pop(steps.WORKER))
        mutate("mixed_display_route",lambda d:d.__setitem__("graphical",not graphical))
        mutate("false_original33_claim",lambda d:d.__setitem__("original_33_check_step_qualification",True))
        mutate("scope_trace_one_arm",lambda d:d.__setitem__("scope_trace_enabled_in_both_arms",False))
        mutate("boolean_worker_count",lambda d:d["plan"].__setitem__("workers",True))
        mutate("missing_steps",lambda d:d["plan"].__setitem__("steps_per_phase",63))
        mutate("missing_process",lambda d:d["executions"].pop())
        mutate("different_source_project",lambda d:d.__setitem__("project_path",d["observer"]["root"]+"\\godot"))
        mutate("different_artifact_path",lambda d:d.__setitem__("evidence_root",d["evidence_root"]+"\\other"))
        mutate("different_import_launcher",lambda d:d["import"]["command"].__setitem__(0,"other.exe"))
        mutate("changed_import_flags",lambda d:d["import"]["command"].append("--disable-render-loop"))
        mutate("unobserved_launch_flag",lambda d:d["executions"][0]["selected_environment"].__setitem__("CYBERSAND_SKIP_PHYSICS","1"))
        mutate("old_expected_DLL",lambda d:d["executions"][0]["selected_environment"].__setitem__("MEGAFLORA_EXPECTED_NATIVE_SHA256","0"*64))
        mutate("misassigned_owner_policy",lambda d:d["executions"][0]["selected_environment"].__setitem__("CYBERSAND_NATIVE_OWNER_POLICY","owner_plus_one"))
        mutate("missing_full_source",lambda d:d["source"]["inputs"].pop("godot/scripts/main.gd"))
    require(not args.output.exists(),"Refusing to overwrite outer custody controls")
    result={"schema":"cybersand.006b.02ee-outer-custody-controls.v1","status":"PASS",
        "control_sha256":sha(Path(__file__)),"readers":{Path(m.__file__).name:sha(Path(m.__file__))
            for m in (producer_reader,production,steps)},"positive_controls":positives,"negative_controls":negatives,
        "scope":"Four retained campaign positives; synthetic in-memory mutations of source/producer/plan/path/environment custody only. Original raw, failed Step statuses and application results unchanged."}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":"PASS","positives":len(positives),"rejected":len(negatives),"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","production-artifacts","step-artifacts","application-root","metadata","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
