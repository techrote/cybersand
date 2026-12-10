#!/usr/bin/env python3
"""Evidence-led, bounded owner-only Windows scheduling discrimination.

The sealed actual application retains published polling, physics, rate and debt
policy. An external controller changes only the authenticated native owner's
relative priority from zero to +1 for eight requested seconds after warmup,
then restores it. This is an unselected causal experiment, never a production
default or original Mature qualification. Every arm has the same controller.
"""
from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import ntpath
import os
from pathlib import Path
import platform
import subprocess
import threading
import time
import uuid

import timing_application_wpr as observation

require = observation.require
load = observation.load
digest = observation.digest


def observer_identity():
    root = Path(__file__).resolve().parents[3]
    paths = [Path(__file__), Path(observation.__file__),
             *[Path(__file__).with_name(name) for name in (
                 "timing_owner_priority_controls.py", "timing_wpr.py", "read_timing_specimen.py")]]
    files = {}
    for path in paths:
        name = path.relative_to(root).as_posix()
        data = subprocess.check_output(["git", "-C", str(root), "show", "HEAD:"+name])
        require(hashlib.sha256(data).hexdigest() == digest(path), "Uncommitted observer: "+name)
        files[name] = digest(path)
    return {"commit":subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"]).decode().strip(),
            "tree":subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD^{tree}"]).decode().strip(),
            "files":files}


class OwnerPolicy(observation.NativeWitness):
    """Retain query and write handles to the same authenticated live thread."""
    def __init__(self, account):
        self.write_handle = None
        super().__init__(account)
        k, w = self.kernel, self.wintypes
        k.SetThreadPriority.argtypes = [w.HANDLE, ctypes.c_int]
        k.SetThreadPriority.restype = w.BOOL
        k.GetExitCodeThread.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
        k.GetExitCodeThread.restype = w.BOOL
        k.GetProcessTimes.argtypes = [w.HANDLE]+[ctypes.POINTER(w.FILETIME)]*4
        k.GetProcessTimes.restype = w.BOOL
        try:
            # QUERY_LIMITED_INFORMATION | SET_LIMITED_INFORMATION, this owner only.
            self.write_handle = k.OpenThread(0x0c00, False, account["thread_id"])
            require(bool(self.write_handle), "Explicit owner policy handle unavailable")
            require(k.GetProcessIdOfThread(self.write_handle) == self.identity["process_id"],
                    "Policy handle process changed")
            values = [w.FILETIME() for _ in range(4)]
            require(k.GetThreadTimes(self.write_handle, *[ctypes.byref(v) for v in values]),
                    "Policy handle creation identity unavailable")
            creation = (values[0].dwHighDateTime << 32) | values[0].dwLowDateTime
            require(creation == self.identity["creation_filetime"], "Policy handle belongs to another thread lifetime")
            self.identity["policy_handle_access_mask"] = 0x0c00
            self.alive()
        except Exception:
            self.close()
            raise

    def alive(self):
        code = self.wintypes.DWORD()
        require(self.kernel.GetExitCodeThread(self.write_handle, ctypes.byref(code)) and code.value == 259,
                "Authenticated owner is no longer live")

    def set_relative(self, value):
        require(type(value) is int and value in (0, 1), "Only normal and one-level owner policy permitted")
        self.alive()
        before = self.qpc()
        ctypes.set_last_error(0)
        okay = bool(self.kernel.SetThreadPriority(self.write_handle, value))
        error = ctypes.get_last_error() if not okay else 0
        after = self.qpc()
        return {"requested_relative_priority":value, "api_success":okay, "win32_error":error,
                "before_qpc":before, "after_qpc":after}

    def process_creation_id(self):
        values=[self.wintypes.FILETIME() for _ in range(4)]
        require(self.process_handle and self.kernel.GetProcessTimes(self.process_handle,*[ctypes.byref(x) for x in values]),
                "Retained process creation identity unavailable")
        return (values[0].dwHighDateTime<<32)|values[0].dwLowDateTime

    def close(self):
        error = None
        if self.write_handle:
            if not self.kernel.CloseHandle(self.write_handle):
                error = ctypes.get_last_error()
            self.write_handle = None
        super().close()
        require(error is None, "Policy handle close failed: "+str(error))


