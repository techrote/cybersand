#!/usr/bin/env python3
"""Run the pending-edit matrix on Linux/Windows; keep generated output outside Git."""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import time
import tomllib

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def run(command: list[str], name: str, out: Path, env: dict, timeout: int) -> dict:
    stdout, stderr = out / f"{name}.stdout.txt", out / f"{name}.stderr.txt"
    started = time.monotonic()
    timed_out = False
    with stdout.open("wb") as o, stderr.open("wb") as e:
        try:
            code = subprocess.run(command, cwd=HERE, env=env, stdout=o, stderr=e,
                                  timeout=timeout, check=False).returncode
        except subprocess.TimeoutExpired:
            timed_out, code = True, None
    return {"command": command, "returncode": code, "timed_out": timed_out,
            "timeout_seconds": timeout, "elapsed_seconds": round(time.monotonic()-started, 6),
            "stdout_sha256": sha(stdout), "stderr_sha256": sha(stderr)}

def compact_case(value: dict) -> dict:
    keys = ["rapier", "case", "capture_boundary", "warmup_steps", "preconditions",
            "snapshot_bytes", "initial_observations_equal", "initial_serialized_bytes_equal",
            "marked_joint_count", "partition_checkpoints", "final_partition_expectations"]
    result = {key: value[key] for key in keys}
    for key in ("raw_restore", "restore_then_mark_existing_joints"):
        result[key] = {k:v for k,v in value[key].items() if k != "first_difference_observations"}
    required = ["four_bodies", "a_point_has_expected_collider_ids",
                "b_point_has_expected_collider_ids", "c_point_has_expected_collider_ids"]
    if value["case"] in {"wake", "sleep_after_move", "force_no_wake", "force_wake",
                         "impulse_no_wake", "impulse_wake"}:
        required.append("a_sleeping_before_edit")
    result["required_preconditions_pass"] = all(value["preconditions"][k] for k in required)
    return result

def compact_dispatcher(value: dict) -> dict:
    rows = value["rows"]
    rebound = [r["rebound"] for r in rows if r["rebound"] is not None]
    return {"rapier": value["rapier"], "snapshot_bytes": value["snapshot_bytes"],
            "warmup_callback_count": value["warmup_callback_count"],
            "initial_observations_equal": value["initial_observations_equal"],
            "first_default_restore_body_difference_step": next((r["step"] for r in rows
                if not r["default_restore_body_observations_equal"]), None),
            "original_callback_counts": [r["original_callbacks"] for r in rows],
            "rebound": {"steps": len(rebound),
                "all_body_observations_equal": all(r["body_observations_equal_to_original"] for r in rebound),
                "all_serialized_bytes_equal": all(r["serialized_world_equal_to_original"] for r in rebound),
                "callback_counts": [r["callback_count"] for r in rebound]} if rebound else None}

