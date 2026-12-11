#!/usr/bin/env python3
"""Bounded pause-publication follow-up retaining exact8eed observations.

Only the reviewed common ACK export and additive owner observations differ.
The eight original application passes remain source8eed evidence, whose parser
and four pause failures are retained. The successor runs the owner fixture,
two original pause/Step controls and the unchanged four public WaterLab cells.
Original runtime/source/readers retain authority; no native rebuild is made.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import sys
import time

HERE = Path(__file__).resolve().parent
APP_SOURCE = "311da0ce40a1f18a0913cead9e554f1f259e0502"
APP_TREE = "40a3a1639493967862c950aaf5d8a23217368def"
GODOT_TREE = "de1dcdf3ee69ec53a7a8df2efb0e0b409a37e31e"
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
OWNER_BLOB = "b69e656e04bdd76e1b1c00f1dd81a96b4a50195b"
PREPARE_BLOB = "e3aaf4102db3302f2697b13e4d8e5faf7e5c06a1"
ALLOWANCE = 9000.0
NAMES = ("test_workbench_paused_step_intent", "test_workbench_step_completion_admission")
PREVIOUS_SOURCE = "8eed45faa2033888e109a1a907e84950cec386f6"
PREVIOUS_TREE = "9c38075f3ed762ff246de1948956bdb9801c70ed"
PREVIOUS_GODOT_TREE = "9239816519d61fb53ce59486864abb722cddeb04"
PREVIOUS_ARTIFACT = 16485171874
PREVIOUS_ARCHIVE_BYTES = 10600402
PREVIOUS_ARCHIVE_SHA = "5574ab430d114ca217f29ce27927d60278cc10416dd24aac78290ce3c8975aa9"
PREVIOUS_MEMBER = "application-control/control.json"
PREVIOUS_CONTROL_BYTES = 639613
PREVIOUS_CONTROL_SHA = "86bb35bef4d73df6e7e4d3ed6cbf4fbfa477b7f11f98660e0b77d4dfea186e3a"
PREVIOUS_PASSES = (
    "import", "test_water_feel_controller", "test_render_world_generation",
    "test_workbench_step_completion_admission", "test_workbench_response_retirement",
    "test_liquid_water_reference_body", "test_cumulative_mechanical_scene_lifecycle",
    "test_workbench_response_retirement_production_owned", "test_cumulative_mechanical_workbench",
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


def retained_previous(path, archive, repo, prepared, original, output):
    """Authenticate prior raw evidence without promoting its failed application."""
    require(archive.stat().st_size==PREVIOUS_ARCHIVE_BYTES
            and prepared.sha(archive)==PREVIOUS_ARCHIVE_SHA,"Prior original archive differs")
    require(path.stat().st_size==PREVIOUS_CONTROL_BYTES
            and prepared.sha(path)==PREVIOUS_CONTROL_SHA,"Prior original control receipt differs")
    previous=json.loads(path.read_text(encoding="utf-8"))
    require(previous["schema"]=="cybersand007.water-transition-application-controls.v1"
            and previous["source"]==PREVIOUS_SOURCE and previous["source_tree"]==PREVIOUS_TREE
            and previous["godot_tree"]==PREVIOUS_GODOT_TREE
            and previous["compiled_source"]==COMPILED_SOURCE and previous["native_sha256"]==NATIVE_SHA
            and previous["status"]=="failed" and previous["source_runtime_unchanged"] is True
            and previous["original_tests_unchanged"] is True
            and previous["original_watchdogs_unchanged"] is True
            and previous["native_build_in_consumer"] is False
            and previous["before"]==previous["after"],"Prior source/failure/custody scope differs")
    prior_custody=previous["before"]["full_native_input_custody"]
    require(prior_custody["ok"] is True and prior_custody["inputs"]==163
            and prior_custody["candidate_source"]==PREVIOUS_SOURCE
            and prior_custody["build_source"]==COMPILED_SOURCE
            and previous["before"]["native"]["runtime_sha256"]==NATIVE_SHA,
            "Prior full163/native identity differs")
    cases=previous["cases"]
    require([row["case"]["name"] for row in cases]==[*PREVIOUS_PASSES,OWNER],
            "Prior original and failed-owner population differs")
    for row in cases:
        directory=(path.parent/row["raw_directory"]).resolve(strict=True)
        require(directory.is_relative_to(path.parent.resolve()),"Prior raw path escaped its archive")
        log=directory/row["process"]["log"]
        require(log.is_file() and prepared.sha(log)==row["log_sha256"],
                "Prior original raw log differs: "+row["case"]["name"])
    for row in cases[:-1]:
        process=row["process"]
        require(row["failed"] is False and process["returncode"]==0
                and process["natural_completion"] is True and process["status"]=="passed"
                and process["skip_messages"]==[],"Prior original process did not pass naturally")
    require(cases[-1]["failed"] is True and cases[-1]["process"]["status"]=="failed",
            "Prior owner parser failure was not preserved")
    water=previous["waterlab_cases"]
    require(len(water)==4 and all(row["failed"] is True and row["status"]=="FAIL" for row in water)
            and [(row["fixture"],row["rgba"]) for row in water]==list(WATERLAB),
            "Prior four failed WaterLab cells were not preserved")
    main=cases[-2]
    main_raw=(path.parent/main["raw_directory"]/main["process"]["log"]).read_text(encoding="utf-8",errors="replace")
    require(original.validate_readiness_log(main_raw,main["installed_world"],"default","main")
            ==main["installed_world_raw_rows"]
            and original.validate_installed_world(main["installed_world"],"default","main")==main["variant_scope"],
            "Retained original Main60 reader result differs")
    paths=["godot/scripts/simulation_worker.gd","godot/tests/"+OWNER+".gd"]
    changed=prepared.git(repo,"diff","--name-only",PREVIOUS_SOURCE,APP_SOURCE).decode().splitlines()
    require(changed==paths,"Successor is not the reviewed two-file correction")
    expected_blobs={
        paths[0]:("4622872c203d67e1370edea9654f9ab7bcf1a874","ab22c11d87f48c7aac584987ba4f24437450e7f2"),
        paths[1]:("6650b7e63c425bf19aca38c9037241c6303f7111",OWNER_BLOB)}
    for relative,(old,new) in expected_blobs.items():
        require(prepared.git(repo,"rev-parse",PREVIOUS_SOURCE+":"+relative).decode().strip()==old
                and prepared.git(repo,"rev-parse",APP_SOURCE+":"+relative).decode().strip()==new,
                "Reviewed successor blob differs")
    old_worker=prepared.git(repo,"show",PREVIOUS_SOURCE+":"+paths[0]).decode()
    new_worker=(repo/paths[0]).read_text(encoding="utf-8")
    addition='\t\t# The existing frame-pause ticket also belongs to admitted Water/Lab Worlds.\n\t\t"workbench_pause_ack_serial":_workbench_pause_ack_serial,\n'
    anchor='\t\tsnapshot.lab_context["workbench_step_serial"] = _workbench_step_serial\n'
    legacy='\t\tsnapshot.lab_context["workbench_pause_ack_serial"] = _workbench_pause_ack_serial\n'
    require(new_worker.count(addition)==1 and new_worker.count(anchor)==1
            and new_worker.replace(addition,"",1).replace(anchor,anchor+legacy,1)==old_worker,
            "Exact worker reversal no longer restores the original entire source")
    retained=output/"retained-8eed";retained.mkdir()
    shutil.copyfile(path,retained/"control.json")
    patch=prepared.git(repo,"diff","--no-ext-diff",PREVIOUS_SOURCE,APP_SOURCE,"--",*paths)
    (retained/"reviewed-successor.patch").write_bytes(patch)
    return {"scope":"Retained observations executed only on source8eed; not newly executed on the successor",
            "source":PREVIOUS_SOURCE,"source_tree":PREVIOUS_TREE,"status":"failed",
            "compiled_source":COMPILED_SOURCE,"native_sha256":NATIVE_SHA,
            "artifact":PREVIOUS_ARTIFACT,"archive_bytes":PREVIOUS_ARCHIVE_BYTES,
            "archive_sha256":PREVIOUS_ARCHIVE_SHA,"control_member":PREVIOUS_MEMBER,
            "control_bytes":PREVIOUS_CONTROL_BYTES,"control_sha256":PREVIOUS_CONTROL_SHA,
            "raw_control_copy":"retained-8eed/control.json",
            "original_import_pass":cases[0],"original_application_passes":cases[1:-1],
            "failed_owner":cases[-1],"failed_waterlab_cases":water,
            "original_main60_reader_rechecked":True,
            "source_equivalence":{"changed_paths":changed,"git_blobs":expected_blobs,
                "patch_sha256":hashlib.sha256(patch).hexdigest(),
                "worker_exact_reversal":True,"main_native_shader_changes":False,
                "scope":"Only reviewed common ACK export and additive observer corrections; full163 independently verified"}}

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
    body=raw["records"][-1]
    actual=body["actual"]
    require(all(type(body[key]) is int for key in (
        "reference_body_count","native_body_result_values","native_tick_before_play",
        "pause_request_before","pause_request_submitted")),"Actual owner numeric operands differ")
    require(body["reference_body_count"]==3 and body["native_body_result_values"]==27
            and actual["native_paint_state"]["tick"]>=body["native_tick_before_play"]+3
            and body["pause_request_submitted"]>body["pause_request_before"]
            and actual["pause_request_serial"]==body["pause_request_submitted"]
            and actual["snapshot_pause_ack_serial"]>=body["pause_request_submitted"]
            and actual["snapshot_paused"] is True and actual["native_paint_state"]["paused"] is True,
            "Actual native work/reference-body/fresh pause acknowledgement operands failed")
    return {"status":"passed","checks":raw["checks"],"phases":phases,
            "raw_sha256":runner.sha256(path),"retained_state_scope":raw["retained_state_scope"],
            "reference_body_and_pause_operands":body}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","inputs","native-artifact","previous-control","previous-archive","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    args=parser.parse_args()
    began=time.monotonic()
    repo=args.repo.resolve(strict=True);inputs=args.inputs.resolve(strict=True)
    candidate=args.native_artifact.resolve(strict=True);output=args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand007.water-transition-pause-followup.v1",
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
            report["retained_previous"]=retained_previous(args.previous_control.resolve(strict=True),
                args.previous_archive.resolve(strict=True),repo,prepared,original,output)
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
        for name in (OWNER,*NAMES):
            matches=[case for case in discovered if case.name==name]
            require(len(matches)==1,"Missing or duplicated original registration: "+name)
            selected.extend(matches)
        original_cases=[runner.Case("import",("--editor","--quit"),
                            runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0),
                        *selected]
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
            if case.name==OWNER:
                env["CYBERSAND_007_WATERLAB_LIFECYCLE_OUTPUT"]=str(directory/"observed.json")
            entry=execute(case,directory,env,"preflight" if index==0 else "case")
            report["cases"].append(entry)
            if not entry["failed"]:
                try:
                    if case.name==OWNER:
                        report["owner_lifecycle"]=entry["owner_lifecycle"]=validate_owner(directory/"observed.json",repo,runner)
                except Exception as error:
                    entry["failed"]=True
                    entry["reader_error"]=type(error).__name__+": "+str(error)
            save()
            if entry["failed"]:
                raise ValueError("Impacted prerequisite failed; subsequent public WaterLab cells are not run: "+case.name)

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
    print("WATER_TRANSITION_PAUSE_FOLLOWUP_007 "+json.dumps({key:report[key] for key in
          ("source","compiled_source","native_sha256","status","errors")}),flush=True)
    return int(report["status"]!="passed")

if __name__=="__main__":
    raise SystemExit(main())
