#!/usr/bin/env python3
"""Replay two authenticated original large logs through the lossless transport.

This renews byte transport on the executing host. It never renews the historical
application cases, changes their source identities, or relabels their failed
parent workflow. Original raw ZIPs are unpacked only by this pinned-input probe;
the production reader must reject their oversized unsegmented members.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import platform
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

from download_godot_custody import MAX_ARCHIVE, MAX_EXPANDED, MAX_MEMBERS, extract
from godot_attempt_custody import CustodyError, require
from performance_history import GitHub, strict_json
from run_godot_regressions import write_json

ROOT = Path(__file__).resolve().parents[2]
INPUTS = "tools/ci/artifact_log_transport_probe_inputs.json"
BUFFER = 1024 * 1024


def remaining(until):
    value = until - time.monotonic()
    if value <= 0:
        raise TimeoutError("Original log transport probe allowance exhausted")
    return value


def source_identity(until):
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=ROOT, timeout=remaining(until))
    delta = git("diff", "--binary", "HEAD")
    value = {"commit": git("rev-parse", "HEAD").decode().strip(),
             "tree": git("rev-parse", "HEAD^{tree}").decode().strip(),
             "tracked_delta_sha256": hashlib.sha256(delta).hexdigest() if delta else None,
             "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
             "job": os.environ.get("GITHUB_JOB")}
    remaining(until)
    return value


def stream(reader, writer, until):
    digest, size = hashlib.sha256(), 0
    while True:
        remaining(until)
        part = reader.read(BUFFER)
        remaining(until)
        if not part:
            break
        size += len(part)
        require(size <= MAX_EXPANDED, "Original file exceeds aggregate bound")
        digest.update(part)
        if writer is not None:
            writer.write(part)
        remaining(until)
    return {"bytes": size, "sha256": digest.hexdigest()}


def original_receipt(archive, row, selection):
    member = archive.getinfo(row["receipt_path"])
    require(member.file_size <= 4 * 1024 * 1024, "Unexpected original receipt size")
    receipt = strict_json(archive.read(member))
    identity = receipt.get("identity", {})
    require(receipt.get("status") == "passed" and receipt.get("completed") is True,
            "Original producer receipt is not terminal and passed")
    require(identity.get("source_sha") == selection["source_sha"] and
            identity.get("source_tree") == selection["source_tree"] and
            identity.get("run_id") == str(selection["run_id"]) and
            identity.get("run_attempt") == str(selection["run_attempt"]) and
            identity.get("shard_index") == row["shard_index"] and
            identity.get("shard_count") == 132,
            "Original receipt source/run/platform assignment changed")
    matches = [case for case in receipt.get("results", [])
               if case.get("name") == row["case_name"]]
    require(len(matches) == 1, "Missing or duplicate original large-log case")
    case = matches[0]
    require(case.get("role") == "case" and case.get("status") == "passed" and
            case.get("returncode") == 0 and type(case.get("returncode")) is int and
            case.get("natural_completion") is True and case.get("skip_messages") == [] and
            case.get("timeout_kind") is None and case.get("launch_error") is None and
            case.get("capture_error") is None and case.get("diagnostic_error") is False,
            "Original large-log case failed, skipped or did not finish naturally")
    require(case.get("log") == PurePosixPath(row["log_path"]).name and
            case.get("log_sha256") == row["log_sha256"] and
            archive.getinfo(row["log_path"]).file_size == row["log_bytes"],
            "Original large-log seal or size changed")
    require(case.get("command", [])[-2:] == ["--script", "res://tests/" + row["case_name"] + ".gd"] and
            case.get("timeout_seconds") == 1200.0 and case.get("requires_display") is False,
            "Original case command/watchdog/display contract changed")
    return {"receipt_sha256": hashlib.sha256(archive.read(member)).hexdigest(),
            "identity": {key: identity[key] for key in
                         ("source_sha", "source_tree", "run_id", "run_attempt", "shard_index", "shard_count")},
            "original_case": {key: case[key] for key in
                              ("name", "log", "log_sha256", "status", "returncode", "natural_completion",
                               "command", "timeout_seconds", "requires_display", "seconds")},
            "qualification": "historical receipt authenticated; no case renewal"}


def unpack_pinned_original(data, output, row, selection, until):
    """Bounded research import, deliberately not a production legacy bypass."""
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        members = archive.infolist()
        require(0 < len(members) <= MAX_MEMBERS, "Original member count exceeded")
        names, expanded = set(), 0
        for member in members:
            name = member.orig_filename
            path = PurePosixPath(name)
            require(name == member.filename and name and not path.is_absolute() and
                    "\\" not in name and ":" not in name and
                    all(part not in ("", ".", "..") for part in name.rstrip("/").split("/")),
                    "Unsafe original archive path")
            require(name.rstrip("/").casefold() not in names, "Aliased original archive path")
            names.add(name.rstrip("/").casefold())
            require(stat.S_IFMT(member.external_attr >> 16) in (0, stat.S_IFREG, stat.S_IFDIR) and
                    not member.flag_bits & 1, "Original archive is nonregular or encrypted")
            expanded += member.file_size
            require(0 <= member.file_size <= MAX_EXPANDED and expanded <= MAX_EXPANDED,
                    "Original archive exceeds unchanged total bound")
            if member.file_size > MAX_ARCHIVE:
                require(name == row["log_path"] and member.file_size == row["log_bytes"],
                        "Unpinned oversized original member")
        receipt = original_receipt(archive, row, selection)
        inventory = {}
        for member in members:
            remaining(until)
            target = output.joinpath(*PurePosixPath(member.filename).parts)
            if member.is_dir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            with archive.open(member) as reader, target.open("xb") as writer:
                inventory[member.filename] = stream(reader, writer, until)
            require(inventory[member.filename]["bytes"] == member.file_size,
                    "Original ZIP expanded length mismatch")
        require(inventory[row["log_path"]] == {"bytes": row["log_bytes"], "sha256": row["log_sha256"]},
                "Original provider log bytes disagree with original receipt")
        return inventory, receipt


def inventory(root, until):
    result = {}
    for path in sorted(root.rglob("*")):
        remaining(until)
        require(not path.is_symlink(), "Replayed member became a symlink")
        if path.is_dir():
            continue
        require(path.is_file(), "Replayed member is not regular")
        with path.open("rb") as reader:
            result[path.relative_to(root).as_posix()] = stream(reader, None, until)
    return result


def replay(data, row, selection, until, output):
    started = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="cybersand-log-replay-") as temporary:
        base = Path(temporary)
        legacy_error = None
        try:
            extract(data, base / "legacy-rejection", until=until)
        except CustodyError as error:
            legacy_error = str(error)
        require(legacy_error is not None and "oversized" in legacy_error.lower(),
                "Production reader did not reject original unsegmented oversized member")
        require(not (base / "legacy-rejection").exists(), "Legacy rejection wrote partial output")
        original = base / "original"
        expected, receipt = unpack_pinned_original(data, original, row, selection, until)
        transport = base / "transport"
        pack_allowance = min(110.0, remaining(until))
        command = [sys.executable, str(ROOT / "tools/ci/artifact_log_chunks.py"),
                   "--root", str(original), "--include", ".", "--output", str(transport),
                   "--allowance-seconds", str(pack_allowance)]
        pack_started = time.monotonic()
        result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                timeout=min(120.0, remaining(until)), check=False)
        remaining(until)
        pack_seconds = time.monotonic() - pack_started
        (output / (str(row["artifact_id"]) + "-pack.log")).write_bytes(result.stdout)
        require(result.returncode == 0, "Production log packer failed")
        require(inventory(original, until) == expected, "Packing changed original producer evidence")
        manifest = transport / "cybersand-log-chunks.json"
        require(manifest.is_file(), "Oversized original log did not produce a chunk manifest")
        shutil.copyfile(manifest, output / (str(row["artifact_id"]) + "-manifest.json"))
        transport_zip = base / "transport.zip"
        zip_started = time.monotonic()
        with zipfile.ZipFile(transport_zip, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for path in sorted(transport.rglob("*")):
                remaining(until)
                if path.is_file():
                    archive.write(path, path.relative_to(transport).as_posix())
                remaining(until)
        zip_seconds = time.monotonic() - zip_started
        require(0 < transport_zip.stat().st_size <= MAX_ARCHIVE, "Repacked ZIP exceeds unchanged archive bound")
        payload = transport_zip.read_bytes()
        # Original/transport bytes have been compared; discard these temporary
        # copies before restoration to keep the probe's disk footprint bounded.
        shutil.rmtree(original)
        shutil.rmtree(transport)
        restored = base / "restored"
        restore_started = time.monotonic()
        files = extract(payload, restored, until=until)
        restore_seconds = time.monotonic() - restore_started
        actual = inventory(restored, until)
        require(actual == expected and files == len(expected),
                "Restored original file inventory, bytes or hashes differ")
        write_json(output / (str(row["artifact_id"]) + "-original-file-inventory.json"), expected)
        return {"artifact_id": row["artifact_id"], "status": "passed", "legacy_rejection": legacy_error,
                "original_receipt": receipt, "logical_files": files,
                "expanded_bytes": sum(v["bytes"] for v in expected.values()),
                "original_log_bytes": row["log_bytes"], "original_log_sha256": row["log_sha256"],
                "transport_bytes": len(payload), "transport_sha256": hashlib.sha256(payload).hexdigest(),
                "pack_allowance_seconds": pack_allowance, "production_pack_allowance_seconds": 110.0,
                "pack_seconds": round(pack_seconds, 6), "zip_seconds": round(zip_seconds, 6),
                "restore_seconds": round(restore_seconds, 6),
                "elapsed_seconds": round(time.monotonic() - started, 6),
                "originals_unchanged": True, "restored_inventory_identical": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    require(not output.exists(), "Preserve previous log transport evidence")
    output.mkdir(parents=True)
    # One allowance includes source observation, provider reads, archive work,
    # child packaging, byte comparison and result publication.
    started = time.monotonic()
    until = started + 1200
    raw = (ROOT / INPUTS).read_bytes()
    selection = strict_json(raw)
    report = {"schema": "cybersand-original-log-transport-probe-v1", "status": "failed",
              "source": source_identity(until),
              "host": {"system": platform.system(), "python": platform.python_version()},
              "selection_sha256": hashlib.sha256(raw).hexdigest(), "selection": selection,
              "full_regression_qualification": False, "case_execution_renewal": False,
              "original_producer_platform": "linux", "results": [], "errors": []}
    write_json(output / "log-transport-probe.json", report)
    try:
        require(report["source"]["tracked_delta_sha256"] is None, "Commit the exact replay source first")
        require(os.environ.get("GITHUB_ACTIONS") != "true" or
                report["source"]["commit"] == os.environ.get("GITHUB_SHA"), "Replay source differs from tested SHA")
        require(raw == subprocess.check_output(["git", "show", "HEAD:" + INPUTS], cwd=ROOT,
                                              timeout=remaining(until)), "Replay selection differs from committed source")
        require(selection.get("schema") == "cybersand-original-log-transport-inputs-v1" and
                selection["repository"] == "techrote/cybersand" and len(selection["artifacts"]) == 2,
                "Unexpected pinned transport input selection")
        client = GitHub(os.environ["GITHUB_TOKEN"], timeout=remaining(until))
        client.until = until  # Source observation did not start a fresh allowance.
        repository = selection["repository"]
        run = client.json(f"/repos/{repository}/actions/runs/{selection['run_id']}/attempts/{selection['run_attempt']}")
        require(run.get("id") == selection["run_id"] and run.get("run_attempt") == selection["run_attempt"] and
                run.get("head_sha") == selection["source_sha"] and run.get("status") == "completed" and
                run.get("conclusion") == selection["original_run_conclusion"], "Original failed run identity changed")
        write_json(output / "original-run.json", run)
        for row in selection["artifacts"]:
            job = client.json(f"/repos/{repository}/actions/jobs/{row['job_id']}")
            metadata = client.json(f"/repos/{repository}/actions/artifacts/{row['artifact_id']}")
            workflow = metadata.get("workflow_run") or {}
            require(job.get("id") == row["job_id"] and job.get("run_id") == selection["run_id"] and
                    job.get("run_attempt") == selection["run_attempt"] and job.get("head_sha") == selection["source_sha"] and
                    job.get("name") == row["job_name"] and job.get("status") == "completed" and
                    job.get("conclusion") == "success", "Original producer job is not authenticated successful execution")
            require(metadata.get("id") == row["artifact_id"] and metadata.get("name") == row["name"] and
                    metadata.get("expired") is False and metadata.get("size_in_bytes") == row["archive_bytes"] and
                    metadata.get("digest") == row["artifact_digest"] and workflow.get("id") == selection["run_id"] and
                    workflow.get("head_sha") == selection["source_sha"], "Original artifact provider custody changed")
            write_json(output / (str(row["artifact_id"]) + "-provider.json"), {"job": job, "artifact": metadata})
            data = client.request(f"/repos/{repository}/actions/artifacts/{row['artifact_id']}/zip", limit=MAX_ARCHIVE)
            require(len(data) == row["archive_bytes"] and
                    "sha256:" + hashlib.sha256(data).hexdigest() == row["artifact_digest"], "Original archive bytes changed")
            report["results"].append(replay(data, row, selection, until, output))
            write_json(output / "log-transport-probe.json", report)
        report["source_after"] = source_identity(until)
        require(report["source_after"] == report["source"], "Source changed during log transport replay")
        remaining(until)
        report.update(status="passed", elapsed_seconds=round(time.monotonic() - started, 6),
                      limitation="Exact original Linux log bytes replayed on this host; no renewed case execution or full campaign admission")
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    write_json(output / "log-transport-probe.json", report)
    print(json.dumps({key: report.get(key) for key in ("status", "host", "elapsed_seconds", "errors")}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
