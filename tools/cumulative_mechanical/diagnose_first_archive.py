#!/usr/bin/env python3
"""Observe cold Main startup in the immutable first cumulative Windows ZIP.

This does not qualify a later candidate or extend the original scene deadline.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
import package_artifact_review as artifact
import package_windows as packaging
import qualify
import startup_process_observer

SOURCE = "2a76b5781edf9ee91b5769811c6bf72981fe2322"
ARCHIVE_SHA = "115bb48085371a0a25dceebc3498c30aa9405faf96beed50926fc0bb0dee14fc"


def write(path: Path, data: object) -> None:
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def run_process(label, command, out, timeout, marker=None, cwd=None):
    return startup_process_observer.execute(qualify, label, command, out, timeout, marker, cwd=cwd)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--download", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if os.name != "nt":
        parser.error("This diagnostic requires actual Windows execution")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    archives = list(args.download.rglob("CyberSand-Cumulative-Mechanical-001-Windows.zip"))
    if len(archives) != 1 or hashlib.sha256(archives[0].read_bytes()).hexdigest() != ARCHIVE_SHA:
        raise ValueError("The immutable first cumulative archive does not match")
    extracted = output / "first cumulative archive with spaces"
    extracted.mkdir()
    cwd = output / "unrelated launch directory"
    cwd.mkdir()
    evidence = output / "evidence"
    evidence.mkdir()
    with zipfile.ZipFile(archives[0]) as bundle:
        for entry in bundle.infolist():
            path = (extracted / entry.filename).resolve()
            if not path.is_relative_to(extracted) or entry.is_dir():
                raise ValueError("Unexpected first-archive member")
        if bundle.testzip() is not None:
            raise ValueError("First archive CRC mismatch")
        bundle.extractall(extracted)
    manifest = json.loads((extracted / artifact.MANIFEST).read_text(encoding="utf-8"))
    if manifest["source_commit"] != SOURCE or manifest["primary_launcher"] != "Open Cumulative Workbench.cmd":
        raise ValueError("First archive source or route mismatch")
    for name, digest in manifest["files_sha256"].items():
        if hashlib.sha256((extracted / name).read_bytes()).hexdigest() != digest:
            raise ValueError("Original sealed payload mismatch: " + name)
    record = {"schema":"cybersand.cmr001.first-archive-startup-diagnostic.v1",
        "archive_source":SOURCE,"archive_sha256":ARCHIVE_SHA,"sealed_payload_verified":True,
        "observer_source":os.environ.get("GITHUB_SHA"),"original_main_deadline_seconds":60,
        "process_watchdog_seconds":600,"rows":[],"ok":False,"disposition":"Draft/HOLD",
        "later_candidate_qualified":False,"physical_owner_acceptance":False}
    settings = {"CYBERSAND_CUMULATIVE_CAPTURE":str(evidence / "images"),
                "APPDATA":str(output / "profile/Roaming"),"LOCALAPPDATA":str(output / "profile/Local"),
                "CYBERSAND_LAUNCH_READY_RECEIPT":"","CYBERSAND_LAUNCH_QUIT_AFTER_READY":"0"}
    previous = {key:os.environ.get(key) for key in settings}
    try:
        os.environ.update(settings)
        for graphical in (False, True):
            label = "original-primary-" + ("graphical" if graphical else "headless")
            ready = evidence / (label + "-ready.json")
            os.environ["CYBERSAND_LAUNCH_READY_RECEIPT"] = str(ready)
            command = [os.environ.get("COMSPEC","cmd.exe"),"/d","/c",
                       str(extracted / "Open Cumulative Workbench.cmd"),"-Smoke"]
            if graphical:
                command.append("-GraphicalSmoke")
            result = run_process(label, command, evidence, 600, "CUMULATIVE_MECHANICAL_WORKBENCH", cwd=cwd)
            log = (evidence / (label + ".log")).read_text(encoding='utf-8', errors="replace")
            phases = [line for line in log.splitlines() if line.startswith(("WORKBENCH_LAUNCH_PROGRESS ","WORKBENCH_LAUNCH_READY ","CUMULATIVE_MECHANICAL_WORKBENCH "))]
            record["rows"].append({"graphical":graphical,"process":result,"phase_observations":phases,
                                   "ready_receipt":json.loads(ready.read_text()) if ready.is_file() else None})
            write(evidence / "diagnostic.json",record)
            packaging.clean_generated_products(extracted,manifest["files_sha256"])
        record["ok"] = all(row["process"]["status"]=="pass" and row["process"]["returncode"]==0 for row in record["rows"])
    finally:
        for key, value in previous.items():
            if value is None:
                os.environ.pop(key,None)
            else:
                os.environ[key]=value
        write(evidence / "diagnostic.json",record)
    print(json.dumps({"ok":record["ok"],"source":SOURCE,"rows":len(record["rows"])}))
    return 0 if record["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
