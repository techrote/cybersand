#!/usr/bin/env python3
"""Experimental read-only worker cadence observation during the unchanged Mature work."""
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

SOURCE = "fe27ca412cb9d3dc810e37c44001c60cc7bd88a5"
TREE = "4690dc9d71e7ba267c3e803becb9a287ec662574"
BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BUILD_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SELF = "tools/admission_003/completion_005/performance/run_mature_wait_boundaries.py"
SCRIPT = "tools/admission_003/completion_005/performance/probe_mature_running_cadence.gd"
PROFILES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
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
    require(1 <= len(observations) <= 180, "Bounded observation population absent or excessive")
    windows = {}
    ordered_windows = []
    trace_generations = []
    growth_world_generations = set()
    for index, row in enumerate(observations):
        require(row.get("schema") == "cybersand.completion005.running-cadence.v1"
                and row.get("source") == SOURCE and row.get("observer_sha256") == script_sha
                and row.get("original_fixture_sha256") == fixture_sha,
                "Observation source/observer/fixture differs")
        require(row.get("original_acceptance") is False and row.get("physical_acceptance") is False
                and row.get("index") == index, "Observation scope/order differs")
        wid = row.get("window")
        require(type(wid) is int and wid in (0,1,2) and row.get("requested_first_tick") == (256,12288,24576)[wid]
                and row.get("window_ticks") == 512
                and type(row.get("actual_first_tick")) is int and row["actual_first_tick"] >= row["requested_first_tick"],
                "Original observation window differs")
        packet = row.get("trace", {})
        require(packet.get("dropped") == 0 and packet.get("capacity") == 16384
                and type(packet.get("generation")) is int and packet["generation"] > 0,
                "Trace lost events or lacks identity")
        if wid not in windows:
            require(wid == len(ordered_windows) and (not windows or windows[wid-1]["finished"]),
                    "Missing/reordered/interleaved observation windows")
            require(not trace_generations or packet["generation"] > trace_generations[-1],
                    "Duplicate/stale trace generation")
            ordered_windows.append(wid); trace_generations.append(packet["generation"])
        previous = windows.setdefault(wid, {"generation":packet["generation"],"first":row["actual_first_tick"],
                                           "trace_started_usec":packet.get("started_usec"),
                                           "finished":False,"ticks":[],"events":0,"frames":0,"world_generations":[],"native_world_generations":[]})
        require(not previous["finished"] and previous["generation"] == packet["generation"]
                and previous["first"] == row["actual_first_tick"]
                and previous["trace_started_usec"] == packet.get("started_usec"), "Duplicate/stale/cross-generation trace")
        previous["finished"] = row.get("finished") is True
        start, end = packet.get("started_usec"), packet.get("ended_usec")
        require(type(start) is int and start > 0 and type(end) is int
                and (end >= start if previous["finished"] else end == 0),
                "Missing/invalid trace boundary timestamps")
        for event in packet.get("events", []):
            require(isinstance(event,dict) and type(event.get("start_usec")) is int
                    and type(event.get("completed_usec")) is int and event["completed_usec"] >= event["start_usec"] >= start
                    and (not end or event["completed_usec"] <= end),
                    "Invalid event timing")
            if event.get("kind") == "native_tick":
                require(event.get("requested_hz") == 60 and event.get("requested_interval_usec") == 16667,
                        "Original60Hz cadence changed")
                require(type(event.get("tick_index")) is int and event["tick_index"] > 0
                        and type(event.get("world_generation")) is int and event["world_generation"] > 0,
                        "Invalid native tick/World identity")
                previous["ticks"].append(event["tick_index"])
                previous["native_world_generations"].append(event.get("world_generation"))
        for frame in row.get("frames", []):
            require(type(frame.get("generation")) is int and frame["generation"] > 0
                    and all(type(frame.get(k)) is int and frame[k] == frame["generation"]
                            for k in ("published_generation","native_generation","render_generation")),
                    "Invalid/crossed frame World generation")
            require(type(frame.get("read_started_usec")) is int and frame["read_started_usec"] >= start
                    and (not end or frame["read_started_usec"] <= end), "Frame outside trace boundary")
            previous["world_generations"].append(frame["generation"])
            require(frame.get("paused") is False and frame.get("step_pending") is False
                    and frame.get("worker_failed") is False and frame.get("domain_active") is True
                    and frame.get("domain_mask") == 7 and frame.get("domain_owner_supported") is True,
                    "Original growth state or material-domain eligibility differs")
            require(frame.get("pacing", {}).get("target_hz") == 60 and frame["pacing"].get("interval_usec") == 16667,
                    "Original worker cadence differs")
            for key in ("native_ms","worker_step_ms","snapshot_copy_ms","snapshot_publication_ms",
                        "render_exchange_ms","hard_surface_packet_ms","observer_read_usec"):
                require(type(frame.get(key)) in (int,float) and math.isfinite(frame[key]) and frame[key] >= 0,
                        "Missing/invalid phase timer")
        previous["events"] += len(packet.get("events", []))
        previous["frames"] += len(row.get("frames", []))
    for wid, data in windows.items():
        ticks = data["ticks"]
        require(len(set(data["world_generations"])) == 1
                and set(data["native_world_generations"]) == set(data["world_generations"]),
                "Frame/native trace World generation mismatch")
        require(ticks and all(b == a+1 for a,b in zip(ticks,ticks[1:])), "Missing/duplicated native tick evidence")
        # Observation completeness only; actual trace tick counts are retained.
        #512is the requested observational span, never a fixed-work equivalence claim.
        growth_world_generations.update(data["world_generations"])
        data["actual_first_captured_tick"] = ticks[0]
        data["actual_last_captured_tick"] = ticks[-1]
        data["actual_captured_native_ticks"] = len(ticks)
        if data["finished"]:
            require(len(ticks) >= 500 and data["frames"] > 0, "Completed bounded window lost original observations")
    require(len(growth_world_generations) == 1, "World changed between original growth windows")
    if complete:
        require(set(windows) == {0,1,2} and all(x["finished"] for x in windows.values()),
                "Complete original run lacks bounded cadence windows")
    return {"status":"PASS", "observations":len(observations), "windows":windows,
            "original_acceptance":False,"physical_acceptance":False,
            "scope":"Existing bounded native cadence trace and per-rendered-frame immutable snapshot counters; instrumentation overhead retained"}


