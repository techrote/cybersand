#!/usr/bin/env python3
"""Bounded original usable controls and a supplemental same-host copy observation."""
from __future__ import annotations
import argparse
import importlib.util
import json
import math
import os
from pathlib import Path
import shutil
import statistics
import sys
import time

HERE = Path(__file__).resolve().parent
BASE = "cb372da107f94e37d151ad29543889fec035fc38"
SOURCES = {
    BASE: "9d606375f66f302450c3b725839c341a6dc55152",
    "fde8bff68e47b4ceaea6da4c861491b4f8d8af7f": "159d3434c3a6b056aea1fcd406461a3685439ac9",
    "95016ffcb4cb6315a30498928ff9cd7ee1645e35": "dbf8919aa82bb04ae9a0c5b7e99236acf5950f46",
}
NAMES = ("test_usables", "test_physical_usables_runtime",
         "test_workbench_actor_equipment_extent", "test_workbench_actor_composition_native")
LIFECYCLE_NAMES = ("test_render_world_generation", "test_workbench_step_completion_admission",
                   "test_workbench_response_retirement", "test_cumulative_mechanical_scene_lifecycle")
RECEIPT = "5a7a07a300cfc3f0d730e90f14610aea4a1893d712c8a5e7044d0cbfc382ecb8"
ALLOWANCE = 9000.0
OWNERS = {"one":[0], "eight":[0,1,2,3,4,5,6,7],
          "sparse_high_ids":[0,63,64,127,255,4095]}

def require(value, message):
    if not value:
        raise ValueError(message)

def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    require(spec is not None and spec.loader is not None, "Missing helper: " + str(path))
    result = importlib.util.module_from_spec(spec)
    sys.modules[name] = result
    spec.loader.exec_module(result)
    return result

def install_inherited_inputs(repo, source, inputs, prepared):
    receipt_path = inputs / "qualification-inputs.json"
    require(prepared.sha(receipt_path) == RECEIPT, "Authenticated shared receipt changed")
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    require(receipt["source"] == BASE and receipt["tree"] == SOURCES[BASE]
            and receipt["status"] == "prepared_not_executed"
            and receipt["outer_sha256"] == prepared.OUTER_SHA
            and receipt["inner_sha256"] == prepared.INNER_SHA
            and receipt["immutable_files_verified"] == 1920, "Original producer custody differs")
    require(prepared.git(repo, "rev-parse", "HEAD").decode().strip() == source
            and prepared.git(repo, "rev-parse", "HEAD^{tree}").decode().strip() == SOURCES[source],
            "Experimental application source/tree differs")
    for path in prepared.RUNTIMES:
        literal = prepared.git(repo, "show", source + ":" + path)
        require(literal == prepared.git(repo, "show", BASE + ":" + path),
                "This experiment cannot change an original runtime pointer")
        pointer = prepared.POINTER.fullmatch(literal)
        require(pointer is not None, "Expected original LFS pointer: " + path)
        row = receipt["materialized_runtimes"][path]
        original = inputs / "runtimes" / path
        require(row["sha256"] == pointer[1].decode() and row["bytes"] == int(pointer[2])
                and prepared.sha(original) == row["sha256"]
                and original.stat().st_size == row["bytes"], "Actual original runtime bytes differ")
        target = repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(original, target)
    require(prepared.sha(inputs / "godot-4.7.zip") == receipt["engine_archive"]["sha256"],
            "Retained official engine archive changed")
    for name, expected in receipt["engine_dependencies"].items():
        require(Path(name).name == name and "/" not in name and "\\" not in name
                and name.lower().endswith(".dll"), "Unsafe dependency name")
        require(prepared.sha(inputs / "godot-4.7" / name) == expected,
                "Retained original engine dependency changed")
    return {"producer_receipt_sha256": RECEIPT, "producer_application_source": BASE,
            "actual_application_source": source, "runtime_pointers_identical": True,
            "native_build_performed": False}

