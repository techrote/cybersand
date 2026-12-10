#!/usr/bin/env python3
"""Independent custody of the one original 33617 focused graphical execution."""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path, PureWindowsPath

import qualification_quiescence_production as gates
import qualification_graphical_captures as capture_reader

require,sha,load = gates.require,gates.sha,gates.load
ARTIFACT = 16430997029


def job_metadata(run,jobs,artifacts):
    index,completed = gates.metadata(run,jobs,artifacts)
    row = index[ARTIFACT]
    require(row["name"] == f"006b-quiescence-original-focused-{gates.APPLICATION}-{gates.RUN}"
        and row["expired"] is False and row["workflow_run"]["id"] == gates.RUN
        and row["workflow_run"]["head_sha"] == gates.OBSERVER
        and row["workflow_run"]["head_branch"] == gates.producer_reader.BRANCH,
        "Focused artifact belongs to another workflow/source")
    selected = [j for j in jobs["jobs"] if j["name"] == "Dependent unchanged original focused Megaflora"]
    require(len(selected) == 1 and selected[0]["run_id"] == gates.RUN, "Actual focused job identity differs")
    job = selected[0]
    names = {"Run one unchanged original route with its full1200-second watchdog",
             "Retain natural original outcome and all failed frontiers","Complete job"}
    steps = [s for s in job["steps"] if s["name"] in names]
    require(len(steps) == 3 and {s["name"] for s in steps} == names
        and all(s["status"] == "completed" and s["conclusion"] == "success" for s in steps),
        "Actual original focused execution/upload/cleanup did not succeed")
    return index,completed,job


