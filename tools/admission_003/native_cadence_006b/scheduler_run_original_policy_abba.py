#!/usr/bin/env python3
"""Same-host policy-only ABBA of two unchanged original graphical routes.

Both arms use the new source-built DLL and identical bounded scope diagnostics.
Original fixtures, natural completion, validators and 1200-second clocks remain
unchanged. Variable damage-Step counts are never presented as equal physical work.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/completion_002/qualification"))
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
import run_foundation_regressions as foundation
import run_candidate_controls as original
from isolated_cli import fresh_environment
import read_production_policy as owner_reader
import read_fixed_work as clock_reader
from run_production_policy_abba import binary_snapshot

BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
PREFIX = "ADMISSION_006B_OWNER_POLICY_SCOPE "

def require(value, reason):
    if not value: raise ValueError(reason)

def sha(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON field: "+key)
        result[key] = value
    return result

TRACE_FIELDS = set("schema event source_revision worker_instance_id policy accounting scope".split())
ACCOUNT_FIELDS = set("schema valid cycles_valid effective_accounting_resolution_known cpu_nanoseconds cycles thread_id process_id method observed_godot_usec".split()) | clock_reader.THREAD_CLOCK_FIELDS | clock_reader.THREAD_POLICY_FIELDS

def strict_json(raw):
    return json.loads(raw, object_pairs_hook=unique,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("nonfinite JSON: "+value)))

def scope_trace(raw, source, requested, process):
    rows = [strict_json(line[len(PREFIX):]) for line in raw.splitlines() if line.startswith(PREFIX)]
    require(rows, "actual original process emitted no owner scope receipts")
    engine = process.get("engine_process", {})
    require(engine.get("available") is True and owner_reader.integer(engine.get("pid"),1)
            and owner_reader.integer(engine.get("start_id"),1), "original supervised engine identity unavailable")
    pairs = {}; lifetimes = {}; active_objects = set()
    for row in rows:
        require(type(row) is dict and set(row)==TRACE_FIELDS and type(row["scope"]) is str,
                "scope trace fields differ")
        require(row["schema"] == "cybersand.006b.owner-policy-scope-trace.v1" and row["source_revision"] == source,
                "scope trace source/schema differs")
        policy, account = row["policy"], row["accounting"]
        require(type(policy) is dict and set(policy) == owner_reader.OUTER and policy["schema"] == "cybersand.owner-policy-scope.v1",
                "actual wrapper receipt fields differ")
        require(policy["requested"] == policy["requested_environment"] == requested
                and policy["binding_available"] is True and type(policy["instance_available"]) is bool
                and type(policy["native"]) is dict and type(policy["phase"]) is str and type(policy["effective"]) is str,
                "original process owner selector/types differ")
        require(type(row["worker_instance_id"]) is int and -(1 << 63) <= row["worker_instance_id"] <= (1 << 63)-1
                and row["worker_instance_id"] != 0 and owner_reader.integer(policy["loop_scope_serial"],1),
                "scope object/lifetime identity invalid")
        require(type(account) is dict and set(account)==ACCOUNT_FIELDS, "scope accounting fields differ")
        require(account["schema"] == "cybersand.native-owner-thread-accounting.v3" and account["valid"] is True
                and account["method"] == "GetThreadTimes" and account["priority_valid"] is True
                and account["qpc_valid"] is True and account["effective_accounting_resolution_known"] is False
                and type(account["cycles_valid"]) is bool and type(account["dynamic_boost_disabled"]) is bool,
                "scope/account actual Windows schema/types invalid")
        require(all(owner_reader.integer(account[k],1) for k in ("thread_id","process_id","qpc_before","qpc_after","qpc_frequency","clock_godot_usec","observed_godot_usec"))
                and all(owner_reader.integer(account[k]) for k in ("cpu_nanoseconds","cycles","process_priority_class","priority_query_error","process_class_query_error","boost_query_error"))
                and owner_reader.integer(account["relative_priority"],-15)
                and account["process_id"] == engine["pid"]
                and all(account[k] == 0 for k in ("priority_query_error","process_class_query_error","boost_query_error")),
                "actual owner accounting/query witness invalid")
        require(account["process_priority_class"] in (0x20,0x4000,0x8000), "original process context ineligible")
        obj,serial=row["worker_instance_id"],policy["loop_scope_serial"]
        key = (obj,serial,account["process_id"],account["thread_id"])
        require(row["event"] in ("entered","finished") and row["event"] not in pairs.setdefault(key,{}), "duplicate/unknown scope edge")
        if row["event"]=="entered":
            require(obj not in active_objects and serial==lifetimes.get(obj,0)+1,"scope serial overlaps or skips lifetime")
            active_objects.add(obj);lifetimes[obj]=serial
        else:
            require(obj in active_objects and "entered" in pairs[key],"finished scope precedes its entry")
            active_objects.remove(obj)
        pairs[key][row["event"]] = row
    require(not active_objects,"unfinished original owner scope")
    validated = []
    for key, edges in pairs.items():
        require(set(edges) == {"entered","finished"}, "original process did not finish every observed owner")
        entry, finish = edges["entered"], edges["finished"]
        a,b = entry["policy"],finish["policy"]
        x,y = entry["accounting"],finish["accounting"]
        require(all(a[k]==b[k] for k in ("schema","requested","requested_environment","loop_scope_serial","binding_available","instance_available"))
                and a["phase"] == "running" and b["phase"] == "finished" and b["effective"] == "normal"
                and x["cpu_nanoseconds"]<=y["cpu_nanoseconds"]
                and (not (x["cycles_valid"] and y["cycles_valid"]) or x["cycles"]<=y["cycles"])
                and all(x[k] == y[k] for k in ("process_priority_class","dynamic_boost_disabled")),
                "joined scope/context/CPU order failed")
        clock=clock_reader.read_thread_clock([x,y],"Windows",x["clock_godot_usec"],y["clock_godot_usec"])
        # The clock join authenticates only the two scope observations. The
        # original graphical fixture exposes no per-native-tick clock witness.
        clock={k:v for k,v in clock.items() if not k.startswith("measured_native_")}
        if requested == "normal":
            require(a["effective"] == "normal" and a["instance_available"] is False and b["instance_available"] is False
                    and a["native"] == b["native"] == {} and x["relative_priority"] == y["relative_priority"] == 0,
                    "normal original arm changed owner policy")
        else:
            n,m = a["native"],b["native"]
            owner_reader.native_shape(n); owner_reader.native_shape(m)
            zero_policy={k:False for k in owner_reader.PBOOL}|{k:0 for k in owner_reader.PINT}
            require(a["instance_available"] and b["instance_available"] and a["effective"] == "owner_plus_one"
                    and n["phase"] == "active" and m["phase"] == "restored" and n["active"] and not m["active"]
                    and n["restore_required"] and n["handle_open"] and not n["handle_closed"]
                    and m["restore_verified"] and m["relative_priority_restored"]
                    and m["handle_closed"] and not m["handle_open"] and not m["restore_required"],
                    "actual original candidate policy/restore incomplete")
            require(all(v["binding_identity_checked"] and v["binding_identity_valid"] and v["enter_attempted"]
                        and v["supported"] and v["entered"] and v["apply_called"] and v["apply_succeeded"] and v["qpc_frequency_valid"]
                        and v["godot_caller_id"]>0 and v["godot_main_id"]>0 and v["godot_caller_id"]!=v["godot_main_id"]
                        and not any(v[k] for k in ("main_thread_refused","reenter_refused","thread_terminated","policy_interference","finish_on_other_thread"))
                        and not any(v[k] for k in ("reason","identity_operation","binding_refusal"))
                        and all(v[k] == 0 for k in owner_reader.ERRORS) for v in (n,m)),"failed/refused/interfered native scope")
            require(all(n[k] == m[k] for k in ("process_id","thread_id","thread_creation_filetime","godot_caller_id","godot_main_id",
                                              "before","applied","qpc_frequency","apply_begin_qpc","apply_end_qpc"))
                    and n["process_id"] == key[2] and n["thread_id"] == m["finish_thread_id"] == key[3]
                    and n["thread_creation_filetime"] >= engine["start_id"], "actual retained owner identity changed or predates process")
            require(n["enter_calls"] == m["enter_calls"] == 1 and n["finish_calls"] == 0 and m["finish_calls"] == 1
                    and n["restore_attempts"]==0 and not n["restore_called"] and m["restore_called"] and m["restore_succeeded"]
                    and m["restore_attempts"] == m["close_attempts"] == 1 and m["destructor_restore_attempts"] == 0
                    and m["exit_code"]==259 and m["last_restore_failure"]==zero_policy
                    and all(n[k] is False for k in ("restore_succeeded","relative_priority_restored","restore_verified","handle_closed"))
                    and all(n[k]==0 for k in ("finish_thread_id","close_attempts","destructor_restore_attempts","restore_begin_qpc","restore_end_qpc","exit_code"))
                    and all(n[k]==zero_policy for k in ("before_restore","restored","last_restore_failure"))
                    and x["relative_priority"] == 1 and y["relative_priority"] == 0,
                    "actual owner scope lifetime or observed priority invalid")
            snapshots=[m[k] for k in ("before","applied","before_restore","restored")]
            require([p["relative_priority"] for p in snapshots] == [0,1,1,0]
                    and all(all(p[k] for k in ("valid","priority_valid","process_class_valid","boost_valid","clock_valid"))
                            and p["begin_qpc"]>0 and p["end_qpc"]>=p["begin_qpc"]
                            and p["priority_error"]==p["process_class_error"]==p["boost_error"]==0
                            and p["process_priority_class"] == x["process_priority_class"]
                            and p["dynamic_boost_disabled"] == x["dynamic_boost_disabled"] for p in snapshots), "actual policy snapshots differ")
            require(0<m["before"]["begin_qpc"]<=m["before"]["end_qpc"]<=m["apply_begin_qpc"]
                    <=m["applied"]["begin_qpc"]<=m["applied"]["end_qpc"]<=m["apply_end_qpc"]
                    <=x["qpc_before"]<=x["qpc_after"]<=m["before_restore"]["begin_qpc"]<=m["before_restore"]["end_qpc"]
                    <=m["restore_begin_qpc"]<=m["restored"]["begin_qpc"]<=m["restored"]["end_qpc"]<=m["restore_end_qpc"]
                    <=y["qpc_before"] and m["qpc_frequency"] == x["qpc_frequency"], "actual policy QPC ordering")
        validated.append({"worker_instance_id":key[0],"loop_scope_serial":key[1],"process_id":key[2],"thread_id":key[3],
                          "requested_policy":requested,"entry_accounting":x,"finished_accounting":y,"paired_scope_clock":clock})
    return {"scope":"Actual body entry/finish policy receipts; no per-tick clock or equal-physical-work claim",
            "complete_scope_count":len(validated),"scopes":validated,"raw_rows":rows}

def main(args):
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    report={"schema":"cybersand.006b.original-policy-abba.v1","status":"running","route":args.route,
            "source":args.expected_source,"sequence":["normal","owner_plus_one","owner_plus_one","normal"],
            "same_host":platform.platform(),"run_id":os.environ.get("GITHUB_RUN_ID"),"run_attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
            "diagnostically_traced_candidate_both_arms":True,"unmodified_B_pass":False,"equal_physical_work_claim":False,
            "original_watchdog_seconds":1200,"executions":[],"errors":[]}
    def save(): runner.write_json(out/"original-policy-abba.json",report)
    save()
    try:
        require(sys.platform=="win32","actual Windows required")
        with windows.metadata_budget():
            identity=original.source_identity(args.expected_source)
            runtime=windows.verify_retained_runtime(ROOT,native_candidate=args.native_candidate.resolve())
            godot,engine=windows.prepare_godot(args.godot_archive.resolve())
            paths={"godot_launcher":godot,"godot_engine":Path(runner.restart_context.engine_executable(str(godot))),
                   "native":ROOT/windows.NATIVE,"rapier":ROOT/windows.RAPIER}
            binaries=binary_snapshot(paths)
            hashes={"godot_launcher":engine["console_sha256"],"godot_engine":engine["runtime_sha256"],
                    "native":runtime["cybersand_runtime"]["sha256"],"rapier":runtime["rapier_runtime"]["sha256"]}
            require(all(binaries[k]["sha256"]==v for k,v in hashes.items()),"pinned runtime hash differs")
            fixture_paths=("godot/tests/test_megaflora_performance_app.gd","godot/tests/fixtures/megaflora_performance_rest_cut.json")
            for p in fixture_paths:
                require((ROOT/p).read_bytes().replace(b"\r\n",b"\n")==windows.git(ROOT,"show",BASELINE+":"+p),"original fixture changed: "+p)
            report.update(source_identity=identity,runtime=runtime,engine=engine,binary_identity=binaries,fixture_sha256={p:sha(ROOT/p) for p in fixture_paths},driver_sha256=sha(__file__))
        case=foundation.select_cases(runner.discover_cases(),"megaflora")[0]
        require(case.timeout==1200 and case.requires_display,"original graphical case changed")
        report["case"]=runner.case_dict(case)
        base={k:v for k,v in os.environ.items() if not k.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
        base.update(CYBERSAND_SOURCE_REVISION=args.expected_source,CYBERSAND_CI_WATCHDOG_SCALE="1",GODOT_SILENCE_ROOT_WARNING="1",
                    **runner.native_qualification_environment(runtime["cybersand_runtime"]["sha256"],args.expected_source))
        import_dir=out/"00-import";import_dir.mkdir()
        imported,failed=runner.run_case(str(godot),runner.Case("import",("--editor","--quit"),1200.0,3.0),import_dir,"preflight",
                                       env=fresh_environment(out/"profiles","import",base))
        report["import"]=imported;save();require(not failed,"original import failed")
        for order,policy in enumerate(report["sequence"]):
            directory=out/f"{order+1:02d}-{policy}";directory.mkdir()
            env=fresh_environment(out/"profiles",str(order),base)
            env.update(CYBERSAND_NATIVE_CADENCE_MODE="published_poll",CYBERSAND_NATIVE_OWNER_POLICY=policy,
                       CYBERSAND_NATIVE_OWNER_POLICY_TRACE="1")
            if args.route=="explicit-domain-off":
                env.update(original.material_domain_environment("off"))
                env.update(CYBERSAND_PALETTE_STATIC_REGION_CACHE="0",CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
                           CYBERSAND_LAUNCH_READY_RECEIPT=str(directory/"installed-world.json"),CYBERSAND_LAUNCH_QUIT_AFTER_READY="0")
            binary_before=binary_snapshot(paths)
            require(binary_before==binaries,"binary changed before original arm")
            selected_environment={k:v for k,v in env.items() if k.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
            process,failed=runner.run_case(str(godot),case,directory,"case",env=env,observe_process_tree=True)
            binary_after=binary_snapshot(paths)
            log=directory/process["log"];raw=log.read_text(encoding="utf-8",errors="replace")
            row={"order":order,"owner_policy":policy,"directory":directory.name,"process":process,"failed":failed,"log_sha256":sha(log),"errors":[],"selected_environment":selected_environment,
                 "binary_before":binary_before,"binary_after":binary_after}
            report["executions"].append(row)
            try:
                require(binary_after==binaries,"binary changed during original arm")
                row["owner_scope_trace"]=scope_trace(raw,args.expected_source,policy,process)
                row["original_mature_terminal"]=original.validate_mature_terminal(raw,process,args.expected_source)
                if args.route=="explicit-domain-off":
                    ready=strict_json((directory/"installed-world.json").read_text())
                    row["installed_world"]=ready
                    row["readiness"]=original.validate_readiness_log(raw,ready,"off","mature")
                    row["variant_scope"]=original.validate_installed_world(ready,"off","mature")
            except (OSError,ValueError,KeyError,TypeError) as error:
                row["failed"]=True;row["errors"].append(type(error).__name__+": "+str(error))
            save() # Original failed arms never prevent later original arms.
        with windows.metadata_budget():
            require(original.source_identity(args.expected_source)==identity,"source/runtime drift during original ABBA")
        require(binary_snapshot(paths)==binaries,"binary changed after original ABBA")
        require(len(report["executions"])==4,"incomplete original ABBA")
        contexts={(s["entry_accounting"]["process_priority_class"],s["entry_accounting"]["dynamic_boost_disabled"])
                  for row in report["executions"] for s in row.get("owner_scope_trace",{}).get("scopes",[])}
        require(len(contexts)<=1,"process class/boost context differs across original arms")
        report["context_uniform_across_observed_scopes"]=len(contexts)==1
        report["profile_scope"]="Fresh per-arm user profile; shader/OS cache coldness is not asserted"
        report["status"]="passed" if all(not row["failed"] for row in report["executions"]) else "completed_with_original_failures"
    except (OSError,ValueError,KeyError,RuntimeError) as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    save();print(json.dumps({"status":report["status"],"route":args.route,"executions":len(report["executions"]),"errors":report["errors"]}))
    return int(report["status"]!="passed")

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--route",choices=("explicit-domain-off","focused-megaflora"),required=True)
    parser.add_argument("--expected-source",required=True)
    parser.add_argument("--godot-archive",type=Path,required=True)
    parser.add_argument("--native-candidate",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    raise SystemExit(main(parser.parse_args()))
