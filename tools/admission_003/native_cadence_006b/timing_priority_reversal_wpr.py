#!/usr/bin/env python3
"""Bounded same-process A/B/A scheduler discrimination on a sealed application.

One separate 1,800-tick actual Main companion retains published polling and all
physical/debt/rate policy. Inside an owned WPR session: two requested seconds
unchanged, eight seconds of either unchanged reference or owner-only +1, then
two seconds after verified restoration. These are raw-QPC scheduler bands, not
Godot clock bands or a production policy selection.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import threading
import uuid

import timing_application_wpr as observation
import timing_owner_priority_experiment as policy

require, load, digest = observation.require, observation.load, observation.digest


def observer_identity():
    result = observation.observer_identity()
    root = Path(__file__).resolve().parents[3]
    for path in (Path(__file__), Path(__file__).with_name("timing_priority_reversal_read.py"),
                 Path(policy.__file__), Path(policy.__file__).with_name("timing_owner_priority_controls.py")):
        name = path.relative_to(root).as_posix()
        require(hashlib.sha256(subprocess.check_output(["git", "-C", str(root), "show", "HEAD:" + name])).hexdigest()
                == digest(path), "Uncommitted reversal observer: " + name)
        result["files"][name] = digest(path)
    result["scope"] = "Separate explicit priority-reversal observer; sealed application source and original WPR lifecycle retained"
    return result


def pre_write_process_join(runner, godot, account):
    observed = runner.restart_context.WindowsEngineObserver(str(godot))
    inventory = observed.reader.inventory()
    child = inventory.get(account["process_id"])
    require(child is not None, "Owner process absent from original live OS inventory")
    launcher = inventory.get(child["parent_pid"])
    require(launcher is not None and launcher["parent_pid"] == os.getpid(), "Owner is not this controller's engine child")
    observed.sample(launcher["pid"])
    identity = observed.result
    require(runner.restart_context.engine_pid({"pid": launcher["pid"], "command": [str(godot)],
            "engine_process": identity}) == account["process_id"], "Original live supervisor identity differs")
    parent = observed.reader.identity(inventory[os.getpid()])
    require(parent["start_id"] <= identity["launcher_start_id"] <= identity["start_id"], "Process creation order differs")
    return {"controller_pid": os.getpid(), "controller_start_id": parent["start_id"],
            "launcher_parent_pid": launcher["parent_pid"], "engine_process": identity,
            "scope": "Original OS process identity observer before any scheduling write"}


def validate_outer_snapshot(snapshot):
    """Authenticate the full read-only witness, including its query interval."""
    names = {"relative_thread_priority", "dynamic_boost_disabled", "process_priority_class"}
    require(type(snapshot) is dict and set(snapshot) == names | {"begin_qpc", "end_qpc", "process_query", "scope"},
            "Outer policy snapshot fields differ")
    require(all(type(snapshot[k]) is int and snapshot[k] > 0 for k in ("begin_qpc", "end_qpc"))
            and snapshot["begin_qpc"] <= snapshot["end_qpc"] and type(snapshot["scope"]) is str,
            "Outer policy snapshot QPC/type differs")
    query = snapshot["process_query"]
    require(type(query) is dict and set(query) == {"available", "access_mask", "error"}
            and query["available"] is True and type(query["access_mask"]) is int and query["access_mask"] == 0x1000
            and type(query["error"]) is int and query["error"] == 0, "Outer read-only process query unavailable")
    for name in names:
        row = snapshot[name]
        require(type(row) is dict and set(row) == {"available", "value", "error", "reason"}
                and row["available"] is True and type(row["error"]) is int and row["error"] == 0
                and row["reason"] == "", "Outer policy API query invalid")
    return policy.policy_values(snapshot)


def validate_reversal(record, capture=None):
    require(record["schema"] == "cybersand.006b.priority-reversal-control.v1" and record["status"] == "RESTORED_AND_POST_OBSERVED",
            "Reversal did not complete all phases")
    require(record["requested_seconds"] == {"pre": 2.0, "intervention": 8.0, "post": 2.0}
            and record["application_completed_during_phases"] is False and record["errors"] == []
            and record["read_only_handle_closed"] is True, "Reversal phase/lifetime/cleanup failed")
    control = record["policy_control"]
    policy.validate_policy(control, record["assigned_policy"])
    require(record["frequency"] == control["frequency"] and type(record["frequency"]) is int and record["frequency"] > 0,
            "Reversal clock domain differs")
    owner = record["native_owner"]
    require(all(owner[k] == control["native_owner"][k] for k in ("thread_id", "process_id", "creation_filetime")),
            "Reversal policy handle belongs to a different owner lifetime")
    require(validate_outer_snapshot(record["before_pre"]) == policy.policy_values(control["before"])
            == validate_outer_snapshot(record["after_post"]), "Outer reversal policy did not remain/return unchanged")
    bands = record["bands"]
    require(set(bands) == {"pre", "intervention", "post"}, "Reversal band population differs")
    ordered = []
    for label in ("pre", "intervention", "post"):
        row = bands[label]
        require(set(row) == {"begin_qpc", "end_qpc"}
                and all(type(row[k]) is int and row[k] > 0 for k in row) and row["begin_qpc"] < row["end_qpc"],
                "Reversal band clock/type")
        ordered += [row["begin_qpc"], row["end_qpc"]]
    require(ordered == sorted(ordered), "Reversal bands overlap or invert")
    require(record["before_pre"]["end_qpc"] <= bands["pre"]["begin_qpc"]
            and bands["post"]["end_qpc"] <= record["after_post"]["begin_qpc"],
            "Outer policy queries do not bracket the reversal bands")
    changes = control["changes"]
    expected_middle = {"begin_qpc": changes[0]["after_qpc"], "end_qpc": changes[1]["before_qpc"]} if changes else {
        "begin_qpc": control["hold_begin_qpc"], "end_qpc": control["restore_begin_qpc"]}
    require(bands["intervention"] == expected_middle, "Intervention band is not joined to actual write/hold witnesses")
    require(bands["pre"]["end_qpc"] == (changes[0]["before_qpc"] if changes else control["hold_begin_qpc"])
            and bands["post"]["begin_qpc"] == (changes[1]["after_qpc"] if changes else control["restored"]["end_qpc"]),
            "Reversal boundary does not exclude policy API uncertainty")
    duration = {k: (v["end_qpc"] - v["begin_qpc"]) / record["frequency"] for k, v in bands.items()}
    require(1.99 <= duration["pre"] <= 4.0 and 7.99 <= duration["intervention"] <= 9.0
            and 1.99 <= duration["post"] <= 4.0 and (ordered[-1] - ordered[0]) / record["frequency"] <= 17.0,
            "Observed reversal phases overran admitted bounds")
    if capture is not None:
        require(capture["status"] == "CAPTURED_UNDECODED" and capture["frequency"] == record["frequency"]
                and capture["begin_qpc"] <= ordered[0] < ordered[-1] <= capture["end_qpc"], "Bands escaped owned active WPR scope")
        require(capture["begin_qpc"] <= record["before_pre"]["begin_qpc"]
                and record["after_post"]["end_qpc"] <= capture["end_qpc"],
                "Outer policy queries escaped owned active WPR scope")
        require(capture["native_owner"] == owner, "WPR and policy controller hold different native owner identities")
    return {"seconds": duration, "assigned_policy": record["assigned_policy"], "godot_qpc_epochs_joined": False,
            "production_selection": False, "policy_apis_excluded_from_bands": True}


class ReversalCompletion:
    """Event-compatible trace wait with explicit work only at the active 12s wait.

    The unmodified capture_worker calls wait(12) only after owned WPR activation,
    the opening QPC boundary and initial read-only policy snapshot. Its shorter
    marker waits simply delegate. No monkeypatch or change to trace cleanup.
    """
    def __init__(self, completed, marker, execution, source, assigned, directory, process_join,
                 witness_factory=observation.NativeWitness, policy_controller=policy.control_worker):
        self.completed, self.marker, self.execution, self.source = completed, marker, execution, source
        self.assigned, self.directory, self.process_join = assigned, directory, process_join
        self.witness_factory, self.policy_controller = witness_factory, policy_controller
        self.started = False
        self.record = {"schema": "cybersand.006b.priority-reversal-control.v1", "status": "WAITING_FOR_ACTIVE_TRACE",
            "execution_id": execution, "source": source, "assigned_policy": assigned,
            "requested_seconds": {"pre": 2.0, "intervention": 8.0, "post": 2.0}, "errors": [],
            "read_only_handle_closed": False, "production_selection": False,
            "scope": "Same-process raw-QPC scheduler bands; no Godot epoch mapping or whole-process policy writes"}
        self.receipt = directory / "priority-reversal-control.json"
        self.save()

    def save(self):
        self.receipt.write_text(json.dumps(self.record, indent=2, sort_keys=True) + "\n")

    def is_set(self):
        return self.completed.is_set()

    def wait(self, seconds):
        if seconds != 12:
            return self.completed.wait(seconds)
        require(not self.started, "Active trace reversal wait invoked twice")
        self.started = True
        witness = None
        try:
            require(not self.completed.is_set(), "Application completed before trace reversal")
            account = observation.marker_identity(load(self.marker), self.execution, self.source)
            witness = self.witness_factory(account)
            self.record.update(native_owner=witness.identity, frequency=witness.frequency, before_pre=witness.priority_snapshot())
            require(policy.policy_values(self.record["before_pre"])["relative_thread_priority"] == 0, "Pre-period owner not normal")
            pre_begin = witness.qpc()
            require(not self.completed.wait(2.0), "Application completed during unchanged pre-period")
            controlled = {}
            self.policy_controller(self.marker, self.completed, self.execution, self.source, self.assigned,
                self.directory / "owner-policy-control.json", controlled, process_join=self.process_join)
            self.record["policy_control"] = controlled
            self.record["policy_control_file"] = "owner-policy-control.json"
            self.record["policy_control_sha256"] = digest(self.directory / self.record["policy_control_file"])
            policy.validate_policy(controlled, self.assigned)
            changes = controlled["changes"]
            require(not self.completed.wait(2.0), "Application completed during restored post-period")
            post_end = witness.qpc()
            self.record["after_post"] = witness.priority_snapshot()
            self.record["bands"] = {
                "pre": {"begin_qpc": pre_begin, "end_qpc": changes[0]["before_qpc"] if changes else controlled["hold_begin_qpc"]},
                "intervention": {"begin_qpc": changes[0]["after_qpc"] if changes else controlled["hold_begin_qpc"],
                                 "end_qpc": changes[1]["before_qpc"] if changes else controlled["restore_begin_qpc"]},
                "post": {"begin_qpc": changes[1]["after_qpc"] if changes else controlled["restored"]["end_qpc"], "end_qpc": post_end}}
            self.record.update(application_completed_during_phases=self.completed.is_set(), status="RESTORED_AND_POST_OBSERVED")
        except Exception as error:
            self.record["errors"].append(repr(error)); self.record["status"] = "FAILED"
            raise
        finally:
            if witness is not None:
                try:
                    witness.close(); self.record["read_only_handle_closed"] = True
                except Exception as error:
                    self.record["errors"].append("CLOSE: " + repr(error)); self.record["status"] = "FAILED"
            self.save()
        self.record["validation"] = validate_reversal(self.record)
        self.save()
        return self.completed.is_set()


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application-root", type=Path, required=True)
    p.add_argument("--expected-source", required=True)
    p.add_argument("--native-candidate", type=Path, required=True)
    p.add_argument("--godot-archive", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--graphical", action="store_true")
    p.add_argument("--fixture", choices=("wall", "sand_water"), default="wall")
    p.add_argument("--workers", type=int, choices=(1, 4), default=1)
    p.add_argument("--assigned-policy", choices=("reference", "owner_plus_one"), required=True)
    args = p.parse_args(argv); args.trace_seconds = 12
    require(os.name == "nt", "Actual Windows reversal only")
    fixed = observation.application_tools(args.application_root); runner, windows = fixed.runner, fixed.windows
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    receipt = output / "application-trace.json"; execution = uuid.uuid4().hex
    group = {"fixture": args.fixture, "workers": args.workers, "ticks": 1800, "warmup": 120,
             "graphical": args.graphical, "platform": "windows"}
    report = {"schema": "cybersand.006b.application-trace.v1", "status": "STARTING", "execution_id": execution,
        "plan": group, "mode": "published_poll", "trace_seconds": 12, "evidence_root": str(output),
        "project_path": str(fixed.ROOT / "godot"), "run_id": os.environ.get("GITHUB_RUN_ID"),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "driver_sha256": digest(Path(__file__)),
        "performance_admission": False, "original_mature_qualification": False, "application_qualification": False,
        "scope": "Explicit external owner-priority reversal during owned WPR; original wait/physical/debt/rate policy retained",
        "external_policy_assignment": args.assigned_policy, "errors": []}
    runner.write_json(receipt, report)
    try:
        with windows.metadata_budget():
            report["observer"] = observer_identity(); report["source"] = fixed.source_identity(args.expected_source)
            report["application_tools"] = observation.application_tool_identity(fixed)
            identity = windows.verify_retained_runtime(fixed.ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = identity["cybersand_runtime"]["sha256"]
            godot, engine = windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher": godot, "godot_engine": Path(runner.restart_context.engine_executable(str(godot))),
                "native": fixed.ROOT / windows.NATIVE, "rapier": fixed.ROOT / windows.RAPIER}
            binaries = fixed.binary_snapshot(paths)
            require(binaries["native"]["sha256"] == native_sha and binaries["rapier"]["sha256"] == identity["rapier_runtime"]["sha256"]
                and binaries["godot_launcher"]["sha256"] == engine["console_sha256"]
                and binaries["godot_engine"]["sha256"] == engine["runtime_sha256"], "Pinned genuine runtime mismatch")
            report.update(runtime=identity, engine=engine, binary_before=binaries)
        import_dir = output / "00-import"; import_dir.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        env = fixed.make_environment(output, "import", args.expected_source, native_sha, "published_poll")
        report["import"], failed = runner.run_case(str(godot), import_case, import_dir, "preflight", env=env)
        require(not failed, "Original import failed")
        directory = output / "case"; directory.mkdir(); raw = directory / "actual-fixed-work.json"; marker = output / "trace-ready.json"
        case = fixed.companion_case(group, raw, execution, "reference")
        environment = fixed.make_environment(output, "case", args.expected_source, native_sha, "published_poll")
        environment["CYBERSAND_006B_TRACE_READY"] = str(marker)
        report["selected_environment"] = {k: environment[k] for k in ("CYBERSAND_NATIVE_CADENCE_MODE", "CYBERSAND_SOURCE_REVISION",
            "CYBERSAND_CI_WATCHDOG_SCALE", "CYBERSAND_006B_TRACE_READY")}
        require(fixed.binary_snapshot(paths) == binaries, "Binary changed before reversal")
        completed = threading.Event(); capture = {}
        phase = ReversalCompletion(completed, marker, execution, args.expected_source, args.assigned_policy, output,
            lambda account: pre_write_process_join(runner, godot, account))
        tracer = threading.Thread(target=observation.capture_worker,
            args=(args, output / "capture", marker, phase, execution, capture), name="006B-owned-WPR-reversal")
        tracer.start()
        try:
            process, failed = runner.run_case(str(godot), case, directory, "case", env=environment, observe_process_tree=True)
            report.update(process=process, process_failed=failed)
        finally:
            completed.set(); tracer.join()
        report.update(capture=capture, capture_file="capture/application-wpr-capture.json",
            capture_sha256=digest(output / "capture/application-wpr-capture.json"), binary_after=fixed.binary_snapshot(paths))
        require(not failed and report["binary_after"] == binaries, "Original supervised process/runtime failed")
        report["readback"] = fixed.read_fixed_work.read(raw, args.expected_source)
        document = load(raw); report["worker_process_join"] = fixed.worker_process_join(document, process)
        require(observation.marker_identity(load(marker), execution, args.expected_source) == document["result"]["thread_accounting_begin"],
                "Warmup marker differs from completed native owner")
        report.update(raw_file="case/actual-fixed-work.json", raw_sha256=digest(raw), marker_file=marker.name, marker_sha256=digest(marker),
            external_policy_file=phase.receipt.name, external_policy_sha256=digest(phase.receipt), external_policy=phase.record)
        report["reversal_validation"] = validate_reversal(phase.record, capture)
        controlled = phase.record["policy_control"]
        require(controlled["pre_write_process_join"]["engine_process"] == process["engine_process"]
                and capture["native_owner"]["thread_id"] == report["worker_process_join"]["native_owner_thread_id"]
                and capture["native_owner"]["process_id"] == report["worker_process_join"]["native_owner_process_id"],
                "Reversal owner differs from original supervised engine lifetime")
        with windows.metadata_budget():
            require(fixed.source_identity(args.expected_source) == report["source"] and fixed.binary_snapshot(paths) == binaries,
                    "Sealed application changed during reversal")
            require(observer_identity() == report["observer"] and observation.application_tool_identity(fixed) == report["application_tools"],
                    "Observer/application helpers changed during reversal")
        report["status"] = "CAPTURED_UNDECODED"
    except Exception as error:
        report["status"] = "FAILED"; report["errors"].append(repr(error))
    runner.write_json(receipt, report)
    print(json.dumps({"status": report["status"], "receipt": str(receipt), "errors": report["errors"]}))
    return int(report["status"] != "CAPTURED_UNDECODED")


if __name__ == "__main__":
    raise SystemExit(main())
