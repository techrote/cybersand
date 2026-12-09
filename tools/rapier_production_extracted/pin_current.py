#!/usr/bin/env python3
"""Pin the exact current delivery for the retained independent #867 replay.

The upload action's immutable artifact ID/digest and producer's inner ZIP digest
are inputs, not discovered by a latest/name search. The live attempt and original
metadata must match the source and attempt. The delivered registry is compared
with the exact checkout's literal registry before any packaged code executes.
"""
from __future__ import annotations

import argparse
import ast
import io
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.request
import zipfile

import replay

ROOT = Path(__file__).resolve().parents[2]
INNER = "CyberSand-Production-Physics-Windows.zip"
RECEIPT = "CyberSand-Production-Physics-Windows.json"
PROFILES = {
    "production-physics": (INNER, RECEIPT, "rapier-production-windows-evaluator"),
    "cumulative-mechanical": ("CyberSand-Cumulative-Mechanical-001-Windows.zip",
                              "CyberSand-Cumulative-Mechanical-001-Windows.json",
                              "cumulative-mechanical-windows-evaluator"),
}
SOURCE_EDITIONS = {
    "admission-001": "CyberSand-Cumulative-Production-Admission-001-Windows-",
    "admission-recovery-002": "CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-",
}
APPLICATION = "tools/rapier_production/qualify_application.py"
# Retain #867's independently qualified official 4.7 engine identities. A
# current artifact pin may select new application/native/backend bytes, but
# cannot silently select a different editor executable from its own manifest.
OFFICIAL_ENGINE = {
    replay.ENGINE: "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
    replay.GUI: "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
}


def delivery_names(profile, source, source_named=False, source_edition="admission-001"):
    """Select the exact delivered census without a latest-artifact lookup."""
    replay.require(profile in PROFILES, "Unknown evaluator delivery profile")
    replay.require(source_edition in SOURCE_EDITIONS, "Unknown source-named delivery edition")
    replay.require(source_named or source_edition == "admission-001",
                   "Delivery edition requires an exact source-named archive")
    inner, receipt, prefix = PROFILES[profile]
    if source_named:
        replay.require(profile == "cumulative-mechanical"
                       and re.fullmatch("[0-9a-f]{40}", source),
                       "Source-named admission archive requires the exact cumulative source")
        stem = SOURCE_EDITIONS[source_edition] + source
        inner, receipt = stem + ".zip", stem + ".json"
    return inner, receipt, prefix


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args]).decode().strip()


def registry(source):
    tree = ast.parse(git("show", source + ":" + APPLICATION))
    values = [ast.literal_eval(node.value) for node in tree.body if isinstance(node, ast.Assign)
              and any(isinstance(target, ast.Name) and target.id == "CASES" for target in node.targets)]
    replay.require(len(values) == 1 and isinstance(values[0], list) and values[0], "Exact source registry missing")
    return [list(row) for row in values[0]]


def check_metadata(metadata, source, run_id, attempt, artifact_id, outer_sha256,
                   artifact_prefix="rapier-production-windows-evaluator"):
    replay.require(type(artifact_id) is int and artifact_id > 0 and type(run_id) is int and run_id > 0
                   and type(attempt) is int and attempt > 0, "Invalid immutable delivery identity")
    replay.require(re.fullmatch("[0-9a-f]{40}", source) and re.fullmatch("[0-9a-f]{64}", outer_sha256),
                   "Invalid delivery source or digest")
    replay.require(metadata.get("id") == artifact_id and metadata.get("name") ==
                   f"{artifact_prefix}-{run_id}-{attempt}"
                   and metadata.get("expired") is False and metadata.get("digest") == "sha256:" + outer_sha256
                   and type(metadata.get("size_in_bytes")) is int and 0 < metadata["size_in_bytes"] <= 512 * 1024**2
                   and metadata.get("workflow_run", {}).get("id") == run_id
                   and metadata.get("workflow_run", {}).get("head_sha") == source,
                   "Exact-attempt delivery metadata mismatch")