def validate_wait_boundaries(observations):
    """Authenticate wall-time intervals; never infer scheduler/mutex CPU time."""
    by_window = {}
    for row in observations:
        data = by_window.setdefault(row['window'], {'generation':row['trace']['generation'], 'events':[]})
        require(data['generation'] == row['trace']['generation'], 'Wait trace generation changed')
        data['events'].extend(e for e in row['trace']['events'] if e['kind'] == 'native_tick')
    summaries = []
    fields = ('started_usec','ended_usec','tick','world_generation','trace_generation',
              'deadline_before_usec','deadline_after_usec','owner_probe_count','owner_probe_total_usec',
              'owner_probe_max_usec','delay_count','delay_total_usec','delay_max_usec',
              'delay_max_started_usec','delay_max_ended_usec','os_delay_usec','overruns_before','overruns_after')
    for window, data in by_window.items():
        previous = None
        joined = []
        missing_initial_history = 0
        for event in data['events']:
            bounds = event.get('wait_boundaries', {})
            require(bounds.get('observation_only') is True and bounds.get('production_acceptance') is False,
                    'Missing wait boundary scope')
            entered, latched = bounds.get('loop_entered_usec'), bounds.get('entry_latch_completed_usec')
            require(type(entered) is int and type(latched) is int
                    and 0 < entered <= latched == event['worker_turn_started_usec'] <= event['start_usec'],
                    'Invalid worker entry/latch boundary')
            require(event.get('body_sample') == -1 and event.get('sample_wake') is True,
                    'Body sample or alternate pacing invalidates no-body wait interpretation')
            wait = bounds.get('prior_wait')
            require(isinstance(wait, dict), 'Missing prior wait dictionary')
            if not wait:
                require(previous is None, 'Missing an interior wait interval')
                missing_initial_history += 1
                previous = event
                continue
            require(all(type(wait.get(k)) is int and wait[k] >= 0 for k in fields), 'Invalid wait counters/timestamps')
            require(wait.get('route') == 'timer', 'Unexpected completed-sample wait route')
            require(wait['tick'] == event['tick_index']-1 and wait['world_generation'] == event['world_generation']
                    and wait['trace_generation'] == data['generation'], 'Stale/crossed wait tick/World/trace identity')
            require(0 < wait['started_usec'] <= wait['ended_usec'] <= entered,
                    'Invalid previous wait ordering')
            require(wait['deadline_after_usec'] == event['deadline_usec']
                    and wait['overruns_after'] == event['scheduler_overruns']
                    and 0 <= wait['overruns_after']-wait['overruns_before'] <= 1,
                    'Wait deadline/overrun does not join next native event')
            duration = wait['ended_usec']-wait['started_usec']
            require(wait['owner_probe_max_usec'] <= wait['owner_probe_total_usec'] <= duration,
                    'Owner probe counters exceed wait duration')
            require(wait['delay_max_usec'] <= wait['delay_total_usec'] <= duration,
                    'Delay counters exceed wait duration')
            require(wait['delay_count'] <= wait['owner_probe_count'] <= wait['delay_count']+1,
                    'Original owner-check/delay ordering differs')
            require(wait['owner_probe_total_usec']+wait['delay_total_usec']+wait['os_delay_usec'] <= duration,
                    'Overlapping/impossible interval accounting')
            if wait['delay_count']:
                require(wait['delay_max_usec'] > 0 and wait['started_usec'] <= wait['delay_max_started_usec']
                        <= wait['delay_max_ended_usec'] <= wait['ended_usec']
                        and wait['delay_max_ended_usec']-wait['delay_max_started_usec'] == wait['delay_max_usec'],
                        'Invalid maximum delay witness')
            else:
                require(all(wait[k] == 0 for k in ('delay_total_usec','delay_max_usec',
                                                  'delay_max_started_usec','delay_max_ended_usec')),
                        'Nonzero delay evidence without a delay call')
            if not wait['owner_probe_count']:
                require(wait['owner_probe_total_usec'] == wait['owner_probe_max_usec'] == 0,
                        'Owner timing without owner call')
            if previous is not None:
                require(previous['tick_index'] == wait['tick'] and previous['completed_usec'] <= wait['started_usec']
                        and wait['deadline_before_usec'] == previous['deadline_usec']
                        and wait['overruns_before'] == previous['scheduler_overruns'],
                        'Prior wait does not follow preceding native completion')
                joined.append({'tick':event['tick_index'], 'previous_native_end_usec':previous['completed_usec'],
                    'after_native_before_wait_usec':wait['started_usec']-previous['completed_usec'],
                    'wait_usec':duration,'after_wait_before_loop_usec':entered-wait['ended_usec'],
                    'entry_latch_usec':latched-entered,'pre_native_usec':event['start_usec']-latched,
                    'native_start_gap_usec':event['start_usec']-previous['start_usec'],
                    'prior_native_call_usec':previous['completed_usec']-previous['start_usec'],
                    'delay_usec':wait['delay_total_usec'],'delay_max_usec':wait['delay_max_usec'],
                    'owner_probe_usec':wait['owner_probe_total_usec'],'owner_probe_max_usec':wait['owner_probe_max_usec'],
                    'os_delay_usec':wait['os_delay_usec'],
                    'wait_residual_usec':duration-wait['delay_total_usec']-wait['owner_probe_total_usec']-wait['os_delay_usec']})
            previous = event
        require(len(joined) >= max(0,len(data['events'])-1), 'Incomplete adjacent native/wait joins')
        summaries.append({'window':window,'native_events':len(data['events']),'adjacent_joins':len(joined),
                          'missing_initial_history':missing_initial_history,'intervals':joined})
    return {'status':'PASS','windows':summaries,'original_acceptance':False,'physical_acceptance':False,
            'scope':'Elapsed wall intervals including instrumentation and host descheduling; no direct mutex, thread CPU or GPU attribution'}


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
    report = {"schema":"cybersand.completion005.mature-wait-boundaries-run.v1", "status":"running",
        "source_expected":{"commit":SOURCE,"tree":TREE}, "cases":[], "errors":[],
        "run_id":os.environ.get("GITHUB_RUN_ID"), "attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
        "original_acceptance":False, "full_qualification":False, "physical_acceptance":False,
        "scope":"Distinct diagnostic application observes existing worker waits and entry/latch wall time during unchanged original Mature work; instrumentation overhead retained; no B/production admission credit",
        "cache_coldness":"unverified; fresh seven-variable profiles are not cold driver/GPU caches"}
    target = output / "mature-running-cadence-run.json"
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
            require(windows.git(root,"diff","--name-only",BASELINE,SOURCE).decode().splitlines()
                    == ["godot/scripts/simulation_worker.gd"], "Diagnostic source changed another application input")
            worker_bytes = windows.git(root,"show",SOURCE+":godot/scripts/simulation_worker.gd")
            require(hashlib.sha256(worker_bytes).hexdigest() == "b15b70ee826ec4be6358ce425655e5d86e96c43af97cef7fd3e5a06d012d5855",
                    "Observed worker differs from reviewed source")
            report["diagnostic_delta"] = {"baseline":BASELINE,"worker_sha256":hashlib.sha256(worker_bytes).hexdigest(),
                                         "instrumentation_overhead":"retained; not zero", "production_acceptance":False}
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
        observed = replace(parent,name="completion005_mature_running_cadence",flags=tuple(flags))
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
                           CYBERSAND_FOUNDATION_TIMING="1",CYBERSAND_DIAG_CADENCE_WAIT_BOUNDARIES="1")
            process,failed=runner.run_case(str(godot),case,directory,"preflight" if index==0 else "case",env=env)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed,
                   "profile_roots":{k:env[k] for k in PROFILES},"log_sha256":sha(directory/process["log"])}
            report["cases"].append(entry)
            if index:
                raw=(directory/process["log"]).read_text(encoding="utf-8",errors="replace")
                observed_path = directory/(case.name+"-artifacts")/"running-cadence.jsonl"
                states = [json.loads(line) for line in observed_path.read_text().splitlines()] if observed_path.is_file() else []
                entry["observations"]=states
                entry["observation_file_sha256"]=sha(observed_path) if observed_path.is_file() else None
                try:
                    markers = rows(raw,"CYBERSAND_RUNNING_CADENCE_OBSERVER ")
                    require(len(markers) == 1 and markers[0].get("source") == SOURCE
                            and markers[0].get("observer_sha256") == sha(staged)
                            and markers[0].get("original_fixture_sha256") == sha(root/"godot/tests/test_megaflora_performance_app.gd")
                            and markers[0].get("window_starts") == [256,12288,24576]
                            and markers[0].get("window_ticks") == 512 and markers[0].get("file_opened") is True,
                            "Missing/duplicate or foreign original observer identity")
                    entry["observer_process_identity"] = markers[0]
                    entry["diagnostic_readback"]=validate_observations(states,sha(staged),
                        sha(root/"godot/tests/test_megaflora_performance_app.gd"),not failed)
                    entry["wait_boundaries_readback"] = validate_wait_boundaries(states)
                    ready_path=directory/"installed-world.json"
                    if ready_path.is_file():
                        entry["installed_world"]=json.loads(ready_path.read_text())
                        entry["readiness"]=original.validate_readiness_log(raw,entry["installed_world"],"default","mature")
                        entry["variant_scope"]=original.validate_installed_world(entry["installed_world"],"default","mature")
                    if not failed:
                        terminals = rows(raw,"CYBERSAND_RUNNING_CADENCE_COMPLETE ")
                        require(len(terminals) == 1 and terminals[0].get("windows") == 3
                                and terminals[0].get("original_exercise_ok") is True
                                and terminals[0].get("original_acceptance") is False
                                and terminals[0].get("physical_acceptance") is False,
                                "Missing/duplicate completed observer boundary")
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
