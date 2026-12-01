#!/usr/bin/env python3
"""Build and run the two version fixtures; keep generated files outside the repo.

Example:
  python3 run.py --output /tmp/rapier-version-evidence \
      --summary-file evidence.json

Cargo and a Rust >= 1.86 toolchain must already be on PATH. The checked lockfile,
not Cargo's currently newest resolution, identifies the tested dependency graph.
"""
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


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(command: list[str], name: str, output: Path, timeout: int, env: dict) -> dict:
    started = time.monotonic()
    stdout_path = output / f"{name}.stdout.txt"
    stderr_path = output / f"{name}.stderr.txt"
    timed_out = False
    with stdout_path.open("wb") as out, stderr_path.open("wb") as err:
        try:
            completed = subprocess.run(command, cwd=HERE, env=env, stdout=out,
                                       stderr=err, timeout=timeout, check=False)
            returncode = completed.returncode
        except subprocess.TimeoutExpired:
            timed_out, returncode = True, None
    return {"command": command, "timeout_seconds": timeout, "timed_out": timed_out,
            "returncode": returncode, "elapsed_seconds": round(time.monotonic() - started, 6),
            "stdout_sha256": sha256(stdout_path), "stderr_sha256": sha256(stderr_path)}


def summarize_self(value: dict) -> dict:
    result = {key: value[key] for key in ("rapier", "parry", "profile", "warmup_steps",
              "snapshot_bytes", "serialized_top_level_keys", "raw_api_sentinel",
              "json_value_error", "json_text_roundtrip_full_snapshot_equal",
              "semantic_initial_observations_equal", "semantic_handle_values_differ",
              "zero_dt_snapshot_boundary", "dispatcher_rebind", "ccd_controls")}
    for name in ("full_snapshot_continuation", "semantic_continuation", "reconstructed_repeat"):
        result[name] = {key: item for key, item in value[name].items() if not key.startswith("final_")}
    result["sleep_and_force_controls"] = []
    for row in value["sleep_and_force_controls"]:
        result["sleep_and_force_controls"].append({"action": row["action"],
            "before_step": row["before_step"][0], "after_step": row["after_step"][0]})
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--summary-file", type=Path, required=True)
    parser.add_argument("--build-timeout", type=int, default=900)
    parser.add_argument("--run-timeout", type=int, default=60)
    parser.add_argument("--skip-build", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    repo = HERE.parents[2]
    if output == repo or repo in output.parents:
        parser.error("--output must be outside the repository (generated artifacts and logs).")
    output.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    target = Path(env.get("CARGO_TARGET_DIR", str(output / "target"))).resolve()
    if target == repo or repo in target.parents:
        parser.error("CARGO_TARGET_DIR must be outside the repository.")
    env["CARGO_TARGET_DIR"] = str(target)
    env.setdefault("CARGO_BUILD_JOBS", "1")
    result = {"schema": 1, "mission": "RAPIER-BACKEND-FORENSICS-001",
              "date_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
              "platform": platform.platform(),
              "rustc": subprocess.check_output(["rustc", "-Vv"], env=env, text=True).strip(),
              "source_sha256": {str(p.relative_to(HERE)): sha256(p) for p in
                    [HERE / "Cargo.toml", HERE / "Cargo.lock", HERE / "src/main.rs",
                     HERE / "versions/v035/Cargo.toml", HERE / "versions/v036/Cargo.toml", Path(__file__)]},
              "processes": {}, "self": {}, "cross": {},
              "scope": "Raw-core sequential fixture evidence on the recorded platform. No Godot adapter, Web, physical or production acceptance."}
    lock = tomllib.loads((HERE / "Cargo.lock").read_text())
    result["packages"] = [{key: p[key] for key in ("name", "version", "checksum") if key in p}
                          for p in lock["package"] if p["name"] in
                          {"rapier2d", "parry2d", "glam", "glamx", "wide", "simba", "nalgebra", "bincode", "serde", "serde_json"}]
    if not args.skip_build:
        result["processes"]["build"] = run(["cargo", "build", "--release", "--locked", "--workspace"],
                                          "build", output, args.build_timeout, env)
        if result["processes"]["build"]["returncode"] != 0:
            args.summary_file.write_text(json.dumps(result, indent=2) + "\n")
            return 1
    for version in ("035", "036"):
        name = f"self-{version}"
        suffix = ".exe" if os.name == "nt" else ""
        command = [str(target / "release" / f"forensics-version-{version}{suffix}"), "self", str(output / name)]
        result["processes"][name] = run(command, name, output, args.run_timeout, env)
        if result["processes"][name]["returncode"] == 0:
            result["self"][version] = summarize_self(json.loads((output / name / "self.json").read_text()))
    for source, destination in (("035", "036"), ("036", "035")):
        if source not in result["self"]:
            continue
        name = f"cross-{source}-to-{destination}"
        suffix = ".exe" if os.name == "nt" else ""
        command = [str(target / "release" / f"forensics-version-{destination}{suffix}"), "cross",
                   str(output / f"self-{source}"), str(output / name)]
        result["processes"][name] = run(command, name, output, args.run_timeout, env)
        if result["processes"][name]["returncode"] == 0:
            value = json.loads((output / name / "cross.json").read_text())
            value.pop("imported_initial", None)
            value["repeat"] = {key:item for key,item in value["repeat"].items() if not key.startswith("final_")}
            result["cross"][name] = value
    result["all_processes_completed"] = all(p["returncode"] == 0 for p in result["processes"].values())
    result["interpretation"] = ("Process completion is not a claim that every equivalence passed. "
        "Null first-difference fields mean no difference in the bounded trace; non-null fields preserve negative evidence.")
    args.summary_file.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({"all_processes_completed":result["all_processes_completed"],
                      "summary_file":str(args.summary_file),"self_versions":list(result["self"])}))
    return 0 if result["all_processes_completed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
