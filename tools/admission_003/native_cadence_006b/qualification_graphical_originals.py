#!/usr/bin/env python3
"""Independent genuine-source custody for successful original policy ABBA routes.

The original adaptive physical work remains explicit. Four natural completions
do not establish equal-work speedup, an unmodified B pass, or a default policy.
"""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import sys

import qualification_production_replay as production
import qualification_graphical_captures as capture_reader

producer_reader=production.producer_reader
require,sha,load=production.require,production.sha,production.load
SOURCE,TREE,RUN=production.SOURCE,production.TREE,production.RUN
TOOLS=production.TOOLS
SEQUENCE=["normal","owner_plus_one","owner_plus_one","normal"]


def metadata(run,jobs,artifacts,route,aid):
    require(run["id"]==RUN and run["run_attempt"]==1 and type(run["run_attempt"]) is int
        and run["head_sha"]==run["head_commit"]["id"]==SOURCE and run["head_commit"]["tree_id"]==TREE
        and run["head_branch"]==producer_reader.BRANCH and run["repository"]["full_name"]=="techrote/cybersand"
        and run["path"]==".github/workflows/admission-003-native-cadence-006b-candidate.yml",
        "Original graphical workflow/source identity differs")
    index={r["id"]:r for r in artifacts["artifacts"]}
    require(len(index)==len(artifacts["artifacts"]),"Duplicate actual artifact identity")
    row=index[aid]
    require(row["name"]==f"006b-original-policy-{route}-{SOURCE}-{RUN}-1" and row["expired"] is False
        and row["workflow_run"]["id"]==RUN and row["workflow_run"]["head_sha"]==SOURCE
        and row["workflow_run"]["head_branch"]==producer_reader.BRANCH,"Original artifact/source/route differs")
    selected=[j for j in jobs["jobs"] if j["name"]==f"Original graphical policy ABBA ({route})"]
    require(len(selected)==1 and selected[0]["run_id"]==RUN,"Original graphical job identity differs")
    job=selected[0]
    names={"Execute balanced original routes with unchanged 1200-second watchdogs",
        "Retain every original arm including natural failures and captures","Complete job"}
    steps=[s for s in job["steps"] if s["name"] in names]
    require(len(steps)==3 and {s["name"] for s in steps}==names
        and all(s["status"]=="completed" and s["conclusion"]=="success" for s in steps),
        "Original graphical execution/upload/cleanup has not completed successfully")
    return row,job


def frozen_helpers(repo,application):
    fixed,identities=production.helpers(application,repo)
    path=application/TOOLS/"scheduler_run_original_policy_abba.py"
    spec=importlib.util.spec_from_file_location("_006b_independent_original_graphical",path)
    original=importlib.util.module_from_spec(spec);spec.loader.exec_module(original)
    require(original.ROOT==application and original.original.ROOT==application and original.runner.ROOT==application,
        "Original graphical helper escaped frozen source root")
    return fixed,original,identities


def imported(repo,application):
    result={}
    for module in list(sys.modules.values()):
        value=getattr(module,"__file__",None)
        if not value:continue
        path=Path(value).resolve()
        if path.suffix!=".py" or not path.is_relative_to(application):continue
        relative=path.relative_to(application).as_posix()
        require(path.read_bytes()==producer_reader.science.git(repo,"show",SOURCE+":"+relative),
            "Frozen original imported helper changed: "+relative)
        result[relative]=sha(path)
    return result


