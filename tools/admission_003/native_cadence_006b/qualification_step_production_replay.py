#!/usr/bin/env python3
"""Independent outer custody of the frozen 02ee/60796 paused-Step observations.

The original observer failed on a Boolean-status predicate. Only the already
reviewed, source-bound one-predicate addendum is replayed. Original failed
reports, raw observations and process receipts are never rewritten.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import sys

import qualification_production_custody as producer_reader
import qualification_production_replay as production

SOURCE,TREE=producer_reader.SOURCE,producer_reader.TREE
RUN=48589240923
OBSERVER="60796d925e60df6277e57a572af7ef815262a221"
OBSERVER_TREE="b0458833a8af91d449325b954b01da51f4069612"
ADDENDUM="59070c987"
TOOLS=production.TOOLS
PROBE="godot/tests/probe_native_cadence_step_boundaries.gd"
WORKER="godot/tests/support/native_cadence_step_worker.gd"
OBSERVER_FILES={PROBE,WORKER,*[TOOLS+n for n in (
    "scheduler_read_step_boundaries.py","timing_step_policy_abba.py",
    "timing_application_wpr.py","timing_wpr.py","read_timing_specimen.py")]}
PLAN={"order":["reference","candidate","candidate","reference"],
    "steps_per_phase":64,"phases":["wall","falling_water"],"workers":1,
    "render_hz":60,"per_process_watchdog_seconds":240}
require,sha,load=producer_reader.require,producer_reader.sha,producer_reader.load
canonical=production.earlier.canonical_sha


def metadata(run,artifacts):
    require(run["id"]==RUN and type(run["run_attempt"]) is int and run["run_attempt"]==1
        and run["head_sha"]==run["head_commit"]["id"]==OBSERVER
        and run["head_commit"]["tree_id"]==OBSERVER_TREE
        and run["head_branch"]==producer_reader.BRANCH
        and run["repository"]["full_name"]=="techrote/cybersand"
        and run["path"]==".github/workflows/admission-003-native-cadence-006b-step-observation.yml"
        and run["status"]=="completed" and run["conclusion"]=="failure",
        "Original failed Step workflow/source identity differs")
    index={r["id"]:r for r in artifacts["artifacts"]}
    require(len(index)==len(artifacts["artifacts"])==3,"Original Step artifact population differs")
    for aid,role in ((16425947632,"headless"),(16425858355,"angle"),(16426183379,"producer-selection")):
        row=index[aid]
        expected_name=(f"006b-step-producer-selection-{RUN}" if role=="producer-selection"
                       else f"006b-step-policy-{role}-{OBSERVER}-{RUN}")
        require(row["workflow_run"]["id"]==RUN and row["workflow_run"]["head_sha"]==OBSERVER
            and row["workflow_run"]["head_branch"]==producer_reader.BRANCH and row["expired"] is False
            and row["name"]==expected_name,
            "Original Step artifact source/role differs")
    return index


def selection(document,producer_index,jobs):
    expected={"native_id":producer_reader.ARTIFACTS["windows_native"],
              "rapier_id":producer_reader.ARTIFACTS["windows_rapier"]}
    require(document["schema"]=="cybersand.006b.step-producer-selection.v1"
        and document["status"]=="selected" and document["errors"]==[]
        and document["repository"]=="techrote/cybersand"
        and type(document["run_id"]) is int and document["run_id"]==producer_reader.RUN
        and type(document["run_attempt"]) is int and document["run_attempt"]==1
        and document["application_source"]==SOURCE and set(document["artifacts"])==set(expected),
        "Frozen Step producer selection differs")
    for name,aid in expected.items():
        require(document["artifacts"][name]=={k:producer_index[aid][k]
            for k in ("digest","expired","id","name","size_in_bytes")},
            "Step selected artifact differs from authenticated genuine producer")
    job=next(j for j in jobs["jobs"] if j["name"]=="Pinned exact-source Windows candidate")
    require(document["producer_job"]=={k:job[k] for k in ("conclusion","id","name","status")},
        "Step selected producer job differs")


def outer(document,graphical,inputs,producer):
    require(document["schema"]=="cybersand.006b.paused-step-policy-abba.v1"
        and document["run_id"]==str(RUN) and document["run_attempt"]=="1"
        and document["graphical"] is graphical
        and document["production_selection"] is False and document["original_mature_qualification"] is False
        and document["original_33_check_step_qualification"] is False
        and document["scope_trace_enabled_in_both_arms"] is True
        and canonical(document["plan"])==canonical(PLAN),"Frozen Step plan, route or scope differs")
    require(type(document["executions"]) is list and len(document["executions"])==4,
        "Original Step process population differs")
    observer=document["observer"]
    require(observer["commit"]==OBSERVER and observer["tree"]==OBSERVER_TREE
        and set(observer["files"])==OBSERVER_FILES
        and observer["scope"]=="Separate observer checkout; application and genuine producer remain frozen",
        "Frozen separate observer identity/population differs")
    host=document["host"]
    require(set(host)=={"cpu_count","hostname","platform"}
        and type(host["cpu_count"]) is int and host["cpu_count"]==4
        and all(type(host[k]) is str and host[k] for k in ("hostname","platform")),"Actual Step host differs")
    custody=production.source_runtime(document,"windows",inputs,producer)
    root=PureWindowsPath(observer["root"])
    project=PureWindowsPath(document["project_path"])
    evidence=PureWindowsPath(document["evidence_root"])
    require(root.is_absolute() and project==root/"application/godot" and evidence==root/"build/step-policy",
        "Actual clean application and external observer paths differ")
    for name,path in (("native",production.earlier.WINDOWS_NATIVE),("rapier",production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(document["binary_identity"][name]["path"])==project.parent/path,
            "Actual Step addon is outside the frozen launched project")
    require(document["import"]["command"]==[document["binary_identity"]["godot_launcher"]["path"],
        "--headless","--path",document["project_path"],"--editor","--quit"],"Original Step import command changed")
    for index,row in enumerate(document["executions"]):
        assigned=PLAN["order"][index]
        mode,owner=(("published_poll","normal") if assigned=="reference"
                    else ("interruptible_remaining_deadline","owner_plus_one"))
        require(row["selected_environment"]=={
            "CYBERSAND_006B_OBSERVER_SOURCE":OBSERVER,"CYBERSAND_CI_WATCHDOG_SCALE":"1",
            "CYBERSAND_NATIVE_CADENCE_MODE":mode,"CYBERSAND_NATIVE_OWNER_POLICY":owner,
            "CYBERSAND_NATIVE_OWNER_POLICY_TRACE":"1","CYBERSAND_SOURCE_REVISION":SOURCE,
            "MEGAFLORA_EXPECTED_NATIVE_SHA256":producer["windows_native_sha256"],"MEGAFLORA_SOURCE_SHA":SOURCE},
            "Actual complete Step launch environment differs")
    return custody


def addendum_module(directory,repo):
    directory=directory.resolve()/TOOLS
    sys.path.insert(0,str(directory))
    path=directory/"timing_step_refusal_addendum.py"
    spec=importlib.util.spec_from_file_location("_006b_independent_step_addendum",path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    identities={}
    for name in ("timing_step_refusal_addendum.py","timing_step_policy_abba.py",
                 "timing_application_wpr.py","timing_wpr.py","read_timing_specimen.py"):
        relative=TOOLS+name
        expected=hashlib.sha256(producer_reader.science.git(repo,"show",ADDENDUM+":"+relative)).hexdigest()
        require(sha(directory/name)==expected,"Independent addendum source changed: "+name)
        identities[relative]=expected
    for selected in (module,module.corrected,module.corrected.application):
        require(Path(selected.__file__).resolve().parent==directory,"Independent addendum import escaped reviewed source")
    return module,identities


def main(args):
    require(not args.output.exists(),"Refusing to overwrite an independent Step custody receipt")
    repo,root,application,observer=[p.resolve() for p in (args.repo,args.artifacts,args.application_root,args.observer_root)]
    producer_run=load(args.metadata/"production-02ee-github-run.json")
    producer_jobs=load(args.metadata/"production-02ee-github-jobs.json")
    producer_artifacts=load(args.metadata/"production-02ee-github-artifacts.json")
    producer=producer_reader.producers(repo,args.producer_artifacts.resolve(),producer_run,producer_jobs,producer_artifacts)
    producer_index,_=producer_reader.metadata(producer_run,producer_jobs,producer_artifacts)
    run=load(args.metadata/"step-02ee-github-run.json")
    artifact_metadata=load(args.metadata/"step-02ee-github-artifacts.json")
    index=metadata(run,artifact_metadata)
    selection_custody=producer_reader.artifact(root,index[16426183379])
    selected=load(root/"16426183379/step-producer-selection.json")
    selection(selected,producer_index,producer_jobs)
    addendum,addendum_identity=addendum_module(args.addendum_root,repo)
    result={"schema":"cybersand.006b.independent-step-production-custody.v1",
        "status":"PASSED_INDEPENDENT_CUSTODY_AND_NARROW_REPLAY","source":SOURCE,"tree":TREE,
        "observer":OBSERVER,"observer_tree":OBSERVER_TREE,"run":RUN,
        "original_workflow_conclusion":"failure","original_campaign_statuses_preserved":True,
        "reader_sha256":sha(Path(__file__)),"source_reader_sha256":sha(Path(production.__file__)),
        "producer_reader_sha256":sha(Path(producer_reader.__file__)),"producer":producer,
        "producer_selection":selection_custody,"reviewed_addendum_source":addendum_identity,
        "primary_metadata_sha256":{n:sha(args.metadata/n) for n in (
            "step-02ee-github-run.json","step-02ee-github-artifacts.json")},"campaigns":[],
        "actual_processes_rerun":False,"original_bytes_rewritten":False,"production_selection":False,
        "original_mature_qualification":False,"original_33_check_step_qualification":False}
    for aid,graphical,label in ((16425947632,False,"headless"),(16425858355,True,"angle")):
        archive=producer_reader.artifact(root,index[aid])
        base=root/str(aid)/"step-policy"
        campaign_path=base/"step-policy-campaign.json"
        document=load(campaign_path)
        fixed,scope,step,helper_ids=addendum.helpers(application,observer,repo,document)
        inputs=production.application_inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
        custody=outer(document,graphical,inputs,producer)
        # Complete imported application Python inputs are independently bound;
        # the addendum also authenticates original observer and declared helpers.
        imported={}
        for mod in list(sys.modules.values()):
            filename=getattr(mod,"__file__",None)
            if filename:
                path=Path(filename).resolve()
                if path.is_relative_to(application) and path.suffix==".py":
                    relative=path.relative_to(application).as_posix()
                    expected=hashlib.sha256(producer_reader.science.git(repo,"show",SOURCE+":"+relative)).hexdigest()
                    require(sha(path)==expected,"Imported frozen application helper differs: "+relative)
                    imported[relative]=expected
        corrected=addendum.replay_known_refusal(document,base,fixed,scope,step)
        retained_path=args.retained_replays.resolve()/f"step-policy-independent-{label}-final/step-known-refusal-addendum.json"
        retained=load(retained_path)
        require(all(retained[key]==value for key,value in corrected.items())
            and retained["original_report_sha256"]==sha(campaign_path)
            and retained["corrected_driver_sha256"]==addendum_identity[TOOLS+"timing_step_policy_abba.py"]
            and retained["addendum_sha256"]==addendum_identity[TOOLS+"timing_step_refusal_addendum.py"],
            "Independent value replay differs from retained narrow addendum")
        process_rows=[production.earlier.inspect_process(fixed,document["import"],base/"00-import",
            "import",1200,"windows",document["binary_identity"])]
        for row in document["executions"]:
            process=production.earlier.inspect_process(fixed,row["process"],base/row["directory"],
                "test_native_cadence_step_boundaries",240,"windows",document["binary_identity"])
            process["process_tree_cpu_scope"]="Whole supervised Step case including startup and per-Step image hashing; not the request-to-ACK interval"
            process_rows.append(process)
        result["campaigns"].append({"artifact":archive,"graphical":graphical,"outer_source_runtime_join":custody,
            "original_campaign_sha256":sha(campaign_path),"original_status":document["status"],
            "original_errors":document["errors"],"host":document["host"],"declared_application_helpers":helper_ids,
            "all_imported_application_helpers":imported,"processes":process_rows,
            "retained_addendum_sha256":sha(retained_path),"narrow_replay":corrected})
    result.update(actual_step_processes=8,actual_steps=1024,actual_import_processes=2,
        exact_physical_image_and_native_work_within_each_ABBA=True,
        limits=["Original observer workflow remains failed; only its uniquely source-bound Boolean predicate is corrected in independent replay",
            "Two actual observations per arm per display route", "Image/ACK observations do not establish GPU presentation",
            "Whole-process CPU includes image-hash observer work", "No continuous-running cadence claim from paused Steps"])
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"actual_steps":1024,"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","producer-artifacts","application-root","observer-root",
                 "addendum-root","metadata","retained-replays","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
