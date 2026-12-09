#!/usr/bin/env python3
"""Experimental read-only Step boundary observation during the unchanged Mature work."""
from __future__ import annotations
import argparse
import ast
from dataclasses import replace
import hashlib
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

SOURCE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
TREE = "20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0"
BASELINE = "3be9720fdae430086f5cc2b96c4241f6fa57e5d5"
BUILD_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SELF = "tools/admission_003/completion_005/performance/run_mature_step_boundaries.py"
SCRIPT = "tools/admission_003/completion_005/performance/probe_mature_step_boundaries.gd"
PROFILES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
PHASES = ("mature-before-cut", "mature-after-cut")
FRONTIER = (
 "godot/addons/cybersand_native/runtime-provenance.json", "godot/addons/cybersand_native/runtime-provenance.linux.json",
 "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll", "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
 "godot/addons/godot-rapier2d/runtime-provenance.windows.json", "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
 "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
 "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rows(text, prefix):
    return [json.loads(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]


def validate_observations(observations, script_sha, fixture_sha, complete):
    require(len(observations) <= 4610, "Step observations exceed complete original fixture capacity")
    for index, row in enumerate(observations):
        require(row.get("schema") == "cybersand.completion005.mature-step-boundary.v1"
                and row.get("source") == SOURCE and row.get("observer_sha256") == script_sha
                and row.get("original_fixture_sha256") == fixture_sha,
                "Observation source/observer/fixture differs")
        require(row.get("original_acceptance") is False and row.get("physical_acceptance") is False
                and row.get("index") == index, "Observation scope or complete ordered population differs")
        require(row.get("phase") in ("mature-before-cut", "damage-response", "mature-after-cut")
                and row.get("before", {}).get("tick", -1) >= 0,
                "Unexpected original Step phase")
        if row.get("original_step_ok"):
            before, after = row["before"], row["after"]
            require(after["tick"] == before["tick"]+1 and after["native_tick"] == after["tick"]
                    and after["simulation_generation"] == before["simulation_generation"]
                    and after["step_pending"] is False,
                    "Observed acknowledged Step violates the unchanged original one-tick fence")
            require(after["uploaded_generation"] == after["simulation_generation"]
                    and after["uploaded_revision"] == after["simulation_revision"]
                    and after["render_revision"] == after["simulation_revision"],
                    "Acknowledged Step does not carry its completed authoritative image")
        for state in (row["before"], row["after"]):
            require(state.get("palette_domain_owner_supported") is True
                    and state.get("palette_domain_active") is True
                    and state.get("palette_domain_absent_families") == 7,
                    "Diagnostic observer lost original botanical domain")
            publication = state.get("material_publication", {})
            require(publication.get("backend") == "full" and publication.get("full_image_slots") == 2,
                    "Original full two-slot publication changed")
            for key in ("image_patch_usec", "content_cache_usec", "backend_submit_usec"):
                require(type(publication.get(key)) in (int, float) and math.isfinite(publication[key])
                        and publication[key] >= 0, "Missing/nonfinite publication phase timer")
            domain = publication.get("palette_material_domain", {})
            require(domain.get("active") is True and domain.get("absent_families") == 7,
                    "Publication-specific material-domain identity differs")
            for key in ("classification_usec", "classified_bytes", "publication_count", "retained_publications", "region_capture_usec"):
                require(type(domain.get(key)) is int and domain[key] >= 0,
                        "Missing/nonintegral domain publication counter")
            proof, timing = state.get("physics_priority_proof", {}), state.get("physics_script_loop", {})
            require(proof.get("supported_at_boundary") is True
                    and proof.get("separate_process_groups") == []
                    and proof.get("thread") == proof.get("main_thread")
                    and timing.get("same_frame") is True
                    and timing.get("started_physics_frame") == timing.get("completed_physics_frame"),
                    "Physics callback interval unsupported or crossed frame/thread")
            require(type(timing.get("callbacks")) is int and timing["callbacks"] >= 0
                    and type(timing.get("total_script_usec")) is int and timing["total_script_usec"] >= 0,
                    "Physics callback counters invalid")
            require(len(state.get("viewports", [])) == 2, "Original root/glow viewport timestamp population missing")
            for viewport in state["viewports"]:
                for key in ("last_draw_cpu_ms", "last_draw_gpu_ms"):
                    require(type(viewport.get(key)) in (int, float) and math.isfinite(viewport[key])
                            and viewport[key] >= 0, "Invalid engine viewport timestamp")
        before, after = row["before"], row["after"]
        require(after["physics_script_loop"]["callbacks"] - before["physics_script_loop"]["callbacks"]
                == after["physics_frame"] - before["physics_frame"]
                and after["physics_script_loop"]["total_script_usec"] >= before["physics_script_loop"]["total_script_usec"],
                "Physics callback population or monotonic timer differs")
        require(row.get("observed_usec", -1) >= row.get("requested_usec", 0)
                and row.get("observer_read_usec", -1) >= 0,
                "Observation clocks or cost absent")
    if complete:
        for phase in ("mature-before-cut", "mature-after-cut"):
            require(sum(row["phase"] == phase for row in observations) == 257,
                    "Complete original rest population missing")
    return {"observations": len(observations), "original_acceptance": False,
            "physical_acceptance": False,
            "scope": "Whole original literal_step, regular node physics callback intervals and lagged engine viewport queries; zero queries do not mean zero cost; no physical presentation claim"}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--observer-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    root = args.root.resolve(strict=True)
    observer_root = Path(__file__).resolve().parents[4]
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    require(root != observer_root and not output.is_relative_to(root), "Observer/output must be outside application checkout")
    sys.path[:0] = [str(root / "tools/admission_003/completion_002/qualification"),
                   str(root / "tools/ci"), str(root / "tools/rapier_production")]
    import run_candidate_controls as original
    import run_godot_regressions as runner
    import run_windows_godot_regressions as windows
    import runtime_publication as publication
    from isolated_cli import fresh_environment
    report = {"schema":"cybersand.completion005.mature-step-boundaries-run.v1", "status":"running",
        "source_expected":{"commit":SOURCE,"tree":TREE}, "cases":[], "errors":[],
        "run_id":os.environ.get("GITHUB_RUN_ID"), "attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
        "original_acceptance":False, "full_qualification":False, "physical_acceptance":False,
        "scope":"Additive Step-boundary observer inherits all original Mature work; existing optional CPU timers and counter reads grant no original admission credit",
        "cache_coldness":"unverified; fresh seven-variable profiles are not cold driver/GPU caches"}
    target = output / "mature-step-boundaries-run.json"
    runner.write_json(target,report)
    began = time.monotonic()
    staged = output / "observer-input.gd"
    try:
        require(sys.platform == "win32", "Actual Windows execution required")
        require(root == original.ROOT == runner.ROOT == windows.ROOT, "Original readers came from another source")
        with windows.metadata_budget():
            observer_commit = windows.git(observer_root,"rev-parse","HEAD").decode().strip()
            require(observer_commit == args.observer_source, "Observer checkout differs")
            report["observer"] = {"commit":observer_commit,"tree":windows.git(observer_root,"rev-parse","HEAD^{tree}").decode().strip()}
            for path in (SELF,SCRIPT):
                require((observer_root/path).read_bytes() == windows.git(observer_root,"show",observer_commit+":"+path),
                        "Observer input differs from frozen commit")
            report["observer_inputs"] = {path:sha(observer_root/path) for path in (SELF,SCRIPT)}
            report["source"] = original.source_identity(SOURCE)
            require(report["source"]["tree"] == TREE, "Application tree differs")
            custody_module = ast.parse(windows.git(root,"show",BASELINE+":tools/cumulative_runtime_preflight/custody.py"))
            scopes = ast.literal_eval(next(node.value for node in custody_module.body if isinstance(node,ast.Assign)
                and any(isinstance(t,ast.Name) and t.id=="SCOPES" for t in node.targets)))
            compiled = windows.git(root,"ls-tree","-r","-z",BUILD_SOURCE,"--",*scopes)
            require(len([x for x in compiled.split(b"\0") if x]) == 163
                    and windows.git(root,"ls-tree","-r","-z",SOURCE,"--",*scopes) == compiled,
                    "Complete compiled/build frontier differs")
            report["compiled_input_count"] = 163
            report["publication_frontier"] = {}
            for path in FRONTIER:
                original_blob = windows.git(root,"show",BASELINE+":"+path)
                require(windows.git(root,"show",SOURCE+":"+path) == original_blob, "Published frontier changed")
                report["publication_frontier"][path] = hashlib.sha256(original_blob).hexdigest()
            runtime = windows.verify_retained_runtime(root)
            require(runtime["runtime_build_commit"] == runtime["runtime_source_commit"] == BUILD_SOURCE,
                    "Native build was replaced or relabelled")
            report["runtime"] = runtime
            report["publication_custody"] = {}
            for kind in ("native","backend"):
                path = publication.PROVENANCE[kind]["windows"]
                raw = (root/path).read_bytes()
                require(raw == windows.git(root,"show",BASELINE+":"+path), "Published provenance changed")
                verified = publication.verify_provenance(root,json.loads(raw),"windows",kind)
                require(verified["materialization"] == "materialized and hash-verified", "Runtime materialization not authenticated")
                report["publication_custody"][kind] = verified
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
        selected = original.select_cases("mature","windows",runner.discover_cases())
        require(len(selected)==1 and selected[0].name=="test_megaflora_performance_app"
                and selected[0].timeout==1200 and selected[0].requires_display, "Original Mature descriptor differs")
        parent = selected[0]
        report["original_parent_descriptor"] = runner.case_dict(parent)
        shutil.copyfile(observer_root/SCRIPT,staged)
        flags = list(parent.flags)
        require(flags.count("res://tests/test_megaflora_performance_app.gd")==1, "Original script selector differs")
        flags[flags.index("res://tests/test_megaflora_performance_app.gd")] = str(staged)
        if "--rendering-driver" not in flags:
            flags = ["--rendering-driver","opengl3_angle",*flags]
        observed = replace(parent,name="completion005_mature_step_boundaries",flags=tuple(flags))
        report["observed_descriptor"] = runner.case_dict(observed)
        report["staged_observer"] = {"path":str(staged),"sha256":sha(staged)}
        import_case = runner.Case("import",("--editor","--quit"),runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0)
        require(import_case.timeout == 1200, "Original import deadline differs")
        for index,case in enumerate((import_case,observed)):
            directory=output/(f"{index:02d}-"+case.name);directory.mkdir()
            base={k:v for k,v in os.environ.items() if not k.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
            env=fresh_environment(output/"profiles",str(index),base)
            env.update(CYBERSAND_SOURCE_REVISION=SOURCE,CYBERSAND_CI_WATCHDOG_SCALE="1",GODOT_SILENCE_ROOT_WARNING="1",
                **runner.native_qualification_environment(runtime["cybersand_runtime"]["sha256"],SOURCE))
            env.update(original.material_domain_environment("default"))
            env.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0",CYBERSAND_PALETTE_STATIC_REGION_TRACE="0")
            if index:
                env.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(directory/"installed-world.json"),CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
                           MEGAFLORA_APP_EVIDENCE_DIR=str(directory/(case.name+"-artifacts")),
                           CYBERSAND_FOUNDATION_TIMING="1")
            process,failed=runner.run_case(str(godot),case,directory,"preflight" if index==0 else "case",env=env)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed,
                   "profile_roots":{k:env[k] for k in PROFILES},"log_sha256":sha(directory/process["log"])}
            report["cases"].append(entry)
            if index:
                raw=(directory/process["log"]).read_text(encoding="utf-8",errors="replace")
                observed_path = directory/(case.name+"-artifacts")/"step-boundaries.jsonl"
                states = [json.loads(line) for line in observed_path.read_text().splitlines()] if observed_path.is_file() else []
                entry["observations"]=states
                entry["observation_file_sha256"]=sha(observed_path) if observed_path.is_file() else None
                try:
                    markers = rows(raw,"CYBERSAND_STEP_BOUNDARY_OBSERVER ")
                    require(len(markers) == 1 and markers[0].get("source") == SOURCE
                            and markers[0].get("observer_sha256") == sha(staged)
                            and markers[0].get("original_fixture_sha256") == sha(root/"godot/tests/test_megaflora_performance_app.gd")
                            and markers[0].get("maximum_rows") == 4610 and markers[0].get("file_opened") is True,
                            "Missing/duplicate or foreign original observer identity")
                    entry["observer_process_identity"] = markers[0]
                    entry["diagnostic_readback"]=validate_observations(states,sha(staged),
                        sha(root/"godot/tests/test_megaflora_performance_app.gd"),not failed)
                    ready_path=directory/"installed-world.json"
                    if ready_path.is_file():
                        entry["installed_world"]=json.loads(ready_path.read_text())
                        entry["readiness"]=original.validate_readiness_log(raw,entry["installed_world"],"default","mature")
                        entry["variant_scope"]=original.validate_installed_world(entry["installed_world"],"default","mature")
                    if not failed:
                        entry["inherited_terminal_reader"]=original.validate_mature_terminal(raw,process,SOURCE)
                except (ValueError,KeyError,OSError) as error:
                    entry["failed"]=True;entry["reader_error"]=str(error)
            runner.write_json(target,report)
            if failed and index==0:break
        with windows.metadata_budget():
            require(original.source_identity(SOURCE)==report["source"],"Application/source/runtime changed")
            require(sha(staged)==report["observer_inputs"][SCRIPT]
                    and all(sha(observer_root/p)==h for p,h in report["observer_inputs"].items()),"Observer changed during execution")
        require(len(report["cases"])==2,"Diagnostic process population incomplete")
        report["status"]="failed" if any(x["failed"] for x in report["cases"]) else "passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    report["seconds"]=time.monotonic()-began
    runner.write_json(target,report)
    print(json.dumps({k:report[k] for k in ("status","seconds","errors","original_acceptance")}))
    return int(report["status"]!="passed")


if __name__=="__main__":
    raise SystemExit(main())