def outer(report,identities,probes):
    require(report["schema"] == "cybersand.006b.quiescence-windows-campaign.v1"
        and report["status"] == "passed" and report["errors"] == [] and report["task"] == "focused"
        and report["graphical"] is True and report["run_id"] == str(gates.RUN) and report["run_attempt"] == "1"
        and report["native_build_performed"] is False and report["default_selection"] is False
        and report["original_mature_acceptance"] is False and report["unmodified_B_pass"] is False
        and report["equal_physical_work_comparison_claimed"] is False,
        "Original focused campaign status/scope differs")
    require(report["source_labeling"] == "MEGAFLORA_SOURCE_SHA and CYBERSAND_SOURCE_REVISION name the actual GDS application; immutable producer/runtime source and CYBERSAND_006B_COMPILED_SOURCE_REVISION name02ee",
        "Original focused application/compiled-source labels differ")
    observer = report["observer"]
    require(observer["commit"] == gates.OBSERVER and observer["tree"] == gates.OBSERVER_TREE
        and observer["files"] == {n:identities["observer"][n] for n in gates.FILES}
        and report["application_probes"] == probes, "Focused imported source identity differs")
    root,project = PureWindowsPath(observer["root"]),PureWindowsPath(report["project_path"])
    require(root.is_absolute() and project == root/"application/godot"
        and PureWindowsPath(report["evidence_root"]) == root/"build/quiescence-focused",
        "Original focused project/evidence path differs")
    for name,relative in (("native",gates.production.earlier.WINDOWS_NATIVE),("rapier",gates.production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(report["binary_identity"][name]["path"]) == project.parent/relative,
            "Focused runtime belongs to another application")
    require(report["execution_budget"] == {"admission":"full-case-watchdog-plus-readback-cleanup-and-terminal-reserve",
        "execution_seconds":4200,"terminal_reserve_seconds":900.0}
        and report["executions"] == report["originals"] == [], "Original focused population/budget differs")
    require(report["import"]["command"] == [report["binary_identity"]["godot_launcher"]["path"],"--headless",
        "--path",report["project_path"],"--editor","--quit"], "Original focused import command differs")
    host = report["host"]
    require(set(host) == {"hostname","platform","cpu_count"} and type(host["cpu_count"]) is int
        and host["cpu_count"] == 4 and all(type(host[k]) is str and host[k] for k in ("hostname","platform")),
        "Original focused host witness differs")


def values(report,base,driver,fixed,repo,application):
    path = application/gates.TOOLS/"scheduler_run_original_policy_abba.py"
    spec = importlib.util.spec_from_file_location("_006b_independent_focused_original",path)
    original = importlib.util.module_from_spec(spec);spec.loader.exec_module(original)
    require(path.read_bytes() == gates.blob(repo,gates.APPLICATION,path.relative_to(application).as_posix()),
        "Original focused validator source changed")
    case = original.foundation.select_cases(fixed.runner.discover_cases(),"megaflora")[0]
    require(case.timeout == 1200 and case.requires_display and report["focused_case"] == fixed.runner.case_dict(case),
        "Original focused case/watchdog changed")
    fixtures = ("godot/tests/test_megaflora_performance_app.gd","godot/tests/fixtures/megaflora_performance_rest_cut.json")
    require(set(report["original_fixture_sha256"]) == set(fixtures), "Original fixture population differs")
    for name in fixtures:
        require((application/name).read_bytes() == gates.blob(repo,original.BASELINE,name)
            and sha(application/name) == report["original_fixture_sha256"][name], "Original B fixture changed")
    row = report["focused"]
    require(row["directory"] == "01-original-focused" and row["failed"] is False and row["errors"] == []
        and row["binary_before"] == row["binary_after"] == report["binary_identity"], "Original focused failed or binaries changed")
    expected = {"CYBERSAND_SOURCE_REVISION":gates.APPLICATION,"MEGAFLORA_SOURCE_SHA":gates.APPLICATION,
        "MEGAFLORA_EXPECTED_NATIVE_SHA256":report["binary_identity"]["native"]["sha256"],
        "CYBERSAND_006B_COMPILED_SOURCE_REVISION":gates.producer_reader.SOURCE,
        "CYBERSAND_006B_OBSERVER_SOURCE":gates.OBSERVER,"CYBERSAND_NATIVE_CADENCE_MODE":"published_poll",
        "CYBERSAND_NATIVE_OWNER_POLICY":"owner_plus_one","CYBERSAND_NATIVE_OWNER_POLICY_TRACE":"1",
        "CYBERSAND_NATIVE_STEP_QUIESCENCE":"1","CYBERSAND_CI_WATCHDOG_SCALE":"1"}
    require(row["selected_environment"] == expected, "Actual focused policy/fixture environment differs")
    command = fixed.runner.case_command(report["binary_identity"]["godot_launcher"]["path"],case,platform="win32")
    command[command.index("--path")+1] = report["project_path"]
    require(row["process"]["command"] == command and PureWindowsPath(row["process"]["log"]).name == row["process"]["log"],
        "Actual focused command/log escaped the original application")
    directory = base/row["directory"]
    raw = driver.process_values(row["process"],directory/row["process"]["log"],case,fixed)
    scope = original.scope_trace(raw,gates.APPLICATION,"owner_plus_one",row["process"])
    terminal = original.original.validate_mature_terminal(raw,row["process"],gates.APPLICATION)
    require(scope == row["owner_scope_trace"] and terminal == row["original_mature_terminal"],
        "Original focused terminal or complete owner scope does not reproduce")
    captures = capture_reader.read(raw,directory/"test_megaflora_performance_app-artifacts",report["source"]["inputs"],
        gates.APPLICATION,report["binary_identity"]["native"]["sha256"],original.strict_json)
    comparison = {"status":"passed","owner_scope_trace":scope,"original_mature_terminal":terminal,
        "original_deadline_seconds":1200,"equal_work_comparison":False,"unmodified_B_pass":False}
    return comparison,captures


def main(args):
    require(not args.output.exists(), "Refusing to overwrite original independent evidence")
    workspace=args.workspace.resolve();repo=workspace/"cybersand";meta=workspace/"evidence/qualification"
    root=workspace/"evidence/hosted/quiescence-48596112930"
    application=workspace/"wt-quiescence-replay-33617";observer=workspace/"evidence/hosted/quiescence-observer-source-87be"
    pr,pj,pa=[load(meta/("production-02ee-github-"+n+".json")) for n in ("run","jobs","artifacts")]
    producer=gates.producer_reader.producers(repo,workspace/"evidence/hosted/production-48586115226",pr,pj,pa)
    names=["quiescence-33617-github-"+n+"-focused-final.json" for n in ("run","jobs","artifacts")]
    run,jobs,artifacts=[load(meta/n) for n in names]
    index,completed,job=job_metadata(run,jobs,artifacts)
    archive=gates.producer_reader.artifact(root,index[ARTIFACT])
    selection_archive=gates.producer_reader.artifact(root,index[16429422334])
    producer_index,_=gates.producer_reader.metadata(pr,pj,pa)
    gates.selection(load(root/"16429422334/quiescence-producer-selection.json"),producer_index,pj)
    driver,qualification,fixed,reader,step,identities=gates.helpers(repo,application,observer)
    source_inputs=gates.inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    support={}
    for name in driver.reuse.BUILD_SUPPORT:
        require(gates.blob(repo,gates.APPLICATION,name)==gates.blob(repo,gates.producer_reader.SOURCE,name),"Reused build support changed")
        support[name]=gates.digest(repo,gates.APPLICATION,name)
    verifiers={"runtime":gates.digest(repo,gates.APPLICATION,Path(fixed.windows.__file__).relative_to(application).as_posix()),
        "candidate":gates.digest(repo,gates.APPLICATION,"tools/ci/native_candidate_identity.py")}
    pointers={}
    for name in (gates.production.earlier.WINDOWS_NATIVE,gates.production.earlier.WINDOWS_RAPIER):
        require(gates.blob(repo,gates.APPLICATION,name)==gates.blob(repo,gates.producer_reader.SOURCE,name),"Canonical runtime pointer changed")
        pointers[name]=gates.digest(repo,gates.APPLICATION,name)
    probes={n:gates.digest(repo,gates.APPLICATION,n) for n in (driver.PROBE,driver.CONTRACT,driver.BASE_PROBE,driver.WORKER)}
    base=root/str(ARTIFACT)/"quiescence-focused";path=base/"quiescence-campaign.json"
    report=step.strict_json(path.read_text(encoding="utf-8"))
    source_join=gates.source_runtime(report,source_inputs,producer,support,verifiers,pointers)
    outer(report,identities,probes)
    require(sha(root/str(ARTIFACT)/"windows-candidate/candidate-provenance.json")==producer["windows_manifest_sha256"],
        "Installed genuine candidate provenance bytes changed")
    install=load(root/str(ARTIFACT)/"acquisition/install.json")
    require(install["status"]=="passed" and install["source_commit"]==gates.producer_reader.SOURCE
        and install["run_id"]==str(gates.producer_reader.RUN) and type(install["attempt"]) is int and install["attempt"]==1
        and install["manifest_sha256"]==producer["artifact_custody"]["windows_rapier"]["verified_members"]["manifest.json"]["sha256"]
        and install["selected"]==[gates.production.earlier.WINDOWS_RAPIER]
        and install["installed"]==[{"path":gates.production.earlier.WINDOWS_RAPIER,"sha256":producer["windows_rapier_sha256"],"bytes":9985536}],
        "Original Rapier acquisition differs")
    comparison,captures=values(report,base,driver,fixed,repo,application)
    retained_path=workspace/"evidence/hosted/quiescence-independent-focused-final/quiescence-frozen-replay.json"
    retained=load(retained_path)
    require(retained["status"]=="passed" and retained["errors"]==[] and retained["original_status"]=="passed"
        and retained["comparison"]==comparison and retained["original_campaign_sha256"]==sha(path)
        and retained["application_source"]==gates.APPLICATION and retained["compiled_source"]==gates.producer_reader.SOURCE
        and retained["observer_source"]==gates.OBSERVER,"Retained frozen focused replay differs")
    row=report["focused"]
    processes=[gates.production.earlier.inspect_process(fixed,report["import"],base/"00-import","import",1200,"windows",report["binary_identity"]),
        gates.production.earlier.inspect_process(fixed,row["process"],base/row["directory"],"test_megaflora_performance_app",1200,"windows",report["binary_identity"])]
    processes[0]["process_tree_cpu_scope"]="Whole supervised original import operation"
    processes[1]["process_tree_cpu_scope"]="Whole supervised original case including startup, adaptive physical work, rendering, captures and shutdown; no per-phase CPU attribution"
    result={"schema":"cybersand.006b.independent-quiescence-focused-custody.v1","status":"ORIGINAL_FOCUSED_NATURALLY_PASSED",
        "application_source":gates.APPLICATION,"application_tree":gates.APPLICATION_TREE,"compiled_source":gates.producer_reader.SOURCE,
        "observer_source":gates.OBSERVER,"observer_tree":gates.OBSERVER_TREE,"run":gates.RUN,"artifact":archive,
        "producer":producer,"producer_selection":selection_archive,"prerequisite_jobs":completed,"focused_job_observation":job,
        "observed_overall_workflow_status":run["status"],"observed_overall_workflow_conclusion":run["conclusion"],
        "original_campaign_sha256":sha(path),"source_runtime_join":source_join,"processes":processes,
        "host":report["host"],"binary_identity":report["binary_identity"],"comparison":comparison,"original_captures_and_source":captures,
        "natural_duration_seconds":row["process"]["seconds"],"original_watchdog_seconds":1200,
        "margin_below_watchdog_seconds":1200-row["process"]["seconds"],"actual_processes":1,
        "reader_sha256":sha(Path(__file__)),"capture_reader_sha256":sha(Path(capture_reader.__file__)),
        "producer_reader_sha256":sha(Path(gates.producer_reader.__file__)),"reuse_reader_sha256":sha(Path(gates.__file__)),
        "all_imported_frozen_helpers":gates.imported(repo,application,observer),
        "primary_metadata_sha256":{name:sha(meta/name) for name in names},"retained_value_replay_sha256":sha(retained_path),
        "original_records_modified":False,"new_application_processes_run":False,"default_selection":False,
        "unmodified_B_pass":False,"equal_physical_work_speedup_claim":False,"isolated_quiescence_benefit_claim":False,
        "repeatability_claim":False,"physical_owner_visual_acceptance_claim":False,
        "limits":["One actual focused execution with owner+1 and quiescence enabled together",
            "The unchanged original fixture performs adaptive damage Steps; no equal-work comparison to historical B",
            "Original full scope entry/finish does not add per-native-tick traces to this fixture",
            "Five actual PNG captures authenticate bytes and publication, not independent human visual acceptance"]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"seconds":result["natural_duration_seconds"],"checks":captures["checks"],"captures":len(captures["captures"]),"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    main(parser.parse_args())
