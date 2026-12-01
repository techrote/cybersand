#!/usr/bin/env python3
"""Follow the hosted queue run using its cached, unpatched stock dependency graph."""
from __future__ import annotations
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import time

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
BASE = HERE.parent/"version-api/pending-state"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--queue-work",type=Path,required=True)
    parser.add_argument("--queue-results",type=Path,required=True)
    parser.add_argument("--work-dir",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args = parser.parse_args()
    work, output = args.work_dir.resolve(), args.output.resolve()
    for path in (work,output):
        if path == REPO or REPO in path.parents:
            parser.error("Generated files must be outside the repository")
    if work == output or work in output.parents or output in work.parents:
        parser.error("Use separate work and result directories")
    if work.exists() and any(work.iterdir()):
        parser.error("Use a new or empty work directory")
    queue_path = args.queue_results/"summary.json"
    queue = json.loads(queue_path.read_text())
    if queue["processes"]["build-stock"]["returncode"] != 0:
        parser.error("Requires a completed stock dependency build from the queue job")
    if queue["profile"]["all_packages_opt_level"] != 0 or queue["profile"]["all_packages_codegen_units"] != 256:
        parser.error("Expected the recorded Opt0/codegen256 stock graph")
    manifest_path = HERE.parent/"snapshot-queue-candidate/candidate-manifest.json"
    manifest = json.loads(manifest_path.read_text())
    work.mkdir(parents=True,exist_ok=True)
    output.mkdir(parents=True,exist_ok=True)
    for name,expected in manifest["fixture_source_sha256"].items():
        if sha(BASE/name) != expected:
            raise ValueError(f"Pinned stock workspace source changed: {name}")
        destination = work/name
        destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(BASE/name,destination)
    shutil.copyfile(HERE/"src/main.rs",work/"src/ccd_cache_crossing.rs")
    for version in ("035","036"):
        with (work/f"versions/v{version}/Cargo.toml").open("a") as file:
            file.write(f'\n[[bin]]\nname="ccd-cache-{version}"\npath="../../src/ccd_cache_crossing.rs"\n')
    env = os.environ.copy()
    env.update(CARGO_TARGET_DIR=str(args.queue_work.resolve()/"target"),CARGO_BUILD_JOBS="1",
        CARGO_PROFILE_RELEASE_OPT_LEVEL="0",CARGO_PROFILE_RELEASE_CODEGEN_UNITS="256")
    rustc = subprocess.check_output(["rustc","-Vv"],env=env,text=True).strip()
    if rustc != queue["rustc"]:
        raise ValueError("Compiler differs from the preceding queue build")
    result = {"schema":1,"mission":"RAPIER-BACKEND-FORENSICS-001",
        "date_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),"platform":platform.platform(),
        "source_sha256":{name:sha(HERE/name) for name in ("src/main.rs","run.py")},
        "base_manifest_sha256":sha(manifest_path),"queue_receipt_sha256":sha(queue_path),
        "stock_dependency_lock_sha256":sha(work/"Cargo.lock"),"rustc":rustc,"profile":queue["profile"],
        "processes":{},"binaries":{},"observations":{},
        "scope":"Unpatched published cores; uses the preceding stock build's dependency target directory. Snapshot restore versus an explicitly cloned live CCDSolver isolates omitted cache state in the measured controls."}

    def save():
        (output/"summary.json").write_text(json.dumps(result,indent=2)+"\n")

    def run(command,name,timeout):
        started = time.monotonic()
        stdout,stderr = output/f"{name}.stdout.txt",output/f"{name}.stderr.txt"
        with stdout.open("wb") as out,stderr.open("wb") as err:
            try:
                code = subprocess.run(command,cwd=work,env=env,stdout=out,stderr=err,
                                      timeout=timeout,check=False).returncode
                timed_out = False
            except subprocess.TimeoutExpired:
                code,timed_out = None,True
        result["processes"][name] = {"command":command,"returncode":code,"timed_out":timed_out,
            "timeout_seconds":timeout,"elapsed_seconds":time.monotonic()-started,
            "stdout_sha256":sha(stdout),"stderr_sha256":sha(stderr)}
        save()
        return code == 0

    if not run(["cargo","build","--release","--locked","--workspace",
                "--bin","ccd-cache-035","--bin","ccd-cache-036"],"build",300):
        return 1
    if sha(work/"Cargo.lock") != manifest["fixture_source_sha256"]["Cargo.lock"]:
        raise ValueError("Stock dependency lock changed")
    for version in ("035","036"):
        binary = args.queue_work.resolve()/f"target/release/ccd-cache-{version}"
        result["binaries"][version] = {"sha256":sha(binary),"bytes":binary.stat().st_size}
        path = output/f"{version}.json"
        if run([str(binary),str(path)],f"probe-{version}",30):
            result["observations"][version] = {"report":json.loads(path.read_text()),"sha256":sha(path)}
        save()
    result["all_processes_completed"] = all(p["returncode"]==0 for p in result["processes"].values())
    result["comparison"] = []
    for version,data in result["observations"].items():
        for case in data["report"]["cases"]:
            rows = case["rows"]
            result["comparison"].append({"version":version,"mode":case["mode"],
                "first_restore_observation_difference":next((r["step"] for r in rows if not r["original_matches_restore_observations"]),None),
                "first_restore_serialized_difference":next((r["step"] for r in rows if not r["original_matches_restore_serialized"]),None),
                "live_ccd_clone_observations_always_match":all(r["original_matches_live_ccd_restore_observations"] for r in rows),
                "live_ccd_clone_serialized_always_match":all(r["original_matches_live_ccd_restore_serialized"] for r in rows)})
    save()
    print(json.dumps({"all_processes_completed":result["all_processes_completed"],"comparison":result["comparison"]}))
    return 0 if result["all_processes_completed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
