#!/usr/bin/env python3
"""Independent actual World-width source/producer/archive/process replay.

Preserves all participation differences. These are correctness pairs, not an
ABBA performance comparison or authorization for broader historical equality.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PureWindowsPath

import qualification_population as observed
import qualification_production_custody as producer
import qualification_production_replay as production
import qualification_step_production_replay as selection_reader

RUN=48590716573
OBSERVER="7421635608df45b5e2ab81e706bffb4c9d8c1f7d"
OBSERVER_TREE="1f90968970887378f8ba770b07fe5652b44fe2b9"
TOOLS=production.TOOLS
require,sha,load=producer.require,producer.sha,producer.load


def metadata(run,jobs,artifacts):
    require(run["id"]==RUN and type(run["run_attempt"]) is int and run["run_attempt"]==1
        and run["head_sha"]==run["head_commit"]["id"]==OBSERVER
        and run["head_commit"]["tree_id"]==OBSERVER_TREE
        and run["head_branch"]==producer.BRANCH and run["repository"]["full_name"]=="techrote/cybersand"
        and run["status"]=="completed" and run["conclusion"]=="success"
        and run["path"]==".github/workflows/admission-003-native-cadence-006b-population-observation.yml",
        "Population workflow/source identity differs")
    require(len(jobs["jobs"])==2 and {r["name"] for r in jobs["jobs"]}=={
        "Authenticate existing frozen native producer","Actual World widths 1 through 32 (headless)"}
        and all(r["run_id"]==RUN and r["status"]=="completed" and r["conclusion"]=="success" for r in jobs["jobs"]),
        "Population selection or actual application job failed")
    index={r["id"]:r for r in artifacts["artifacts"]}
    require(len(index)==len(artifacts["artifacts"])==2,"Population artifact population differs")
    for aid,name in ((16427295142,f"006b-population-producer-selection-{RUN}"),
        (16427149921,f"006b-world-population-{OBSERVER}-{RUN}")):
        row=index[aid]
        require(row["workflow_run"]["id"]==RUN and row["workflow_run"]["head_sha"]==OBSERVER
            and row["workflow_run"]["head_branch"]==producer.BRANCH and row["name"]==name and row["expired"] is False,
            "Population artifact source/role differs")
    return index


def outer(document,inputs,genuine):
    require(document["status"]=="passed" and document["errors"]==[] and document["run_id"]==str(RUN)
        and document["run_attempt"]=="1" and document["balanced_abba_admitted"] is False
        and document["production_selection"] is False and document["original_mature_qualification"] is False,
        "Population terminal status or scope differs")
    observer=document["observer"]
    require(observer["commit"]==OBSERVER and observer["tree"]==OBSERVER_TREE
        and set(observer["files"])=={observed.PROBE,observed.WORKER,TOOLS+"qualification_population.py"},
        "Actual population observer differs")
    root=PureWindowsPath(observer["root"])
    project=PureWindowsPath(document["project_path"])
    require(root.is_absolute() and project==root/"application/godot"
        and PureWindowsPath(document["evidence_root"])==root/"build/population", "Population application/observer paths differ")
    custody=production.source_runtime(document,"windows",inputs,genuine)
    for name,path in (("native",production.earlier.WINDOWS_NATIVE),("rapier",production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(document["binary_identity"][name]["path"])==project.parent/path,
            "Actual population addon is outside launched frozen application")
    require(document["import"]["command"]==[document["binary_identity"]["godot_launcher"]["path"],
        "--headless","--path",document["project_path"],"--editor","--quit"],"Population import command differs")
    require(type(document["host"]["cpu_count"]) is int and document["host"]["cpu_count"]==4
        and type(document["host"]["hostname"]) is str and document["host"]["hostname"],"Population host differs")
    for row in document["executions"]:
        mode,owner=observed.SELECTORS[row["assigned_arm"]]
        require(row["selected_environment"]=={"CYBERSAND_006B_OBSERVER_SOURCE":OBSERVER,
            "CYBERSAND_CI_WATCHDOG_SCALE":"1","CYBERSAND_NATIVE_CADENCE_MODE":mode,
            "CYBERSAND_NATIVE_OWNER_POLICY":owner,"CYBERSAND_SOURCE_REVISION":producer.SOURCE,
            "MEGAFLORA_EXPECTED_NATIVE_SHA256":genuine["windows_native_sha256"],"MEGAFLORA_SOURCE_SHA":producer.SOURCE},
            "Population complete launch environment differs")
    return custody


def participation_fields(document,comparison):
    """Retain exact unresolved values and original sidecar paths, never normalize."""
    results=[]
    for pair in comparison["participation_differences"]:
        actual={r["assigned_arm"]:r for r in document["executions"] if r["width"]==pair["width"]}
        before=pair["actual_observed_participation"]["reference"]
        after=pair["actual_observed_participation"]["candidate"]
        fields=[]
        for field in ("workers_observed","maximum_participants"):
            if before[field]!=after[field]:
                paths=["terminal.wave."+field]
                if field=="workers_observed":paths.append("terminal.statistics.values.worker_threads_observed")
                fields.append({"field":field,"original_sidecar_field_paths":paths,
                    "reference":before[field],"candidate":after[field]})
        require(fields,"Reported participation difference has no differing observed field")
        results.append({"width":pair["width"],"status":"UNRESOLVED_PROTECTED_FIELD_INEQUALITY",
            "fields":fields,"original_sidecars":{arm:{"path":row["directory"]+"/actual-fixed-work.json.population.json",
                "sha256":row["population_sha256"]} for arm,row in actual.items()},
            "historical_four_differences_or_owner_exception_applies":False})
    return results


def main(args):
    require(not args.output.exists(),"Refusing to overwrite actual population replay")
    repo,root,application=args.repo.resolve(),args.artifacts.resolve(),args.application_root.resolve()
    primary={name:load(root/name) for name in ("github-run.json","github-jobs.json","github-artifacts.json")}
    index=metadata(primary["github-run.json"],primary["github-jobs.json"],primary["github-artifacts.json"])
    artifacts=[producer.artifact(root,index[aid]) for aid in (16427295142,16427149921)]
    producer_run=load(args.metadata/"production-02ee-github-run.json")
    producer_jobs=load(args.metadata/"production-02ee-github-jobs.json")
    producer_artifacts=load(args.metadata/"production-02ee-github-artifacts.json")
    genuine=producer.producers(repo,args.producer_artifacts.resolve(),producer_run,producer_jobs,producer_artifacts)
    producer_index,_=producer.metadata(producer_run,producer_jobs,producer_artifacts)
    selection_reader.selection(load(root/"16427295142/population-producer-selection.json"),producer_index,producer_jobs)
    base=root/"16427149921/population"
    document=load(base/"population-campaign.json")
    fixed,helper_ids=observed.application_tools(application)
    require(helper_ids==document["application_tools"],"Frozen population application helper population differs")
    for path,digest in helper_ids.items():
        expected=hashlib.sha256(producer.science.git(repo,"show",producer.SOURCE+":"+path)).hexdigest()
        require(expected==digest,"Actual imported application helper differs from frozen source: "+path)
    require(document["observer"]["files"][TOOLS+"qualification_population.py"]==sha(Path(observed.__file__)),
        "Original population reader changed before replay")
    for path,digest in document["observer"]["files"].items():
        require(digest==hashlib.sha256(producer.science.git(repo,"show",OBSERVER+":"+path)).hexdigest(),
            "Actual observed population input differs from published source")
    inputs=production.application_inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    source_runtime=outer(document,inputs,genuine)
    parsed=observed.validate_campaign(document,base,fixed)
    require(parsed==document["comparison"],"Original population value comparison differs on replay")
    processes=[production.earlier.inspect_process(fixed,document["import"],base/"00-import",
        "import",1200,"windows",document["binary_identity"])]
    for row in document["executions"]:
        value=production.earlier.inspect_process(fixed,row["process"],base/row["directory"],
            "test_native_cadence_fixed_work",240,"windows",document["binary_identity"])
        value["process_tree_cpu_scope"]="Whole supervised 120-warmup/180-measured-tick case, including startup, physical hashing and terminal copied diagnostics"
        processes.append(value)
    differences=participation_fields(document,parsed)
    result={"schema":"cybersand.006b.independent-actual-population-replay.v2","status":"PHYSICAL_CORRECTNESS_PAIRS_COMPLETE",
        "reader_sha256":sha(Path(__file__)),"original_reader_sha256":sha(Path(observed.__file__)),
        "outer_source_reader_sha256":sha(Path(production.__file__)),"producer_reader_sha256":sha(Path(producer.__file__)),
        "primary_metadata_sha256":{n:sha(root/n) for n in primary},"artifact_custody":artifacts,
        "source":producer.SOURCE,"tree":producer.TREE,"observer":OBSERVER,"observer_tree":OBSERVER_TREE,
        "genuine_producer":genuine,"outer_source_runtime_join":source_runtime,"application_helpers":helper_ids,
        "original_campaign_sha256":sha(base/"population-campaign.json"),"original_value_comparison_reproduced":True,
        "host":document["host"],"actual_processes":64,"actual_measured_ticks":11520,"actual_warmup_ticks":7680,
        "processes":processes,"comparison":parsed,"all_protected_fields_equal":parsed["all_protected_fields_equal"],
        "participation_differences_preserved":parsed["participation_differences"],"participation_normalized":False,
        "unresolved_protected_field_inequalities":differences,
        "scientific_participation_adjudication":"UNRESOLVED" if differences else "OBSERVED_EQUAL_WITHIN_PAIRS",
        "blanket_scientific_or_participation_pass":False,
        "historical_authorization_broadened":False,"original_bytes_modified":False,"new_process_execution":False,
        "balanced_ABBA_performance_claim":False,"cross_width_equality_claim":False,"original_Mature_qualification":False,
        "scope":"All actual native World configured widths1..32 independently joined to genuine02ee. Equal physical/native work within each width; observed participation differences retained separately.",
        "limits":["One reference and one candidate process per width, alternating order; no ABBA performance admission",
            "Configured worker capacity differs from observed task-claiming participation; no assumption that all workers participated",
            "Only the terminal copied pool/Wave diagnostics are observed, not per-worker utilization or every dispatch",
            "Sand/Water fixture does not replace all-width heavy mechanical/mixed fixture coverage",
            "New population participation differences are not the four historical B/Q differences and receive no normalization"]}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"processes":64,"widths":32,
        "all_protected_fields_equal":result["all_protected_fields_equal"],
        "participation_difference_widths":[r["width"] for r in parsed["participation_differences"]],"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","producer-artifacts","application-root","metadata","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