def policy_values(snapshot):
    require(type(snapshot) is dict, "Policy snapshot missing")
    values = {}
    for key in ("relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"):
        row = snapshot[key]
        require(row["available"] is True and row["error"] == 0, "Required policy query unavailable")
        value = row["value"]
        require(type(value) is (bool if key == "dynamic_boost_disabled" else int), "Policy value scalar type")
        values[key] = value
    return values


def validate_policy(record, assigned):
    require(assigned in ("reference", "owner_plus_one") and record["assigned_policy"] == assigned,
            "Intervention assignment changed")
    require(record["schema"] == "cybersand.006b.owner-policy-control.v1" and record["status"] == "RESTORED",
            "Policy control did not finish and restore")
    before, applied, after = [policy_values(record[k]) for k in ("before", "applied", "restored")]
    require(before["relative_thread_priority"] == 0 and after == before, "Original owner policy was not restored")
    require(before["process_priority_class"] in (0x20, 0x4000, 0x8000), "Unqualified process priority class")
    expected = dict(before, relative_thread_priority=1 if assigned == "owner_plus_one" else 0)
    require(applied == expected, "Actual policy differs from assigned owner-only change")
    require(type(record["requested_seconds"]) in (int,float) and not isinstance(record["requested_seconds"],bool)
            and record["requested_seconds"] == 8.0 and record["early_application_completion"] is False,
            "Intervention interval was not completed")
    require(type(record["frequency"]) is int and record["frequency"] > 0, "QPC frequency missing")
    duration = (record["restore_begin_qpc"]-record["hold_begin_qpc"])/record["frequency"]
    require(7.99 <= duration <= 9.0 and record["actual_hold_seconds"] == duration,
            "Bounded policy hold overran its qualified interval")
    require(record["native_owner"]["access_mask"] == 0x0800
            and record["native_owner"]["policy_handle_access_mask"] == 0x0c00,
            "Owner handle access scope changed")
    changes = record["changes"]
    require(len(changes) == (2 if assigned == "owner_plus_one" else 0), "Unexpected policy writes")
    for row, value in zip(changes, (1,0)):
        require(type(row["requested_relative_priority"]) is int and row["requested_relative_priority"] == value
                and row["api_success"] is True and type(row["win32_error"]) is int and row["win32_error"] == 0,
                "Policy write failed or differed")
        require(type(row["before_qpc"]) is int and type(row["after_qpc"]) is int
                and 0 < row["before_qpc"] <= row["after_qpc"], "Policy API timestamp invalid")
    stamps = [record["before"]["begin_qpc"],record["before"]["end_qpc"]]
    if changes:stamps += [changes[0]["before_qpc"],changes[0]["after_qpc"]]
    stamps += [record["applied"]["begin_qpc"],record["applied"]["end_qpc"],record["hold_begin_qpc"],record["restore_begin_qpc"]]
    if changes:stamps += [changes[1]["before_qpc"],changes[1]["after_qpc"]]
    stamps += [record["restored"]["begin_qpc"],record["restored"]["end_qpc"]]
    require(all(type(x) is int and x>0 for x in stamps) and stamps==sorted(stamps),
            "Policy read/write/hold/restore QPC order changed")
    exposure=(changes[-1]["after_qpc"]-changes[0]["before_qpc"])/record["frequency"] if changes else 0.0
    require(record["changed_policy_exposure_seconds"]==exposure and 0<=exposure<=9.0,
            "Conservative changed-policy exposure exceeded its admitted bound")
    require(record["errors"] == [] and record["handles_closed"] is True, "Policy cleanup failed")
    return {"assigned_policy":assigned, "actual_hold_seconds":duration,"changed_policy_exposure_seconds":exposure, "before":before, "applied":applied,
            "restored":after, "whole_process_policy_changed":False, "production_selection":False}


