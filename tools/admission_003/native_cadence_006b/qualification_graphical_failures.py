#!/usr/bin/env python3
"""Preserve and independently adjudicate the actual failed domain-OFF ABBA.

The two normal arms remain censored failures. This reader never supplies a
missing terminal, owner-finish edge, physical-work total or capture witness.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path, PureWindowsPath
import re
from PIL import Image

import qualification_graphical_originals as success

require,sha,load=success.require,success.sha,success.load
SOURCE,TREE,RUN=success.SOURCE,success.TREE,success.RUN
ARTIFACT=16430224440
CASE_NAME="test_megaflora_performance_app"


def metadata(run,jobs,artifacts):
    require(run["id"]==RUN and type(run["run_attempt"]) is int and run["run_attempt"]==1
        and run["head_sha"]==run["head_commit"]["id"]==SOURCE and run["head_commit"]["tree_id"]==TREE
        and run["repository"]["full_name"]=="techrote/cybersand" and run["head_branch"]==success.producer_reader.BRANCH
        and run["path"]==".github/workflows/admission-003-native-cadence-006b-candidate.yml"
        and run["status"]=="completed" and run["conclusion"]=="failure", "Original failed workflow/source changed")
    index={r["id"]:r for r in artifacts["artifacts"]}
    require(len(index)==len(artifacts["artifacts"]),"Duplicate actual artifact identity")
    row=index[ARTIFACT]
    require(row["name"]==f"006b-original-policy-explicit-domain-off-{SOURCE}-{RUN}-1" and row["expired"] is False
        and row["workflow_run"]["id"]==RUN and row["workflow_run"]["head_sha"]==SOURCE
        and row["workflow_run"]["head_branch"]==success.producer_reader.BRANCH,"Original failed-route artifact identity differs")
    selected=[j for j in jobs["jobs"] if j["name"]=="Original graphical policy ABBA (explicit-domain-off)"]
    require(len(selected)==1 and selected[0]["run_id"]==RUN and selected[0]["status"]=="completed"
        and selected[0]["conclusion"]=="failure","Original failed job was relabeled")
    expected={"Execute balanced original routes with unchanged 1200-second watchdogs":"failure",
        "Retain every original arm including natural failures and captures":"success","Complete job":"success"}
    steps={s["name"]:s for s in selected[0]["steps"]}
    require(all(steps[n]["status"]=="completed" and steps[n]["conclusion"]==v for n,v in expected.items()),
        "Original failure/upload/cleanup step result differs")
    return row,selected[0]


def outer(report,original,fixed,application,repo):
    require(report["schema"]=="cybersand.006b.original-policy-abba.v1"
        and report["status"]=="completed_with_original_failures" and report["errors"]==[]
        and report["route"]=="explicit-domain-off" and report["sequence"]==success.SEQUENCE
        and report["source"]==SOURCE and report["run_id"]==str(RUN) and report["run_attempt"]=="1"
        and report["diagnostically_traced_candidate_both_arms"] is True and report["unmodified_B_pass"] is False
        and report["equal_physical_work_claim"] is False and type(report["original_watchdog_seconds"]) is int
        and report["original_watchdog_seconds"]==1200 and len(report["executions"])==4,
        "Original failed campaign source/population/outcome changed")
    require(report["driver_sha256"]==sha(Path(original.__file__)) and type(report["same_host"]) is str and report["same_host"]
        and report["context_uniform_across_observed_scopes"] is True
        and report["profile_scope"]=="Fresh per-arm user profile; shader/OS cache coldness is not asserted",
        "Original driver/host/context differs")
    cases=fixed.runner.discover_cases();require(len(cases)==705,"Original case registry differs")
    case=original.foundation.select_cases(cases,"megaflora")[0]
    require(case.timeout==1200 and case.requires_display and report["case"]==fixed.runner.case_dict(case),
        "Original case/watchdog descriptor changed")
    fixtures=("godot/tests/test_megaflora_performance_app.gd","godot/tests/fixtures/megaflora_performance_rest_cut.json")
    require(set(report["fixture_sha256"])==set(fixtures),"Original fixture population differs")
    for name in fixtures:
        require((application/name).read_bytes()==success.producer_reader.science.git(repo,"show",original.BASELINE+":"+name)
            and report["fixture_sha256"][name]==sha(application/name),"Original B fixture changed")
    command=report["import"]["command"]
    require(len(command)==6 and command[1:3]==["--headless","--path"],"Original import command differs")
    project=PureWindowsPath(command[3]);checkout=project.parent
    require(project.is_absolute() and project.name=="godot" and command==[
        report["binary_identity"]["godot_launcher"]["path"],"--headless","--path",str(project),"--editor","--quit"],
        "Original import launcher/project changed")
    for name,relative in (("native",success.production.earlier.WINDOWS_NATIVE),("rapier",success.production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(report["binary_identity"][name]["path"])==checkout/relative,
            "Original runtime belongs to another project")
    require([r["failed"] for r in report["executions"]]==[True,False,False,True]
        and all(type(r["failed"]) is bool for r in report["executions"]),"Original censored/successful arm population changed")
    return case,str(project),checkout


def partial_normal_entry(raw,original,engine):
    rows=[original.strict_json(line[len(original.PREFIX):]) for line in raw.splitlines() if line.startswith(original.PREFIX)]
    require(len(rows)==1,"Censored original expected one actual entry and no finish")
    row=rows[0];policy=row["policy"];account=row["accounting"];integer=original.owner_reader.integer
    require(set(row)==original.TRACE_FIELDS and row["schema"]=="cybersand.006b.owner-policy-scope-trace.v1"
        and row["source_revision"]==SOURCE and row["event"]=="entered" and type(row["scope"]) is str
        and type(row["worker_instance_id"]) is int and -(1<<63)<=row["worker_instance_id"]<1<<63
        and row["worker_instance_id"]!=0,"Censored actual entry identity/schema differs")
    require(set(policy)==original.owner_reader.OUTER and policy["schema"]=="cybersand.owner-policy-scope.v1"
        and policy["requested"]==policy["requested_environment"]==policy["effective"]=="normal"
        and policy["phase"]=="running" and policy["binding_available"] is True
        and policy["instance_available"] is False and policy["native"]=={}
        and type(policy["loop_scope_serial"]) is int and policy["loop_scope_serial"]==1,
        "Censored normal arm falsely acquired elevation/finish authority")
    require(set(account)==original.ACCOUNT_FIELDS and account["schema"]=="cybersand.native-owner-thread-accounting.v3"
        and account["valid"] is True and account["method"]=="GetThreadTimes" and account["priority_valid"] is True
        and account["qpc_valid"] is True and account["effective_accounting_resolution_known"] is False
        and type(account["cycles_valid"]) is bool and type(account["dynamic_boost_disabled"]) is bool,
        "Censored actual entry accounting schema/types differ")
    require(all(integer(account[k],1) for k in ("thread_id","process_id","qpc_before","qpc_after","qpc_frequency","clock_godot_usec","observed_godot_usec"))
        and all(integer(account[k]) for k in ("cpu_nanoseconds","cycles","process_priority_class","priority_query_error","process_class_query_error","boost_query_error"))
        and type(account["relative_priority"]) is int and account["relative_priority"]==0
        and account["process_id"]==engine["pid"]
        and all(account[k]==0 for k in ("priority_query_error","process_class_query_error","boost_query_error"))
        and account["process_priority_class"] in (0x20,0x4000,0x8000)
        and account["qpc_before"]<=account["qpc_after"] and account["clock_godot_usec"]<=account["observed_godot_usec"],
        "Censored actual entry query/order/engine join differs")
    frequency=account["qpc_frequency"];stamp=account["clock_godot_usec"]
    require((stamp*frequency+999999)//1000000<((stamp+1)*frequency+999999)//1000000,
        "Censored entry Godot clock value has no representable QPC tick")
    return {"entry":row,"entry_policy_observed":"normal relative0","complete_scope":False,
        "finished_edge_available":False,"restoration_claim":False,"elevation_attempted":False,
        "paired_clock_interval_available":False,"post_termination_owner_state_available":False}


def censored_row(report,row,index,case,project,checkout,base,original,fixed):
    require(index in (0,3) and type(row["order"]) is int and row["order"]==index
        and row["owner_policy"]=="normal" and row["directory"]==f"{index+1:02d}-normal"
        and row["failed"] is True and row["errors"]==["ValueError: unfinished original owner scope"]
        and row["binary_before"]==row["binary_after"]==report["binary_identity"],
        "Original censored arm status/order/binary/error changed")
    require(not any(k in row for k in ("owner_scope_trace","original_mature_terminal","installed_world","readiness","variant_scope")),
        "Original censored arm fabricated successful derived fields")
    expected={"CYBERSAND_SOURCE_REVISION":SOURCE,"CYBERSAND_CI_WATCHDOG_SCALE":"1","MEGAFLORA_SOURCE_SHA":SOURCE,
        "MEGAFLORA_EXPECTED_NATIVE_SHA256":report["binary_identity"]["native"]["sha256"],
        "CYBERSAND_NATIVE_CADENCE_MODE":"published_poll","CYBERSAND_NATIVE_OWNER_POLICY":"normal",
        "CYBERSAND_NATIVE_OWNER_POLICY_TRACE":"1","CYBERSAND_PALETTE_MATERIAL_DOMAIN":"0",
        "CYBERSAND_PALETTE_STATIC_REGION_CACHE":"0","CYBERSAND_PALETTE_STATIC_REGION_TRACE":"0",
        "CYBERSAND_LAUNCH_QUIT_AFTER_READY":"0",
        "CYBERSAND_LAUNCH_READY_RECEIPT":str(checkout/"build/original-policy-abba"/row["directory"]/"installed-world.json")}
    require(row["selected_environment"]==expected,"Censored arm environment/fixture differs")
    process=row["process"]
    command=fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"],case,platform="win32")
    command[command.index("--path")+1]=project
    require(process["command"]==command and process["name"]==CASE_NAME and process["role"]=="case"
        and process["requires_display"] is True and process["timeout_seconds"]==1200.0
        and type(process["timeout_seconds"]) in (int,float) and type(process["seconds"]) in (int,float)
        and process["seconds"]>=1200 and process["status"]=="timeout" and process["timeout_kind"]=="case_deadline"
        and process["returncode"] is None and process["natural_completion"] is False
        and process["diagnostic_error"] is False and process["skip_messages"]==[]
        and all(process[k] is None for k in ("capture_error","launch_error","timeout_diagnostic_error")),
        "Original censored process/watchdog or natural outcome changed")
    require(process["execution_policy"]==report["import"]["execution_policy"]
        and process["execution_policy"]["scale"]==1.0
        and process["execution_policy"]["sha256"]=="9eaec2e6318073bff7cfbac209d2d959a751b85ffd63cb94c147e9be237516dc",
        "Original censored execution policy changed")
    require(process["log"]==CASE_NAME+".log" and process["diagnostics"]==CASE_NAME+"-diagnostics"
        and process["timeout_diagnostics"]==CASE_NAME+".timeout-diagnostics.txt", "Censored log/diagnostics path changed")
    directory=base/row["directory"];log=directory/process["log"];raw=log.read_text(encoding="utf-8",errors="strict")
    require(sha(log)==process["log_sha256"]==row["log_sha256"]
        and "Godot Engine v4.7.stable.official.5b4e0cb0f" in raw
        and not fixed.runner.case_diagnostic_error(CASE_NAME,raw,None)
        and not re.search(r"\bSKIP(?:PED)?\b",raw,re.I),"Censored actual raw/engine/diagnostic policy differs")
    timeouts=[line for line in raw.splitlines() if line.startswith("TIMEOUT ")]
    require(timeouts==[f"TIMEOUT (case_deadline) after {process['seconds']:.3f}s; case limit 1200.0s"],
        "Censored original watchdog marker differs")
    engine=process["engine_process"]
    require(engine["available"] is True and engine["errors"]==[] and engine["schema"]=="cybersand.workbench.engine-process.v1"
        and engine["executable"]==report["binary_identity"]["godot_engine"]["path"]
        and engine["launcher_executable"]==report["binary_identity"]["godot_launcher"]["path"]
        and engine["parent_pid"]==engine["launcher_pid"]==process["pid"]
        and all(type(engine[k]) is int and engine[k]>0 for k in ("pid","start_id","launcher_start_id"))
        and engine["launcher_start_id"]<=engine["start_id"],"Censored actual engine-child creation join differs")
    partial=partial_normal_entry(raw,original,engine)
    refusals={}
    for name,call in (("scope",lambda:original.scope_trace(raw,SOURCE,"normal",process)),
                      ("terminal",lambda:original.original.validate_mature_terminal(raw,process,SOURCE))):
        try:call()
        except ValueError as error:refusals[name]="ValueError: "+str(error)
        else:raise ValueError("Censored original validator unexpectedly admitted "+name)
    require(refusals=={"scope":row["errors"][0],"terminal":"ValueError: Original complete Mature terminal result missing or duplicated"},
        "Original censored validator refusal changed")
    require(not any(line.startswith(success.capture_reader.PREFIX) for line in raw.splitlines()),"Censored arm acquired a complete terminal")
    ready=original.strict_json((directory/"installed-world.json").read_text())
    readiness=original.original.validate_readiness_log(raw,ready,"off","mature")
    variant=original.original.validate_installed_world(ready,"off","mature")
    require(ready["source"]==SOURCE and ready["process_id"]==engine["pid"]
        and PureWindowsPath(ready["project_path"])==PureWindowsPath(project)
        and PureWindowsPath(ready["executable_path"])==PureWindowsPath(engine["executable"]),
        "Censored installed-world context belongs to another actual process")
    artifacts=directory/(CASE_NAME+"-artifacts")
    require(not list(artifacts.glob("*.json")) and {p.name for p in artifacts.iterdir()}=={"performance-settled.png","performance-cut.png"},
        "Censored partial capture/result population changed")
    images=[]
    for path in sorted(artifacts.iterdir()):
        with Image.open(path) as image:
            require(image.format=="PNG" and image.size==(1600,900),"Censored partial PNG format/dimensions differ")
            mode=image.mode;image.verify()
        images.append({"file":path.name,"bytes":path.stat().st_size,"sha256":sha(path),"width":1600,"height":900,"encoded_mode":mode,
            "complete_terminal_publication_witness_available":False})
    diagnostics={p.relative_to(directory).as_posix():{"sha256":sha(p),"bytes":p.stat().st_size}
        for p in sorted((directory/process["diagnostics"]).rglob("*")) if p.is_file()}
    snapshot=directory/process["timeout_diagnostics"]
    require(snapshot.read_text().startswith(f"PID: {process['pid']}\nElapsed before snapshot: {process['seconds']:.3f}s\n"),
        "Original timeout snapshot pid/observed clock differs")
    diagnostics[snapshot.name]={"sha256":sha(snapshot),"bytes":snapshot.stat().st_size}
    progress=[original.strict_json(line.split(" ",1)[1]) for line in raw.splitlines() if line.startswith("MEGAFLORA_PERFORMANCE_PROGRESS ")]
    ticks=re.findall(r"^ART_UNDO_CHECK literal native rest tick: ([0-9]+) true$",raw,re.M)
    return {"order":index,"policy":"normal","directory":row["directory"],"status":"ORIGINAL_CENSORED_TIMEOUT",
        "reported_deadline_observation_seconds":process["seconds"],"original_watchdog_seconds":1200,
        "natural_completion":False,"complete_terminal_available":False,"original_failure_preserved":True,
        "engine_process":engine,"raw_log_sha256":sha(log),"original_validator_refusals":refusals,
        "partial_owner_entry":partial,"installed_world":ready,"readiness":readiness,"variant_scope":variant,
        "retained_partial_pngs":images,"retained_diagnostics":diagnostics,"diagnostic_seconds":process["diagnostic_seconds"],
        "last_retained_progress":progress[-1] if progress else None,"last_logged_literal_native_tick":int(ticks[-1]) if ticks else None,
        "last_progress_is_exact_deadline_state":False,"native_work_during_diagnostic_tail_possible":True,
        "actual_final_physical_work_total_available":False,"owner_cpu_interval_available":False,
        "observed_process_tree_cpu_seconds":process.get("process_tree_resources",{}).get("observed_cpu_seconds"),
        "cpu_scope":"Original sampled process-tree counter lower bound; no aligned terminal or per-phase CPU value",
        "supervisor_cleanup_scope":"Frozen supervisor enters taskkill/job cleanup; no finished owner edge or independent post-termination state is manufactured"}


def main(args):
    require(not args.output.exists(),"Refusing to overwrite retained failure adjudication")
    workspace=args.workspace.resolve();repo=workspace/"cybersand";meta=workspace/"evidence/qualification"
    root=workspace/"evidence/hosted/graphical-48586115226";application=workspace/"evidence/hosted/graphical-source-02ee"
    pr,pj,pa=[load(meta/("production-02ee-github-"+n+".json")) for n in ("run","jobs","artifacts")]
    producer=success.producer_reader.producers(repo,workspace/"evidence/hosted/production-48586115226",pr,pj,pa)
    names=["graphical-02ee-domain-final-github-"+n+".json" for n in ("run","jobs","artifacts")]
    run,jobs,artifacts=[load(meta/n) for n in names]
    artifact_row,job=metadata(run,jobs,artifacts);archive=success.producer_reader.artifact(root,artifact_row)
    fixed,original,identities=success.frozen_helpers(repo,application)
    source_inputs=success.production.application_inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    base=root/str(ARTIFACT)/"original-policy-abba";path=base/"original-policy-abba.json"
    report=original.strict_json(path.read_text(encoding="utf-8"))
    source_join=success.production.source_runtime({"source":report["source_identity"],"engine":report["engine"],
        "runtime":report["runtime"],"binary_identity":report["binary_identity"]},"windows",source_inputs,producer)
    case,project,checkout=outer(report,original,fixed,application,repo)
    require(sha(root/str(ARTIFACT)/"windows-candidate/candidate-provenance.json")==producer["windows_manifest_sha256"],
        "Installed genuine candidate provenance changed")
    install=load(root/str(ARTIFACT)/"completion-002-acquisition/install.json")
    require(install["status"]=="passed" and install["source_commit"]==SOURCE and install["run_id"]==str(RUN)
        and type(install["attempt"]) is int and install["attempt"]==1
        and install["manifest_sha256"]==producer["artifact_custody"]["windows_rapier"]["verified_members"]["manifest.json"]["sha256"]
        and install["selected"]==[success.production.earlier.WINDOWS_RAPIER]
        and install["installed"]==[{"path":success.production.earlier.WINDOWS_RAPIER,"sha256":producer["windows_rapier_sha256"],"bytes":9985536}],
        "Original domain-OFF Rapier acquisition differs")
    imported=success.production.earlier.inspect_process(fixed,report["import"],base/"00-import","import",1200,"windows",report["binary_identity"])
    imported["process_tree_cpu_scope"]="Whole supervised original import operation"
    rows=[]
    for i,row in enumerate(report["executions"]):
        if i in (0,3):rows.append(censored_row(report,row,i,case,project,checkout,base,original,fixed))
        else:
            value=success.row_values(report,row,i,case,project,checkout,base,original,fixed)
            value["status"]="ORIGINAL_NATURAL_COMPLETION";rows.append(value)
    lifetimes=[(r["engine_process"]["pid"],r["engine_process"]["start_id"]) for r in rows]
    require(len(set(lifetimes))==4 and all(lifetimes[i][1]<lifetimes[i+1][1] for i in range(3)),
        "Actual mixed-outcome ABBA engine lifetimes repeated or reordered")
    accounts=[r["partial_owner_entry"]["entry"]["accounting"] if r["status"]=="ORIGINAL_CENSORED_TIMEOUT"
        else r["owner_scope_trace"]["scopes"][0]["entry_accounting"] for r in rows]
    require(len({(a["process_priority_class"],a["dynamic_boost_disabled"]) for a in accounts})==1,
        "Actual normal/elevated process class or queried boost setting changed")
    result={"schema":"cybersand.006b.independent-original-domain-failure-adjudication.v1",
        "status":"TWO_NATURAL_CANDIDATE_COMPLETIONS_TWO_CENSORED_REFERENCE_FAILURES",
        "source":SOURCE,"tree":TREE,"run":RUN,"artifact":archive,"job":job,"source_runtime_join":source_join,
        "original_campaign_status":report["status"],"original_campaign_sha256":sha(path),"original_workflow_conclusion":run["conclusion"],
        "producer":producer,"binary_identity":report["binary_identity"],"original_import":imported,"executions":rows,
        "actual_processes":4,"natural_candidate_completions":2,"censored_reference_failures":2,
        "original_failed_workflow_or_campaign_relabeled":False,"original_records_modified":False,"new_application_processes_run":False,
        "original_watchdog_seconds":1200,"physical_work_equality_claim":False,"whole_fixture_speedup_ratio":None,
        "timed_out_reference_completion_seconds":None,"default_selection":False,"unmodified_B_pass":False,
        "reader_sha256":sha(Path(__file__)),"successful_original_reader_sha256":sha(Path(success.__file__)),
        "capture_reader_sha256":sha(Path(success.capture_reader.__file__)),"producer_reader_sha256":sha(Path(success.producer_reader.__file__)),
        "all_imported_frozen_helpers":success.imported(repo,application),
        "primary_metadata_sha256":{n:sha(meta/n) for n in names},"process_creation_identities":lifetimes,
        "limits":["Original job and workflow remain failed because both reference arms timed out",
            "Only two actual successful candidate observations on one hosted machine",
            "Reference physical totals and natural completion durations are censored; no whole-fixture ratio",
            "Normal timed-out owners have no finished scope; no restoration or normal-retirement claim is manufactured",
            "The application can continue producing work during timeout diagnostics; last log/progress is not exact deadline state",
            "Partial reference PNGs have ZIP custody but lack the missing complete terminal publication witnesses",
            "Independent numerical scientific goldens and seven unresolved new worker-participation inequalities are unchanged"]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"candidate_seconds":[r["seconds"] for r in rows if r["status"]=="ORIGINAL_NATURAL_COMPLETION"],
        "reference_deadline_observations":[r["reported_deadline_observation_seconds"] for r in rows if r["status"]=="ORIGINAL_CENSORED_TIMEOUT"],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
