#!/usr/bin/env python3
"""Record all sixty prescribed moving partial comparisons, including failures.

Exit zero means complete, independently readable comparative evidence. The
actual engine exit code and physical FAIL disposition remain explicit. This
does not grant original-405 matching or a trajectory-equivalence tolerance.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import time

import build_and_run as campaign
from reduce_original_motion import MARKER, reduce_log


def file_sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def execute_stream(command, out, timeout, label="original-motion", marker=MARKER):
    """Keep the large trajectory log on disk throughout execution and review."""
    log = out / ("actual-"+label+".log")
    receipt = out / ("actual-"+label+".process.json")
    row = {"command": command, "cwd": str(campaign.ROOT), "timeout_seconds": timeout,
           "status": "RUNNING", "log_storage": "streamed directly to file"}
    campaign.write(receipt, row)
    started = time.monotonic()
    with log.open("wb") as stream:
        process = subprocess.Popen(command, cwd=campaign.ROOT, stdin=subprocess.DEVNULL,
            stdout=stream, stderr=subprocess.STDOUT, start_new_session=os.name != "nt",
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0)
        row["pid"] = process.pid
        try:
            row["returncode"] = process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            row["timed_out"] = True
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                    stdout=stream, stderr=stream, timeout=20, check=False)
            else:
                os.killpg(process.pid, signal.SIGTERM)
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    os.killpg(process.pid, signal.SIGKILL)
            row["returncode"] = process.wait(timeout=20)
    diagnostics, terminal_count = [], 0
    with log.open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:|Parse Error:)", line):
                diagnostics.append(line[:1000].strip())
            terminal_count += int(line.startswith(marker))
    row.update(seconds=time.monotonic()-started, joined=process.poll() is not None,
        log_sha256=file_sha(log), log_bytes=log.stat().st_size, diagnostics=diagnostics,
        terminal_count=terminal_count, status="PROCESS_EXITED" if process.poll() is not None else "INCOMPLETE")
    campaign.write(receipt, row)
    return row, log


def run(args, out, report):
    require = campaign.require
    identity = campaign.source()
    platform = "windows" if os.name == "nt" else "linux"
    qualification = args.qualification.resolve()
    qualified = json.loads(qualification.read_text(encoding="utf-8"))
    require(qualified.get("ok") is True and qualified.get("platform") == platform and
            qualified.get("source") == identity["commit"] and qualified.get("tree") == identity["tree"],
            "Passing exact-source owner campaign required before separate comparative execution")
    require(json.loads((qualification.parent / "source.json").read_text(encoding="utf-8")) == identity,
            "Comparative source inventory differs from the qualified implementation")
    runtime = json.loads((qualification.parent / "runtime-identity.json").read_text(encoding="utf-8"))
    native = campaign.native_runtime.verify(campaign.ROOT, args.native_manifest.resolve(), platform)
    require(native["runtime_sha256"] == runtime["native"]["runtime_sha256"] == qualified["native_runtime_sha256"],
            "Comparative native artifact differs from qualified execution")
    loaded = campaign.ROOT / "godot" / native["runtime_path"]
    require(file_sha(loaded) == native["runtime_sha256"], "Loaded native bytes differ from the verified artifact")
    godot, engine = campaign.qualify.prepare_engine(args.godot_archive.resolve())
    require(engine == runtime["engine"], "Comparative engine differs from qualified runtime")
    selected = campaign.qualify.selected_rapier()
    require(selected == runtime["selected_rapier"], "Comparative mechanical backend differs")
    provenance = campaign.ROOT / "godot/addons/godot-rapier2d" / ("runtime-provenance."+platform+".json")
    rapier = json.loads(provenance.read_text())
    mechanical = campaign.ROOT / rapier["artifact"]
    require(file_sha(provenance) == runtime["rapier_manifest_sha256"] and
            file_sha(mechanical) == rapier["sha256"] == qualified["rapier_runtime_sha256"] and
            mechanical.stat().st_size == rapier["size"] and file_sha(godot) == rapier["godot_sha256"],
            "Comparative selected runtime bytes changed")
    campaign.write(out / "source.json", identity)
    campaign.write(out / "runtime-identity.json", runtime)
    report.update(source=identity["commit"], tree=identity["tree"], platform=platform,
        qualification_sha256=file_sha(qualification), engine=engine,
        native_runtime_sha256=native["runtime_sha256"], rapier_runtime_sha256=rapier["sha256"])
    command = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(campaign.ROOT / "godot"),
               "--script", "res://tests/test_object_shard_m5_original_motion.gd", "--", "--rapier-production-owned"]
    process, log = execute_stream(command, out, args.timeout)
    report["process"] = process
    require(process.get("joined") is True and not process.get("timed_out") and
            process["returncode"] in (0, 1) and not process["diagnostics"] and process["terminal_count"] == 1,
            "Comparative process incomplete or has unregistered engine errors; raw evidence retained")
    reduction = reduce_log(log, run_adverse=True)
    require(reduction.get("campaign_execution_completed") is True and reduction.get("matched_executions") == 0,
            "Incomplete comparative population or relabelled original matching")
    expected_exit = 1 if reduction["physical_execution_disposition"] == "FAIL" else 0
    require(process["returncode"] == expected_exit, "Actual process exit contradicts physical trajectory outcomes")
    campaign.write(out / "independent-original-motion.json", reduction)
    require(campaign.source() == identity and file_sha(loaded) == native["runtime_sha256"] and
            file_sha(mechanical) == rapier["sha256"] and file_sha(godot) == rapier["godot_sha256"],
            "Source/runtime moved during original-ID comparative execution")
    failures = [{key: row[key] for key in ("case_id", "representation", "native_intervals", "failed_interval",
                 "refusal_detail", "actual_translation_cells", "actual_rotation_radians",
                 "actual_translation_plus_rotated_radius_cells")}
                for row in reduction["executions"] if row["execution_disposition"] == "FAIL"]
    report.update(execution_complete=True, evidence_reduction="PASS",
        physical_execution_disposition=reduction["physical_execution_disposition"],
        fully_completed_trajectories=reduction["fully_completed_trajectories"],
        refused_trajectories=reduction["refused_trajectories"], physical_failures=failures,
        partial_original_ids=60, actual_native_intervals=reduction["actual_native_intervals"],
        launch_native_intervals=reduction["actual_launch_native_intervals"],
        adverse_controls=len(reduction["adverse_controls"]),
        independent_reduction_sha256=file_sha(out / "independent-original-motion.json"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot-archive", "qualification", "native-manifest", "output"):
        parser.add_argument("--"+name, type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=2400)
    args = parser.parse_args()
    campaign.require(60 <= args.timeout <= 3600, "Comparative process budget outside admitted range")
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.m5.original-motion-campaign.v1", "execution_complete": False,
        "evidence_reduction": "NOT_RUN", "physical_execution_disposition": "NOT_RUN",
        "original_405_fully_matched": "NOT_RUN", "representation_equivalence": "INCONCLUSIVE",
        "accepted": False, "disposition": "EXPERIMENTAL_DRAFT_HOLD", "owner_physical_acceptance": False,
        "workflow_success_scope": "Complete readable comparative execution, including retained physical failures"}
    try:
        run(args, out, report)
    except Exception as error:
        report.update(evidence_reduction="FAIL", error=type(error).__name__+": "+str(error))
        raise
    finally:
        campaign.write(out / "original-motion-campaign.json", report)
        print("M5_ORIGINAL_MOTION_CAMPAIGN "+json.dumps(report, sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
