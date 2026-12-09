#!/usr/bin/env python3
"""Experimental read-only render-state observation during the unchanged Mature work."""
from __future__ import annotations
import argparse
import ast
from dataclasses import replace
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

SOURCE = "413b074f0af3f29bbb08e4787cfdaba2eabc9eff"
TREE = "ef3f85bebea620c62587783e8d8e646441df3185"
BASELINE = "4ef3b80abec9ffb29186467ba11258abb538ef3b"
BUILD_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SELF = "tools/admission_003/completion_004/performance/run_mature_render_state.py"
SCRIPT = "tools/admission_003/completion_004/performance/probe_mature_render_state.gd"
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


def validate_observations(observations, costs, script_sha, fixture_sha, complete):
    require([r.get("phase") for r in observations] == list(PHASES[:len(observations)])
            and len(observations) <= 2, "Missing, reordered or duplicate rest-boundary observations")
    require([r.get("phase") for r in costs] == [r["phase"] for r in observations], "Observation cost inventory differs")
    if complete:
        require(len(observations) == 2, "Natural diagnostic completion lacks both rest boundaries")
    for row, cost in zip(observations, costs):
        require(row.get("schema") == "cybersand.completion004.mature-render-state.v1"
                and row.get("source") == SOURCE and row.get("observer_sha256") == script_sha
                and row.get("original_fixture_sha256") == fixture_sha, "Observation source/observer differs")
        require(row.get("original_acceptance") is False and row.get("physical_acceptance") is False,
                "Experimental observation claims admission")
        require(row.get("environment", {}).get("driver") == "opengl3_angle", "Actual ANGLE observation absent")
        require(row.get("truncated") is False and row.get("viewports") and row.get("materials"),
                "Viewport or material inventory incomplete")
        require(len({v["instance_id"] for v in row["viewports"]}) == len(row["viewports"]),
                "Duplicate viewport inventory")
        for key in ("tick", "snapshot_serial", "process_frame"):
            require(row.get(key) == row.get("after_read", {}).get(key), "Observed frame changed during synchronous read")
        require(row.get("after_read", {}).get("rendered_frame", -1) >= row.get("rendered_frame", 0),
                "Rendered-frame counter regressed")
        material = row["materials"].get(str(row.get("owner", {}).get("world_shader_material_id")))
        require(material and isinstance(material.get("users"),list) and len(material.get("shader_code_sha256", "")) == 64,
                "Referenced world ShaderMaterial/source absent")
        for observed in row["materials"].values():
            count = sum(user.get("visible_in_tree") is True and user.get("use_parent_material") is False
                        for user in observed.get("users",[]))
            expected_scope = ("visible direct CanvasItem references; no GPU draw proof" if count
                              else "referenced material; no visible direct CanvasItem user observed")
            require(observed.get("visible_direct_user_count") == count and observed.get("gpu_draw_proven") is False
                    and observed.get("binding_scope") == expected_scope, "Material reference visibility is misclassified")
        for key in ("ambient_sources_absent", "particle_sources_absent", "vapour_trail_strength"):
            require(key in material["parameters"], "Requested live guard not observed: " + key)
        require(cost.get("file_written") is True and cost.get("observer_acceptance") is False
                and cost.get("read_and_primary_emission_elapsed_usec", -1) >= row.get("read_elapsed_usec", 0),
                "Bounded read/emission evidence missing")
    return {"observations": len(observations), "both_rest_boundaries": len(observations) == 2,
            "original_acceptance": False, "physical_acceptance": False,
            "scope": "Synchronous read-only live state; no GPU pass timing or uninstrumented performance credit"}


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
    report = {"schema":"cybersand.completion004.mature-render-state-run.v1", "status":"running",
        "source_expected":{"commit":SOURCE,"tree":TREE}, "cases":[], "errors":[],
        "run_id":os.environ.get("GITHUB_RUN_ID"), "attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
        "original_acceptance":False, "full_qualification":False, "physical_acceptance":False,
        "scope":"Additive observer inherits unchanged original Mature work; instrumentation prevents original admission credit",
        "cache_coldness":"unverified; fresh seven-variable profiles are not cold driver/GPU caches"}
    target = output / "mature-render-state-run.json"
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
        observed = replace(parent,name="completion004_mature_render_state",flags=tuple(flags))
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
                           MEGAFLORA_APP_EVIDENCE_DIR=str(directory/(case.name+"-artifacts")))
            process,failed=runner.run_case(str(godot),case,directory,"preflight" if index==0 else "case",env=env)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed,
                   "profile_roots":{k:env[k] for k in PROFILES},"log_sha256":sha(directory/process["log"])}
            report["cases"].append(entry)
            if index:
                raw=(directory/process["log"]).read_text(encoding="utf-8",errors="replace")
                states=rows(raw,"CYBERSAND_MATURE_RENDER_STATE ");costs=rows(raw,"CYBERSAND_MATURE_RENDER_STATE_COST ")
                entry["observations"]=states;entry["observation_costs"]=costs
                try:
                    entry["diagnostic_readback"]=validate_observations(states,costs,sha(staged),
                        sha(root/"godot/tests/test_megaflora_performance_app.gd"),not failed)
                    for state in states:
                        disk=directory/(case.name+"-artifacts")/("render-state-"+state["phase"]+".json")
                        require(json.loads(disk.read_text())==state,"Raw observation file/log differ")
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
