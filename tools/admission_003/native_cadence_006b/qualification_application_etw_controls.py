#!/usr/bin/env python3
"""Independent synthetic scheduler-chain and named-session lifecycle controls.

These controls execute Python reducers and a mocked WPR command boundary.
They do not execute Windows, collect ETW, or qualify application performance.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
from unittest.mock import patch


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def event(stamp, opcode, *, cpu=0, new=7, old=0, state=0, reason=0):
    return {"kind": "event", "timestamp": stamp, "opcode": opcode, "version": 2, "cpu": cpu,
            "new_tid": new, "old_tid": old, "header_tid": 99, "header_pid": 4,
            "old_state": state, "old_reason": reason, "ready_flags": 1 if opcode == 50 else 0,
            "new_priority": 8 if opcode == 36 else 0, "old_priority": 8 if opcode == 36 else 0,
            "old_ideal_cpu": 0, "adjust_reason": 0, "adjust_increment": 0}


def cycle(start=100, ready=600, resumed=100600):
    return [event(start, 36, new=11, old=7, state=5, reason=6),
            event(ready, 50), event(resumed, 36, old=11)]


def run(args):
    directory = args.reader.resolve().parent
    sys.path.insert(0, str(directory))
    spec = importlib.util.spec_from_file_location("independent_whole_worker_etw", args.reader)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    capture = sys.modules["timing_application_wpr"]
    paths = [args.reader, Path(capture.__file__), directory / "timing_etw_read.py",
             directory / "read_timing_specimen.py", directory / "timing_wpr.py"]
    identity = {p.name: sha(p) for p in paths}
    report = {"schema": "cybersand.006b.independent-application-etw-controls.v1", "status": "running",
              "scope": "Synthetic reducer inputs and mocked WPR command responses only; no Windows/ETW/application credit",
              "controls_sha256": sha(__file__), "input_files": identity, "controls": []}

    def check(label, function):
        try:
            function()
            row = {"name": label, "passed": True}
        except Exception as error:
            row = {"name": label, "passed": False, "error": repr(error)}
        report["controls"].append(row)

    def equal(actual, expected):
        if actual != expected:
            raise AssertionError(f"{actual!r} != {expected!r}")

    def reduce(values):
        return reader.reduce_worker(values, 1_000_000, 7)

    def count(values, cycles=0, preemptions=0, unknown=0):
        result = reduce(values)
        equal(len(result["complete_waiting_ready_running"]), cycles)
        equal(len(result["complete_preempted_ready"]), preemptions)
        equal(len(result["unknown_offcpu"]), unknown)
        return result

    check("positive-complete-waiting-ready-running", lambda: count(cycle(), 1))
    check("waiting-is-not-ready-latency", lambda: equal(
        [reduce(cycle())["complete_waiting_ready_running"][0][key] for key in
         ("waiting_to_ready_ms", "ready_to_running_ms", "readier_cause_identified")], [.5, 100, False]))
    check("input-order-does-not-rewrite-QPC-order", lambda: count(list(reversed(cycle())), 1))
    check("missing-ready-remains-unknown", lambda: count([cycle()[0], cycle()[2]], unknown=1))
    check("missing-switch-in-remains-partial", lambda: count(cycle()[:2]))
    check("missing-switch-out-remains-partial", lambda: count(cycle()[1:]))
    check("duplicate-ready-refused", lambda: count([cycle()[0], cycle()[1], event(700, 50), cycle()[2]]))
    check("same-stamp-ready-refused", lambda: count(cycle(100, 100, 200)))
    check("same-stamp-switch-in-refused", lambda: count(cycle(100, 200, 200)))
    check("same-CPU-positive-one-tick-permitted", lambda: count(cycle(100, 101, 102), 1))
    for label, index, stamps in (("out-to-ready", 1, (100, 101, 200)), ("ready-to-in", 2, (100, 200, 201))):
        values = cycle(*stamps)
        values[index]["cpu"] = 1
        check("cross-CPU-one-tick-ambiguous-" + label, lambda values=values: count(values))
    values = cycle(100, 102, 104)
    values[1]["cpu"] = 1
    check("cross-CPU-two-tick-ordered", lambda: count(values, 1))
    check("unknown-scheduler-state-does-not-become-wait", lambda: count(
        [event(100, 36, new=11, old=7, state=3), event(500, 36, old=11)], unknown=1))
    check("preempted-ready-kept-separate", lambda: count(
        [event(100, 36, new=11, old=7, state=1), event(500, 36, old=11)], preemptions=1))
    check("other-thread-ready-cannot-complete-owner", lambda: count(
        [cycle()[0], event(600, 50, new=77), cycle()[2]], unknown=1))
    check("boundary-fragment-does-not-poison-next-complete-cycle", lambda: count(
        [event(20, 50), event(30, 36, old=11), *cycle()], 1))
    check("running-duration-requires-paired-same-CPU-transitions", lambda: equal(
        reduce([event(100, 36, old=11), event(200, 36, new=11, old=7, state=5, cpu=1)])
        ["complete_scheduled_running_intervals"], []))
    check("running-duration-excludes-outer-boundaries", lambda: equal(
        reduce([event(100, 36, old=11), event(200, 36, new=11, old=7, state=5)])
        ["complete_scheduled_running_intervals"][0]["scheduled_running_ms"], .1))
    check("extra-owner-switch-out-refuses-uncompleted-interval", lambda: equal(
        len(reduce([cycle()[0], event(300, 36, new=11, old=7, state=5), *cycle()[1:]])
            ["refused_or_boundary_intervals"]), 1))

    def context(ambiguous=False, mismatch=False):
        values = cycle()
        if mismatch:
            values[-1]["old_tid"] = 22
        identities = [{"thread_id": 11, "process_id": 90}]
        if ambiguous:
            identities.append({"thread_id": 11, "process_id": 91})
        return reader.context_intervals(values, identities,
            reduce(values)["complete_waiting_ready_running"], 1_000_000)[0]

    check("context-occupant-is-observed-not-eligible-policy", lambda: equal(
        [context()[key] for key in ("processor_eligibility_known", "policy_cause_identified")], [False, False]))
    check("context-known-matched-CPU-span", lambda: equal(
        context()["cpu_observations"][0]["known_covered_ms"], 100))
    check("context-TID-reuse-remains-explicit", lambda: equal(
        context(True)["cpu_observations"][0]["occupants"][0]["process_identity_unambiguous"], False))
    check("context-missing-switch-identity-is-not-filled", lambda: equal(
        [context(mismatch=True)["cpu_observations"][0][key] for key in
         ("known_covered_ms", "unjoined_transition_ms", "occupants")], [0, 100, []]))

    marker = {"schema": "cybersand.006b.fixed-work-trace-ready.v1", "execution_id": "a" * 32,
              "source_revision": "b" * 40, "account": {"valid": True, "process_id": 44, "thread_id": 7}}

    def marker_refusal(forged):
        try:
            capture.marker_identity(forged, "a" * 32, "b" * 40)
        except (KeyError, ValueError, TypeError):
            return
        raise AssertionError("Invalid marker accepted")

    check("positive-native-marker-identity", lambda: equal(
        capture.marker_identity(marker, "a" * 32, "b" * 40), marker["account"]))
    for key, value in (("schema", "wrong"), ("execution_id", "c" * 32), ("source_revision", "c" * 40),
                       ("extra", "unauthenticated")):
        forged = copy.deepcopy(marker)
        forged[key] = value
        check("marker-refuses-" + key, lambda forged=forged: marker_refusal(forged))
    for key in ("process_id", "thread_id"):
        for value in (True, 1.0, 0, -1, 2 ** 32, "7"):
            forged = copy.deepcopy(marker)
            forged["account"][key] = value
            check(f"marker-refuses-{key}-{value!r}", lambda forged=forged: marker_refusal(forged))

    class Completed:
        def is_set(self):
            return False
        def wait(self, seconds):
            return False

    class Witness:
        instances = []
        def __init__(self, account):
            self.identity = {"thread_id": account["thread_id"], "process_id": account["process_id"],
                             "creation_filetime": 123, "access_mask": 0x800, "handle_retained_through_trace": True}
            self.frequency = 1_000_000
            self.counter = 100
            self.closed = False
            self.instances.append(self)
        def qpc(self):
            self.counter += 100
            return self.counter
        def priority_snapshot(self):
            return {"mocked": True}
        def close(self):
            self.closed = True

    def session(label, *, default="idle", start="success", active=True, stop="success"):
        with tempfile.TemporaryDirectory(prefix="006b-wpr-contract-") as temporary:
            root = Path(temporary)
            wpr = root / "wpr.exe"
            wpr.write_bytes(b"Synthetic WPR placeholder, not executable")
            marker_file = root / "marker.json"
            marker_file.write_text(json.dumps(marker))
            state = {"active": False, "calls": []}
            idle_text = b"WPR is not recording"
            active_text = b"WPR recording is in progress\nGeneralProfile\nMemory"

            def command(argv, **kwargs):
                state["calls"].append(list(argv))
                if "-cancel" in argv:
                    raise AssertionError("Cancellation was attempted")
                if "-start" in argv:
                    state["active"] = active
                    if start == "timeout":
                        raise subprocess.TimeoutExpired(argv, kwargs["timeout"], output=b"mock partial start")
                    return SimpleNamespace(returncode=1 if start == "nonzero" else 0, stdout=b"start response")
                if "-stop" in argv:
                    if "-instancename" not in argv:
                        raise AssertionError("An unowned default recording was stopped")
                    if stop == "success":
                        state["active"] = False
                        Path(argv[argv.index("-stop") + 1]).write_bytes(b"Synthetic trace bytes")
                    return SimpleNamespace(returncode=0 if stop == "success" else 1, stdout=b"stop response")
                if "-profiles" in argv:
                    return SimpleNamespace(returncode=0, stdout=b"GeneralProfile")
                if "-instancename" in argv:
                    return SimpleNamespace(returncode=0, stdout=active_text if state["active"] else idle_text)
                return SimpleNamespace(returncode=0, stdout=active_text if default == "active"
                                       else idle_text if default == "idle" else b"unrecognized local output")

            args = SimpleNamespace(expected_source="b" * 40, trace_seconds=1)
            result = {}
            before = len(Witness.instances)
            with patch.object(capture, "os", SimpleNamespace(name="nt")), \
                 patch.object(capture.shutil, "which", lambda _: str(wpr)), \
                 patch.object(capture, "NativeWitness", Witness), \
                 patch.object(capture.subprocess, "run", command):
                capture.capture_worker(args, root / "capture", marker_file, Completed(), "a" * 32, result)
            if default != "idle":
                equal(result["status"], "REFUSED")
                equal(any("-start" in argv or "-stop" in argv for argv in state["calls"]), False)
                return
            equal(all(witness.closed for witness in Witness.instances[before:]), True)
            if stop == "success":
                equal(state["active"], False)
            else:
                equal(result["status"], "STOP_UNRESOLVED")
            selected_instances = [argv[argv.index("-instancename") + 1] for argv in state["calls"]
                                  if "-instancename" in argv]
            equal(len(set(selected_instances)), 1)
            equal(selected_instances[0], result["instance"])
            equal(selected_instances[0].startswith("CyberSand006BApp_"), True)
            if start == "success" and stop == "success":
                equal(result["status"], "CAPTURED_UNDECODED")
                equal(result["owned_session_after_stop"], "idle")
            elif start != "success":
                equal(result["status"] == "CAPTURED_UNDECODED", False)

    for label, options in (
        ("successful-owned-session-retired", {}),
        ("existing-default-never-changed", {"default": "active"}),
        ("ambiguous-default-never-changed", {"default": "unknown"}),
        ("nonzero-partial-start-owned-state-retired", {"start": "nonzero"}),
        ("timed-out-partial-start-owned-state-retired", {"start": "timeout"}),
        ("failed-start-with-no-session-not-stopped", {"start": "nonzero", "active": False}),
        ("failed-stop-remains-unresolved", {"stop": "nonzero"}),
    ):
        check("mock-WPR-" + label, lambda label=label, options=options: session(label, **options))

    report["input_files_unchanged"] = identity == {p.name: sha(p) for p in paths}
    report["passed"] = sum(row["passed"] for row in report["controls"])
    report["failed"] = len(report["controls"]) - report["passed"]
    report["status"] = "PASS" if report["failed"] == 0 and report["input_files_unchanged"] else "FAIL"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key: report[key] for key in ("status", "passed", "failed", "input_files_unchanged")}))
    return 0 if report["status"] == "PASS" else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(run(parser.parse_args()))
