#!/usr/bin/env python3
"""Independent synthetic admission controls, not Windows execution evidence."""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path


def blank_policy():
    return {"valid": False, "priority_valid": False, "process_class_valid": False,
            "boost_valid": False, "clock_valid": False, "relative_priority": 0,
            "process_priority_class": 0, "dynamic_boost_disabled": False,
            "priority_error": 0, "process_class_error": 0, "boost_error": 0,
            "begin_qpc": 0, "end_qpc": 0}


def policy(relative, begin, end):
    result = blank_policy()
    result.update(valid=True, priority_valid=True, process_class_valid=True, boost_valid=True,
                  clock_valid=True, relative_priority=relative, process_priority_class=0x8000,
                  begin_qpc=begin, end_qpc=end)
    return result


def native():
    result = {key: False for key in (
        "supported enter_attempted main_thread_refused reenter_refused entered active restore_required "
        "relative_priority_restored restore_verified handle_open handle_closed thread_terminated "
        "policy_interference finish_on_other_thread apply_called apply_succeeded restore_called restore_succeeded "
        "qpc_frequency_valid binding_identity_checked binding_identity_valid").split()}
    result.update({key: 0 for key in (
        "enter_calls finish_calls restore_attempts restore_failures close_attempts close_failures "
        "destructor_restore_attempts process_id thread_id finish_thread_id thread_creation_filetime duplicate_error "
        "identity_error clock_error apply_error restore_error last_restore_failure_error exit_code_error close_error "
        "last_close_failure_error exit_code godot_caller_id godot_main_id qpc_frequency apply_begin_qpc "
        "apply_end_qpc restore_begin_qpc restore_end_qpc").split()})
    result.update(schema="cybersand.native-owner-policy.v1", phase="not_entered", reason="",
                  identity_operation="", binding_refusal="")
    for name in ("before", "applied", "before_restore", "restored", "last_restore_failure"):
        result[name] = blank_policy()
    return result


def fixture(platform="Windows", requested="owner_plus_one"):
    before = {"schema": "cybersand.owner-policy-scope.v1", "requested": requested,
              "requested_environment": requested, "loop_scope_serial": 1, "phase": "running",
              "effective": "normal", "binding_available": True,
              "instance_available": requested != "normal", "native": {}}
    after = copy.deepcopy(before); after["phase"] = "finished"
    accounts = [{"schema": "cybersand.native-owner-thread-accounting.v3", "valid": True,
                 "process_id": 42, "thread_id": 41, "priority_valid": platform == "Windows",
                 "relative_priority": int(platform == "Windows" and requested == "owner_plus_one"),
                 "process_priority_class": 0x8000 if platform == "Windows" else 0,
                 "dynamic_boost_disabled": False, "priority_query_error": 0,
                 "process_class_query_error": 0, "boost_query_error": 0} for _ in range(2)]
    clock = {"available": True, "frequency": 1_000_000,
             "measured_native_begin_qpc_bounds": [200, 201], "measured_native_end_qpc_bounds": [900, 901]}
    if requested == "normal":
        return [before, after, platform, accounts, clock]
    a = native()
    a.update(enter_attempted=True, enter_calls=1, binding_identity_checked=True,
             binding_identity_valid=True, godot_caller_id=10, godot_main_id=11)
    if platform == "Linux":
        a.update(phase="inapplicable", reason="windows_only")
        b = copy.deepcopy(a); b["finish_calls"] = 1
    else:
        a.update(supported=True, entered=True, active=True, restore_required=True, handle_open=True,
                 apply_called=True, apply_succeeded=True, qpc_frequency_valid=True,
                 process_id=42, thread_id=41, thread_creation_filetime=12345, qpc_frequency=1_000_000,
                 phase="active", apply_begin_qpc=120, apply_end_qpc=130,
                 before=policy(0, 100, 110), applied=policy(1, 125, 129))
        b = copy.deepcopy(a)
        b.update(phase="restored", active=False, restore_required=False, handle_open=False, handle_closed=True,
                 relative_priority_restored=True, restore_verified=True, restore_called=True, restore_succeeded=True,
                 finish_calls=1, finish_thread_id=41, restore_attempts=1, close_attempts=1, exit_code=259,
                 before_restore=policy(1, 1000, 1010), restored=policy(0, 1025, 1030),
                 restore_begin_qpc=1020, restore_end_qpc=1040)
        before["effective"] = "owner_plus_one"
    before["native"], after["native"] = a, b
    return [before, after, platform, accounts, clock]