def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--summary-file", type=Path, required=True)
    p.add_argument("--versions", choices=["035", "036"], nargs="+", default=["035", "036"])
    p.add_argument("--cases", nargs="*")
    p.add_argument("--build-timeout", type=int, default=1800)
    p.add_argument("--run-timeout", type=int, default=30)
    p.add_argument("--skip-build", action="store_true")
    args = p.parse_args()
    out = args.output.resolve()
    if out == REPO or REPO in out.parents: p.error("--output must be outside the repository")
    out.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    target = Path(env.get("CARGO_TARGET_DIR", str(out.parent/(out.name+"-target")))).resolve()
    if target == REPO or REPO in target.parents: p.error("Cargo target must be outside the repository")
    env["CARGO_TARGET_DIR"] = str(target)
    env.setdefault("CARGO_BUILD_JOBS", "1")
    names = ["Cargo.toml", "Cargo.lock", "versions/v035/Cargo.toml", "versions/v036/Cargo.toml",
             "src/main.rs", "src/dispatcher.rs", "run.py"]
    e = {"schema":1, "mission":"RAPIER-BACKEND-FORENSICS-001",
         "date_utc":dt.datetime.now(dt.timezone.utc).isoformat(), "platform":platform.platform(),
         "rustc":subprocess.check_output(["rustc","-Vv"], env=env, text=True).strip(),
         "source_sha256":{n:sha(HERE/n) for n in names},
         "scope":"Raw-core sequential pending-edit snapshot comparison; no Godot adapter or production persistence guarantee.",
         "profile":{"features":"f32,dim2,std,block-solver,serde-serialize,enhanced-determinism; no parallel",
             "workspace_release":tomllib.loads((HERE/"Cargo.toml").read_text())["profile"]["release"],
             "environment_overrides":{k:env[k] for k in sorted(env) if k in {"RUSTFLAGS","CARGO_BUILD_JOBS"}
                                      or k.startswith("CARGO_PROFILE_RELEASE_")}},
         "processes":{}, "cases":[], "dispatcher":{}, "api":{}}
    lock = tomllib.loads((HERE/"Cargo.lock").read_text())
    e["packages"] = [{k:q[k] for k in ("name","version","checksum") if k in q}
        for q in lock["package"] if q["name"] in {"rapier2d","parry2d","glam","glamx","wide","bincode","serde","serde_json"}]
    def save():
        args.summary_file.parent.mkdir(parents=True, exist_ok=True)
        args.summary_file.write_text(json.dumps(e, indent=2)+"\n")
    if not args.skip_build:
        command = ["cargo","build","--release","--locked"]
        for v in args.versions: command += ["-p",f"forensics-version-{v}"]
        e["processes"]["build"] = run(command,"build",out,env,args.build_timeout)
        save()
        if e["processes"]["build"]["returncode"] != 0: return 1
    suffix = ".exe" if os.name == "nt" else ""
    for v in args.versions:
        binary = target/"release"/f"pending-state-{v}{suffix}"
        name = f"list-{v}"
        e["processes"][name] = run([str(binary),"list"],name,out,env,args.run_timeout)
        if e["processes"][name]["returncode"] != 0:
            save(); continue
        plan = json.loads((out/f"{name}.stdout.txt").read_text())
        cases = args.cases if args.cases is not None else plan["cases"]
        if any(c not in plan["cases"] for c in cases): p.error("unknown case")
        for case in cases:
            for boundary in plan["boundaries"]:
                name = f"{v}-{case}-{boundary}"
                raw = out/f"{name}.json"
                e["processes"][name] = run([str(binary),"case",case,boundary,str(raw)],name,out,env,args.run_timeout)
                if e["processes"][name]["returncode"] == 0:
                    row = compact_case(json.loads(raw.read_text())); row["report_sha256"] = sha(raw)
                    e["cases"].append(row)
                save()
        for mode in ("dispatcher","api"):
            name = f"{v}-{mode}"; raw = out/f"{name}.json"
            e["processes"][name] = run([str(binary),mode,str(raw)],name,out,env,args.run_timeout)
            if e["processes"][name]["returncode"] == 0:
                value = json.loads(raw.read_text())
                e[mode][v] = compact_dispatcher(value) if mode == "dispatcher" else value
                e[mode][v]["report_sha256"] = sha(raw)
            save()
    e["all_processes_completed"] = all(q["returncode"] == 0 for q in e["processes"].values())
    e["all_required_preconditions_pass"] = all(q["required_preconditions_pass"] for q in e["cases"])
    e["interpretation"] = ("Process completion and fixture preconditions are separate from snapshot equivalence. "
        "Non-null first-difference fields preserve negative evidence. Partition expectations are checked on the original world too; "
        "equivalence to existing behavior does not prove that behavior matches the intended joint graph.")
    save()
    print(json.dumps({k:e[k] for k in ("all_processes_completed","all_required_preconditions_pass")}))
    return 0 if e["all_processes_completed"] and e["all_required_preconditions_pass"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
