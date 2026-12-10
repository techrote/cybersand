#!/usr/bin/env python3
"""Bounded, separately labelled scheduler trace of the actual Main companion.

The original supervisor still owns process lifetime and its 240-second bound.
Tracing begins only after the optional post-warmup marker. It never blocks the
native worker and stops after at most the selected 1--60 second observation
window, or when the supervised process finishes. WPR flushing is additional.
This is a diagnostic observation, never an ABBA performance admission.
"""
from __future__ import annotations

import argparse
import ctypes
import datetime
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import threading
import time
import uuid

from read_timing_specimen import object_without_duplicates, require
from timing_wpr import decoded, digest, recording_state


def application_tools(root):
    """Load the sealed application's existing tools, without rewriting ROOTs."""
    root = Path(root).resolve()
    directory = root / "tools/admission_003/native_cadence_006b"
    path = directory / "run_fixed_work.py"
    require(path.is_file(), "Explicit application checkout lacks its original fixed-work driver")
    sys.path.insert(0, str(directory))
    spec = importlib.util.spec_from_file_location("_006b_sealed_application_fixed_tools", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    require(module.ROOT == root and Path(module.read_fixed_work.__file__).resolve().parent == directory
            and Path(module.runner.__file__).resolve().parents[2] == root,
            "Application helper imports escaped the explicit checkout")
    return module


def observer_identity():
    root = Path(__file__).resolve().parents[3]
    def git(*argv):
        return subprocess.check_output(["git", "-C", str(root), *argv]).decode().strip()
    paths = [Path(__file__), *[Path(__file__).with_name(name) for name in (
        "timing_application_etw.py", "timing_wpr.py", "timing_etw_read.py", "read_timing_specimen.py", "timing_etw_decode.cpp")]]
    files = {}
    for path in paths:
        relative = path.relative_to(root).as_posix()
        data = subprocess.check_output(["git", "-C", str(root), "show", "HEAD:"+relative])
        import hashlib
        require(hashlib.sha256(data).hexdigest() == digest(path), "Observer differs from its declared Git commit: "+relative)
        files[relative] = digest(path)
    return {"commit": git("rev-parse", "HEAD"), "tree": git("rev-parse", "HEAD^{tree}"), "files": files,
            "scope": "Separate observer source; the application checkout retains its own source guard"}


def application_tool_identity(fixed):
    paths = [Path(fixed.__file__), Path(fixed.read_fixed_work.__file__), Path(fixed.runner.__file__),
             Path(fixed.windows.__file__), fixed.ROOT / "godot/tests/probe_native_cadence_fixed_work.gd",
             fixed.ROOT / "godot/tests/support/native_cadence_fixed_worker.gd"]
    return {path.relative_to(fixed.ROOT).as_posix(): digest(path) for path in paths}


def load(path):
    require(path.stat().st_size <= 32 * 1024 * 1024, "Unbounded JSON evidence")
    return json.loads(path.read_bytes(), object_pairs_hook=object_without_duplicates)


def marker_identity(marker, execution, source):
    require(type(marker) is dict and set(marker) == {"schema", "execution_id", "source_revision", "account"}
            and marker["schema"] == "cybersand.006b.fixed-work-trace-ready.v1",
            "Unexpected trace-ready marker schema")
    require(marker["execution_id"] == execution and marker["source_revision"] == source,
            "Trace marker belongs to another execution/source")
    account = marker["account"]
    require(type(account) is dict and account.get("valid") is True, "Native thread accounting unavailable")
    require(all(type(account.get(k)) is int and 0 < account[k] <= 0xffffffff
                for k in ("thread_id", "process_id")), "Native process/thread identity invalid")
    return account


class NativeWitness:
    """Read-only live thread identity and QPC; no scheduling policy writes."""
    def __init__(self, account):
        from ctypes import wintypes
        self.kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        self.kernel.QueryPerformanceCounter.argtypes = [ctypes.POINTER(ctypes.c_int64)]
        self.kernel.QueryPerformanceCounter.restype = wintypes.BOOL
        self.kernel.QueryPerformanceFrequency.argtypes = [ctypes.POINTER(ctypes.c_int64)]
        self.kernel.QueryPerformanceFrequency.restype = wintypes.BOOL
        self.kernel.OpenThread.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        self.kernel.OpenThread.restype = wintypes.HANDLE
        self.kernel.GetProcessIdOfThread.argtypes = [wintypes.HANDLE]
        self.kernel.GetProcessIdOfThread.restype = wintypes.DWORD
        self.kernel.GetThreadTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
        self.kernel.GetThreadTimes.restype = wintypes.BOOL
        self.kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        self.kernel.CloseHandle.restype = wintypes.BOOL
        self.wintypes = wintypes
        self.process_handle = None
        # These queries are optional context, not a prerequisite to tracing.
        self.priority_api = {}
        for name, arguments, result in (
            ("GetThreadPriority", [wintypes.HANDLE], ctypes.c_int),
            ("GetThreadPriorityBoost", [wintypes.HANDLE, ctypes.POINTER(wintypes.BOOL)], wintypes.BOOL),
            ("OpenProcess", [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD], wintypes.HANDLE),
            ("GetPriorityClass", [wintypes.HANDLE], wintypes.DWORD)):
            function = getattr(self.kernel, name, None)
            if function is not None:
                function.argtypes, function.restype = arguments, result
            self.priority_api[name] = function
        frequency = ctypes.c_int64()
        require(self.kernel.QueryPerformanceFrequency(ctypes.byref(frequency)) and frequency.value > 0,
                "QPC frequency unavailable")
        self.frequency = frequency.value
        self.handle = self.kernel.OpenThread(0x0800, False, account["thread_id"])
        require(bool(self.handle), "Read-only native owner thread handle unavailable")
        try:
            process = self.kernel.GetProcessIdOfThread(self.handle)
            require(process == account["process_id"], "Live thread belongs to another process")
            creation, exit_time, kernel, user = [wintypes.FILETIME() for _ in range(4)]
            require(self.kernel.GetThreadTimes(self.handle, ctypes.byref(creation), ctypes.byref(exit_time),
                    ctypes.byref(kernel), ctypes.byref(user)), "Live thread creation identity unavailable")
            self.identity = {"thread_id": account["thread_id"], "process_id": process,
                             "creation_filetime": (creation.dwHighDateTime << 32) | creation.dwLowDateTime,
                             "access_mask": 0x0800, "handle_retained_through_trace": True}
            open_process = self.priority_api["OpenProcess"]
            if open_process is not None:
                ctypes.set_last_error(0)
                self.process_handle = open_process(0x1000, False, process)
                error = ctypes.get_last_error() if not self.process_handle else 0
                self.process_query = {"available": bool(self.process_handle), "access_mask": 0x1000, "error": error}
            else:
                self.process_query = {"available": False, "access_mask": 0x1000, "error": None}
        except Exception:
            self.close()
            raise

    def qpc(self):
        value = ctypes.c_int64()
        require(bool(self.kernel.QueryPerformanceCounter(ctypes.byref(value))) and value.value > 0,
                "QPC timestamp unavailable")
        return value.value

    def close(self):
        errors = []
        for attribute in ("process_handle", "handle"):
            handle = getattr(self, attribute, None)
            if handle:
                if not self.kernel.CloseHandle(handle):
                    errors.append(attribute+": "+str(ctypes.get_last_error()))
                setattr(self, attribute, None)
        require(not errors, "Read-only handle close failed: "+str(errors))

    def priority_snapshot(self):
        result = {"begin_qpc": self.qpc(), "process_query": self.process_query,
                  "scope": "Read-only policy snapshots; not current ETW dynamic priority or a policy-cause attribution"}
        for name, label in (("GetThreadPriority", "relative_thread_priority"),
                            ("GetThreadPriorityBoost", "dynamic_boost_disabled"),
                            ("GetPriorityClass", "process_priority_class")):
            function = self.priority_api[name]
            row = {"available": False, "value": None, "error": None, "reason": "API unavailable"}
            if function is not None:
                ctypes.set_last_error(0)
                if name == "GetThreadPriority":
                    value = function(self.handle)
                    okay = value != 0x7fffffff
                elif name == "GetThreadPriorityBoost":
                    disabled = self.wintypes.BOOL()
                    okay = bool(function(self.handle, ctypes.byref(disabled)))
                    value = bool(disabled.value)
                elif self.process_handle:
                    value = function(self.process_handle)
                    okay = value != 0
                else:
                    row["reason"] = "Read-only process handle unavailable"
                    result[label] = row
                    continue
                error = ctypes.get_last_error() if not okay else 0
                row.update(available=okay, value=value if okay else None, error=error,
                           reason="" if okay else "Win32 query failed")
            result[label] = row
        result["end_qpc"] = self.qpc()
        return result


def capture_worker(args, directory, marker_path, completed, execution, result):
    """Own one unpredictable named WPR instance, never another recording."""
    directory.mkdir()
    instance = "CyberSand006BApp_" + uuid.uuid4().hex
    record = {"schema": "cybersand.006b.application-wpr-capture.v1", "status": "STARTING",
              "instance": instance, "profile": "GeneralProfile.Verbose", "logging_mode": "Memory",
              "execution_id": execution, "source_revision": args.expected_source,
              "window_limit_seconds": args.trace_seconds, "commands": [],
              "scope": "Whole native owner thread; no per-helper/API or timer-expiration attribution",
              "application_qualification": False, "performance_admission": False,
              "script_sha256": digest(Path(__file__)),
              "start_utc": datetime.datetime.now(datetime.timezone.utc).isoformat()}
    receipt = directory / "application-wpr-capture.json"
    trace = directory / "application-scheduler.etl"
    owns = False
    attempted_start = False
    witness = None
    start = None
    wpr = None

    def save():
        receipt.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n")

    def command(label, argv, timeout=30):
        row = {"label": label, "command": argv, "timeout_seconds": timeout}
        record["commands"].append(row)
        save()
        started = time.monotonic()
        try:
            process = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
            text = decoded(process.stdout)
            row.update(returncode=process.returncode, timed_out=False)
        except subprocess.TimeoutExpired as error:
            text = decoded(error.stdout or b"")
            row.update(returncode=None, timed_out=True, error=str(error))
        except OSError as error:
            text = str(error)
            row.update(returncode=None, timed_out=False, error=repr(error))
        row["seconds"] = time.monotonic() - started
        path = directory / (label + ".log")
        path.write_text(text)
        row.update(log=path.name, log_sha256=digest(path))
        save()
        return row, text

    save()
    try:
        wpr = shutil.which("wpr.exe") if os.name == "nt" else None
        if wpr is None:
            record.update(status="UNAVAILABLE", reason="Actual Windows WPR unavailable")
            return
        record["wpr"] = {"path": wpr, "sha256": digest(Path(wpr))}
        _, status = command("default-session-before", [wpr, "-status"])
        record["default_session_before"] = recording_state(status)
        if record["default_session_before"] != "idle":
            record.update(status="REFUSED", reason="Existing or ambiguous WPR session; no recording changed")
            return
        profiles, text = command("profiles", [wpr, "-profiles"])
        if profiles["returncode"] != 0 or "GeneralProfile" not in text:
            record.update(status="UNAVAILABLE", reason="Built-in GeneralProfile not observed")
            return
        # The marker is a one-shot main-thread write after native warmup. A
        # short partial-write interval is tolerated; invalid completed bytes
        # are never admitted as a live identity.
        ready_deadline = time.monotonic() + 220
        marker = None
        last_marker_error = None
        while not completed.is_set() and time.monotonic() < ready_deadline:
            if marker_path.is_file():
                try:
                    candidate = load(marker_path)
                    account = marker_identity(candidate, execution, args.expected_source)
                    marker = candidate
                    break
                except (ValueError, OSError) as error:
                    last_marker_error = repr(error)
            completed.wait(0.05)
        if marker is None:
            record.update(status="MARKER_UNAVAILABLE", reason=last_marker_error or "No warmup marker before process ended/bound")
            return
        require(not completed.is_set(), "Application completed before trace could start")
        record.update(marker_sha256=digest(marker_path), marker=marker)
        witness = NativeWitness(account)
        record.update(native_owner=witness.identity, frequency=witness.frequency)
        attempted_start = True
        start, _ = command("start-owned-session", [wpr, "-start", "GeneralProfile.Verbose", "-instancename", instance])
        owns = start["returncode"] == 0
        record["start_acknowledged"] = owns
        require(owns, "WPR did not acknowledge this owned trace start")
        active, text = command("owned-session-active", [wpr, "-status", "profiles", "collectors", "-instancename", instance])
        require(active["returncode"] == 0 and recording_state(text) == "active"
                and "GeneralProfile" in text and "Memory" in text, "Owned profile/memory mode not authenticated")
        record["begin_qpc"] = witness.qpc()
        record["priority_before"] = witness.priority_snapshot()
        record["application_complete_at_begin"] = completed.is_set()
        observed_start = time.monotonic()
        completed.wait(args.trace_seconds)
        record["end_qpc"] = witness.qpc()
        record["priority_after"] = witness.priority_snapshot()
        record["observed_window_seconds"] = time.monotonic() - observed_start
        record["stop_reason"] = "application_completed" if completed.is_set() else "bounded_window_elapsed"
        record["status"] = "CAPTURED_PENDING_STOP"
    except Exception as error:
        record.update(status="FAILED", reason=repr(error))
    finally:
        # Any attempted start can leave partial state, including a nonzero
        # return or an exception before command result assignment. Probe only
        # our unpredictable name before cleanup, never another recording.
        if attempted_start and not owns:
            _, text = command("uncertain-owned-session", [wpr, "-status", "-instancename", instance])
            state = recording_state(text)
            record["uncertain_owned_session_state"] = state
            owns = state == "active"
            if state == "unknown":
                record.update(status="STOP_UNRESOLVED", cleanup_reason="Attempted named trace has ambiguous retirement state")
        if owns:
            stop, _ = command("stop-owned-session", [wpr, "-stop", str(trace),
                "CyberSand006B actual Main worker scheduler diagnostic", "-skipPdbGen", "-compress",
                "-instancename", instance], timeout=60)
            record["stop_acknowledged"] = stop["returncode"] == 0
            _, text = command("owned-session-after-stop", [wpr, "-status", "-instancename", instance])
            record["owned_session_after_stop"] = recording_state(text)
            if stop["returncode"] == 0 and trace.is_file() and record["owned_session_after_stop"] == "idle":
                record["trace"] = {"file": trace.name, "bytes": trace.stat().st_size, "sha256": digest(trace)}
                if record["status"] == "CAPTURED_PENDING_STOP":
                    record["status"] = "CAPTURED_UNDECODED"
            else:
                record.update(status="STOP_UNRESOLVED", reason="Owned trace retirement/custody unconfirmed")
        if witness is not None:
            try:
                witness.close()
                record["thread_handle_closed"] = True
                record["process_handle_closed"] = True
            except Exception as error:
                record.update(status="HANDLE_CLOSE_UNRESOLVED", reason=repr(error))
        record["end_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
        save()
        result.update(record)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--application-root", type=Path, default=Path(__file__).resolve().parents[3],
                        help="Separate clean exact application checkout; observer files remain outside it")
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--fixture", choices=("wall", "sand_water"), default="wall")
    parser.add_argument("--workers", type=int, default=1)
    parser.add_argument("--ticks", type=int, default=600)
    parser.add_argument("--warmup", type=int, default=120)
    parser.add_argument("--mode", choices=("published_poll", "native_inner_poll", "interruptible_sliced_deadline"), default="published_poll")
    parser.add_argument("--trace-seconds", type=int, default=30)
    args = parser.parse_args(argv)
    require(os.name == "nt", "Actual Windows application required")
    require(1 <= args.trace_seconds <= 60 and 2 <= args.ticks <= 3600 and 2 <= args.warmup <= 600
            and 1 <= args.workers <= 32, "Bounded explicit application/trace scope required")
    fixed = application_tools(args.application_root)
    runner, windows = fixed.runner, fixed.windows
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "application-trace.json"
    execution = uuid.uuid4().hex
    group = {"fixture": args.fixture, "workers": args.workers, "ticks": args.ticks, "warmup": args.warmup,
             "graphical": args.graphical, "platform": "windows"}
    report = {"schema": "cybersand.006b.application-trace.v1", "status": "STARTING", "execution_id": execution,
              "plan": group, "mode": args.mode, "trace_seconds": args.trace_seconds,
              "evidence_root": str(output), "project_path": str(fixed.ROOT / "godot"),
              "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "driver_sha256": digest(Path(__file__)), "performance_admission": False,
              "original_mature_qualification": False, "application_qualification": False,
              "scope": "One separately traced actual Main companion, not an ABBA comparison", "errors": []}
    runner.write_json(receipt, report)
    try:
        with windows.metadata_budget():
            report["observer"] = observer_identity()
            report["source"] = fixed.source_identity(args.expected_source)
            report["application_tools"] = application_tool_identity(fixed)
            identity = windows.verify_retained_runtime(fixed.ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = identity["cybersand_runtime"]["sha256"]
            godot, engine = windows.prepare_godot(args.godot_archive.resolve())
            paths = {"godot_launcher": godot, "godot_engine": Path(runner.restart_context.engine_executable(str(godot))),
                     "native": fixed.ROOT / windows.NATIVE, "rapier": fixed.ROOT / windows.RAPIER}
            binaries = fixed.binary_snapshot(paths)
            require(binaries["native"]["sha256"] == native_sha and binaries["rapier"]["sha256"] == identity["rapier_runtime"]["sha256"]
                    and binaries["godot_launcher"]["sha256"] == engine["console_sha256"]
                    and binaries["godot_engine"]["sha256"] == engine["runtime_sha256"], "Pinned runtime changed")
            report.update(runtime=identity, engine=engine, binary_before=binaries)
        import_dir = output / "00-import"
        import_dir.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        env = fixed.make_environment(output, "import", args.expected_source, native_sha, "published_poll")
        record, failed = runner.run_case(str(godot), import_case, import_dir, "preflight", env=env)
        report["import"] = record
        require(not failed, "Original import failed")
        directory = output / "case"
        directory.mkdir()
        raw = directory / "actual-fixed-work.json"
        marker = output / "trace-ready.json"
        arm = "reference" if args.mode == "published_poll" else "candidate"
        case = fixed.companion_case(group, raw, execution, arm)
        environment = fixed.make_environment(output, "case", args.expected_source, native_sha, args.mode)
        environment["CYBERSAND_006B_TRACE_READY"] = str(marker)
        report["selected_environment"] = {k: environment[k] for k in ("CYBERSAND_NATIVE_CADENCE_MODE",
            "CYBERSAND_SOURCE_REVISION", "CYBERSAND_CI_WATCHDOG_SCALE", "CYBERSAND_006B_TRACE_READY")}
        require(fixed.binary_snapshot(paths) == binaries, "Binary changed before diagnostic launch")
        completed = threading.Event()
        capture = {}
        tracer = threading.Thread(target=capture_worker,
            args=(args, output / "capture", marker, completed, execution, capture), name="006B-owned-WPR")
        tracer.start()
        try:
            record, failed = runner.run_case(str(godot), case, directory, "case", env=environment, observe_process_tree=True)
            report.update(process=record, process_failed=failed)
        finally:
            completed.set()
            # The trace controller has independent bounded WPR commands and
            # cleanup. Never abandon its owned session by daemonizing it.
            tracer.join()
        report["capture"] = capture
        report["capture_file"] = "capture/application-wpr-capture.json"
        report["capture_sha256"] = digest(output / report["capture_file"])
        report["binary_after"] = fixed.binary_snapshot(paths)
        require(report["binary_after"] == binaries, "Binary changed during diagnostic")
        require(not failed, "Original supervisor refused diagnostic process")
        report["readback"] = fixed.read_fixed_work.read(raw, args.expected_source)
        document = load(raw)
        report["worker_process_join"] = fixed.worker_process_join(document, record)
        report["raw_file"] = "case/actual-fixed-work.json"
        report["raw_sha256"] = digest(raw)
        report["marker_file"] = marker.name
        report["marker_sha256"] = digest(marker) if marker.is_file() else None
        if capture["status"] == "CAPTURED_UNDECODED":
            ready = load(marker)
            account = marker_identity(ready, execution, args.expected_source)
            require(account == document["result"]["thread_accounting_begin"], "Warmup marker differs from completed native witness")
            require(capture["native_owner"]["thread_id"] == report["worker_process_join"]["native_owner_thread_id"]
                    and capture["native_owner"]["process_id"] == report["worker_process_join"]["native_owner_process_id"],
                    "Live thread differs from original supervisor's engine identity")
        with windows.metadata_budget():
            require(fixed.source_identity(args.expected_source) == report["source"], "Source changed during diagnostic")
            require(observer_identity() == report["observer"] and application_tool_identity(fixed) == report["application_tools"],
                    "Observer/application tools changed during diagnostic")
        report["status"] = "CAPTURED_UNDECODED" if capture["status"] == "CAPTURED_UNDECODED" else "APPLICATION_COMPLETED_TRACE_UNAVAILABLE"
    except Exception as error:
        report["status"] = "FAILED"
        report["errors"].append(repr(error))
    runner.write_json(receipt, report)
    print(json.dumps({"status": report["status"], "receipt": str(receipt), "errors": report["errors"]}))
    return 0 if report["status"] in {"CAPTURED_UNDECODED", "APPLICATION_COMPLETED_TRACE_UNAVAILABLE"} else 1


if __name__ == "__main__":
    raise SystemExit(main())