def outer(report,route,original,fixed,application,repo):
    require(report["schema"]=="cybersand.006b.original-policy-abba.v1" and report["status"]=="passed"
        and report["errors"]==[] and report["route"]==route and report["sequence"]==SEQUENCE
        and report["source"]==SOURCE and report["run_id"]==str(RUN) and report["run_attempt"]=="1"
        and report["diagnostically_traced_candidate_both_arms"] is True and report["unmodified_B_pass"] is False
        and report["equal_physical_work_claim"] is False and type(report["original_watchdog_seconds"]) is int
        and report["original_watchdog_seconds"]==1200 and len(report["executions"])==4,
        "Original graphical outcome/population/source/scope differs")
    require(report["driver_sha256"]==sha(Path(original.__file__)) and type(report["same_host"]) is str and report["same_host"]
        and report["context_uniform_across_observed_scopes"] is True
        and report["profile_scope"]=="Fresh per-arm user profile; shader/OS cache coldness is not asserted",
        "Original driver/host/context scope differs")
    cases=fixed.runner.discover_cases()
    require(len(cases)==705,"Original case registry population differs")
    case=original.foundation.select_cases(cases,"megaflora")[0]
    require(case.timeout==1200 and case.requires_display and report["case"]==fixed.runner.case_dict(case),
        "Original case/fixture/watchdog descriptor changed")
    fixtures=("godot/tests/test_megaflora_performance_app.gd","godot/tests/fixtures/megaflora_performance_rest_cut.json")
    require(set(report["fixture_sha256"])==set(fixtures),"Original fixture population differs")
    for name in fixtures:
        require((application/name).read_bytes()==producer_reader.science.git(repo,"show",original.BASELINE+":"+name)
            and report["fixture_sha256"][name]==sha(application/name),"Original B fixture bytes changed")
    command=report["import"]["command"]
    require(len(command)==6 and command[1:3]==["--headless","--path"],"Original import command malformed")
    project=PureWindowsPath(command[3]);checkout=project.parent
    require(project.is_absolute() and project.name=="godot"
        and command==[report["binary_identity"]["godot_launcher"]["path"],"--headless","--path",str(project),"--editor","--quit"],
        "Original import launcher/project differs")
    for name,relative in (("native",production.earlier.WINDOWS_NATIVE),("rapier",production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(report["binary_identity"][name]["path"])==checkout/relative,
            "Original runtime belongs to another project")
    return case,str(project),checkout


def row_values(report,row,index,case,project,checkout,base,original,fixed):
    policy=SEQUENCE[index]
    require(type(row["order"]) is int and row["order"]==index and row["owner_policy"]==policy
        and row["directory"]==f"{index+1:02d}-{policy}" and row["failed"] is False and row["errors"]==[]
        and row["binary_before"]==row["binary_after"]==report["binary_identity"],
        "Original graphical arm failed/reordered or binaries changed")
    expected={"CYBERSAND_SOURCE_REVISION":SOURCE,"CYBERSAND_CI_WATCHDOG_SCALE":"1",
        "MEGAFLORA_SOURCE_SHA":SOURCE,"MEGAFLORA_EXPECTED_NATIVE_SHA256":report["binary_identity"]["native"]["sha256"],
        "CYBERSAND_NATIVE_CADENCE_MODE":"published_poll","CYBERSAND_NATIVE_OWNER_POLICY":policy,
        "CYBERSAND_NATIVE_OWNER_POLICY_TRACE":"1"}
    if report["route"]=="explicit-domain-off":
        expected.update(original.original.material_domain_environment("off"))
        expected.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0",CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
            CYBERSAND_LAUNCH_READY_RECEIPT=str(checkout/"build/original-policy-abba"/row["directory"]/"installed-world.json"),
            CYBERSAND_LAUNCH_QUIT_AFTER_READY="0")
    require(row["selected_environment"]==expected,"Original arm fixture/policy environment differs")
    command=fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"],case,platform="win32")
    command[command.index("--path")+1]=project
    require(row["process"]["command"]==command and PureWindowsPath(row["process"]["log"]).name==row["process"]["log"],
        "Original arm command/log path differs")
    directory=base/row["directory"];log=directory/row["process"]["log"]
    require(sha(log)==row["log_sha256"],"Original graphical raw log digest differs")
    process=production.earlier.inspect_process(fixed,row["process"],directory,case.name,1200,"windows",report["binary_identity"])
    process["process_tree_cpu_scope"]="Whole supervised original case including startup, adaptive physical work, rendering, captures and shutdown; no per-phase CPU attribution"
    raw=log.read_text(encoding="utf-8",errors="strict")
    scope=original.scope_trace(raw,SOURCE,policy,row["process"])
    terminal=original.original.validate_mature_terminal(raw,row["process"],SOURCE)
    require(scope==row["owner_scope_trace"] and terminal==row["original_mature_terminal"],
        "Original full terminal/owner-scope readback differs")
    captures=capture_reader.read(raw,directory/"test_megaflora_performance_app-artifacts",report["source_identity"]["inputs"],
        SOURCE,report["binary_identity"]["native"]["sha256"],original.strict_json)
    result={"order":index,"policy":policy,"directory":row["directory"],"seconds":row["process"]["seconds"],
        "margin_below_original_watchdog_seconds":1200-row["process"]["seconds"],"process":process,
        "engine_process":row["process"]["engine_process"],"original_terminal":terminal,"owner_scope_trace":scope,
        "captures_and_work":captures,"selected_environment":row["selected_environment"],"raw_log_sha256":sha(log)}
    if report["route"]=="explicit-domain-off":
        ready=original.strict_json((directory/"installed-world.json").read_text(encoding="utf-8"))
        readiness=original.original.validate_readiness_log(raw,ready,"off","mature")
        variant=original.original.validate_installed_world(ready,"off","mature")
        require(ready==row["installed_world"] and readiness==row["readiness"] and variant==row["variant_scope"],
            "Original explicit-domain installation/readiness differs")
        result.update(installed_world=ready,readiness=readiness,variant_scope=variant)
    return result


