#!/usr/bin/env python3
"""Run bounded original/native transition controls against a genuinely rebuilt DLL."""
from __future__ import annotations
import argparse
import importlib.util
import json
import os
from pathlib import Path
import shutil
import sys
import time

HERE = Path(__file__).resolve().parent
SOURCE = "7e7eb82e0294cef0bb77d38a621ee171d1de5427"
TREE = "38dfe45d00c096e176c24a340664a68ed153b593"
PRODUCER_RUN = 48703192056
PRODUCER_WORKFLOW = "8aef2171d6b24c8f55910d28ba85e3b862e17830"
SHARED_RECEIPT = "5a7a07a300cfc3f0d730e90f14610aea4a1893d712c8a5e7044d0cbfc382ecb8"
NAMES = ("test_liquid_water_feel_host", "test_workbench_retained_pressure",
         "test_native_body_roster_bounds", "test_liquid_level_preparation",
         "test_liquid_physical_preparation")
ALLOWANCE = 9000.0
NATIVE_NAME = "cybersand_native.windows.x86_64.dll"
NATIVE_SHA = "275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
MANIFEST_SHA = "6d6b24701c5e64564cbfb7cebfc4a50472c2b5aa1b731ae7849a5a8c51917481"
CUSTODY_SHA = "31d2af94cf0b922ed8a22ea91522f35350c4daa7bd434a63aa383dee7094980e"
DESTINATIONS = ("waterfeel","explicit_pressure","tuned","world_default","world_gameplay",
                "legacy_reopen","native_reset_default","native_reset_gameplay")

def require(value, message):
    if not value:
        raise ValueError(message)

def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Original helper missing")
    result = importlib.util.module_from_spec(spec)
    sys.modules[name] = result
    spec.loader.exec_module(result)
    return result

def install(repo, inputs, candidate, prepared):
    require(prepared.git(repo,"rev-parse","HEAD").decode().strip()==SOURCE
            and prepared.git(repo,"rev-parse","HEAD^{tree}").decode().strip()==TREE,
            "Consumer is not the reviewed exact native application")
    receipt_path=inputs/"qualification-inputs.json"
    require(prepared.sha(receipt_path)==SHARED_RECEIPT,"Original shared input receipt differs")
    shared=json.loads(receipt_path.read_text(encoding="utf-8"))
    require(shared["source"]==prepared.SOURCE and shared["tree"]==prepared.TREE
            and shared["status"]=="prepared_not_executed"
            and shared["outer_sha256"]==prepared.OUTER_SHA
            and shared["inner_sha256"]==prepared.INNER_SHA
            and shared["source_manifest_sha256"]==prepared.MANIFEST_SHA
            and shared["immutable_files_verified"]==1920,"Shared source custody differs")
    retained={}
    for relative in prepared.RUNTIMES:
        pointer=prepared.POINTER.fullmatch(prepared.git(repo,"show","HEAD:"+relative))
        require(pointer is not None,"Committed runtime pointer is not canonical")
        row=shared["materialized_runtimes"][relative]
        original=inputs/"runtimes"/relative
        require(row["sha256"]==pointer[1].decode() and row["bytes"]==int(pointer[2])
                and prepared.sha(original)==row["sha256"] and original.stat().st_size==row["bytes"],
                "Retained dependency/runtime carrier differs")
        retained[relative]=row
        if relative!=prepared.RUNTIMES[0]:
            target=repo/relative
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(original,target)
    require(prepared.sha(inputs/"godot-4.7.zip")==shared["engine_archive"]["sha256"],
            "Original official engine archive differs")
    for name, expected in shared["engine_dependencies"].items():
        require(Path(name).name==name and "/" not in name and "\\" not in name
                and name.lower().endswith(".dll"),"Unsafe original engine dependency")
        require(prepared.sha(inputs/"godot-4.7"/name)==expected,
                "Original engine dependency differs")
    producer=json.loads((candidate/"PRODUCER-READBACK.json").read_text(encoding="utf-8"))
    require(producer["schema"]=="cybersand007.constructor-native-producer.v1"
            and producer["status"]=="PASS" and producer["compiled_source"]==SOURCE
            and producer["compiled_tree"]==TREE and producer["workflow_source"]==PRODUCER_WORKFLOW
            and producer["run_id"]==PRODUCER_RUN and producer["run_attempt"]==1
            and producer["native_definition_inputs"]==153
            and producer["complete_native_build_inputs"]==163
            and producer["input_bytes_unchanged"] is True
            and producer["producer_script_inputs_unchanged"] is True
            and producer["accepted_runtime_publication"] is False
            and producer["runtime_execution"] is False,"Fresh producer receipt differs")
    for name,row in producer["files"].items():
        require(Path(name).name==name and "/" not in name and "\\" not in name,
                "Unsafe producer member")
        actual=candidate/name
        require(actual.is_file() and not actual.is_symlink() and actual.stat().st_size==row["bytes"]
                and prepared.sha(actual)==row["sha256"],"Original producer bytes differ: "+name)
    fresh=candidate/NATIVE_NAME
    require(producer["native"]["file"]==NATIVE_NAME
            and prepared.sha(fresh)==producer["native"]["sha256"]
            and fresh.stat().st_size==producer["native"]["bytes"]
            and producer["native"]["sha256"]==NATIVE_SHA
            and prepared.sha(candidate/"native-candidate.json")==MANIFEST_SHA
            and prepared.sha(candidate/"native-input-custody.json")==CUSTODY_SHA
            and producer["native"]["sha256"]!=retained[prepared.RUNTIMES[0]]["sha256"],
            "Fresh native DLL differs or retained B was relabelled")
    target=repo/prepared.RUNTIMES[0]
    target.parent.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(fresh,target)
    return {"shared_receipt_sha256":SHARED_RECEIPT,
            "producer_readback_sha256":prepared.sha(candidate/"PRODUCER-READBACK.json"),
            "compiled_source":SOURCE,"compiled_tree":TREE,"producer_run":PRODUCER_RUN,
            "native_sha256":producer["native"]["sha256"],
            "committed_retained_runtime_identity":retained[prepared.RUNTIMES[0]],
            "retained_pointer_or_manifest_rewritten":False,
            "retained_engine_or_rapier_rebuilt":False}

