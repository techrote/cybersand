#!/usr/bin/env python3
"""Qualify all cumulative runtime witnesses within complete hosted budgets.

Each shard retains exact registered cases/watchdogs. Only consolidation of every
authenticated producer can produce the inherited validated-runtime receipt.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile

import godot_attempt_custody as custody
import mainline_runtime_publication as publication

engine = publication.engine
SHARD_COUNT = publication.RUNTIME_SHARD_COUNT
JOB_SECONDS = 360 * 60
SCHEMA = "mainline-runtime-execution-shard-v1"
CUSTODY_SCHEMA = "mainline-runtime-artifact-custody-v1"


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def cases_and_plan():
    cases = engine.focused_cases({case.name: case for case in engine.runner.discover_cases()})
    engine.require(cases[0].name == "import" and len(cases) == len(engine.CASE_MARKERS) + 1
                   and not any(case.requires_display for case in cases), "Incomplete focused runtime inventory")
    policy = engine.runner.execution_policy
    cleanup = policy.godot_process_cleanup_seconds()
    groups, costs = [[] for _ in range(SHARD_COUNT)], [0.0] * SHARD_COUNT
    for case in sorted(cases[1:], key=lambda case: -case.timeout):
        index = min(range(SHARD_COUNT), key=lambda index: costs[index])
        groups[index].append(case.name)
        costs[index] += case.timeout + cleanup
    plan = []
    order = {case.name: number for number, case in enumerate(cases)}
    for index, names in enumerate(groups):
        names.sort(key=order.get)
        seconds = costs[index] + cases[0].timeout + cleanup + policy.watchdog_seconds("godot_setup_seconds") + policy.watchdog_seconds("godot_metadata_seconds")
        engine.require(names and seconds <= JOB_SECONDS, "Current complete runtime inventory exceeds its hosted shard budget")
        plan.append({"index": index, "cases": names, "complete_budget_seconds": seconds,
                     "case_watchdogs": {case.name: case.timeout for case in cases if case.name in names or case.name == "import"}})
    engine.require(sorted(name for group in groups for name in group) == sorted(engine.CASE_MARKERS), "Runtime plan omitted or duplicated a case")
    return {case.name: case for case in cases}, plan


def select_custody(jobs, artifacts, *, platform, source, run_id, attempt):
    engine.require(platform in engine.RUNTIMES and re.fullmatch(r"[0-9a-f]{40}", source), "Invalid runtime custody source/platform")
    expected = {f"execute {platform} cumulative shard {index}" for index in range(SHARD_COUNT)}
    observed = {job["name"] for job in jobs if re.fullmatch(fr"execute {platform} cumulative shard [0-9]+", job["name"])}
    engine.require(expected == observed, "Runtime execution job inventory is incomplete")
    def select(name, prefix):
        return custody.select_artifact(artifacts, custody.latest_job(jobs, name, run_id, attempt), prefix, run_id)
    runtime = select(f"build {platform} cumulative runtime", f"mainline-convergence-build-{platform}")
    shards = {str(index): select(f"execute {platform} cumulative shard {index}",
              f"mainline-runtime-shard-{platform}-{index}") for index in range(SHARD_COUNT)}
    rows = [runtime, *shards.values()]
    engine.require(len({row["artifact_id"] for row in rows}) == len(rows)
                   and {row["api_head_sha"] for row in rows} == {source}, "Runtime artifact source or identity differs")
    return {"schema": CUSTODY_SCHEMA, "platform": platform, "source_sha": source,
            "run_id": run_id, "consumer_attempt": str(attempt), "runtime": runtime, "shards": shards}


def collect(args):
    from performance_history import GitHub
    client = GitHub(os.environ["GITHUB_TOKEN"])
    repository, run_id = os.environ["GITHUB_REPOSITORY"], os.environ["GITHUB_RUN_ID"]
    value = select_custody(custody.inventory(client, repository, run_id, "jobs"),
                          custody.inventory(client, repository, run_id, "artifacts"),
                          platform=args.platform, source=args.source_sha, run_id=run_id,
                          attempt=int(os.environ["GITHUB_RUN_ATTEMPT"]))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    engine.write_json(args.output, value)
    with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
        output.write("runtime_id=" + str(value["runtime"]["artifact_id"]) + "\n")
        output.write("shard_ids=" + ",".join(str(row["artifact_id"]) for row in value["shards"].values()) + "\n")


def prepare_godot(args):
    if args.platform == "windows":
        return engine.windows.prepare_godot(args.godot_archive)
    engine.require(digest(args.godot_archive) == engine.GODOT_LINUX_SHA256, "Linux Godot archive hash mismatch")
    directory = args.godot_archive.with_suffix("")
    with zipfile.ZipFile(args.godot_archive) as bundle:
        engine.require(bundle.testzip() is None, "Linux Godot archive integrity failure")
        bundle.extractall(directory)
    godot = directory / "Godot_v4.7-stable_linux.x86_64"
    godot.chmod(0o755)
    version = subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip()
    engine.require(version == engine.GODOT_VERSION, "Linux Godot version mismatch")
    subprocess.run(["bash", "tools/check_linux_runtime_floor.sh"], cwd=engine.ROOT, check=True, timeout=60)
    return godot, {"version": version, "archive_sha256": engine.GODOT_LINUX_SHA256, "runtime_sha256": digest(godot)}


def execute(args):
    engine.require((args.platform == "windows" and sys.platform == "win32") or
                   (args.platform == "linux" and sys.platform.startswith("linux")), "Actual target-OS shard execution is required")
    manifest = engine.verify_bundle(args.build_bundle, args.platform, args.source_sha, validated=False)
    cases, plan = cases_and_plan()
    engine.require(type(args.shard_index) is int and 0 <= args.shard_index < SHARD_COUNT, "Invalid runtime shard")
    args.output.mkdir(parents=True, exist_ok=False)
    binary = args.build_bundle / Path(engine.RUNTIMES[args.platform]).name
    shutil.copyfile(binary, engine.ROOT / engine.RUNTIMES[args.platform])
    original_bytes = engine.manifest_path(args.build_bundle, args.platform).read_bytes()
    native_view = publication.make_native_publication_view(original_bytes)
    publication.verify_native_publication_view(native_view, original_bytes)
    staged_manifest = engine.ROOT / engine.MANIFESTS[args.platform]
    engine.write_json(staged_manifest, native_view)
    view_digest = digest(staged_manifest)
    rapier_path, rapier_hash = engine.RAPIER[args.platform]
    engine.require(digest(engine.ROOT / rapier_path) == rapier_hash, "Rapier runtime differs from its pin")
    godot, godot_identity = prepare_godot(args)
    report = {"schema": SCHEMA, "source_commit": args.source_sha, "source_tree": manifest["source_tree"],
        "platform": args.platform, "execution_platform": sys.platform,
        "runtime": engine.runtime_identity(binary, args.platform), "godot": godot_identity, "rapier_sha256": rapier_hash,
        "build_provenance_sha256": digest(engine.manifest_path(args.build_bundle, args.platform)),
        "native_publication_view_sha256": view_digest,
        "workflow_run": "https://github.com/techrote/cybersand/actions/runs/" + os.environ["GITHUB_RUN_ID"],
        "workflow_attempt": os.environ["GITHUB_RUN_ATTEMPT"], "shard_count": SHARD_COUNT,
        "shard_index": args.shard_index, "selection": plan[args.shard_index],
        "status": "running", "completed": False, "results": [], "log_sha256": {}}
    path = args.output / "shard.json"
    engine.write_json(path, report)
    try:
        for name in ["import", *plan[args.shard_index]["cases"]]:
            result, failed = engine.runner.run_case(str(godot), cases[name], args.output, "preflight" if name == "import" else "case")
            if name in engine.CASE_MARKERS and len(re.findall(engine.CASE_MARKERS[name], (args.output / (name + ".log")).read_text(encoding="utf-8"))) != 1:
                result["status"] = "failed"
                failed = True
            report["results"].append(result)
            report["log_sha256"][name + ".log"] = digest(args.output / (name + ".log"))
            if failed:
                report["status"] = "failed"
            engine.write_json(path, report)
            if failed and name == "import":
                break
        engine.require(report["status"] != "failed", "Runtime shard failed; no validated runtime was produced")
        engine.require(engine.runtime_identity(engine.ROOT / engine.RUNTIMES[args.platform], args.platform) == report["runtime"], "Runtime changed during shard execution")
        engine.require(engine.input_ledgers(args.source_sha) == {key: manifest[key] for key in ("source_inputs", "build_inputs")}, "Runtime shard source inputs changed")
        engine.require(digest(staged_manifest) == view_digest, "Runtime publication view changed during execution")
        publication.verify_native_publication_view(json.loads(staged_manifest.read_bytes()), original_bytes)
        report.update(status="passed", completed=True)
        engine.write_json(path, report)
    except Exception as error:
        report.update(status="failed", failure=type(error).__name__ + ": " + str(error))
        engine.write_json(path, report)
        raise


def verify_selected_custody(value, platform, source):
    run, attempt = os.environ["GITHUB_RUN_ID"], os.environ["GITHUB_RUN_ATTEMPT"]
    engine.require(value.get("schema") == CUSTODY_SCHEMA and value.get("platform") == platform
                   and value.get("source_sha") == source and value.get("run_id") == run
                   and value.get("consumer_attempt") == attempt
                   and set(value.get("shards", {})) == {str(index) for index in range(SHARD_COUNT)}, "Runtime custody receipt identity mismatch")
    rows = [(value.get("runtime", {}), f"mainline-convergence-build-{platform}")]
    rows += [(value["shards"][str(index)], f"mainline-runtime-shard-{platform}-{index}") for index in range(SHARD_COUNT)]
    for row, prefix in rows:
        producer = row.get("producer_attempt")
        engine.require(isinstance(producer, str) and re.fullmatch(r"[1-9][0-9]*", producer)
                       and int(producer) <= int(attempt) and custody.positive(row.get("artifact_id"))
                       and row.get("api_head_sha") == source and row.get("name") == f"{prefix}-{run}-{producer}", "Invalid runtime artifact producer")
    engine.require(len({row["artifact_id"] for row, _ in rows}) == len(rows), "Aliased runtime artifact identity")


def verify_shard(directory, manifest, platform, source, index, selected):
    _, plan = cases_and_plan()
    value = json.loads((directory / "shard.json").read_text(encoding="utf-8"))
    engine.require(value.get("schema") == SCHEMA and value.get("source_commit") == source
                   and value.get("source_tree") == manifest["source_tree"] and value.get("platform") == platform
                   and value.get("execution_platform") == ("win32" if platform == "windows" else "linux")
                   and value.get("workflow_run") == manifest["workflow_run"]
                   and value.get("workflow_attempt") == selected["producer_attempt"]
                   and value.get("shard_count") == SHARD_COUNT and value.get("shard_index") == index
                   and value.get("selection") == plan[index]
                   and value.get("status") == "passed" and value.get("completed") is True,
                   "Incomplete or foreign runtime shard: " + str(index))
    expected_view = publication.make_native_publication_view(publication.canonical_bytes(manifest))
    engine.require(value.get("native_publication_view_sha256") ==
                   hashlib.sha256(publication.canonical_bytes(expected_view)).hexdigest(),
                   "Runtime shard did not execute the exact native publication view")
    engine.require(value.get("runtime") == {key: manifest[key] for key in ("artifact", "sha256", "size")}
                   and value.get("rapier_sha256") == engine.RAPIER[platform][1], "Runtime shard binary/physics identity differs")
    archive_key = "archive_sha512" if platform == "windows" else "archive_sha256"
    archive_hash = engine.windows.GODOT_SHA512 if platform == "windows" else engine.GODOT_LINUX_SHA256
    engine.require(value.get("godot", {}).get("version") == engine.GODOT_VERSION
                   and value["godot"].get(archive_key) == archive_hash, "Runtime shard engine differs from its pin")
    engine.require([row.get("name") for row in value.get("results", [])] == ["import", *plan[index]["cases"]], "Runtime shard case inventory differs")
    engine.require(set(value.get("log_sha256", {})) == {row["name"] + ".log" for row in value["results"]}, "Runtime shard log inventory differs")
    for row in value["results"]:
        name = row["name"]
        engine.require(row.get("status") == "passed" and row.get("returncode") == 0 and row.get("diagnostic_error") is False
                       and row.get("launch_error") is None and row.get("skip_messages") == [], "Non-passing runtime shard case: " + name)
        path = directory / (name + ".log")
        engine.require(digest(path) == value["log_sha256"][path.name], "Runtime shard log digest mismatch")
        output = path.read_text(encoding="utf-8")
        engine.require("SCRIPT ERROR:" not in output and "ERROR:" not in output
                       and re.search(r"\bskipped\b|^\s*SKIP\b", output, re.I | re.M) is None, "Runtime shard contains an error or skip")
    return value


def assemble(args):
    manifest = engine.verify_bundle(args.build_bundle, args.platform, args.source_sha, validated=False)
    selected = json.loads(args.custody.read_text(encoding="utf-8"))
    verify_selected_custody(selected, args.platform, args.source_sha)
    engine.require(manifest["build_attempt"] == selected["runtime"]["producer_attempt"], "Runtime build producer differs from selected artifact")
    expected = {row["name"] for row in selected["shards"].values()}
    engine.require({path.name for path in args.shards.iterdir()} == expected, "Downloaded runtime shard artifact inventory differs")
    values = []
    for index in range(SHARD_COUNT):
        row = selected["shards"][str(index)]
        directory = args.shards / row["name"]
        value = verify_shard(directory, manifest, args.platform, args.source_sha, index, row)
        engine.require(value.get("build_provenance_sha256") == digest(engine.manifest_path(args.build_bundle, args.platform)), "Runtime shard used another build producer")
        values.append((directory, value))
    engine.require(all(value["godot"] == values[0][1]["godot"] for _, value in values), "Runtime shards used different engine bytes")
    args.bundle.mkdir(parents=True, exist_ok=False)
    binary = args.build_bundle / Path(engine.RUNTIMES[args.platform]).name
    shutil.copyfile(binary, args.bundle / binary.name)
    records, supplemental = {}, {}
    for index, (directory, value) in enumerate(values):
        for row in value["results"]:
            name = row["name"]
            if name != "import" or index == 0:
                engine.require(name not in records, "Duplicate cumulative runtime case")
                records[name] = row
                shutil.copyfile(directory / (name + ".log"), args.bundle / (name + ".log"))
        relative = f"execution-shard-{index}.json"
        shutil.copyfile(directory / "shard.json", args.bundle / relative)
        supplemental[relative] = digest(args.bundle / relative)
        if index:
            relative = f"shard-import-{index}.log"
            shutil.copyfile(directory / "import.log", args.bundle / relative)
            supplemental[relative] = digest(args.bundle / relative)
    shutil.copyfile(args.custody, args.bundle / "artifact-custody.json")
    supplemental["artifact-custody.json"] = digest(args.bundle / "artifact-custody.json")
    report = {"schema_version": 1, "source_commit": args.source_sha, "platform": args.platform,
        "runtime": engine.runtime_identity(binary, args.platform), "godot": values[0][1]["godot"],
        "rapier_sha256": engine.RAPIER[args.platform][1], "status": "passed", "completed": True,
        "scope": engine.EXECUTION_SCOPE, "results": [records[name] for name in ["import", *engine.CASE_MARKERS]],
        "log_sha256": {name + ".log": digest(args.bundle / (name + ".log")) for name in records},
        "runtime_shards": {"count": SHARD_COUNT, "plan": cases_and_plan()[1], "producer_custody": selected},
        "supplemental_files_sha256": supplemental}
    publication.verify_case_results(args.bundle, report)
    engine.write_json(args.bundle / "validation.json", report)
    manifest.update(status="validated-development-runtime", workflow_attempt=os.environ["GITHUB_RUN_ATTEMPT"],
        validated_platform=args.platform.title() + " x86_64 Godot 4.7 (actual GitHub-hosted execution shards)",
        acceptance="This exact source-matched runtime passed " + engine.EXECUTION_SCOPE,
        validation_sha256=digest(args.bundle / "validation.json"))
    engine.write_json(engine.manifest_path(args.bundle, args.platform), manifest)
    engine.verify_bundle(args.bundle, args.platform, args.source_sha, validated=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("plan")
    for name in ("custody", "execute", "assemble"):
        command = commands.add_parser(name)
        command.add_argument("--platform", choices=engine.RUNTIMES, required=True)
        command.add_argument("--source-sha", required=True)
        if name in ("custody", "execute"):
            command.add_argument("--output", type=Path, required=True)
        if name in ("execute", "assemble"):
            command.add_argument("--build-bundle", type=Path, required=True)
        if name == "execute":
            command.add_argument("--godot-archive", type=Path, required=True)
            command.add_argument("--shard-index", type=int, required=True)
        if name == "assemble":
            command.add_argument("--shards", type=Path, required=True)
            command.add_argument("--custody", type=Path, required=True)
            command.add_argument("--bundle", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "plan":
        print(json.dumps(cases_and_plan()[1], indent=2, sort_keys=True))
    else:
        {"custody": collect, "execute": execute, "assemble": assemble}[args.command](args)


if __name__ == "__main__":
    main()
