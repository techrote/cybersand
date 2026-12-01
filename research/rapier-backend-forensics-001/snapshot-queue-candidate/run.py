#!/usr/bin/env python3
"""Isolated paired stock/candidate capture experiment; no production dependency edits.

Generated source copies, crate archives and build outputs live in --work-dir;
only bounded reports and receipts go in --output. Both directories must be
outside the repository. The fixed fixture source is copied without modification.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import platform
import shutil
import subprocess
import sys
import tarfile
import time
import tomllib
import urllib.request

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
FIXTURE = HERE.parent/"version-api/pending-state"
CASES = ["completed_control", "joint_insert", "joint_remove", "joint_disable_get_mut",
         "joint_disable_iter_mut", "joint_enable_get_mut", "joint_rewire",
         "multibody_insert", "multibody_remove", "body_remove"]
BOUNDARIES = ["pending_edit", "completed_step"]


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def inventory(root: Path) -> dict:
    return {p.relative_to(root).as_posix():sha(p) for p in sorted(root.rglob("*")) if p.is_file()}


def run(command: list[str], name: str, cwd: Path, output: Path, env: dict, timeout: int) -> dict:
    stdout, stderr = output/f"{name}.stdout.txt", output/f"{name}.stderr.txt"
    started, timed_out = time.monotonic(), False
    with stdout.open("wb") as out, stderr.open("wb") as err:
        try:
            code = subprocess.run(command, cwd=cwd, env=env, stdout=out, stderr=err,
                                  timeout=timeout, check=False).returncode
        except subprocess.TimeoutExpired:
            code, timed_out = None, True
    return {"command":command, "cwd":str(cwd), "returncode":code,
            "timed_out":timed_out, "timeout_seconds":timeout,
            "elapsed_seconds":round(time.monotonic()-started, 6),
            "stdout_sha256":sha(stdout), "stderr_sha256":sha(stderr)}


def extract_verified_archive(archive: Path, destination: Path, prefix: str) -> None:
    destination.mkdir()
    with tarfile.open(archive, "r:gz") as tar:
        for member in tar.getmembers():
            parts = PurePosixPath(member.name).parts
            if not parts or parts[0] != prefix or ".." in parts:
                raise ValueError(f"Unexpected archive path {member.name}")
            target = destination.joinpath(*parts[1:])
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
            elif member.isfile():
                target.parent.mkdir(parents=True, exist_ok=True)
                with tar.extractfile(member) as source, target.open("wb") as out:
                    shutil.copyfileobj(source, out)
            else:
                raise ValueError(f"Unexpected non-file archive member {member.name}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--crate-cache", type=Path)
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--build-timeout", type=int, default=1800)
    parser.add_argument("--run-timeout", type=int, default=30)
    args = parser.parse_args()
    work, output = args.work_dir.resolve(), args.output.resolve()
    for directory in (work, output):
        if directory == REPO or REPO in directory.parents:
            parser.error("Generated directories must be outside the repository")
    if work == output or work in output.parents or output in work.parents:
        parser.error("Use separate, non-nested work and result directories")
    if work.exists() and any(work.iterdir()):
        parser.error("--work-dir must be new or empty; each source variant gets an isolated copy")
    work.mkdir(parents=True, exist_ok=True)
    output.mkdir(parents=True, exist_ok=True)
    manifest_path = HERE/"candidate-manifest.json"
    manifest = json.loads(manifest_path.read_text())
    for name, expected in manifest["fixture_source_sha256"].items():
        if sha(FIXTURE/name) != expected:
            raise ValueError(f"Fixture source differs from the pinned candidate manifest: {name}")
    for name, expected in manifest["supplementary_source_sha256"].items():
        if sha(HERE/name) != expected:
            raise ValueError(f"Supplementary source differs from the candidate manifest: {name}")
    env = os.environ.copy()
    env.update(CARGO_TARGET_DIR=str(work/"target"), CARGO_BUILD_JOBS="1",
               CARGO_PROFILE_RELEASE_OPT_LEVEL="0", CARGO_PROFILE_RELEASE_CODEGEN_UNITS="256")
    result = {"schema":1, "mission":"RAPIER-BACKEND-FORENSICS-001",
        "date_utc":dt.datetime.now(dt.timezone.utc).isoformat(), "platform":platform.platform(),
        "state":"preparing", "candidate_manifest_sha256":sha(manifest_path), "runner_sha256":sha(Path(__file__)),
        "fixture_source_commit":manifest["fixture_source_commit"],
        "fixture_source_sha256":manifest["fixture_source_sha256"],
        "supplementary_source_sha256":manifest["supplementary_source_sha256"],
        "profile":{"features":"f32,dim2,std,block-solver,serde-serialize,enhanced-determinism; no parallel",
                   "all_packages_opt_level":0, "all_packages_codegen_units":256, "cargo_jobs":1,
                   "RUSTFLAGS":env.get("RUSTFLAGS")},
        "scope":"Paired causal source experiment. Candidate changes the opaque snapshot wire layout. No production patch, compatibility or performance claim.",
        "source_audits":{}, "processes":{}, "variants":{}, "paired_cases":[]}

    def save() -> None:
        (output/"summary.json").write_text(json.dumps(result, indent=2)+"\n")

    source_inventories = {}
    for version, entry in manifest["variants"].items():
        filename = f"rapier2d-{version}.crate"
        archive = work/filename
        candidates = []
        if args.crate_cache:
            candidates = [args.crate_cache/filename] + list(args.crate_cache.glob(f"*/{filename}"))
        cached = next((p for p in candidates if p.is_file() and sha(p)==entry["archive_sha256"]), None)
        if cached:
            shutil.copyfile(cached, archive)
        else:
            with urllib.request.urlopen(entry["archive_url"], timeout=90) as response:
                archive.write_bytes(response.read())
        if sha(archive) != entry["archive_sha256"]:
            raise ValueError(f"Unexpected published archive identity for {version}")
        stock = work/f"published-{version}"
        candidate = work/f"candidate-{version}"
        extract_verified_archive(archive, stock, f"rapier2d-{version}")
        shutil.copytree(stock, candidate)
        before = inventory(stock)
        for change in entry["source_changes"]:
            if before[change["path"]] != change["stock_sha256"]:
                raise ValueError(f"Unexpected stock source {version}/{change['path']}")
        patch = HERE/entry["patch"]
        if sha(patch) != entry["patch_sha256"]:
            raise ValueError(f"Unexpected patch identity for {version}")
        name = f"apply-patch-{version}"
        result["processes"][name] = run(["patch","--batch","--fuzz=0","-p1","-i",str(patch)],
                                        name, candidate, output, env, 30)
        if result["processes"][name]["returncode"] != 0:
            save(); return 1
        after = inventory(candidate)
        changed = [p for p in sorted(set(before)|set(after)) if before.get(p) != after.get(p)]
        if changed != sorted(c["path"] for c in entry["source_changes"]):
            raise ValueError(f"Unexpected changed files: {version}: {changed}")
        for change in entry["source_changes"]:
            if after[change["path"]] != change["candidate_sha256"]:
                raise ValueError(f"Unexpected candidate source {version}/{change['path']}")
        source_inventories[version] = {"stock":before, "candidate":after}
        result["source_audits"][version] = {"archive_sha256":sha(archive),
            "archive_bytes":archive.stat().st_size, "archive_source":"verified-local-cache" if cached else entry["archive_url"],
            "published_vcs_metadata":json.loads((stock/".cargo_vcs_info.json").read_text()),
            "all_archive_files_compared":len(before), "source_files_compared":sum(p.startswith("src/") for p in before),
            "changed_files":entry["source_changes"], "only_expected_files_changed":True,
            "patch_sha256":sha(patch), "wire_layout_changed":True}
        save()

    workspaces = {}
    for label in ("stock", "candidate"):
        directory = work/f"fixture-{label}"
        workspaces[label] = directory
        for name in manifest["fixture_source_sha256"]:
            target = directory/name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(FIXTURE/name, target)
        shutil.copyfile(HERE/"src/zero_dt_crossing.rs", directory/"src/zero_dt_crossing.rs")
        for version in ("035", "036"):
            with (directory/f"versions/v{version}/Cargo.toml").open("a") as out:
                out.write(f'\n[[bin]]\nname = "zero-dt-crossing-{version}"\npath = "../../src/zero_dt_crossing.rs"\n')
        if label == "candidate":
            with (directory/"Cargo.toml").open("a") as out:
                out.write("\n[patch.crates-io]\n")
                for version in manifest["variants"]:
                    alias = "rapier"+version.replace(".", "")
                    out.write(f'{alias} = {{ package = "rapier2d", path = {json.dumps(str(work/f"candidate-{version}"))} }}\n')
        result.setdefault("prepared_workspaces", {})[label] = inventory(directory)
    if args.prepare_only:
        result["state"] = "prepared_only"
        save()
        return 0
    result["rustc"] = subprocess.check_output(["rustc","-Vv"], env=env, text=True).strip()
    if not result["rustc"].startswith("rustc 1.100.1 "):
        raise ValueError("Use the research campaign's pinned Rust 1.100.1 toolchain")
    # Reuse only the fixture's summarizer; its Rust source and runner stay unchanged.
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("pending_state_runner", FIXTURE/"run.py")
    fixture_module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(fixture_module)
    raw_records = {}
    for label in ("stock", "candidate"):
        directory = workspaces[label]
        if label == "candidate":
            name = "candidate-resolve-lock"
            result["processes"][name] = run(["cargo","metadata","--offline","--format-version","1"],
                                             name, directory, output, env, 120)
            if result["processes"][name]["returncode"] != 0:
                save(); return 1
            original = tomllib.loads((FIXTURE/"Cargo.lock").read_text())
            updated = tomllib.loads((directory/"Cargo.lock").read_text())
            keyed = lambda lock: {(p["name"],p["version"]):p for p in lock["package"]}
            before, after = keyed(original), keyed(updated)
            differences = [key for key in set(before)|set(after) if before.get(key)!=after.get(key)]
            expected = [("rapier2d",version) for version in manifest["variants"]]
            if sorted(differences) != sorted(expected):
                raise ValueError(f"Unexpected lockfile changes: {differences}")
            for key in expected:
                normalized = {k:v for k,v in before[key].items() if k not in {"source","checksum"}}
                if after[key] != normalized:
                    raise ValueError(f"Unexpected dependency graph change for {key}")
            result["candidate_lock_changes"] = [{"name":k[0],"version":k[1],"stock":before[k],"candidate":after[k]} for k in sorted(expected)]
        shutil.copyfile(directory/"Cargo.lock", output/f"{label}.Cargo.lock")
        result["state"] = f"building-{label}"
        name = f"build-{label}"
        result["processes"][name] = run(["cargo","build","--release","--locked","--workspace"],
                                         name, directory, output, env, args.build_timeout)
        save()
        if result["processes"][name]["returncode"] != 0:
            return 1
        result["variants"][label] = {"lock_sha256":sha(directory/"Cargo.lock"), "binaries":{}, "cases":[]}
        for version in ("035", "036"):
            suffix = ".exe" if os.name == "nt" else ""
            binary = work/"target/release"/f"pending-state-{version}{suffix}"
            result["variants"][label]["binaries"][version] = {"sha256":sha(binary),"bytes":binary.stat().st_size}
            if label == "stock":
                name = f"stock-zero-dt-{version}"
                zero_binary = work/"target/release"/f"zero-dt-crossing-{version}{suffix}"
                zero_path = output/f"{name}.json"
                result["processes"][name] = run([str(zero_binary),str(zero_path)], name, directory, output, env, args.run_timeout)
                if result["processes"][name]["returncode"] == 0:
                    result.setdefault("zero_dt_crossing", {})[version] = {
                        "report":json.loads(zero_path.read_text()), "report_sha256":sha(zero_path),
                        "binary_sha256":sha(zero_binary), "snapshot_sha256":sha(zero_path.with_suffix(".snapshot.bin"))}
                save()
            for case in CASES:
                for boundary in BOUNDARIES:
                    name = f"{label}-{version}-{case}-{boundary}"
                    raw_path = output/f"{name}.json"
                    result["processes"][name] = run([str(binary),"case",case,boundary,str(raw_path)],
                                                     name, directory, output, env, args.run_timeout)
                    if result["processes"][name]["returncode"] == 0:
                        raw = json.loads(raw_path.read_text())
                        raw_records[(label,version,case,boundary)] = raw
                        row = fixture_module.compact_case(raw)
                        row["report_sha256"] = sha(raw_path)
                        result["variants"][label]["cases"].append(row)
                    save()
    for version in ("035", "036"):
        for case in CASES:
            for boundary in BOUNDARIES:
                key = (version,case,boundary)
                stock = raw_records.get(("stock",*key))
                candidate = raw_records.get(("candidate",*key))
                if stock is None or candidate is None:
                    result["paired_cases"].append({"version":version,"case":case,"boundary":boundary,"complete":False})
                    continue
                result["paired_cases"].append({"version":version,"case":case,"boundary":boundary,"complete":True,
                    "before_edit_observations_equal":stock["before_edit"] == candidate["before_edit"],
                    "original_final_observations_equal":stock["final_original"] == candidate["final_original"],
                    "stock_first_body_difference":stock["raw_restore"]["first_body_difference_step"],
                    "stock_first_serialized_difference":stock["raw_restore"]["first_serialized_difference_step"],
                    "candidate_first_body_difference":candidate["raw_restore"]["first_body_difference_step"],
                    "candidate_first_serialized_difference":candidate["raw_restore"]["first_serialized_difference_step"],
                    "stock_snapshot_bytes":stock["snapshot_bytes"],"candidate_snapshot_bytes":candidate["snapshot_bytes"]})
    for version, inventories in source_inventories.items():
        for label, expected in inventories.items():
            root = work/f"{'published' if label=='stock' else 'candidate'}-{version}"
            if inventory(root) != expected:
                raise ValueError(f"Upstream source copy changed during execution: {label}/{version}")
        result["source_audits"][version]["post_execution_inventory_unchanged"] = True
    result["all_processes_completed"] = all(p["returncode"]==0 for p in result["processes"].values())
    result["all_required_preconditions_pass"] = all(r["required_preconditions_pass"] for variant in result["variants"].values() for r in variant["cases"])
    result["all_original_observations_unchanged"] = all(r.get("complete") and r["before_edit_observations_equal"] and r["original_final_observations_equal"] for r in result["paired_cases"])
    result["all_candidate_continuations_match"] = all(r.get("complete") and r["candidate_first_serialized_difference"] is None for r in result["paired_cases"])
    result["state"] = "complete"
    save()
    print(json.dumps({k:result[k] for k in ["all_processes_completed","all_required_preconditions_pass",
        "all_original_observations_unchanged","all_candidate_continuations_match"]}))
    return 0 if (result["all_processes_completed"] and result["all_required_preconditions_pass"]
                 and result["all_original_observations_unchanged"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