def mutations():
    rows = []
    def add(label, mutate, base=None):
        rows.append((label, base or fixture, mutate))
    for side in (0, 1):
        for key in ("supported", "enter_attempted", "entered", "apply_called", "apply_succeeded",
                    "qpc_frequency_valid", "binding_identity_checked", "binding_identity_valid"):
            add(f"windows-{side}-{key}-false", lambda x, s=side, k=key: x[s]["native"].update({k: False}))
        for key in ("main_thread_refused", "reenter_refused", "thread_terminated", "policy_interference", "finish_on_other_thread"):
            add(f"windows-{side}-{key}-true", lambda x, s=side, k=key: x[s]["native"].update({k: True}))
    for key in ("relative_priority_restored", "restore_verified", "restore_succeeded", "handle_closed"):
        add("active-"+key, lambda x, k=key: x[0]["native"].update({k: True}))
    for key in ("finish_thread_id", "close_attempts", "destructor_restore_attempts", "restore_begin_qpc", "restore_end_qpc", "exit_code"):
        add("active-nonzero-"+key, lambda x, k=key: x[0]["native"].update({k: 1}))
    add("restored-owner-not-still-active", lambda x: x[1]["native"].update(exit_code=0))
    for side, keys in ((0, ("before_restore", "restored", "last_restore_failure")), (1, ("last_restore_failure",))):
        for key in keys:
            add(f"unexecuted-policy-{side}-{key}", lambda x, s=side, k=key: x[s]["native"].update({k: policy(0, 10, 20)}))
    for side in (0, 1):
        for key in ("enter_calls", "thread_id", "qpc_frequency", "thread_creation_filetime", "apply_end_qpc"):
            add(f"bool-counter-{side}-{key}", lambda x, s=side, k=key: x[s]["native"].update({k: True}))
        add(f"unknown-native-field-{side}", lambda x, s=side: x[s]["native"].update(unrecognized=True))
    for key, value in (("apply_end_qpc", 201), ("restore_begin_qpc", 900)):
        if key == "apply_end_qpc":
            def late_apply(x):
                for side in (0, 1): x[side]["native"]["apply_end_qpc"] = 201
            add("apply-after-begin-lower-bound", late_apply)
        else:
            def early_restore(x):
                x[1]["native"].update(before_restore=policy(1, 880, 890), restore_begin_qpc=900)
            add("restore-before-end-upper-bound", early_restore)
    add("owner-account-process-mismatch", lambda x: x[3][1].update(process_id=43))
    add("owner-account-thread-mismatch", lambda x: x[3][1].update(thread_id=40))
    add("frequency-mismatch", lambda x: x[4].update(frequency=2_000_000))
    add("clock-unavailable", lambda x: x[4].update(available=False))
    add("scope-serial-changed", lambda x: x[1].update(loop_scope_serial=2))
    add("normal-created-instance", lambda x: x[0].update(instance_available=True), lambda: fixture(requested="normal"))
    add("normal-retained-native", lambda x: x[0].update(native={"active":True}), lambda: fixture(requested="normal"))
    for platform in ("Windows", "Linux"):
        for requested in ("normal", "owner_plus_one"):
            factory = lambda p=platform, r=requested: fixture(p, r)
            for side in (0, 1):
                add(f"account-{platform}-{requested}-{side}-priority-type",
                    lambda x, s=side: x[3][s].update(relative_priority=True), factory)
                add(f"account-{platform}-{requested}-{side}-query-error-type",
                    lambda x, s=side: x[3][s].update(priority_query_error=False), factory)
                for key in ("priority_query_error", "process_class_query_error", "boost_query_error"):
                    add(f"account-{platform}-{requested}-{side}-{key}",
                        lambda x, s=side, k=key: x[3][s].update({k:5}), factory)
            def wrong_priority(x):
                for account in x[3]: account["relative_priority"] = 2
            add(f"account-{platform}-{requested}-wrong-priority", wrong_priority, factory)
            def wrong_validity(x):
                for account in x[3]: account["priority_valid"] = not account["priority_valid"]
            add(f"account-{platform}-{requested}-wrong-validity", wrong_validity, factory)
            add(f"account-{platform}-{requested}-class-changes",
                lambda x: x[3][1].update(process_priority_class=0x20), factory)
            add(f"account-{platform}-{requested}-boost-changes",
                lambda x: x[3][1].update(dynamic_boost_disabled=True), factory)
    for side in (0, 1):
        for key in ("enter_attempted", "binding_identity_valid"):
            add(f"linux-{side}-{key}-false", lambda x, s=side, k=key: x[s]["native"].update({k: False}), lambda: fixture("Linux"))
        for key in ("apply_succeeded", "restore_succeeded", "relative_priority_restored", "restore_verified", "qpc_frequency_valid", "handle_closed"):
            add(f"linux-impossible-{side}-{key}", lambda x, s=side, k=key: x[s]["native"].update({k: True}), lambda: fixture("Linux"))
        for key in ("process_id", "thread_id", "thread_creation_filetime", "apply_begin_qpc", "restore_begin_qpc", "apply_error", "restore_attempts", "close_attempts"):
            def change(x, s=side, k=key):
                # Preserve the existing across-scope identity join to isolate
                # the Linux zero-operation contract, not a mismatched pair.
                for target in ((0, 1) if k in ("process_id", "thread_id", "thread_creation_filetime") else (s,)):
                    x[target]["native"][k] = 1
            add(f"linux-impossible-{side}-{key}", change, lambda: fixture("Linux"))
        add(f"linux-invented-policy-{side}", lambda x, s=side: x[s]["native"].update(before=policy(0, 100, 110)), lambda: fixture("Linux"))
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, default=Path(__file__).with_name("read_production_policy.py"))
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    spec = importlib.util.spec_from_file_location("reviewed_production_policy", args.reader.resolve())
    reader = importlib.util.module_from_spec(spec); spec.loader.exec_module(reader)
    positives = []
    for platform in ("Windows", "Linux"):
        for requested in ("normal", "owner_plus_one"):
            values = fixture(platform, requested)
            positives.append({"platform":platform, "requested":requested, "readback":reader.read(*values)})
    rejected, accepted = [], []
    for label, factory, change in mutations():
        values = factory(); change(values)
        try:
            reader.read(*values)
        except (ValueError, KeyError, TypeError) as error:
            rejected.append({"name":label, "error":str(error)})
        else:
            accepted.append(label)
    report = {"schema":"cybersand.006b.production-policy-independent-controls.v1",
              "status":"PASS" if not accepted else "READER_GAPS", "positive_count":len(positives),
              "adverse_count":len(rejected)+len(accepted), "rejected_count":len(rejected),
              "accepted_adverse":accepted, "positives":positives, "rejected":rejected,
              "reader":str(args.reader.resolve()), "reader_sha256":hashlib.sha256(args.reader.read_bytes()).hexdigest(),
              "controls_sha256":hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "actual_windows_execution":False,
              "scope":"Synthetic scope-state, clock-coverage and lifecycle admission controls; independent of paired-clock derivation proof"}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k:report[k] for k in ("status", "positive_count", "adverse_count", "rejected_count", "accepted_adverse")}))
    return int(bool(accepted))


if __name__ == "__main__":
    raise SystemExit(main())