def main(args):
    require(not args.output.exists(),"Refusing to overwrite original independent graphical evidence")
    workspace=args.workspace.resolve();repo=workspace/"cybersand";meta=workspace/"evidence/qualification"
    application=workspace/"evidence/hosted/graphical-source-02ee";root=workspace/"evidence/hosted/graphical-48586115226"
    pr,pj,pa=[load(meta/("production-02ee-github-"+n+".json")) for n in ("run","jobs","artifacts")]
    producer=producer_reader.producers(repo,workspace/"evidence/hosted/production-48586115226",pr,pj,pa)
    names=[args.metadata_stem+"-github-"+n+".json" for n in ("run","jobs","artifacts")]
    run,jobs,artifacts=[load(meta/n) for n in names]
    artifact_row,job=metadata(run,jobs,artifacts,args.route,args.artifact_id)
    archive=producer_reader.artifact(root,artifact_row)
    fixed,original,identities=frozen_helpers(repo,application)
    source_inputs=production.application_inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    base=root/str(args.artifact_id)/"original-policy-abba";path=base/"original-policy-abba.json"
    report=original.strict_json(path.read_text(encoding="utf-8"))
    source_join=production.source_runtime({"source":report["source_identity"],"engine":report["engine"],
        "runtime":report["runtime"],"binary_identity":report["binary_identity"]},"windows",source_inputs,producer)
    case,project,checkout=outer(report,args.route,original,fixed,application,repo)
    require(sha(root/str(args.artifact_id)/"windows-candidate/candidate-provenance.json")==producer["windows_manifest_sha256"],
        "Installed genuine candidate provenance changed")
    install=load(root/str(args.artifact_id)/"completion-002-acquisition/install.json")
    require(install["status"]=="passed" and install["source_commit"]==SOURCE and install["run_id"]==str(RUN)
        and type(install["attempt"]) is int and install["attempt"]==1
        and install["manifest_sha256"]==producer["artifact_custody"]["windows_rapier"]["verified_members"]["manifest.json"]["sha256"]
        and install["selected"]==[production.earlier.WINDOWS_RAPIER]
        and install["installed"]==[{"path":production.earlier.WINDOWS_RAPIER,"sha256":producer["windows_rapier_sha256"],"bytes":9985536}],
        "Original graphical Rapier acquisition differs")
    import_process=production.earlier.inspect_process(fixed,report["import"],base/"00-import","import",1200,"windows",report["binary_identity"])
    import_process["process_tree_cpu_scope"]="Whole supervised original import operation"
    rows=[row_values(report,row,i,case,project,checkout,base,original,fixed) for i,row in enumerate(report["executions"])]
    lifetimes=[(r["engine_process"]["pid"],r["engine_process"]["start_id"]) for r in rows]
    require(len(set(lifetimes))==4 and all(lifetimes[i][1]<lifetimes[i+1][1] for i in range(3)),
        "Original ABBA did not use distinct ordered actual engine lifetimes")
    contexts={(s["entry_accounting"]["process_priority_class"],s["entry_accounting"]["dynamic_boost_disabled"])
        for r in rows for s in r["owner_scope_trace"]["scopes"]}
    require(len(contexts)==1,"Original ABBA process class/boost-query context differed")
    a=[r["seconds"] for r in rows if r["policy"]=="normal"]
    b=[r["seconds"] for r in rows if r["policy"]=="owner_plus_one"]
    result={"schema":"cybersand.006b.independent-original-graphical-custody.v1","status":"FOUR_ORIGINAL_NATURAL_COMPLETIONS",
        "source":SOURCE,"tree":TREE,"run":RUN,"route":args.route,"artifact":archive,"job_observation":job,
        "overall_workflow_status":run["status"],"overall_workflow_conclusion":run["conclusion"],"producer":producer,
        "outer_source_runtime_join":source_join,"original_campaign_sha256":sha(path),"binary_identity":report["binary_identity"],
        "frozen_helpers":imported(repo,application),"original_import":import_process,"executions":rows,
        "primary_metadata_sha256":{name:sha(meta/name) for name in names},"process_creation_identities":lifetimes,
        "same_host_authority":"Four sequential executions in one authenticated GitHub job; original driver has no hostname field",
        "observed_elapsed_seconds":{"normal":a,"owner_plus_one":b,
            "normal_mean":sum(a)/2,"owner_plus_one_mean":sum(b)/2,
            "descriptive_mean_reduction_percent":100*(1-(sum(b)/sum(a)))},
        "actual_processes":4,"original_watchdog_seconds":1200,"original_registry_population":705,
        "original_records_modified":False,"new_application_processes_run":False,"equal_physical_work_claim":False,
        "default_selection":False,"unmodified_B_pass":False,"cross_host_generalization":False,
        "reader_sha256":sha(Path(__file__)),"capture_reader_sha256":sha(Path(capture_reader.__file__)),
        "producer_reader_sha256":sha(Path(producer_reader.__file__)),"source_reader_sha256":sha(Path(production.__file__)),
        "limits":["Two actual observations per policy, one hosted machine and balanced order",
            "Original fixture performs adaptive damage Steps; elapsed reduction is not equal-work speedup",
            "Both arms use the genuine new native binary and identical diagnostic scope receipts, not unmodified B",
            "Fresh user profiles do not establish cold shader or operating-system caches",
            "Owner entry/finish scope authenticates lifecycle and restoration; no per-native-tick ETW attribution",
            "Captured PNGs authenticate bytes/publication, not independent human visual acceptance"]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"route":args.route,"durations":result["observed_elapsed_seconds"],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace",type=Path,required=True)
    parser.add_argument("--artifact-id",type=int,required=True)
    parser.add_argument("--route",choices=("focused-megaflora","explicit-domain-off"),required=True)
    parser.add_argument("--metadata-stem",default="graphical-02ee")
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