def validate_probe(raw, source, observer, repo, runner, engine):
    require(raw["source"] == source and raw["failures"] == 0 and raw["checks"] > 0,
            "Supplemental control failed or used another source")
    require(raw["os"] == "Windows" and raw["engine_sha256"] == engine["runtime_sha256"]
            and raw["observer_sha256"] == runner.sha256(observer), "Actual engine/observer differs")
    require(raw["native_sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26",
            "Actual retained native bytes differ")
    for key, path in (("original_fixture_sha256","godot/tests/test_physical_usables_runtime.gd"),
                      ("usable_source_sha256","godot/scripts/usable_runtime.gd"),
                      ("physical_source_sha256","godot/scripts/physical_usable_runtime.gd"),
                      ("worker_source_sha256","godot/scripts/simulation_worker.gd")):
        require(raw[key] == runner.sha256(repo/path), "Actual controlled source differs: " + path)
    require(raw["advance_without_snapshot_available"] is (source != BASE),
            "Unexpected direct-advance API")
    require(raw["blocks_per_operation"] == 12 and raw["iterations_per_block"] == 64
            and len(raw["fixtures"]) == 3 and len(raw["raw_blocks"]) == 72,
            "Incomplete fixed-work copy population")
    by_fixture = {row["fixture"]: row for row in raw["fixtures"]}
    require(set(by_fixture) == set(OWNERS), "Fixture identity differs")
    for name, owners in OWNERS.items():
        fixture = by_fixture[name]
        require(fixture["owners"] == owners and fixture["raw_blocks"] == 24
                and fixture["native_solver_ticks_in_timed_window"] == 0,
                "Fixed native setup or copy-only scope differs")
        rows = [row for row in raw["raw_blocks"] if row["fixture"] == name]
        require(len(rows) == 24 and {(row["operation"],row["block"]) for row in rows}
                == {(op,n) for op in ("snapshot","worker_advance") for n in range(12)},
                "Missing/duplicate raw copy blocks")
        for row in rows:
            require(row["iterations"] == 64 and row["actor_rows"] == len(owners)
                    and row["expected_internal_actor_slots"] == owners[-1]+1
                    and row["ended_usec"]-row["started_usec"] == row["elapsed_usec"]
                    and row["state_sha256"] == fixture["state_sha256"]
                    and row["native_revision"] == fixture["native_revision"]
                    and type(row["elapsed_usec"]) in (int,float)
                    and math.isfinite(row["elapsed_usec"]) and row["elapsed_usec"] >= 0,
                    "Raw timing work or immutable physical-owner state differs")
    return {"checks":raw["checks"],"raw_blocks":72,
            "fixture_state_sha256":{name:row["state_sha256"] for name,row in by_fixture.items()},
            "scope":"Supplemental CPU copy/advance only; no gameplay or GPU inference"}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=Path,required=True)
    parser.add_argument("--expected-source",choices=tuple(SOURCES),required=True)
    parser.add_argument("--inputs",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--mode",choices=("controls","probe","lifecycle"),required=True)
    parser.add_argument("--campaign-started",type=float,required=True)
    parser.add_argument("--controls-receipt",type=Path)
    args = parser.parse_args()
    repo,inputs,output = args.repo.resolve(strict=True),args.inputs.resolve(strict=True),args.output.resolve()
    output.mkdir(parents=True,exist_ok=False)
    report = {"schema":"cybersand007.usable-copy-run.v1","source":args.expected_source,
              "source_tree":SOURCES[args.expected_source],"mode":args.mode,"status":"running",
              "original_tests_unchanged":True,"native_build":False,"physical_gpu_acceptance":False,
              "full_qualification":False,"cases":[],"errors":[]}
    def save():
        (output/"control.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    save()
    try:
        require(sys.platform=="win32","Actual Windows required")
        require(math.isfinite(args.campaign_started) and 0 <= args.campaign_started <= time.monotonic(),
                "Invalid shared campaign clock")
        adapter = load("usable007_retained", HERE/"run_main60_control.py")
        prepared = load("usable007_inputs", HERE/"prepare_hosted_controls.py")
        sys.path[:0] = [str(repo/"tools/ci"),str(repo/"tools/admission_003/completion_002/qualification")]
        import run_candidate_controls as original
        runner,windows = original.runner,original.windows
        require(runner.execution_policy.identity()["scale"] == 1.0,"Original deadlines require watchdog scale1")
        common=adapter.load_module("usable007_common",repo/"tools/wb_ergonomics/common.py")
        custody=adapter.load_module("usable007_custody",repo/"tools/cumulative_runtime_preflight/custody.py")
        for helper in (original,runner,windows,common,custody):
            require(Path(helper.__file__).resolve().is_relative_to(repo),"Wrong original helper source")
        with windows.metadata_budget():
            report["input_custody"]=install_inherited_inputs(repo,args.expected_source,inputs,prepared)
            before=adapter.retained_state(repo,args.expected_source,original,common,custody)
            godot,engine=windows.prepare_godot(inputs/"godot-4.7.zip")
        report.update(before=before,engine=engine,adapter_sha256=runner.sha256(Path(__file__)))
        if args.mode in ("controls","lifecycle"):
            require(args.mode!="lifecycle" or args.expected_source=="95016ffcb4cb6315a30498928ff9cd7ee1645e35",
                    "The additional lifecycle population is C2-only")
            selected_names=NAMES if args.mode=="controls" else LIFECYCLE_NAMES
            discovered=runner.discover_cases()
            cases=[]
            for name in selected_names:
                found=[case for case in discovered if case.name==name]
                require(len(found)==1,"Original focused registration differs")
                cases.extend(found)
            cases.insert(0,runner.Case("import",("--editor","--quit"),
                                      runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0))
        else:
            require(args.controls_receipt is not None,"Prior original controls receipt is required")
            controls=json.loads(args.controls_receipt.read_text(encoding="utf-8"))
            require(controls["status"]=="passed" and controls["source"]==args.expected_source
                    and controls["mode"]=="controls"
                    and [row["case"]["name"] for row in controls["cases"]]==["import",*NAMES],
                    "Supplemental timing requires complete original controls on this exact source")
            observer=HERE/"copy_snapshot_probe.gd"
            require(observer.is_file() and not observer.resolve().is_relative_to(repo),
                    "Supplemental observer must remain outside the exact application checkout")
            cases=[runner.Case("usable007_copy",("--script",str(observer)),1200.0,3.0)]
        contexts=runner.architecture_context.prepare_contexts(cases,output)
        results=[]
        base={key:value for key,value in os.environ.items()
              if not key.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
        cleanup=runner.execution_policy.godot_process_cleanup_seconds()
        report["admission"]={"shared_started":args.campaign_started,"allowance_seconds":ALLOWANCE,
                             "original_cleanup_seconds":cleanup,"evidence_reserve_seconds":120}
        report["plan"]=[runner.case_dict(case) for case in cases]
        save()
        for index,case in enumerate(cases):
            remaining=ALLOWANCE-(time.monotonic()-args.campaign_started)
            require(remaining>=case.timeout+cleanup+120,
                    "Incomplete: original full case/cleanup cannot fit shared campaign budget")
            directory=output/(str(index).zfill(2)+"-"+case.name);directory.mkdir()
            env=original.fresh_environment(output/"profiles",str(index),base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source,CYBERSAND_CI_WATCHDOG_SCALE="1",
                       GODOT_SILENCE_ROOT_WARNING="1",
                       **runner.native_qualification_environment(adapter.NATIVE_SHA256,args.expected_source))
            if args.mode=="probe":env["CYBERSAND_007_COPY_OUTPUT"]=str(directory/"observed.json")
            process,failed=runner.run_case(str(godot),case,directory,
                "preflight" if case.name=="import" else "case",env=env,
                **runner.context_case_kwargs(case,contexts,results))
            results.append(process)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed}
            report["cases"].append(entry)
            if args.mode=="probe" and not failed:
                raw_path=directory/"observed.json"
                raw=json.loads(raw_path.read_text(encoding="utf-8"))
                entry["observation"]=validate_probe(raw,args.expected_source,observer,repo,runner,engine)
                entry["raw_sha256"]=runner.sha256(raw_path)
            save()
            if case.name=="import" and failed:break
        with windows.metadata_budget():
            after=adapter.retained_state(repo,args.expected_source,original,common,custody)
        require(after==before,"Source/runtime custody changed during control")
        report["source_runtime_unchanged"]=True
        require(len(report["cases"])==len(cases),"Original selected population was not executed")
        report["status"]="failed" if any(row["failed"] for row in report["cases"]) else "passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    save()
    print("USABLE007_CONTROL "+json.dumps({key:report[key] for key in ("source","mode","status","errors")}))
    return int(report["status"]!="passed")

if __name__=="__main__":
    raise SystemExit(main())
