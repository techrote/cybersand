#!/usr/bin/env python3
"""Replay original workflow evidence and expose bounded original frames to review.

This reads already executed fixture evidence. It never runs Godot, changes a
receipt, dispatches a provider request or substitutes for native qualification.
"""
from __future__ import annotations
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import struct

import run_creative_workflow_003 as campaign

MAX_SUMMARY_BYTES = 8 * 1024 * 1024
MAX_LOG_BYTES = 2 * 1024 * 1024
MAX_FRAME_BYTES = 2 * 1024 * 1024
MAX_FRAMES = 8
MAX_JSON_BYTES = 2 * 1024 * 1024
MAX_JSON_FILES = 8


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def bounded_read(path: Path, limit: int) -> bytes:
    if path.stat().st_size > limit:
        raise ValueError("Evidence exceeds the bounded review export")
    with path.open("rb") as stream:
        raw = stream.read(limit + 1)
    if len(raw) > limit:
        raise ValueError("Evidence grew beyond the bounded review export")
    return raw


def file_digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def contained(root: Path, relative: str) -> Path:
    if not isinstance(relative, str) or not relative or "\\" in relative or ":" in relative:
        raise ValueError("Invalid evidence path")
    item = Path(relative)
    if item.is_absolute() or ".." in item.parts:
        raise ValueError("Evidence path escapes its case")
    path = root / item
    if path.is_symlink() or not path.resolve().is_relative_to(root.resolve()):
        raise ValueError("Evidence path escapes its case")
    return path


def read_summary(path: Path, expected_source: str, expected_tree: str) -> tuple[dict, list[dict]]:
    original = bounded_read(path, MAX_SUMMARY_BYTES)
    value = json.loads(original)
    if value.get("schema") != campaign.SCHEMA or value.get("status") != "passed":
        raise ValueError("A complete passed workflow campaign is required")
    source = value.get("source", {})
    if source.get("commit") != expected_source or source.get("clean") is not True:
        raise ValueError("Evidence source does not match the requested clean application")
    if (re.fullmatch(r"[0-9a-f]{40}", expected_tree) is None
            or source.get("tree") != expected_tree):
        raise ValueError("Evidence tree does not match the requested application")
    graphical = value.get("graphical")
    if type(graphical) is not bool or value.get("platform") not in ("linux", "windows"):
        raise ValueError("Evidence platform or display scope is invalid")
    prerequisites = campaign.validate_prerequisites(value, expected_source, expected_tree, graphical)
    expected = campaign.DISPLAYED if graphical else campaign.HEADLESS
    cases = value.get("cases")
    if not isinstance(cases, list) or [case.get("name") for case in cases] != list(expected):
        raise ValueError("Evidence cases are missing, duplicated or reordered")
    runtime = value.get("runtime", {})
    if runtime.get("version") != campaign.VERSION:
        raise ValueError("Evidence uses another engine")
    expected_payloads = (campaign.WINDOWS_RUNTIME_PATHS if value["platform"] == "windows"
                         else campaign.LINUX_RUNTIME_PATHS)
    payloads = runtime.get("payloads", {})
    if not isinstance(payloads, dict) or set(payloads) != expected_payloads:
        raise ValueError("Complete platform-specific native/Rapier identity is required")
    for item in [runtime.get("engine_sha256"), *payloads.values()]:
        if not isinstance(item, str) or re.fullmatch(r"[0-9a-f]{64}", item) is None:
            raise ValueError("Engine/runtime digest is missing or invalid")
    if value["platform"] == "windows":
        campaign.validate_summary(value, expected_source, expected_tree, graphical)
    records, raw_logs = [], []
    for case in cases:
        if (case.get("status") != "passed" or type(case.get("exit_code")) is not int
                or case.get("exit_code") != 0 or case.get("timed_out") is not False):
            raise ValueError("Failed or interrupted case: " + case["name"])
        directory = contained(path.parent, case["name"])
        raw = bounded_read(contained(directory, "process.log"), MAX_LOG_BYTES)
        if digest(raw) != case.get("log_sha256"):
            raise ValueError("Original process log changed: " + case["name"])
        parsed = campaign.parse_result(raw.decode("utf-8"))
        if parsed != case.get("result"):
            raise ValueError("Original assertions disagree with summary: " + case["name"])
        artifacts = case.get("artifacts_sha256")
        if not isinstance(artifacts, dict):
            raise ValueError("Declared artifact inventory is missing")
        for relative, expected_hash in artifacts.items():
            if file_digest(contained(directory, relative)) != expected_hash:
                raise ValueError("Declared artifact changed: " + case["name"] + "/" + relative)
        records.append({"name": case["name"], "checks": parsed["checks"],
                        "log_sha256": digest(raw), "result": parsed,
                        "artifacts_sha256": artifacts})
        raw_logs.append({"case": case["name"], "sha256": digest(raw),
                         "utf8": raw.decode("utf-8")})
    report = {"schema": "creative-workflow-original-evidence-v1",
              "source": source, "runtime": value["runtime"],
              "platform": value["platform"], "graphical": graphical, "prerequisites": prerequisites,
              "summary_sha256": digest(original), "status": "passed",
              "case_count": len(records), "checks": sum(c["checks"] for c in records),
              "artifact_count": sum(len(c["artifacts_sha256"]) for c in records),
              "cases": records,
              "scope": "Reparsed original fixture logs and recomputed declared artifacts; not genuine-model or physical-owner acceptance."}
    return report, raw_logs


