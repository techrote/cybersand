#!/usr/bin/env python3
"""Original combined-app gates and unchanged public WaterLab controls on fresh native7e.

The application remains exact8eed. This adapter does not turn the separately
compiled7e runtime into a different build. Original source/case/custody/readiness
readers retain authority. The supplemental observer is declared and removed
before the original final source guard; no production source is overwritten.
"""
from __future__ import annotations
import argparse
from dataclasses import replace
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import sys
import time

HERE = Path(__file__).resolve().parent
APP_SOURCE = "8eed45faa2033888e109a1a907e84950cec386f6"
APP_TREE = "9c38075f3ed762ff246de1948956bdb9801c70ed"
GODOT_TREE = "9239816519d61fb53ce59486864abb722cddeb04"
COMPILED_SOURCE = "7e7eb82e0294cef0bb77d38a621ee171d1de5427"
COMPILED_TREE = "38dfe45d00c096e176c24a340664a68ed153b593"
PRODUCER_RUN = 48703192056
PRODUCER_WORKFLOW = "8aef2171d6b24c8f55910d28ba85e3b862e17830"
PRODUCER_READBACK_SHA = "aaffb8340408930b83342fd0968015b3af5984bb45a551cc1e3e8fb413ecebdc"
SHARED_RECEIPT = "5a7a07a300cfc3f0d730e90f14610aea4a1893d712c8a5e7044d0cbfc382ecb8"
NATIVE_NAME = "cybersand_native.windows.x86_64.dll"
NATIVE_SHA = "275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
MANIFEST_SHA = "6d6b24701c5e64564cbfb7cebfc4a50472c2b5aa1b731ae7849a5a8c51917481"
CUSTODY_SHA = "31d2af94cf0b922ed8a22ea91522f35350c4daa7bd434a63aa383dee7094980e"
RAPIER_SOURCE = "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
RAPIER_SHA = "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"
BASE_BLOB = "b2c360b02d4ef61cb7527a6aee0d5926200d28d5"
HELPER_BLOB = "349dac2059400c519b05592c852ad199e5d929bb"
OWNER_BLOB = "6650b7e63c425bf19aca38c9037241c6303f7111"
PREPARE_BLOB = "e3aaf4102db3302f2697b13e4d8e5faf7e5c06a1"
ALLOWANCE = 9000.0
NAMES = (
    "test_water_feel_controller", "test_render_world_generation",
    "test_workbench_step_completion_admission", "test_workbench_response_retirement",
    "test_liquid_water_reference_body", "test_cumulative_mechanical_scene_lifecycle",
)
OWNER = "test_waterlab_owner_transition_007"
WATERLAB = (("waterlab-coverage", False), ("waterlab-coverage", True),
            ("waterlab-oriented", True), ("waterlab-oriented", False))
WATER_ENVIRONMENT = {
    "CYBERSAND_EXACT_MATERIAL_UPLOAD":"0", "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE":"0",
    "CYBERSAND_NATIVE_CADENCE_MODE":"", "CYBERSAND_NATIVE_OWNER_POLICY":"",
    "CYBERSAND_NATIVE_STEP_QUIESCENCE":"", "CYBERSAND_NATIVE_STEP_STATUS":"",
    "CYBERSAND_PALETTE_CACHE":"1", "CYBERSAND_PALETTE_FULL_HISTORY":"0",
    "CYBERSAND_PALETTE_MATERIAL_DOMAIN":"", "CYBERSAND_PALETTE_RGBA_CACHE":"0",
    "CYBERSAND_PALETTE_STATIC_REGION_CACHE":"0",
    "CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES":"0",
    "CYBERSAND_RENDER_PADDED_COPY":"bulk", "CYBERSAND_VAPOUR_SEED_SCAN":"native",
    "CYBERSAND_WATER_NEIGHBOUR_REUSE_006A":"0",
}

def require(value, message):
    if not value:
        raise ValueError(message)

def write(path, value):
    path.write_text(json.dumps(value, sort_keys=True, indent=2, allow_nan=False)+"\n", encoding="utf-8")

def blob(path):
    data=path.read_bytes()
    return hashlib.sha1(b"blob "+str(len(data)).encode("ascii")+b"\0"+data).hexdigest()

