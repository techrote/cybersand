#!/usr/bin/env python3
"""Discriminate cross-source/runtime and actual original-case custody failures."""
from __future__ import annotations

import argparse
import copy
import json
from pathlib import Path

import qualification_quiescence_production as replay


def setpath(value, path, replacement):
    for key in path[:-1]: value = value[key]
    value[path[-1]] = replacement


def main(args):
    replay.require(not args.output.exists(), "Refusing to overwrite adverse control evidence")
    repo, application, observer = [p.resolve() for p in (args.repo,args.application_root,args.observer_root)]
    driver,qualification,fixed,reader,step,identities = replay.helpers(repo,application,observer)
    manifest = replay.inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    retained = replay.load(args.positive_receipt)
    replay.require(retained["status"] == "PASSED" and retained["application_source"] == replay.APPLICATION,
        "Positive actual receipt differs")
    producer = retained["producer"]
    support = {name:replay.digest(repo,replay.APPLICATION,name) for name in driver.reuse.BUILD_SUPPORT}
    verifiers = {"runtime":replay.digest(repo,replay.APPLICATION,Path(fixed.windows.__file__).relative_to(application).as_posix()),
        "candidate":replay.digest(repo,replay.APPLICATION,"tools/ci/native_candidate_identity.py")}
    pointers = {name:replay.digest(repo,replay.APPLICATION,name)
        for name in (replay.production.earlier.WINDOWS_NATIVE,replay.production.earlier.WINDOWS_RAPIER)}
    probes = {name:replay.digest(repo,replay.APPLICATION,name)
        for name in (driver.PROBE,driver.CONTRACT,driver.BASE_PROBE,driver.WORKER)}
    reports = {aid:step.strict_json((args.artifacts/str(aid)/"quiescence/quiescence-campaign.json").read_text())
        for aid in replay.ARTIFACTS}
    def common(document,aid):
        task,graphical,_ = replay.ARTIFACTS[aid]
        joined = replay.source_runtime(document,manifest,producer,support,verifiers,pointers)
        return replay.outer(document,task,graphical,identities,joined,probes)
    def original(document):
        return driver.validate_originals(document,args.artifacts/"16427024590/quiescence",qualification,fixed,step)
    def stepped(document):
        return driver.validate_step_campaign(document,args.artifacts/"16430130042/quiescence",fixed,reader,step)
    positives = []
    for aid,document in reports.items():
        common(document,aid)
        result = original(document) if aid == 16427024590 else driver.validate_step_campaign(
            document,args.artifacts/str(aid)/"quiescence",fixed,reader,step)
        replay.require(result == document["comparison"], "Actual positive semantic result changed")
        positives.append({"artifact_id":aid,"campaign_sha256":replay.sha(args.artifacts/str(aid)/"quiescence/quiescence-campaign.json")})
    controls = []
    def adverse(name,base,mutator,validator):
        altered = copy.deepcopy(base);mutator(altered)
        try:
            validator(altered)
        except (ValueError,KeyError,TypeError,IndexError) as error:
            controls.append({"name":name,"rejected":True,"reason":str(error)})
        else:
            controls.append({"name":name,"rejected":False})
    base = reports[16430130042]
    native = replay.production.earlier.WINDOWS_NATIVE
    sourcefile = "godot/scripts/simulation_worker.gd"
    header = "godot/native_extension/worker_owner_priority_scope.hpp"
    mutations = [
        ("application_claims_compiled_source",["source","commit"],replay.producer_reader.SOURCE),
        ("application_tree_retagged",["source","tree"],replay.producer_reader.TREE),
        ("source_worker_changed",["source","inputs",sourcefile],"0"*64),
        ("materialized_native_old_binary",["source","inputs",native],"2fbca7dde1ee2b5ac0ad62ba1d9facd1f1966f3de7dd71f7ff51afe6b06909ab"),
        ("native_source_input_changed",["source","inputs",header],"0"*64),
        ("reused_source_retagged",["reuse","compiled_source"],replay.APPLICATION),
        ("reused_tree_retagged",["reuse","compiled_tree"],replay.APPLICATION_TREE),
        ("native_input_count_bool",["reuse","exact_compiled_input_count"],True),
        ("native_input_count_float",["reuse","exact_compiled_input_count"],157.0),
        ("native_input_value_changed",["reuse","exact_compiled_inputs",header],"0"*64),
        ("manifest_rewritten_claim",["reuse","manifest_rewritten"],True),
        ("new_native_build_claim",["reuse","new_native_build_claimed"],True),
        ("support_verifier_changed",["reuse","unchanged_build_and_dependency_support","tools/ci/native_build_configuration.py"],"0"*64),
        ("runtime_verifier_changed",["reuse","original_runtime_verifier_sha256"],"0"*64),
        ("candidate_verifier_changed",["reuse","original_candidate_verifier_sha256"],"0"*64),
        ("producer_manifest_changed",["reuse","candidate_provenance_sha256"],"0"*64),
        ("runtime_build_source_retagged",["reuse","original_verified_runtime","runtime_build_commit"],replay.APPLICATION),
        ("runtime_old_DLL",["reuse","original_verified_runtime","cybersand_runtime","sha256"],"0"*64),
        ("engine_unpinned",["engine","runtime_sha256"],"0"*64),
        ("binary_native_changed",["binary_identity","native","sha256"],"0"*64),
        ("binary_size_float",["binary_identity","native","bytes"],7984640.0),
        ("binary_outside_project",["binary_identity","native","path"],"D:\\other\\native.dll"),
        ("campaign_failed",["status"],"failed"),
        ("campaign_errors",["errors"],["actual failure"]),
        ("wrong_task",["task"],"originals"),
        ("wrong_display",["graphical"],True),
        ("wrong_workflow_run",["run_id"],"48586115226"),
        ("second_attempt",["run_attempt"],"2"),
        ("default_selection_claim",["default_selection"],True),
        ("Mature_credit_claim",["original_mature_acceptance"],True),
        ("application_native_build_claim",["native_build_performed"],True),
        ("provenance_label_rewritten",["source_labeling"],"Both sources are 33617"),
        ("observer_source_changed",["observer","commit"],replay.APPLICATION),
        ("observer_tree_changed",["observer","tree"],replay.APPLICATION_TREE),
        ("observer_driver_changed",["observer","files",replay.TOOLS+"timing_quiescence_windows.py"],"0"*64),
        ("application_probe_changed",["application_probes",driver.PROBE],"0"*64),
        ("host_cpu_bool",["host","cpu_count"],True),
        ("project_elsewhere",["project_path"],"D:\\other\\godot"),
        ("evidence_elsewhere",["evidence_root"],"D:\\other\\evidence"),
        ("campaign_budget_extended",["execution_budget","execution_seconds"],5000),
        ("import_launcher_changed",["import","command",0],"D:\\other\\Godot.exe"),
        ("extra_original_process",["originals"],[{}]),
    ]
    for name,path,value in mutations:
        adverse(name,base,lambda d,p=path,v=value:setpath(d,p,v),lambda d:common(d,16430130042))
    adverse("missing_current_input",base,lambda d:d["source"]["inputs"].pop(sourcefile),lambda d:common(d,16430130042))
    adverse("missing_compiled_input",base,lambda d:d["reuse"]["exact_compiled_inputs"].pop(header),lambda d:common(d,16430130042))
    adverse("unknown_reuse_witness",base,lambda d:d["reuse"].update(unverified_native_override=True),lambda d:common(d,16430130042))
    adverse("all_source_claims_retagged_consistently",base,lambda d:(d["source"].update(commit=replay.producer_reader.SOURCE),d["reuse"]["application_source"].update(commit=replay.producer_reader.SOURCE)),lambda d:common(d,16430130042))
    original_mutations = [
        ("original_registry_changed",["registry_population"],706),
        ("original_descriptor_watchdog_changed",["assigned_cases",0,"timeout_seconds"],2400),
        ("contract_count_reduced",["originals",0,"contract_readback","checks"],599),
        ("original_fail_ignored",["originals",1,"failed"],True),
        ("original_full_marker_changed",["originals",1,"original_readback","complete_original_marker"],"RENDER_CADENCE_WORKER: 42 checks"),
        ("original_launch_project_changed",["originals",1,"process","command",3],"D:\\other\\godot"),
        ("original_log_hash_changed",["originals",1,"process","log_sha256"],"0"*64),
        ("original_timeout_changed",["originals",1,"process","timeout_seconds"],2400),
        ("original_quiescence_off",["originals",1,"selected_environment","CYBERSAND_NATIVE_STEP_QUIESCENCE"],"0"),
        ("original_source_env_retagged",["originals",1,"selected_environment","MEGAFLORA_SOURCE_SHA"],replay.producer_reader.SOURCE),
        ("original_binary_changed_after",["originals",1,"binary_after","native","sha256"],"0"*64),
        ("original_diagnostic_error",["originals",1,"process","diagnostic_error"],True),
    ]
    for name,path,value in original_mutations:
        adverse(name,reports[16427024590],lambda d,p=path,v=value:setpath(d,p,v),original)
    step_mutations = [
        ("step_assigned_order_changed",["executions",0,"order"],1),
        ("step_reference_enabled",["executions",0,"quiescence_enabled"],True),
        ("step_compiled_source_env_retagged",["executions",0,"selected_environment","CYBERSAND_006B_COMPILED_SOURCE_REVISION"],replay.APPLICATION),
        ("step_owner_priority_changed",["executions",0,"selected_environment","CYBERSAND_NATIVE_OWNER_POLICY"],"owner_plus_one"),
        ("step_extra_ambient_override",["executions",0,"selected_environment","CYBERSAND_NEW_OVERRIDE"],"1"),
        ("step_unmatched_engine",["executions",0,"process","engine_process","executable"],"D:\\other\\Godot.exe"),
        ("step_launch_timeout_changed",["executions",0,"process","timeout_seconds"],1200),
        ("step_raw_digest_changed",["executions",0,"raw_sha256"],"0"*64),
        ("step_binary_changed_after",["executions",0,"binary_after","native","sha256"],"0"*64),
    ]
    for name,path,value in step_mutations:
        adverse(name,base,lambda d,p=path,v=value:setpath(d,p,v),stepped)
    run,jobs,artifacts = [replay.load(args.metadata/("quiescence-33617-github-"+s+".json")) for s in ("run","jobs","artifacts")]
    replay.metadata(run,jobs,artifacts)
    for name,path,value in [("observer_run_retagged",["head_sha"],replay.APPLICATION),
                            ("wrong_observer_tree",["head_commit","tree_id"],replay.APPLICATION_TREE),
                            ("wrong_workflow",["path"],".github/workflows/other.yml")]:
        adverse(name,run,lambda d,p=path,v=value:setpath(d,p,v),lambda d:replay.metadata(d,jobs,artifacts))
    failed_job = next(i for i,j in enumerate(jobs["jobs"]) if j["name"] == "New GDS quiescence originals (headless)")
    adverse("failed_original_gate_job",jobs,lambda d:setpath(d,["jobs",failed_job,"conclusion"],"failure"),lambda d:replay.metadata(run,d,artifacts))
    artifact_index = next(i for i,r in enumerate(artifacts["artifacts"]) if r["id"] == 16430130042)
    adverse("artifact_from_other_source",artifacts,lambda d:setpath(d,["artifacts",artifact_index,"workflow_run","head_sha"],replay.APPLICATION),lambda d:replay.metadata(run,jobs,d))
    result = {"schema":"cybersand.006b.quiescence-outer-adverse-controls.v1","status":"PASS" if all(c["rejected"] for c in controls) else "FAIL",
        "reader_sha256":replay.sha(Path(replay.__file__)),"controls_sha256":replay.sha(Path(__file__)),
        "actual_positive_campaigns":positives,"actual_positive_count":len(positives),"adverse_count":len(controls),
        "rejected_count":sum(c["rejected"] for c in controls),"controls":controls,
        "actual_application_executions_added":False,"original_records_modified":False}
    args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({k:result[k] for k in ("status","actual_positive_count","adverse_count","rejected_count")}))
    replay.require(result["status"] == "PASS", "Independent outer controls found an accepted adverse record")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("repo","application-root","observer-root","artifacts","metadata","positive-receipt","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
