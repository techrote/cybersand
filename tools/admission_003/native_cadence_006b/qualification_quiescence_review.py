#!/usr/bin/env python3
"""Independent GDS quiescence source and retained local result reconciliation.

This performs no Godot execution. The local direct-subprocess observations,
the newly published GDS application and the genuine native producer remain
three explicitly different identities.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re

import qualification_production_custody as producer
import qualification_production_replay as production
import qualification_read_application as original
import qualification_scientific_join as science

COMPILED=producer.SOURCE
APPLICATION="33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
APPLICATION_TREE="34e51a3c188ea547bb4b67a899bc397b8092d175"
EXECUTED="011fd93ae861f56dea075a405c91184202ea966c"
EXECUTED_TREE="9add69d2b798e2edc4d2d93ff8e0e6aa9c117604"
REVIEWED="ebfe5938d187a5d1968a43f007b5149ee436ce88"
WORKER="godot/scripts/simulation_worker.gd"
WORKER_SHA="8550cf763f95976e333d5f65c716af4532762cabf2112ccc2e94a768c859c3c3"
READER_SOURCE="a510806e9"
TOOLS=production.TOOLS
require,sha,load=producer.require,producer.sha,producer.load
ORIGINALS=("test_workbench_paused_step_intent","test_workbench_paused_step_adoption",
    "test_workbench_step_completion_admission","test_workbench_step_material_completion",
    "test_render_cadence_contract","test_render_cadence_worker","test_workbench_wave")


def function(text,name):
    match=re.search(r"(?m)^func "+re.escape(name)+r"\(",text)
    require(match is not None,"Missing reviewed original function: "+name)
    lines=text[match.start():].splitlines(keepends=True)
    result=[]
    for index,line in enumerate(lines):
        if index and line.strip() and not line[0].isspace():break
        result.append(line)
    return "".join(result).rstrip()


def source_join(repo,science_path):
    joined=load(science_path)
    require(joined["source"]=={"commit":APPLICATION,"tree":APPLICATION_TREE}
        and not joined["changed_direct_scientific_inputs"] and not joined["changed_native_kernel_inputs"]
        and not joined["changed_canonical_runtime_pointers"]
        and joined["participation_normalized"] is False and joined["authorization_broadened"] is False
        and joined["four_observed_participation_differences"]==science.PARTICIPATION,
        "Fresh GDS scientific source/result join differs")
    worker=science.git(repo,"show",APPLICATION+":"+WORKER)
    require(hashlib.sha256(worker).hexdigest()==WORKER_SHA
        and all(science.git(repo,"show",s+":"+WORKER)==worker for s in (EXECUTED,REVIEWED)),
        "Reviewed, actually executed and published GDS worker differ")
    old=science.git(repo,"show",COMPILED+":"+WORKER).decode()
    new=worker.decode()
    protected=("try_queue_paused_step","_paused_step_inputs_idle_locked","_paused_step_cell_only",
        "_check_paused_step_owner","_finish_paused_step","_publish_paused_step_locked",
        "_paused_step_completion_matches_locked","paint_queue","_worker_loop_body")
    preserved={}
    for name in protected:
        before,after=function(old,name),function(new,name)
        require(before==after,"Protected original owner/Step function changed: "+name)
        preserved[name]=hashlib.sha256(before.encode()).hexdigest()
    require('_paused_step_quiescence_enabled: bool = OS.get_environment("CYBERSAND_NATIVE_STEP_QUIESCENCE") == "1"' in new,
        "Default-OFF quiescence selector differs")
    require(function(old,"_publish_snapshot").replace(
        "\t_published_snapshot = snapshot\n", "\t_published_snapshot = _paused_step_quiescent_successor_locked(snapshot,completion_cell_only)\n")
        ==function(new,"_publish_snapshot"),"Original snapshot path changed beyond final copied-status successor")
    helper=function(new,"_paused_step_quiescent_successor_locked")
    require(not re.search(r"\b_world\s*\.",helper) and not re.search(r"\b_workbench_pause_ack_serial\s*=(?!=)",helper),
        "Quiescent helper added native access or pause-ACK mutation")
    compiled={}
    for source in (COMPILED,EXECUTED,APPLICATION):
        values=science.content_inventory(repo,source,("native/include","native/src","godot/native_extension"))
        compiled[source]={p:r["sha256"] for p,r in values.items() if Path(p).suffix in producer.CPP}
    require(len(compiled[COMPILED])==157 and compiled[COMPILED]==compiled[EXECUTED]==compiled[APPLICATION],
        "GDS follow-up changed genuine native input population")
    populations={}
    for name,scopes,count in (("native_physical_kernels",("native/include","native/src"),117),
        ("original_native_tests",("native/tests",),124),("original_godot_tests",("godot/tests",),959),
        ("original_derived_state",("tools/simulation_qualification",),11)):
        base=science.tree_inventory(repo,science.BASE,scopes)
        require(len(base)==count,"Original protected population differs")
        for source in (COMPILED,EXECUTED,APPLICATION):
            observed=science.tree_inventory(repo,source,scopes)
            require(all(observed.get(p)==value for p,value in base.items()),"Original protected body changed: "+name)
        populations[name]={"count":count,"all_original_entries_unchanged":True,
            "original_inventory_sha256":hashlib.sha256(science.encoded(base)).hexdigest()}
    base_godot=science.tree_inventory(repo,COMPILED,("godot",))
    new_godot=science.tree_inventory(repo,APPLICATION,("godot",))
    changed=[p for p,value in base_godot.items() if new_godot.get(p)!=value]
    prior_probe="godot/tests/probe_native_cadence_step_boundaries.gd"
    require(changed==[WORKER,prior_probe],"Existing application inputs changed beyond reviewed worker and additive probe")
    old_probe=science.git(repo,"show",COMPILED+":"+prior_probe)
    expected_probe=old_probe.replace(
        b'mode in ["native_inner_poll","interruptible_sliced_deadline"]',
        b'mode in ["native_inner_poll","interruptible_sliced_deadline","interruptible_remaining_deadline"]')
    require(old_probe!=expected_probe and science.git(repo,"show",EXECUTED+":"+prior_probe)==old_probe
        and science.git(repo,"show",APPLICATION+":"+prior_probe)==expected_probe,
        "Observer candidate-selector change exceeds exact additive allowlist")
    return {"reviewed_source":REVIEWED,"executed_application":EXECUTED,"executed_tree":EXECUTED_TREE,
        "published_application":APPLICATION,"published_tree":APPLICATION_TREE,
        "genuine_compiled_source":COMPILED,"native_inputs":compiled[COMPILED],
        "worker_sha256":WORKER_SHA,"preserved_original_functions":preserved,"protected_populations":populations,
        "changed_existing_Godot_files_from_02ee":changed,"fresh_scientific_join_sha256":sha(science_path),
        "additive_probe_allowlist":"Only adds interruptible_remaining_deadline to candidate-arm validation; actual local quiescence arms remain observation/published_poll",
        "scientific_authorization":science.OWNER_SCOPE,"four_participation_differences":science.PARTICIPATION,
        "source_review":"Final mailbox mutex; current copied owner/control/paint/generation/lease/input fences; new immutable metadata successor; original physical/image packet retained; no tick, World access, pause-ACK advancement or predecessor mutation"}


def main(args):
    require(not args.output.exists(),"Refusing to overwrite independent quiescence evidence")
    repo,base,app=args.repo.resolve(),args.local_evidence.resolve(),args.local_application.resolve()
    joined=source_join(repo,args.scientific_join)
    fixed,helpers=production.helpers(args.application_root.resolve(),repo)
    original_report=load(base/"qualification.json")
    require(original_report["schema"]=="cybersand.006b.step-quiescence-local.v1"
        and original_report["passed"] is True and original_report["source_revision"]==EXECUTED
        and original_report["source_tree"]==EXECUTED_TREE and original_report["compiled_input_source"]==COMPILED
        and original_report["compiled_input_diff"]=="", "Local executed/source/compiled identity differs")
    identities=original_report["identities"]
    require(len(identities)==11,"Local selected source/runtime witness population differs")
    genuine=load(args.producer_receipt)
    require(genuine["source"]==COMPILED and genuine["tree"]==producer.TREE and genuine["status"]=="GENUINE_PRODUCERS_JOINED",
        "Independent genuine producer receipt differs")
    binaries={"engine":(producer.ENGINES["linux"]["runtime_sha256"],144186224),
        "native":(genuine["linux_native_sha256"],genuine["linux_native_bytes"]),
        "rapier":(genuine["linux_rapier_sha256"],117219088)}
    historical_sources={}
    for name,row in identities.items():
        path=Path(row["path"])
        if name in binaries:
            require((row["sha256"],row["bytes"])==binaries[name] and path.is_file()
                and sha(path)==row["sha256"] and path.stat().st_size==row["bytes"],"Pinned local runtime differs")
        else:
            require(path.is_relative_to(app),"Local source witness escaped application")
            expected=science.git(repo,"show",EXECUTED+":"+path.relative_to(app).as_posix())
            require(hashlib.sha256(expected).hexdigest()==row["sha256"] and len(expected)==row["bytes"],
                "Local selected source differs from actual011fd")
            historical_sources[name]={"executed_git_source":EXECUTED,"executed_sha256":row["sha256"],
                "current_worktree_still_identical":path.is_file() and sha(path)==row["sha256"],
                "scope":"Historical exact Git bytes plus all per-process before/after witnesses; later worktree edits are not relabelled as original execution"}
    expected_labels=["quiescence-contract",*ORIGINALS,*[f"step-{i}-"+("quiescent" if i in (1,2) else "reference") for i in range(4)]]
    require([r["label"] for r in original_report["rows"]]==expected_labels,"Local complete executed population differs")
    source_hashes={k:v["sha256"] for k,v in identities.items()}
    controls=[];originals=[]
    for index,row in enumerate(original_report["rows"]):
        require(row["passed"] is True and type(row["returncode"]) is int and row["returncode"]==0
            and row["timed_out"] is False and row["diagnostic_error"] is False
            and row["identities_before"]==row["identities_after"]==source_hashes,"Local process failed or selected input bytes changed")
        enabled=index<8 or index in (9,10)
        require(row["environment"]=={"CYBERSAND_NATIVE_CADENCE_MODE":"published_poll","CYBERSAND_NATIVE_OWNER_POLICY":"normal",
            "CYBERSAND_NATIVE_STEP_QUIESCENCE":"1" if enabled else "0","CYBERSAND_SOURCE_REVISION":EXECUTED,
            "CYBERSAND_006B_OBSERVER_SOURCE":EXECUTED},"Local selector/source attribution changed")
        command=row["command"]
        require(command[:5]==[identities["engine"]["path"],"--headless","--path",str(app/"godot"),"--script"],
            "Local command escaped witnessed application/engine")
        log=base/(row["label"]+".log")
        require(sha(log)==row["log_sha256"],"Local log changed")
        text=log.read_text(errors="strict")
        case_name=row["label"] if index<8 else "test_native_cadence_step_boundaries"
        require(not fixed.runner.case_diagnostic_error(case_name,text,0)
            and not re.search(r"\bSKIP(?:PED)?\b",text,re.I),"Original diagnostic policy rejects local log")
        if index==0:
            require(command[5:]==["res://tests/probe_native_step_quiescence_contract.gd"] and row["timeout_seconds"]==60,
                "Local controlled-case command/bound changed")
            record=original.embedded(text,"NATIVE_STEP_QUIESCENCE_CONTRACT_RESULT ")
            require(type(record["checks"]) is int and record["checks"]==600
                and type(record["failures"]) is int and record["failures"]==0,"Complete controlled contract differs")
            controls.append({"checks":600,"log_sha256":sha(log),"scope":"Copied-value actual protocol; no native physical work credit"})
        elif index<8:
            require(command[5:]==[f"res://tests/{row['label']}.gd"] and row["timeout_seconds"]==300,
                "Local original-body command/bound changed")
            if row["label"]=="test_render_cadence_contract":
                parsed=original.embedded(text,"RENDER_CADENCE_CONTRACT_RESULT ")
                require(parsed=={"checks":65,"failures":[],"observations":8,"platform":"Linux"},"Original render contract population differs")
            else: parsed=original.case_result(row["label"],text,binaries["native"][0],"Linux")
            originals.append({"name":row["label"],"result":parsed,"log_sha256":sha(log),"local_timeout_seconds":300,
                "elapsed_seconds":row["elapsed_seconds"],"original_source_body_unchanged":True})
    reader_path=args.reader_root.resolve()/TOOLS/"scheduler_read_quiescence.py"
    require(sha(reader_path)==hashlib.sha256(science.git(repo,"show",READER_SOURCE+":"+TOOLS+reader_path.name)).hexdigest(),
        "Additive metadata reader differs from reviewed source")
    spec=importlib.util.spec_from_file_location("_006b_independent_quiescence_values",reader_path)
    reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
    step=reader.load_reader(args.step_reader.resolve())
    abba=[]
    for i,row in enumerate(original_report["rows"][8:]):
        raw=base/(row["label"]+".json");document=step.strict_json(raw.read_text())
        enabled=i in (1,2)
        require(document["probe_sha256"]==identities["probe"]["sha256"]
            and document["worker_observer_sha256"]==identities["observer"]["sha256"]
            and document["observer_source_revision"]==EXECUTED and document["platform"]=="Linux"
            and document["display_server"]=="headless" and document["render_hz"]==1
            and document["workers_requested"]==1 and document["steps_per_phase_requested"]==64,
            "Actual local Step observer recipe differs")
        require(row["timeout_seconds"]==180 and row["command"][5:]==[
            "res://tests/probe_native_step_quiescence_application.gd","--",f"--006b-output={raw}",
            f"--006b-execution={document['execution_id']}","--006b-step-count=64","--006b-workers=1",
            "--006b-render-hz=1","--006b-arm=observation"],"Local Step command/work changed")
        parsed=reader.validate(document,enabled,step,EXECUTED)
        retained=load(base/f"quiescence-readback-{i}.json")
        require(retained==parsed,"Retained local quiescence value replay differs")
        abba.append({"raw_sha256":sha(raw),"enabled":enabled,"readback":parsed,
            "elapsed_seconds":row["elapsed_seconds"],"original_log_sha256":row["log_sha256"]})
    require(len({r["readback"]["actual_work_identity_sha256"] for r in abba})==1,"Local ABBA physical/image/native work differs")
    result={"schema":"cybersand.006b.independent-quiescence-source-local-review.v1","status":"PASS",
        "reader_sha256":sha(Path(__file__)),"source_join":joined,"actual_local_report_sha256":sha(base/"qualification.json"),
        "independent_genuine_producer_receipt_sha256":sha(args.producer_receipt),"selective_local_inputs":identities,
        "strict_Step_reader_sha256":sha(args.step_reader),"quiescence_metadata_reader_sha256":sha(reader_path),
        "historical_source_witnesses":historical_sources,
        "frozen_original_helpers":helpers,"controls":controls,"original_body_results":originals,"abba":abba,
        "actual_local_steps":512,"new_application_source_build_claimed":False,"original_observations_modified":False,
        "new_Godot_execution_performed":False,"source_approval":"Default-OFF reviewed GDS successor, separate from native scheduling modes",
        "limits":["Local runner witnesses 11 selected source/runtime inputs, not a clean complete 2010-input application checkout",
            "Local runner records selected environment overrides and inherits other host environment; no complete environment-custody claim",
            "Local original-body runs used direct subprocess supervision and 300-second ceilings; no original-supervisor/literal-watchdog campaign credit",
            "Local Step render_hz1 is separate from the earlier pinned render_hz60 policy campaign",
            "Controlled 600-check protocol does not execute physical work",
            "Post-clone stamps are a partial locked-tail observation, not total allocation or mutex-hold cost",
            "Actual hosted Windows follow-up remains separately qualified; neither default selection nor original Mature acceptance is inferred"]}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":"PASS","local_steps":512,"original_bodies":7,"controlled_checks":600,"sha256":sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","local-evidence","local-application","application-root","reader-root","step-reader","scientific-join","producer-receipt","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