def load(name, path):
    spec=importlib.util.spec_from_file_location(name,path)
    require(spec is not None and spec.loader is not None,"Missing reviewed helper: "+str(path))
    module=importlib.util.module_from_spec(spec)
    sys.modules[name]=module
    spec.loader.exec_module(module)
    return module

# The reviewed native installer, with separate exact consumer and compiled pins.
def install(repo, inputs, candidate, prepared):
    require(prepared.git(repo,"rev-parse","HEAD").decode().strip()==APP_SOURCE
            and prepared.git(repo,"rev-parse","HEAD^{tree}").decode().strip()==APP_TREE,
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
    require(prepared.sha(candidate/"PRODUCER-READBACK.json")==PRODUCER_READBACK_SHA,
            "Fresh producer readback differs")
    producer=json.loads((candidate/"PRODUCER-READBACK.json").read_text(encoding="utf-8"))
    require(producer["schema"]=="cybersand007.constructor-native-producer.v1"
            and producer["status"]=="PASS" and producer["compiled_source"]==COMPILED_SOURCE
            and producer["compiled_tree"]==COMPILED_TREE and producer["workflow_source"]==PRODUCER_WORKFLOW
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
            "compiled_source":COMPILED_SOURCE,"compiled_tree":COMPILED_TREE,"producer_run":PRODUCER_RUN,
            "native_sha256":producer["native"]["sha256"],
            "committed_retained_runtime_identity":retained[prepared.RUNTIMES[0]],
            "retained_pointer_or_manifest_rewritten":False,
            "retained_engine_or_rapier_rebuilt":False}

def state(repo, candidate, original, custody, publication):
    source=original.source_identity(APP_SOURCE)
    require(source["tree"]==APP_TREE and original.windows.git(repo,"rev-parse","HEAD:godot").decode().strip()==GODOT_TREE,
            "Combined application/Godot tree differs")
    native=custody.native_runtime.verify(repo,candidate/"native-candidate.json","windows")
    proof=custody.verify(repo,candidate/"native-input-custody.json",candidate/"native-candidate.json","windows")
    require(native["candidate_source"]==APP_SOURCE and native["candidate_tree"]==APP_TREE
            and native["manifest"]["source_commit"]==COMPILED_SOURCE
            and native["manifest"]["source_tree"]==COMPILED_TREE
            and len(native["manifest"]["source_inputs"])==153
            and native["runtime_sha256"]==NATIVE_SHA and proof["inputs"]==163
            and proof["candidate_source"]==APP_SOURCE and proof["candidate_tree"]==APP_TREE
            and proof["build_source"]==COMPILED_SOURCE and proof["ok"] is True,
            "Original complete native equivalence disagrees")
    installed=repo/"godot/addons/cybersand_native/bin"/NATIVE_NAME
    require(original.runner.sha256(installed)==NATIVE_SHA
            and installed.stat().st_size==native["runtime_size"],"Actual installed native differs from producer")
    custody.native_runtime.verify_executable(installed,"windows")
    rapier=publication.verify_backend_provenance(
        repo,repo/"godot/addons/godot-rapier2d/runtime-provenance.windows.json","windows")
    require(rapier["build_source"]==RAPIER_SOURCE and rapier["sha256"]==RAPIER_SHA,
            "Original retained Rapier provenance differs")
    return {"source":source,"native":native,"full_native_input_custody":proof,
            "rapier":rapier,"installed_native_sha256":NATIVE_SHA}

def validate_owner(path, repo, runner):
    raw=json.loads(path.read_text(encoding="utf-8"))
    require(raw["schema"]=="cybersand007.waterlab-owner-transition.v1" and raw["ok"] is True
            and raw["checks"]>0 and raw["failures"]==[]
            and raw["expected_constructor_refusal"] is False
            and raw["performance_measurement"] is False and raw["physical_gpu_acceptance"] is False
            and raw["original_assertions_modified"] is False,"Owner transition did not complete")
    expected={key:runner.sha256(repo/relative) for key,relative in {
        "main_sha256":"godot/scripts/main.gd",
        "worker_sha256":"godot/scripts/simulation_worker.gd",
        "control_sha256":"godot/tests/"+OWNER+".gd"}.items()}
    require(raw["source"]==expected,"Actual owner transition source differs")
    phases=[row["phase"] for row in raw["records"]]
    require(phases==["invalid_policy_before_queue","native_owner_refusal",
                     "playing_owner_refusal_and_resume","accepted_water_apply",
                     "same_policy_reset","reference_body_water"],
            "Real refusal/resume/new-generation/reference-body population incomplete")
    require(all(row["before"]==row["after"] for row in raw["records"] if "before" in row),
            "Refusal changed the retained owner census")
    return {"status":"passed","checks":raw["checks"],"phases":phases,
            "raw_sha256":runner.sha256(path),"retained_state_scope":raw["retained_state_scope"]}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","inputs","native-artifact","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    args=parser.parse_args()
    began=time.monotonic()
    repo=args.repo.resolve(strict=True);inputs=args.inputs.resolve(strict=True)
    candidate=args.native_artifact.resolve(strict=True);output=args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand007.water-transition-application-controls.v1",
            "source":APP_SOURCE,"source_tree":APP_TREE,"godot_tree":GODOT_TREE,
            "compiled_source":COMPILED_SOURCE,"native_sha256":NATIVE_SHA,
            "status":"running","cases":[],"waterlab_cases":[],"errors":[],
            "original_tests_unchanged":True,"original_watchdogs_unchanged":True,
            "native_build_in_consumer":False,"accepted_runtime_publication":False,
            "full_qualification":False,"physical_gpu_acceptance":False}
    before=None;overlay=None;overlay_hash=None;support_hashes={}
    def save():
        write(output/"control.json",report)
    save()
    try:
        require(sys.platform=="win32","Actual Windows required")
        require(blob(HERE/"prepare_hosted_controls.py")==PREPARE_BLOB,"Shared input helper differs")
        prepared=load("water007_combined_inputs",HERE/"prepare_hosted_controls.py")
        reader=load("water007_strict_reader",HERE/"render/read_waterlab_controls.py")
        sys.path[:0]=[str(repo/"tools/ci"),str(repo/"tools/admission_003/completion_002/qualification")]
        import run_candidate_controls as original
        runner,windows=original.runner,original.windows
        require(runner.execution_policy.identity()["scale"]==1.0,"Original watchdog scale must be one")
        custody=load("water007_combined_custody",repo/"tools/cumulative_runtime_preflight/custody.py")
        import runtime_publication as publication
        for module in (original,runner,windows,custody,publication,custody.native_runtime):
            require(Path(module.__file__).resolve().is_relative_to(repo),"Original helper from another checkout")
        with windows.metadata_budget():
            report["input_installation"]=install(repo,inputs,candidate,prepared)
            before=state(repo,candidate,original,custody,publication)
            godot,engine=windows.prepare_godot(inputs/"godot-4.7.zip")
        report.update(before=before,engine=engine,adapter_sha256=runner.sha256(Path(__file__)),
                      reader_sha256=runner.sha256(HERE/"render/read_waterlab_controls.py"))
        owner=repo/("godot/tests/"+OWNER+".gd")
        helper=repo/"tools/admission_003/performance_purge_007/gameplay_waterlab_probe.gd"
        base=repo/"tools/admission_003/performance_purge_007/gameplay_probe.gd"
        require(blob(owner)==OWNER_BLOB and blob(helper)==HELPER_BLOB and blob(base)==BASE_BLOB,
                "Declared original/additive control source differs")
        support_hashes={str(path):runner.sha256(path) for path in (owner,helper,base,Path(__file__),HERE/"render/read_waterlab_controls.py")}
        report["control_source_sha256"]=support_hashes
        discovered=runner.discover_cases()
        selected=[]
        for name in (*NAMES,OWNER):
            matches=[case for case in discovered if case.name==name]
            require(len(matches)==1,"Missing or duplicated original registration: "+name)
            selected.extend(matches)
        main_cases=original.select_cases("main","windows",discovered)
        require(len(main_cases)==1 and main_cases[0].name=="test_cumulative_mechanical_workbench"
                and main_cases[0].requires_display and main_cases[0].timeout==600,
                "Original Main60 selection differs")
        main_command=runner.case_command(str(godot),main_cases[0])
        require("--headless" not in main_command and "opengl3_angle" in main_command
                and "gl_compatibility" in main_command,"Original Main60 command lacks actual ANGLE")
        retirement=next(case for case in selected if case.name=="test_workbench_response_retirement")
        owned=replace(retirement,name=retirement.name+"_production_owned",
                      flags=(*retirement.flags,"--","--rapier-production-owned"))
        original_cases=[runner.Case("import",("--editor","--quit"),
                            runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0),
                        *selected[:-1],owned,*main_cases,selected[-1]]
        water_cases=[runner.Case("water007_"+str(index)+"_"+fixture,
                       ("--rendering-driver","opengl3_angle","--resolution","1920x1080",
                        "--script",str(helper),"--","--workbench"),600.0,3.0,requires_display=True)
                     for index,(fixture,rgba) in enumerate(WATERLAB)]
        report["plan"]=[runner.case_dict(case) for case in (*original_cases,*water_cases)]
        contexts=runner.architecture_context.prepare_contexts(original_cases,output)
        prior=[]
        cleanup=runner.execution_policy.godot_process_cleanup_seconds()
        report["admission"]={"allowance_seconds":ALLOWANCE,"original_cleanup_seconds":cleanup,
                             "final_metadata_reserve_seconds":300,"evidence_reserve_seconds":120,
                             "origin":"Before source/runtime preparation and the original import"}
        parent_env={key:value for key,value in os.environ.items()
                    if not key.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
        def environment(label):
            env=original.fresh_environment(output/"profiles",label,parent_env)
            env.update(CYBERSAND_SOURCE_REVISION=APP_SOURCE,CYBERSAND_CI_WATCHDOG_SCALE="1",
                       GODOT_SILENCE_ROOT_WARNING="1",
                       **runner.native_qualification_environment(NATIVE_SHA,APP_SOURCE))
            return env
        def execute(case,directory,env,role="case"):
            require(ALLOWANCE-(time.monotonic()-began)>=case.timeout+cleanup+300+120,
                    "Incomplete: full next original clock, cleanup and evidence do not fit")
            directory.mkdir()
            kwargs=runner.context_case_kwargs(case,contexts,prior)
            kwargs.pop("env",None)
            env.update(contexts.get(case.name,{}))
            record,failed=runner.run_case(str(godot),case,directory,role,env=env,**kwargs)
            prior.append(record)
            return {"case":runner.case_dict(case),"process":record,"failed":failed,
                    "raw_directory":directory.relative_to(output).as_posix(),
                    "log_sha256":runner.sha256(directory/record["log"])}
        save()
        for index,case in enumerate(original_cases):
            directory=output/(str(index).zfill(2)+"-"+case.name)
            env=environment(str(index))
            if case.name=="test_cumulative_mechanical_workbench":
                env.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(directory/"installed-world.json"),
                           CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
                           CYBERSAND_CUMULATIVE_CAPTURE=str(directory/"captures"))
            if case.name==OWNER:
                env["CYBERSAND_007_WATERLAB_LIFECYCLE_OUTPUT"]=str(directory/"observed.json")
            entry=execute(case,directory,env,"preflight" if index==0 else "case")
            report["cases"].append(entry)
            if not entry["failed"]:
                try:
                    if case.name=="test_cumulative_mechanical_workbench":
                        ready=json.loads((directory/"installed-world.json").read_text(encoding="utf-8"))
                        raw=(directory/entry["process"]["log"]).read_text(encoding="utf-8",errors="replace")
                        entry["installed_world"]=ready
                        entry["installed_world_raw_rows"]=original.validate_readiness_log(raw,ready,"default","main")
                        entry["variant_scope"]=original.validate_installed_world(ready,"default","main")
                    elif case.name==OWNER:
                        report["owner_lifecycle"]=entry["owner_lifecycle"]=validate_owner(directory/"observed.json",repo,runner)
                except Exception as error:
                    entry["failed"]=True
                    entry["reader_error"]=type(error).__name__+": "+str(error)
            save()
            if index==0 and entry["failed"]:
                raise ValueError("Original import failed; no application population was claimed")

        # Only this declared observer is added, after the original source/fixture
        # population. No tracked file is replaced and discovery is not rerun.
        overlay=repo/"godot/mission007/gameplay_probe.gd"
        require(not overlay.exists() and not overlay.parent.exists(),
                "Additive observer destination is not pristine")
        overlay.parent.mkdir()
        shutil.copyfile(base,overlay)
        overlay_hash=runner.sha256(base)
        require(runner.sha256(overlay)==overlay_hash,"Additive base observer copy differs")
        inventory={"schema":"cybersand007.application-control-input-inventory.v1",
            "scope":"Exact source checkout plus declared supplemental observer; not a portable package",
            "source_commit":APP_SOURCE,"source_tree":APP_TREE,
            "engine":{"Godot_v4.7-stable_win64.exe":{"sha256":engine["runtime_sha256"]}},
            "runtime":{"native":{"sha256":NATIVE_SHA}},
            "files_sha256":{relative:runner.sha256(repo/relative) for relative in (
                "godot/scripts/main.gd","godot/mission007/gameplay_probe.gd",
                "godot/scripts/water_experiment_profiles.gd","godot/scripts/water_feel_scenarios.gd",
                "godot/scripts/water_experiment_panel.gd")}}
        write(output/"waterlab-control-inputs.json",inventory)
        report["supplemental_observer"]={"source":APP_SOURCE,"git_blob":BASE_BLOB,
            "sha256":overlay_hash,"destination":"godot/mission007/gameplay_probe.gd",
            "production_source_replaced":False}
        for index,((fixture,rgba),case) in enumerate(zip(WATERLAB,water_cases)):
            directory=output/("waterlab-"+str(index).zfill(2)+"-"+fixture+("-rgba" if rgba else "-paired"))
            env=environment("waterlab-"+str(index))
            treatment={**WATER_ENVIRONMENT,"CYBERSAND_PALETTE_RGBA_CACHE":"1" if rgba else "0"}
            env.update(treatment)
            env.update(CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",CYBERSAND_EMISSION_REUSE_TRACE="0",
                       CYBERSAND_007_ARM="selected-007",
                       CYBERSAND_007_PROFILE="waterlab-rgba" if rgba else "waterlab-paired",
                       CYBERSAND_007_FIXTURE=fixture,CYBERSAND_007_VIEW="source-default",
                       CYBERSAND_007_SECONDS="10",CYBERSAND_007_WORKERS="1",
                       CYBERSAND_007_OUTPUT=str(directory))
            entry=execute(case,directory,env)
            entry.update(fixture=fixture,rgba=rgba,status="FAIL")
            write(directory/"configuration.json",{"fixture":fixture,"rgba":rgba,
                  "expected_environment":treatment,"source":APP_SOURCE,"compiled_source":COMPILED_SOURCE})
            if not entry["failed"]:
                try:
                    checked=reader.read_case(directory,inventory,runner.sha256(helper),fixture,rgba,treatment,10,
                                             expected_source=APP_SOURCE,expected_tree=APP_TREE)
                    write(directory/"control-readback.json",checked)
                    entry.update(checked)
                except Exception as error:
                    entry["failed"]=True
                    entry["reader_error"]=type(error).__name__+": "+str(error)
            report["waterlab_cases"].append(entry)
            save()
        report["waterlab_comparison"]=reader.compare_cases(report["waterlab_cases"])
        require(len(report["cases"])==len(original_cases) and len(report["waterlab_cases"])==4,
                "Declared application population did not complete")
        require(not any(row["failed"] for row in (*report["cases"],*report["waterlab_cases"])),
                "A declared original or supplemental application control failed")
        report["status"]="passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    finally:
        try:
            if overlay_hash is not None:
                require(overlay is not None and overlay.is_file() and runner.sha256(overlay)==overlay_hash,
                        "Declared observer changed during execution")
                overlay.unlink()
                overlay.parent.rmdir()
                report["supplemental_observer"]["removed_before_original_source_guard"]=True
            if before is not None:
                require(all(Path(path).is_file() and runner.sha256(Path(path))==digest
                            for path,digest in support_hashes.items()),"Control source changed")
                with windows.metadata_budget():
                    after=state(repo,candidate,original,custody,publication)
                report["after"]=after
                report["source_runtime_unchanged"]=after==before
                require(report["source_runtime_unchanged"],"Original source/runtime custody changed")
        except Exception as error:
            report["status"]="failed"
            report["errors"].append("Final custody: "+type(error).__name__+": "+str(error))
        report["seconds"]=time.monotonic()-began
        save()
    print("WATER_TRANSITION_APPLICATION_007 "+json.dumps({key:report[key] for key in
          ("source","compiled_source","native_sha256","status","errors")}),flush=True)
    return int(report["status"]!="passed")

if __name__=="__main__":
    raise SystemExit(main())