def frame_records(path: Path, report: dict, cases: list[str], limit: int,
                  files: list[str] | None = None) -> list[dict]:
    if type(limit) is not int or not 0 <= limit <= MAX_FRAMES:
        raise ValueError("Frame review limit must be 0 through 8")
    if not report["graphical"] or not limit:
        return []
    inventory = {case["name"]: case for case in report["cases"]}
    if set(cases) - set(inventory):
        raise ValueError("Requested frame case did not execute")
    selected = []
    if files:
        if len(files) > limit or len(set(files)) != len(files):
            raise ValueError("Exact frame selection exceeds its bound or repeats a frame")
        for item in files:
            name, separator, relative = item.partition("/")
            if not separator or name not in inventory or (cases and name not in cases):
                raise ValueError("Requested frame case did not execute or was not selected")
            contained(contained(path.parent, name), relative)
            expected = inventory[name]["artifacts_sha256"].get(relative)
            if not relative.endswith(".png") or expected is None:
                raise ValueError("Exact frame was not recorded in the original campaign")
            selected.append((name, relative, expected))
    else:
        for case in report["cases"]:
            if cases and case["name"] not in cases:
                continue
            names = sorted(relative for relative in case["artifacts_sha256"]
                           if relative.endswith(".png"))[:2]
            for relative in names:
                selected.append((case["name"], relative, case["artifacts_sha256"][relative]))
        selected = selected[:limit]
    results = []
    for name, relative, expected in selected:
        raw = bounded_read(contained(contained(path.parent, name), relative), MAX_FRAME_BYTES)
        if digest(raw) != expected:
            raise ValueError("Frame changed or exceeds the bounded review export")
        if len(raw) < 24 or raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b"IHDR":
            raise ValueError("Original frame is not PNG")
        width, height = struct.unpack(">II", raw[16:24])
        if not 1 <= width <= 8192 or not 1 <= height <= 8192:
            raise ValueError("Original frame dimensions exceed review bounds")
        results.append({"case": name, "file": relative,
                        "sha256": expected, "width": width, "height": height,
                        "source_commit": report["source"]["commit"],
                        "mime": "image/png",
                        "base64": base64.b64encode(raw).decode("ascii")})
    return results


def json_records(path: Path, report: dict, files: list[str]) -> list[dict]:
    if len(files) > MAX_JSON_FILES or len(set(files)) != len(files):
        raise ValueError("Original JSON selection exceeds its bound or repeats a file")
    inventory = {case["name"]: case for case in report["cases"]}
    result = []
    for item in files:
        name, separator, relative = item.partition("/")
        if not separator or name not in inventory:
            raise ValueError("Requested JSON case did not execute")
        target = contained(contained(path.parent, name), relative)
        expected = inventory[name]["artifacts_sha256"].get(relative)
        if not relative.endswith(".json") or expected is None:
            raise ValueError("Original JSON was not recorded in the campaign")
        raw = bounded_read(target, MAX_JSON_BYTES)
        if digest(raw) != expected:
            raise ValueError("Original JSON changed after campaign verification")
        original = raw.decode("utf-8")
        json.loads(original)
        result.append({"case": name, "file": relative, "sha256": expected,
                       "source_commit": report["source"]["commit"],
                       "platform": report["platform"], "graphical": report["graphical"],
                       "utf8": original})
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--summary", type=Path, action="append", required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--tree", required=True, help="Expected tree resolved independently from the selected Git source")
    parser.add_argument("--include-logs", action="store_true")
    parser.add_argument("--json-file", action="append", default=[],
                        help="Exact recorded case/relative.json, at most eight bounded original files")
    parser.add_argument("--frame-case", action="append", default=[])
    parser.add_argument("--frame-limit", type=int, default=0)
    parser.add_argument("--frame-file", action="append", default=[],
                        help="Exact recorded case/relative.png; at most the requested frame limit")
    args = parser.parse_args()
    if any(re.fullmatch(r"[0-9a-f]{40}", item) is None for item in (args.source, args.tree)):
        raise ValueError("Complete application source and tree SHAs are required")
    if not 0 <= args.frame_limit <= MAX_FRAMES:
        raise ValueError("Frame review limit must be 0 through 8")
    checked = [(path, *read_summary(path, args.source, args.tree)) for path in args.summary]
    modes = {}
    for _path, report, _logs in checked:
        if report["graphical"] in modes:
            raise ValueError("Review one headless/displayed campaign pair per invocation")
        modes[report["graphical"]] = report
    if True in modes:
        if False not in modes:
            raise ValueError("Displayed evidence review needs its supplied headless originals")
        campaign.validate_cross_proof(modes[False], modes[True], modes[False]["summary_sha256"])
    for path, report, logs in checked:
        print("WORKFLOW_ORIGINAL_EVIDENCE " + json.dumps(report, sort_keys=True), flush=True)
        if args.include_logs:
            for log in logs:
                print("WORKFLOW_ORIGINAL_LOG " + json.dumps(log, sort_keys=True), flush=True)
        for original in json_records(path, report, args.json_file):
            print("WORKFLOW_ORIGINAL_JSON " + json.dumps(original, sort_keys=True), flush=True)
        for frame in frame_records(path, report, args.frame_case, args.frame_limit, args.frame_file):
            print("WORKFLOW_ORIGINAL_FRAME " + json.dumps(frame, sort_keys=True), flush=True)


if __name__ == "__main__":
    main()