def pin_from_archive(outer, metadata, source, tree, plan, inner_sha256,
                     inner_name=INNER, receipt_name=RECEIPT):
    replay.require(re.fullmatch("[0-9a-f]{64}", inner_sha256), "Invalid producer inner archive digest")
    replay.require(outer.stat().st_size == metadata["size_in_bytes"]
                   and replay.sha(outer) == metadata["digest"].removeprefix("sha256:"),
                   "Downloaded original artifact identity mismatch")
    with zipfile.ZipFile(outer) as bundle:
        replay.require(replay.inventory(bundle, 512 * 1024**2) == {inner_name, receipt_name}, "Original artifact census differs")
        delivery_raw, inner_raw = bundle.read(receipt_name), bundle.read(inner_name)
    replay.require(replay.digest(inner_raw) == inner_sha256, "Producer and downloaded evaluator digest differ")
    delivery = replay.strict_json(delivery_raw)
    replay.require(delivery.get("source") == source and delivery.get("tree") == tree
                   and delivery.get("zip") == inner_name
                   and delivery.get("sha256") == inner_sha256 and delivery.get("bytes") == len(inner_raw)
                   and delivery.get("ok") is True and delivery.get("owner_physical_acceptance") is False
                   and delivery.get("disposition") == "Draft/HOLD", "Delivery source or qualification differs")
    with zipfile.ZipFile(io.BytesIO(inner_raw)) as bundle:
        replay.inventory(bundle, 2 * 1024**3)
        manifest_raw = bundle.read(replay.MANIFEST)
        manifest = replay.strict_json(manifest_raw)
        qualification_raw = bundle.read("hosted-qualification.json")
        qualification = replay.strict_json(qualification_raw)
        replay.require(manifest.get("source_commit") == source and manifest.get("source_tree") == tree
                       and qualification.get("source") == source and qualification.get("plan") == plan,
                       "Delivered registry does not match the exact source")
        payload = manifest["files_sha256"]
        replay.require(all(payload.get(name) == digest for name, digest in OFFICIAL_ENGINE.items()),
                       "Delivered engine differs from the retained official 4.7 identities")
        replay.require(qualification.get("engine", {}).get("sha256") == OFFICIAL_ENGINE[replay.ENGINE]
                       and qualification["engine"].get("version") == "4.7.stable.official.5b4e0cb0f",
                       "Application execution used another engine")
        for _, entry, _, _ in plan:
            path = replay.entry_source(entry)
            expected = subprocess.check_output(["git", "-C", str(ROOT), "show", source + ":" + path])
            replay.require(bundle.read(path) == expected and payload.get(path) == replay.digest(expected),
                           "Delivered registry entry differs from exact source: " + path)
        return {"schema": "cybersand.production-extracted-replay-input.v1", "source": source, "tree": tree,
                "run_id": metadata["workflow_run"]["id"], "artifact_id": metadata["id"],
                "artifact_name": metadata["name"], "archive_bytes": metadata["size_in_bytes"],
                "archive_sha256": metadata["digest"].removeprefix("sha256:"), "inner_name": inner_name,
                "inner_bytes": len(inner_raw), "inner_sha256": inner_sha256,
                "delivery_sha256": replay.digest(delivery_raw), "manifest_sha256": replay.digest(manifest_raw),
                "qualification_sha256": replay.digest(qualification_raw),
                "plan_sha256": replay.digest(json.dumps(plan, separators=(",", ":"), ensure_ascii=True).encode()),
                "payload_count": len(payload), "case_count": len(plan),
                "console_sha256": payload[replay.ENGINE], "gui_sha256": payload[replay.GUI],
                "native_sha256": payload["godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"],
                "backend_sha256": payload["godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifact-id", type=int, required=True)
    parser.add_argument("--run-id", type=int, required=True)
    parser.add_argument("--run-attempt", type=int, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--outer-sha256", required=True)
    parser.add_argument("--inner-sha256", required=True)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", choices=sorted(PROFILES), default="production-physics")
    parser.add_argument("--source-named", action="store_true",
                        help="Require the cumulative admission archive named for the complete expected source")
    parser.add_argument("--source-edition", choices=sorted(SOURCE_EDITIONS), default="admission-001",
                        help="Exact source-named archive edition; predecessor admission remains the default")
    args = parser.parse_args()
    replay.require(git("rev-parse", "HEAD") == args.expected_source, "Replay preparation checkout differs")
    tree = git("rev-parse", "HEAD^{tree}")
    headers = {"Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"}
    if os.environ.get("GITHUB_TOKEN"):
        headers["Authorization"] = "Bearer " + os.environ["GITHUB_TOKEN"]
    opener = urllib.request.build_opener(replay.Redirect())

    def get(url):
        return opener.open(urllib.request.Request(url, headers=headers), timeout=120)

    work, out = args.work.resolve(), args.output.resolve()
    work.mkdir(parents=True, exist_ok=False)
    out.mkdir(parents=True, exist_ok=False)
    endpoint = replay.API + "/actions/artifacts/" + str(args.artifact_id)
    with get(endpoint) as response:
        metadata = replay.strict_json(response.read())
    replay.write(out / "original-artifact-metadata.json", metadata)
    inner_name, receipt_name, artifact_prefix = delivery_names(
        args.profile, args.expected_source, args.source_named, args.source_edition)
    check_metadata(metadata, args.expected_source, args.run_id, args.run_attempt, args.artifact_id,
                   args.outer_sha256, artifact_prefix)
    with get(replay.API + f"/actions/runs/{args.run_id}/attempts/{args.run_attempt}") as response:
        attempt = replay.strict_json(response.read())
    replay.require(attempt.get("id") == args.run_id and attempt.get("run_attempt") == args.run_attempt
                   and attempt.get("head_sha") == args.expected_source, "Original workflow attempt differs")
    replay.write(out / "original-run-attempt.json", attempt)
    outer = work / "original-artifact.zip"
    with get(endpoint + "/zip") as response, outer.open("xb") as stream:
        count = 0
        while data := response.read(1024 * 1024):
            count += len(data)
            replay.require(count <= metadata["size_in_bytes"], "Original artifact exceeded declared bytes")
            stream.write(data)
    spec = pin_from_archive(outer, metadata, args.expected_source, tree, registry(args.expected_source),
                            args.inner_sha256, inner_name, receipt_name)
    replay.write(out / "input.json", spec)
    print(json.dumps({"pinned": True, "source": args.expected_source, "run_id": args.run_id,
                      "run_attempt": args.run_attempt, "artifact_id": args.artifact_id,
                      "cases": spec["case_count"], "execution": "NOT-RUN; independent replay follows"}))


if __name__ == "__main__":
    main()
