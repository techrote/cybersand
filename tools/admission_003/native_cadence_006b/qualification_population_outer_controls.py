#!/usr/bin/env python3
"""Actual population outer positive plus copied source/metadata adversaries."""
import argparse
import copy
import json
from pathlib import Path

import qualification_population_replay as target


def main(args):
    load,require,sha=target.load,target.require,target.sha
    run=load(args.artifacts/"github-run.json");jobs=load(args.artifacts/"github-jobs.json")
    artifacts=load(args.artifacts/"github-artifacts.json")
    target.metadata(run,jobs,artifacts)
    genuine=target.producer.producers(args.repo,args.producer_artifacts,
        load(args.metadata/"production-02ee-github-run.json"),load(args.metadata/"production-02ee-github-jobs.json"),
        load(args.metadata/"production-02ee-github-artifacts.json"))
    fixed,helpers=target.observed.application_tools(args.application_root)
    inputs=target.production.application_inputs(args.repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    document=load(args.artifacts/"16427149921/population/population-campaign.json")
    target.outer(document,inputs,genuine)
    differences=target.participation_fields(document,document["comparison"])
    require([r["width"] for r in differences]==[8,10,12,13,21,26,32]
        and sum(len(r["fields"]) for r in differences)==10
        and all(r["historical_four_differences_or_owner_exception_applies"] is False for r in differences),
        "Actual unresolved participation field population differs")
    positives=["actual_primary_workflow_jobs_artifacts","actual_64process_outer_source_custody",
        "seven_actual_unresolved_widths_ten_observed_counter_inequalities"]
    negatives=[]
    def rejects(name,call):
        try:call()
        except (ValueError,KeyError,TypeError,IndexError) as error:
            negatives.append({"name":name,"status":"REJECTED","reason":str(error)})
        else:raise AssertionError("Adverse population outer custody admitted: "+name)
    for key,value in (("head_sha","0"*40),("head_branch","principal"),("conclusion","failure"),
        ("status","in_progress"),("run_attempt",True),("path",".github/workflows/other.yml")):
        bad=copy.deepcopy(run);bad[key]=value
        rejects("run_"+key,lambda:target.metadata(bad,jobs,artifacts))
    for key,value in (("run_id",1),("status","in_progress"),("conclusion","failure")):
        bad=copy.deepcopy(jobs);bad["jobs"][-1][key]=value
        rejects("actual_job_"+key,lambda:target.metadata(run,bad,artifacts))
    for key,value in (("expired",True),("name","old-population")):
        bad=copy.deepcopy(artifacts);bad["artifacts"][0][key]=value
        rejects("artifact_"+key,lambda:target.metadata(run,jobs,bad))
    def mutation(name,change):
        bad=copy.deepcopy(document);change(bad)
        rejects(name,lambda:target.outer(bad,inputs,genuine))
    mutation("failed_original",lambda d:d.__setitem__("status","failed"))
    mutation("recorded_failure",lambda d:d.__setitem__("errors",["failure"]))
    mutation("wrong_run",lambda d:d.__setitem__("run_id","48589240923"))
    mutation("wrong_attempt",lambda d:d.__setitem__("run_attempt","2"))
    mutation("false_ABBA_claim",lambda d:d.__setitem__("balanced_abba_admitted",True))
    mutation("false_production_selection",lambda d:d.__setitem__("production_selection",True))
    mutation("false_Mature_claim",lambda d:d.__setitem__("original_mature_qualification",True))
    mutation("different_observer",lambda d:d["observer"].__setitem__("commit","0"*40))
    mutation("missing_observer_worker",lambda d:d["observer"]["files"].pop(target.observed.WORKER))
    mutation("project_escaped_source",lambda d:d.__setitem__("project_path",d["observer"]["root"]+"\\godot"))
    mutation("changed_import",lambda d:d["import"]["command"].append("--disable-render-loop"))
    mutation("different_engine",lambda d:d["engine"].__setitem__("runtime_sha256","0"*64))
    mutation("different_genuine_source",lambda d:d["runtime"].__setitem__("runtime_source_commit","0"*40))
    mutation("missing_native_input",lambda d:d["runtime"]["native_source_inputs"].pop("godot/native_extension/worker_owner_priority_scope.hpp"))
    mutation("different_actual_DLL",lambda d:d["binary_identity"]["native"].__setitem__("sha256","0"*64))
    mutation("boolean_CPU_count",lambda d:d["host"].__setitem__("cpu_count",True))
    mutation("changed_main",lambda d:d["source"]["inputs"].__setitem__("godot/scripts/main.gd","0"*64))
    mutation("unwitnessed_launch_flag",lambda d:d["executions"][0]["selected_environment"].__setitem__("CYBERSAND_NATIVE_SKIP_TICK","1"))
    mutation("different_expected_native",lambda d:d["executions"][0]["selected_environment"].__setitem__("MEGAFLORA_EXPECTED_NATIVE_SHA256","0"*64))
    mutation("different_megaflora_source",lambda d:d["executions"][0]["selected_environment"].__setitem__("MEGAFLORA_SOURCE_SHA","0"*40))
    mutation("misassigned_owner",lambda d:d["executions"][0]["selected_environment"].__setitem__("CYBERSAND_NATIVE_OWNER_POLICY","owner_plus_one"))
    require(not args.output.exists(),"Refusing to overwrite population outer controls")
    result={"schema":"cybersand.006b.population-outer-controls.v1","status":"PASS",
        "reader_sha256":sha(Path(target.__file__)),"control_sha256":sha(Path(__file__)),
        "positive_controls":positives,"negative_controls":negatives,"original_bytes_modified":False,
        "scope":"Three retained actual outer/inequality positives and synthetic copied adverse records; does not normalize any participation difference or rerun an application"}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":"PASS","positives":len(positives),"rejected":len(negatives),"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","producer-artifacts","application-root","metadata","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