def state(repo, candidate, original, custody):
    source=original.source_identity(SOURCE)
    require(source["tree"]==TREE,"Reviewed application tree differs")
    # Original exact-source candidate verification checks all153 native
    # definitions, actual DLL, original retained Rapier and LFS identities.
    runtime=original.windows.verify_retained_runtime(repo,native_candidate=candidate)
    full=custody.native_runtime.verify(repo,candidate/"native-candidate.json","windows")
    proof=custody.verify(repo,candidate/"native-input-custody.json",
                         candidate/"native-candidate.json","windows")
    require(full["manifest"]["source_commit"]==SOURCE and full["manifest"]["source_tree"]==TREE
            and proof["inputs"]==163 and proof["candidate_source"]==SOURCE
            and proof["build_source"]==SOURCE
            and full["runtime_sha256"]==runtime["cybersand_runtime"]["sha256"]
            and len(runtime["native_source_inputs"])==153,
            "Original full native/producer custody disagrees")
    return {"source":source,"runtime":runtime,"native_manifest":full["manifest"],
            "full_native_input_custody":proof}

def validate_probe(path, repo, observer, runner, native_sha):
    raw=json.loads(path.read_text(encoding="utf-8"))
    require(raw["schema"]=="cybersand007.native-constructor-transition.v2"
            and raw["ok"] is True and raw["checks"]>0 and raw["failures"]==[]
            and raw["source"]==SOURCE and raw["native_sha256"]==native_sha
            and raw["observer_sha256"]==runner.sha256(observer)
            and raw["original_fixture_sha256"]==runner.sha256(repo/"godot/tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json")
            and raw["exclusive_native_owner"] is True
            and raw["performance_measurement"] is False,"Native transition observation failed")
    destinations=[row for row in raw["records"] if row["kind"]=="destination"]
    refusals=[row for row in raw["records"] if row["kind"]=="refusal"]
    expected={f"{name}-from-{side}-C{cap}" for name in DESTINATIONS
              for side,cap in ((512,1024),(2048,2048))}
    require(len(destinations)==16 and {row["label"] for row in destinations}==expected
            and len(refusals)==12 and len(raw["records"])==28,
            "Original declared transition/refusal population incomplete")
    require(all(row["before"]==row["after"] and row["accepted"] is False and row["error"]
                for row in refusals),"A refused native replacement changed authoritative state")
    require(all(row["post_tick"]==1 and row["after"]["tick"]==0
                and row["after"]["generation"]==row["before"]["generation"]+1
                and row["after"]["material_format"]=="R8"
                and row["after"]["material_bytes"]==1024*1024
                and row["completed_image_rectangles"]==[0,0,1024,1024,0,2048]
                and row["completed_image_format"]=="RG8"
                and row["completed_image_channels"]==2
                and row["completed_image_bytes"]==1024*1024*2
                and len(row["completed_image_sha256"])==64
                and len(row["reference_body_results"])==9 for row in destinations),
            "A successful native replacement lacks completed-image/body/work evidence")
    return {"checks":raw["checks"],"successful_destinations":16,"exact_refusals":12,
            "raw_sha256":runner.sha256(path),"exclusive_native_owner":True,
            "scope":"Functional native transitions; no gameplay performance measurement"}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=Path,required=True)
    parser.add_argument("--inputs",type=Path,required=True)
    parser.add_argument("--native-artifact",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--prior-original-control",type=Path,
                        help="Authenticate preserved passing original cases; execute only corrected additive probe")
    args=parser.parse_args()
    began=time.monotonic()
    repo=args.repo.resolve(strict=True);inputs=args.inputs.resolve(strict=True)
    candidate=args.native_artifact.resolve(strict=True);output=args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand007.native-transition-control.v1","source":SOURCE,"source_tree":TREE,
            "compiled_source":SOURCE,"status":"running","cases":[],"errors":[],
            "original_tests_unchanged":True,"native_build_in_consumer":False,
            "full_qualification":False,"physical_gpu_acceptance":False}
    def save():
        (output/"control.json").write_text(json.dumps(report,sort_keys=True,indent=2,allow_nan=False)+"\n",
                                          encoding="utf-8")
    save()
    try:
        require(sys.platform=="win32","Actual Windows required")
        prepared=load("native007_shared_inputs",HERE/"prepare_hosted_controls.py")
        sys.path[:0]=[str(repo/"tools/ci"),str(repo/"tools/admission_003/completion_002/qualification")]
        import run_candidate_controls as original
        runner,windows=original.runner,original.windows
        require(runner.execution_policy.identity()["scale"]==1.0,"Original watchdog scale must be one")
        custody=load("native007_original_custody",repo/"tools/cumulative_runtime_preflight/custody.py")
        for module in (original,runner,windows,custody):
            require(Path(module.__file__).resolve().is_relative_to(repo),"Original helper came from another source")
        with windows.metadata_budget():
            report["input_installation"]=install(repo,inputs,candidate,prepared)
            before=state(repo,candidate,original,custody)
            godot,engine=windows.prepare_godot(inputs/"godot-4.7.zip")
        native_sha=before["runtime"]["cybersand_runtime"]["sha256"]
        report.update(before=before,engine=engine,native_sha256=native_sha,
                      adapter_sha256=runner.sha256(Path(__file__)))
        observer=HERE/"native_transition_probe.gd"
        require(observer.is_file() and not observer.resolve().is_relative_to(repo),
                "Additive observer must stay outside exact application checkout")
        discovered=runner.discover_cases()
        originals=[]
        for name in NAMES:
            found=[case for case in discovered if case.name==name]
            require(len(found)==1,"Original focused registration differs: "+name)
            originals.extend(found)
        if args.prior_original_control is not None:
            prior_path=args.prior_original_control.resolve(strict=True)
            prior=json.loads(prior_path.read_text(encoding="utf-8"))
            require(prior["schema"]=="cybersand007.native-transition-control.v1"
                    and prior["source"]==SOURCE and prior["source_tree"]==TREE
                    and prior["compiled_source"]==SOURCE and prior["native_sha256"]==NATIVE_SHA
                    and prior["status"]=="failed" and prior["errors"]==[]
                    and prior["source_runtime_unchanged"] is True,
                    "Preserved original run source/runtime or adverse outcome differs")
            prior_cases=[row for row in prior["cases"] if row["case"]["name"] in NAMES]
            require(len(prior_cases)==len(NAMES)
                    and {row["case"]["name"] for row in prior_cases}==set(NAMES)
                    and all(row["failed"] is False for row in prior_cases),
                    "Every unchanged original control must already have passed")
            prior_observed=prior_path.parent/"01-native007_transition/observed.json"
            observed=json.loads(prior_observed.read_text(encoding="utf-8"))
            require(observed["schema"]=="cybersand007.native-constructor-transition.v1"
                    and observed["source"]==SOURCE and observed["native_sha256"]==NATIVE_SHA
                    and observed["checks"]==309 and len(observed["failures"])==32
                    and observed["ok"] is False and len(observed["records"])==28,
                    "Original adverse observer population differs")
            retained=output/"prior-original-run";retained.mkdir()
            shutil.copyfile(prior_path,retained/"control.json")
            shutil.copyfile(prior_observed,retained/"observed.json")
            report["preserved_original_control"]={
                "run":48705613728,"job":149715891185,"artifact":16483418331,
                "archive_bytes":6380689,
                "archive_sha256":"f2dcc462a9d8e154cbc91cb24bfc2e5a6eb768c8a7022f8ebec77cf00e6fd09c",
                "control_sha256":runner.sha256(prior_path),
                "observer_sha256":runner.sha256(prior_observed),
                "cases":[{"name":row["case"]["name"],"failed":row["failed"]} for row in prior_cases],
                "original_overall_status":"failed","adverse_observer_checks":309,
                "adverse_observer_failures":32,"original_cases_reexecuted":False}
            print("NATIVE_TRANSITION_007_PRESERVED_ORIGINALS "+json.dumps(report["preserved_original_control"]),flush=True)
            originals=[]
        cases=[runner.Case("import",("--editor","--quit"),
                           runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0),
               runner.Case("native007_transition",("--script",str(observer)),1200.0,3.0),*originals]
        report["plan"]=[runner.case_dict(case) for case in cases]
        contexts=runner.architecture_context.prepare_contexts(cases,output)
        prior=[]
        cleanup=runner.execution_policy.godot_process_cleanup_seconds()
        report["admission"]={"allowance_seconds":ALLOWANCE,"original_cleanup_seconds":cleanup,
                             "metadata_reserve_seconds":300,"evidence_reserve_seconds":120}
        base={key:value for key,value in os.environ.items()
              if not key.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
        save()
        for index,case in enumerate(cases):
            require(ALLOWANCE-(time.monotonic()-began)>=case.timeout+cleanup+300+120,
                    "Incomplete: original next case/cleanup/final metadata does not fit bounded allowance")
            directory=output/(str(index).zfill(2)+"-"+case.name);directory.mkdir()
            env=original.fresh_environment(output/"profiles",str(index),base)
            env.update(CYBERSAND_SOURCE_REVISION=SOURCE,CYBERSAND_CI_WATCHDOG_SCALE="1",
                       GODOT_SILENCE_ROOT_WARNING="1",
                       **runner.native_qualification_environment(native_sha,SOURCE))
            if case.name=="native007_transition":
                env["CYBERSAND_007_NATIVE_TRANSITION_OUTPUT"]=str(directory/"observed.json")
            process,failed=runner.run_case(str(godot),case,directory,
                "preflight" if case.name=="import" else "case",env=env,
                **runner.context_case_kwargs(case,contexts,prior))
            prior.append(process)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed}
            report["cases"].append(entry)
            if case.name=="native007_transition" and not failed:
                try:
                    entry["transition"]=validate_probe(directory/"observed.json",repo,observer,runner,native_sha)
                except Exception as error:
                    entry["failed"]=True;entry["reader_error"]=type(error).__name__+": "+str(error)
            save()
            if case.name=="import" and failed:break
        with windows.metadata_budget():
            after=state(repo,candidate,original,custody)
        report["source_runtime_unchanged"]=after==before
        require(report["source_runtime_unchanged"],"Exact source/runtime custody changed during controls")
        require(len(report["cases"])==len(cases),"Selected original population not completed")
        report["status"]="failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    report["scope"]="Corrected supplemental observer plus preserved original controls" if args.prior_original_control else "Original and supplemental native controls"
    report["seconds"]=time.monotonic()-began
    save()
    print("NATIVE_TRANSITION_007_CONTROL "+json.dumps({key:report[key] for key in
          ("source","compiled_source","status","errors")}))
    return int(report["status"]!="passed")

if __name__=="__main__":
    raise SystemExit(main())
