#!/usr/bin/env python3
"""Join actual steady programs to an independently reviewed standalone preflight.

This verifies archive/source/process/program identities. It neither reads pixels
nor accepts timing boundaries or frame statistics. Use the original numerical
reader and separately reviewed timing observer for those claims.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile

from review_execution_programs import parse, require, sha


def review(folder: Path, repo: Path, source: str, preflight: Path, collections: list[str]) -> dict:
    require(collections and len(collections) == len(set(collections))
            and all(re.fullmatch(r"[a-z0-9][a-z0-9_-]*", value) for value in collections),
            "Explicit unique top-level steady collection names required")
    checked = parse(preflight.read_bytes())
    custody = parse((folder / "ARTIFACT-CUSTODY.json").read_bytes())
    archive = folder / "original-artifact.zip"
    provider = custody["provider"]
    require(checked["source"] == source == provider["workflow_run"]["head_sha"], "Source differs")
    require(provider["workflow_run"]["head_branch"] == "renaissance/admission-003-shader-compiler-006a", "Branch differs")
    require(provider["id"] == checked["artifact"] and provider["workflow_run"]["id"] == checked["run"], "Preflight artifact differs")
    raw = archive.read_bytes()
    require(sha(raw) == checked["archive_sha256"] == custody["archive_sha256"] == provider["digest"].removeprefix("sha256:")
            and len(raw) == provider["size_in_bytes"], "Provider archive differs")
    expected = {(p["hlsl_sha256"], p["dxbc_sha256"]) for p in checked["programs"]}
    require(len(expected) == 2, "Expected exactly two distinct preflight programs")
    inputs, scenes = {}, []
    with zipfile.ZipFile(archive) as bundle:
        names = [entry.filename for entry in bundle.infolist() if not entry.is_dir()]
        members = custody["members"]
        require(len(names) == len(set(names)) == len(members) and set(names) == {r["path"] for r in members}, "ZIP population differs")
        for item in members:
            name = item["path"]
            require(not PurePosixPath(name).is_absolute() and ".." not in PurePosixPath(name).parts, "Unsafe ZIP member")
            value = bundle.read(name)
            require(len(value) == item["bytes"] and sha(value) == item["sha256"], "ZIP member differs")
        selected = [name + "/process.json" for name in collections]
        require(all(name in names for name in selected), "Requested steady collection missing")
        for name in selected:
            scene = name.split("/")[0]
            root = scene + "/"
            process = parse(bundle.read(name))
            require(process["schema"] == "cybersand.006a.steady-palette-process.v1", "Not a steady process")
            app = process["application"]
            emission = parse(bundle.read(root + "emitted-programs/extraction.json"))
            stage = parse(bundle.read(root + "stage.json"))
            require(emission["status"] == "extracted" and emission == process["emission"] and emission["producer_process"] == app,
                    "Process/emission join differs")
            require(app["exit_code"] == 0 and app["timed_out"] is False and app["completed_before_watchdog"] is True
                    and app["tree_closed"] is True and app["had_survivors"] is False, "Natural successful closure required")
            require(app["log"] == "application.log" and sha(bundle.read(root + app["log"])) == app["log_sha256"], "Raw log differs")
            request = bundle.read(root + "request.json")
            require(stage["source_pin"] == stage["expected_source"] == source and stage["request_sha256"] == sha(request)
                    and stage["request"] == parse(request), "Source-pinned request/stage differs")
            for inventory in (stage["observer_inputs"], stage["explicit_source_inputs"], emission["observer_inputs"],
                              app["observer_inputs"], process["observer_inputs_before"], process["observer_inputs_after"]):
                for path, digest in inventory.items():
                    require(path not in inputs or inputs[path] == digest, "Conflicting source inventory")
                    inputs[path] = digest
            def owned(identity):
                path = identity.get("path", identity.get("file", "")).replace("\\", "/")
                require("/" + scene + "/" in path, "Program outside owned scene")
                suffix = path.split("/" + scene + "/", 1)[1]
                require(not PurePosixPath(suffix).is_absolute() and ".." not in PurePosixPath(suffix).parts, "Unsafe program path")
                value = bundle.read(root + suffix)
                require(len(value) == identity["bytes"] and sha(value) == identity["sha256"], "Actual program bytes differ")
                return sha(value)
            actual = set()
            require(len(emission["programs"]) == 2, "Unexpected complete program count")
            for program in emission["programs"]:
                require(len(program["pixels"]) == 1, "Unexpected pixel executable population")
                actual.add((owned(program["input"]), owned(program["pixels"][0])))
            require(actual == expected, "Steady program differs from reviewed actual preflight")
            scenes.append({"collection": scene, "scene": stage["request"]["scene"], "actual_program_pairs": sorted(actual),
                           "natural_process_seconds": app["natural_process_seconds"],
                           "source_pin": source, "raw_log_sha256": app["log_sha256"]})
    for path, digest in inputs.items():
        require(not PurePosixPath(path).is_absolute() and ".." not in PurePosixPath(path).parts, "Unsafe source input")
        value = subprocess.check_output(["git", "-C", str(repo), "show", source + ":" + path], timeout=30)
        require(sha(value) == digest, "Committed source input differs: " + path)
    return {"schema": "cybersand.006a.independent-steady-program-join.v1", "source": source,
            "artifact": provider["id"], "archive_sha256": sha(raw), "all_members_verified": len(members),
            "preflight_receipt_sha256": sha(preflight.read_bytes()), "committed_inputs_verified": len(inputs),
            "explicit_steady_collections": collections,
            "scenes": scenes, "numerical_qualification": False, "timing_boundary_or_performance_qualification": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--folder", type=Path, required=True)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--preflight-receipt", type=Path, required=True)
    parser.add_argument("--collections", nargs="+", required=True,
                        help="Exact top-level steady directories; standalone baseline/candidate directories are outside this join")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = review(args.folder, args.repo, args.expected_source, args.preflight_receipt, args.collections)
    result["reader_sha256"] = sha(Path(__file__).read_bytes())
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"scenes": len(result["scenes"]), "committed_inputs_verified": result["committed_inputs_verified"]}))