def control_worker(marker, completed, execution, source, assigned, receipt, result,
                   witness_factory=OwnerPolicy, process_join=None):
    record = {"schema":"cybersand.006b.owner-policy-control.v1", "status":"WAITING_FOR_WARMUP",
              "assigned_policy":assigned, "requested_seconds":8.0, "execution_id":execution,
              "source":source, "changes":[], "errors":[], "handles_closed":False,
              "production_selection":False}
    witness = None
    restore_required = False
    def save():
        receipt.write_text(json.dumps(record, indent=2, sort_keys=True)+"\n")
    save()
    try:
        started = time.monotonic()
        while not marker.is_file() and not completed.wait(0.01):
            require(time.monotonic()-started < 220, "Actual owner warmup marker absent")
        require(marker.is_file() and not completed.is_set(), "Application ended before owner policy control")
        marker_deadline=time.monotonic()+2.0
        while True:
            try:
                document=load(marker)
                break
            except (OSError,json.JSONDecodeError):
                require(not completed.is_set() and time.monotonic()<marker_deadline,
                        "Warmup marker remained incomplete")
                completed.wait(0.01)
        account = observation.marker_identity(document, execution, source)
        witness = witness_factory(account)
        record.update(native_owner=witness.identity, frequency=witness.frequency, before=witness.priority_snapshot())
        require(callable(process_join),"Pre-write original-supervisor process join is required")
        record["pre_write_process_join"]=process_join(account)
        require(record["pre_write_process_join"]["engine_process"]["start_id"]==witness.process_creation_id(),
                "Retained owner process differs from controller child lifetime")
        before = policy_values(record["before"])
        require(before["relative_thread_priority"] == 0
                and before["process_priority_class"] in (0x20,0x4000,0x8000), "Original policy outside experiment scope")
        if assigned == "owner_plus_one":
            # Mark restoration as necessary BEFORE attempting a policy write.
            restore_required = True
            row = witness.set_relative(1)
            record["changes"].append(row)
            require(row["api_success"], "Owner +1 policy request failed")
        else:
            require(assigned == "reference", "Unknown assigned policy")
        record["applied"] = witness.priority_snapshot()
        expected = dict(before, relative_thread_priority=1 if assigned == "owner_plus_one" else 0)
        require(policy_values(record["applied"]) == expected, "Owner-only applied policy readback differs")
        record.update(status="HOLDING", hold_begin_qpc=witness.qpc())
        save()
        record["early_application_completion"] = completed.wait(8.0)
        record["restore_begin_qpc"] = witness.qpc()
        record["actual_hold_seconds"] = (record["restore_begin_qpc"]-record["hold_begin_qpc"])/witness.frequency
    except Exception as error:
        record["errors"].append(repr(error))
    finally:
        if witness:
            try:
                if restore_required:
                    row = witness.set_relative(0)
                    record["changes"].append(row)
                    require(row["api_success"], "Owner policy restoration failed")
                record["restored"] = witness.priority_snapshot()
            except Exception as error:
                record["errors"].append("RESTORE: "+repr(error))
            try:
                witness.close()
                record["handles_closed"] = True
            except Exception as error:
                record["errors"].append("CLOSE: "+repr(error))
        record["status"] = "RESTORED" if not record["errors"] else "FAILED"
        changes=record["changes"]
        record["changed_policy_exposure_seconds"]=(changes[-1]["after_qpc"]-changes[0]["before_qpc"])/record["frequency"] \
            if len(changes)==2 else (0.0 if not changes else None)
        try:
            record["validation"] = validate_policy(record, assigned)
        except Exception as error:
            record["status"] = "FAILED"
            record["errors"].append("VALIDATION: "+repr(error))
        save()
        result.update(record)


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application-root", type=Path, required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--native-candidate", type=Path, required=True)
    p.add_argument("--godot-archive", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--graphical", action="store_true")
    p.add_argument("--fixtures", nargs="+", choices=("wall","sand_water"), default=["wall","sand_water"])
    p.add_argument("--workers", nargs="+", type=int, choices=(1,4), default=[1,4])
    args = p.parse_args(argv)
    require(os.name == "nt", "Actual Windows control only")
    fixed = observation.application_tools(args.application_root)
    runner, windows = fixed.runner, fixed.windows
    output = args.output.resolve();output.mkdir(parents=True, exist_ok=False)
    receipt = output / "owner-policy-campaign.json"
    report = {"schema":"cybersand.006b.owner-policy-campaign.v1", "status":"RUNNING", "groups":[], "errors":[],
              "run_id":os.environ.get("GITHUB_RUN_ID"), "run_attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
              "host":{"hostname":platform.node(), "system":platform.platform(), "cpu_count":os.cpu_count()},
              "plan":{"fixtures":args.fixtures, "workers":args.workers, "ticks":600, "warmup":120,
                      "assigned_order":["reference","owner_plus_one","owner_plus_one","reference"],
                      "priority_hold_seconds":8.0, "wait_mode":"published_poll", "graphical":args.graphical},
              "production_selection":False, "original_mature_qualification":False,
              "scope":"Matched complete 600-tick work with a bounded post-warmup intervention during the authenticated process; exact measured-window overlap is not established without a Godot/QPC join"}
    runner.write_json(receipt,report)
    try:
        with windows.metadata_budget():
            report["observer"] = observer_identity()
            report["source"] = fixed.source_identity(args.expected_source)
            report["application_tools"] = observation.application_tool_identity(fixed)
            identity = windows.verify_retained_runtime(fixed.ROOT,native_candidate=args.native_candidate.resolve())
            native_sha = identity["cybersand_runtime"]["sha256"]
            godot,engine = windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher":godot,"godot_engine":Path(runner.restart_context.engine_executable(str(godot))),
                     "native":fixed.ROOT/windows.NATIVE,"rapier":fixed.ROOT/windows.RAPIER}
            binaries = fixed.binary_snapshot(paths)
            require(binaries["native"]["sha256"] == native_sha
                    and binaries["rapier"]["sha256"] == identity["rapier_runtime"]["sha256"]
                    and binaries["godot_launcher"]["sha256"] == engine["console_sha256"]
                    and binaries["godot_engine"]["sha256"] == engine["runtime_sha256"], "Pinned runtime mismatch")
            report.update(runtime=identity, engine=engine, binary_identity=binaries)
        directory=output/"00-import";directory.mkdir()
        case=runner.Case("import",("--editor","--quit"),runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0)
        environment=fixed.make_environment(output,"import",args.expected_source,native_sha,"published_poll")
        report["import"],failed=runner.run_case(str(godot),case,directory,"preflight",env=environment)
        require(not failed,"Original import failed")
        for fixture in args.fixtures:
            for workers in args.workers:
                group={"fixture":fixture,"workers":workers,"ticks":600,"warmup":120,"graphical":args.graphical,
                       "platform":"windows","executions":[]}
                report["groups"].append(group)
                for order,assigned in enumerate(report["plan"]["assigned_order"]):
                    label=f"{fixture}-w{workers}-{order}-{assigned}"
                    directory=output/label;directory.mkdir()
                    raw,marker=directory/"actual-fixed-work.json",directory/"trace-ready.json"
                    execution=uuid.uuid4().hex
                    case=fixed.companion_case(group,raw,execution,"observation")
                    environment=fixed.make_environment(output,label,args.expected_source,native_sha,"published_poll")
                    environment["CYBERSAND_006B_TRACE_READY"]=str(marker)
                    require(fixed.binary_snapshot(paths)==binaries,"Runtime changed before process")
                    completed=threading.Event();control={}
                    def pre_write_join(account):
                        # Reuse the sealed original query-only engine observer.
                        # The actual engine must be the pinned console's child,
                        # and that console must be a direct child of this driver.
                        observer=runner.restart_context.WindowsEngineObserver(str(godot))
                        inventory=observer.reader.inventory()
                        child=inventory.get(account["process_id"])
                        require(child is not None,"Owner process absent from live OS inventory")
                        launcher=inventory.get(child["parent_pid"])
                        require(launcher is not None and launcher["parent_pid"]==os.getpid(),
                                "Owner process is not this controller's launched engine child")
                        observer.sample(launcher["pid"])
                        observed=observer.result
                        expected=runner.restart_context.engine_pid({"pid":launcher["pid"],"command":[str(godot)],
                                                                  "engine_process":observed})
                        require(expected==account["process_id"],"Live supervisor engine identity differs from marker")
                        parent=observer.reader.identity(inventory[os.getpid()])
                        require(parent["start_id"]<=observed["launcher_start_id"]<=observed["start_id"],
                                "Live controller/launcher/engine creation order differs")
                        return {"controller_pid":os.getpid(),"controller_start_id":parent["start_id"],
                                "launcher_parent_pid":launcher["parent_pid"],"engine_process":observed,
                                "scope":"Original OS identity observer before any policy write"}
                    thread=threading.Thread(target=control_worker,args=(marker,completed,execution,args.expected_source,
                        assigned,directory/"owner-policy-control.json",control),
                        kwargs={"process_join":pre_write_join},name="006B-owner-only-control")
                    thread.start()
                    try:
                        process,failed=runner.run_case(str(godot),case,directory,"case",env=environment,observe_process_tree=True)
                    finally:
                        completed.set();thread.join()
                    row={"assigned_policy":assigned,"order":order,"execution_id":execution,"process":process,"failed":failed,
                         "control":control,"directory":label,"binary_after":fixed.binary_snapshot(paths),
                         "selected_environment":{k:environment[k] for k in ("CYBERSAND_SOURCE_REVISION",
                            "CYBERSAND_NATIVE_CADENCE_MODE","CYBERSAND_CI_WATCHDOG_SCALE","CYBERSAND_006B_TRACE_READY")}}
                    group["executions"].append(row)
                    runner.write_json(receipt,report)
                    require(not failed and row["binary_after"]==binaries,"Actual supervised process/runtime failed")
                    row["readback"]=fixed.read_fixed_work.read(raw,args.expected_source)
                    document=load(raw)
                    row["process_join"]=fixed.worker_process_join(document,process)
                    account=observation.marker_identity(load(marker),execution,args.expected_source)
                    require(account==document["result"]["thread_accounting_begin"],"Warmup identity differs from actual owner")
                    require(control["native_owner"]["thread_id"]==row["process_join"]["native_owner_thread_id"]
                            and control["native_owner"]["process_id"]==row["process_join"]["native_owner_process_id"],
                            "Controlled thread differs from actual supervised native owner")
                    require(control["pre_write_process_join"]["engine_process"]==process["engine_process"],
                            "Pre-write and original supervisor process lifetime differ")
                    row["policy_validation"]=validate_policy(control,assigned)
                    row["raw_sha256"]=digest(raw);row["marker_sha256"]=digest(marker)
                    row["control_sha256"]=digest(directory/"owner-policy-control.json")
                    runner.write_json(receipt,report)
                rows=group["executions"]
                require(len({r["readback"]["identity_sha256"] for r in rows})==1,"Actual physical work differs")
                require(all(policy_values(r["control"]["before"])==policy_values(rows[0]["control"]["before"]) for r in rows),
                        "Initial OS scheduling policy changed across ABBA arms")
                # Frozen application's join omits creation, retain that record;
                # independent admission derives it from the original OS receipt.
                group["equal_physical_work"]=True
                refs=[rows[0]["readback"],rows[3]["readback"]];cands=[r["readback"] for r in rows[1:3]]
                group["fixed_work_speed_ratio"]=sum(r["elapsed_seconds"] for r in refs)/sum(r["elapsed_seconds"] for r in cands)
                group["status"]="PASSED_CONTROL"
                runner.write_json(receipt,report)
        with windows.metadata_budget():
            require(fixed.source_identity(args.expected_source)==report["source"] and fixed.binary_snapshot(paths)==binaries,
                    "Application source/runtime changed during experiment")
            require(observer_identity()==report["observer"] and observation.application_tool_identity(fixed)==report["application_tools"],
                    "Observer/source helpers changed during experiment")
        report["status"]="COMPLETED_UNSELECTED_CONTROL"
    except Exception as error:
        report["status"]="FAILED";report["errors"].append(repr(error))
    runner.write_json(receipt,report)
    print(json.dumps({"status":report["status"],"errors":report["errors"]}))
    return int(report["status"]!="COMPLETED_UNSELECTED_CONTROL")


if __name__=="__main__":
    raise SystemExit(main())
