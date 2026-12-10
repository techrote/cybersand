#!/usr/bin/env python3
"""Capture a bounded, separately labelled Windows scheduler diagnostic specimen.

Uses a fresh named WPR instance and GeneralProfile.Verbose in memory mode.
Never cancels any WPR session. An existing or ambiguous default session is a
refusal, not permission to stop it. A trace is not a kernel-attribution result.
Reference: https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import time
import uuid

from read_timing_specimen import read, require


class CaptureUnavailable(Exception):
    pass


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def decoded(raw):
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16", errors="replace")
    if b"\x00" in raw:
        return raw.decode("utf-16-le", errors="replace")
    return raw.decode("utf-8", errors="replace")


def recording_state(text):
    """Match documented English status; unknown/localized output stays unknown."""
    lower = text.lower()
    idle = bool(re.search(r"\bwpr (?:is )?not recording\b|\bthere are no trace profiles running\b", lower))
    active = bool(re.search(r"\bwpr recording is in progress\b", lower))
    if idle == active:
        return "unknown"
    return "idle" if idle else "active"


def run(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    binary = args.binary.resolve()
    require(binary.is_file(), "specimen binary missing")
    instance = "CyberSand006B_" + uuid.uuid4().hex
    record = {"schema": "cybersand.006b.wpr-capture.v1", "status": "starting",
              "instance": instance, "profile": "GeneralProfile.Verbose", "logging_mode": "Memory",
              "start_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
              "platform": platform.platform(), "binary_sha256": digest(binary),
              "script_sha256": digest(Path(__file__)), "commands": [], "specimens": [],
              "load_workers": args.load, "ticks_per_specimen": args.ticks,
              "kernel_attribution": False, "timer_expiration_observed": False,
              "ready_to_running_observed": False, "application_qualification": False,
              "trace_overhead": "Enabled for these diagnostic runs only; no performance admission.",
              "documentation": "https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options"}
    receipt = output / "wpr-capture.json"

    def save():
        receipt.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n")

    def command(label, argv, timeout=30):
        row = {"label": label, "command": argv, "timeout_seconds": timeout}
        record["commands"].append(row)
        save()
        start = time.monotonic()
        try:
            result = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
            text = decoded(result.stdout)
            row.update(returncode=result.returncode, timed_out=False)
        except subprocess.TimeoutExpired as exc:
            text = decoded(exc.stdout or b"")
            row.update(returncode=None, timed_out=True, error=str(exc))
        except OSError as exc:
            text = str(exc)
            row.update(returncode=None, timed_out=False, error=repr(exc))
        row["seconds"] = time.monotonic() - start
        log = output / (label + ".log")
        log.write_text(text)
        row.update(log=log.name, log_sha256=digest(log))
        save()
        return row, text

    save()
    wpr = shutil.which("wpr.exe") if os.name == "nt" else None
    if wpr is None:
        record.update(status="UNAVAILABLE", reason="Windows WPR executable unavailable")
        save()
        return 0
    record["wpr"] = {"path": wpr, "sha256": digest(Path(wpr))}
    status, text = command("default-session-before", [wpr, "-status"])
    state = recording_state(text)
    record["default_session_before"] = state
    if state != "idle":
        record.update(status="REFUSED", reason="Existing or ambiguous default WPR session; no session changed")
        save()
        return 0
    help_result, help_text = command("wpr-help", [wpr, "-help"])
    record["help_mentions_instance_name"] = "instancename" in help_text.lower()
    profiles, profile_text = command("wpr-profiles", [wpr, "-profiles"])
    if profiles["returncode"] != 0 or "GeneralProfile" not in profile_text:
        record.update(status="UNAVAILABLE", reason="Required built-in GeneralProfile not observed")
        save()
        return 0
    # A unique instance prevents stop from affecting a default/named recording
    # started independently after the read-only default-session check above.
    start, _ = command("start-owned-session", [wpr, "-start", "GeneralProfile.Verbose", "-instancename", instance])
    owns_session = start["returncode"] == 0
    record["start_acknowledged"] = owns_session
    trace = output / "cadence-scheduler.etl"
    try:
        if not owns_session:
            raise CaptureUnavailable("WPR did not acknowledge owned trace start")
        active, active_text = command("owned-session-active", [wpr, "-status", "profiles", "collectors", "-instancename", instance])
        require(active["returncode"] == 0 and recording_state(active_text) == "active",
                "Started WPR instance not observed active")
        require("GeneralProfile" in active_text and "Memory" in active_text,
                "Owned WPR profile/memory mode not authenticated")
        for mode in ("poll", "deadline"):
            path = output / (mode + ".jsonl")
            argv = [str(binary), str(path), mode, str(args.ticks), "250", "1", str(args.load), "none", "1024", "confirm-synthetic"]
            result, _ = command("specimen-" + mode, argv, timeout=60)
            require(result["returncode"] == 0, "WPR specimen failed: " + mode)
            parsed = read(path)
            summary = output / (mode + ".summary.json")
            summary.write_text(json.dumps(parsed, indent=2, sort_keys=True) + "\n")
            record["specimens"].append({"mode": mode, "raw": path.name, "raw_sha256": digest(path),
                "summary": summary.name, "summary_sha256": digest(summary), "thread_id": parsed["workers"][0]["thread_id"],
                "clock": parsed["header"]["clock"], "frequency": parsed["header"]["frequency"],
                "begin": parsed["header"]["begin"], "end": parsed["header"]["end"]})
            save()
        command("owned-session-before-stop", [wpr, "-status", "profiles", "collectors", "-instancename", instance])
        record["status"] = "CAPTURED_PENDING_STOP"
    except CaptureUnavailable as exc:
        record.update(status="UNAVAILABLE", reason=str(exc))
    except Exception as exc:
        record.update(status="FAILED", reason=repr(exc))
    finally:
        # If start timed out, an instance with our unpredictable fresh name can
        # only be the attempted capture. Query it before any cleanup action.
        if not owns_session and start["timed_out"]:
            _, own_text = command("uncertain-owned-session", [wpr, "-status", "-instancename", instance])
            owns_session = recording_state(own_text) == "active"
        if owns_session:
            stop, _ = command("stop-owned-session", [wpr, "-stop", str(trace),
                "CyberSand006B actual-helper scheduler diagnostic", "-skipPdbGen", "-compress", "-instancename", instance], timeout=60)
            record["stop_acknowledged"] = stop["returncode"] == 0
            _, own_text = command("owned-session-after-stop", [wpr, "-status", "-instancename", instance])
            record["owned_session_after_stop"] = recording_state(own_text)
            if stop["returncode"] == 0 and trace.is_file() and record["owned_session_after_stop"] == "idle":
                record["trace"] = {"file": trace.name, "bytes": trace.stat().st_size, "sha256": digest(trace)}
                if record["status"] == "CAPTURED_PENDING_STOP":
                    record["status"] = "CAPTURED_UNDECODED"
            else:
                record.update(status="STOP_UNRESOLVED", reason="Owned trace stop or ETL custody unconfirmed; no other session touched")
        record["end_utc"] = datetime.datetime.now(datetime.timezone.utc).isoformat()
        save()
    print(json.dumps({"status": record["status"], "receipt": str(receipt), "instance": instance}))
    return 0 if record["status"] in {"CAPTURED_UNDECODED", "UNAVAILABLE", "REFUSED"} else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--ticks", type=int, default=600)
    parser.add_argument("--load", type=int, default=0,
                        help="Bounded synthetic CPU contention workers (0 through 8); dedicated host only")
    args = parser.parse_args()
    require(2 <= args.ticks <= 1200, "WPR specimen count exceeds bounded diagnostic scope")
    require(0 <= args.load <= 8, "WPR contention exceeds bounded diagnostic scope")
    require(args.load == 0 or args.ticks <= 180,
            "Contended WPR specimens are bounded to at most 180 ticks")
    raise SystemExit(run(args))
