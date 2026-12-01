#!/usr/bin/env python3
"""Source-bound Rapier/Parry experiments. Keep work-dir/raw process logs outside Git.

The released zero-dt miss is an expected negative control, never a query pass.
The one-line candidate is an isolated core experiment, not a production patch.
"""
from __future__ import annotations

import argparse
import datetime as dt
import difflib
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import time


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def process(command: list[str], raw: Path, name: str, timeout: int = 20) -> dict:
    start = time.monotonic()
    try:
        done = subprocess.run(command, capture_output=True, timeout=timeout, check=False)
        stdout, stderr, code, timed_out = done.stdout, done.stderr, done.returncode, False
    except subprocess.TimeoutExpired as exc:
        stdout, stderr, code, timed_out = exc.stdout or b"", exc.stderr or b"", None, True
    (raw / (name + ".stdout")).write_bytes(stdout)
    (raw / (name + ".stderr")).write_bytes(stderr)
    return {"command": command, "exit_code": code, "timed_out": timed_out,
            "timeout_seconds": timeout, "elapsed_seconds": round(time.monotonic() - start, 6),
            "stdout_sha256": sha(stdout), "stderr_sha256": sha(stderr),
            "stdout": stdout.decode("utf-8", errors="replace"),
            "stderr": stderr.decode("utf-8", errors="replace")}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work-dir", type=Path, required=True)
    parser.add_argument("--target-dir", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cargo", default="cargo")
    args = parser.parse_args()
    here = Path(__file__).resolve().parent
    work = args.work_dir.resolve()
    if work == here or here in work.parents:
        parser.error("work-dir must be outside the committed experiment directory")
    work.mkdir(parents=True, exist_ok=True)
    raw = work / "raw"
    raw.mkdir(exist_ok=True)
    target = args.target_dir.resolve() if args.target_dir else work / "target"
    manifest = here / "Cargo.toml"
    builds: list[dict] = []
    cases: list[dict] = []

    def checked(command: list[str], name: str, timeout: int = 300) -> dict:
        item = process(command, raw, name, timeout)
        if item["exit_code"] != 0:
            failure = {k:v for k,v in item.items() if k not in {"stdout", "stderr"}}
            failure["stderr_excerpt"] = item["stderr"][-1200:]
            failure["name"] = name
            failure["observed_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
            failure["build_environment"] = {key:os.environ.get(key) for key in
                ["CARGO_BUILD_JOBS","RUSTFLAGS","CARGO_PROFILE_RELEASE_OPT_LEVEL",
                 "CARGO_PROFILE_RELEASE_CODEGEN_UNITS"]}
            previous = json.loads(args.output.read_text()) if args.output.exists() else {
                "schema":"rapier-backend-kernel-matrix-v1", "cases":[],"builds":[]}
            previous["status"] = "PREPARATION_FAILED"
            previous.setdefault("preparation_failures", []).append(failure)
            args.output.parent.mkdir(parents=True,exist_ok=True)
            args.output.write_text(json.dumps(previous,indent=2)+"\n")
            raise RuntimeError(json.dumps(item, indent=2))
        return item

    compiler = checked([args.cargo, "--version"], "cargo-version")
    rustc = checked(["rustc", "-vV"], "rustc-version")
    metadata = checked([args.cargo, "metadata", "--all-features", "--locked", "--format-version", "1",
                        "--manifest-path", str(manifest)], "metadata")
    packages = json.loads(metadata["stdout"])["packages"]
    rapier = next(p for p in packages if p["name"] == "rapier2d")
    source = Path(rapier["manifest_path"]).parent
    assert rapier["version"] == "0.36.1"
    relative = Path("src/pipeline/physics_pipeline/substep.rs")
    original = (source / relative).read_text()
    assert sha(original.encode()) == "c8afc37889439dcb59ffaaae0f0cd040c652b76b32af1452ef5e156b805e7447"
    before = "        if integration_parameters.dt <= 0.0 {\n"
    after = before + "            self.join_deferred_bvh_optimize(broad_phase);\n"
    assert original.count(before) == 1
    patched = original.replace(before, after)
    patch = "".join(difflib.unified_diff(original.splitlines(keepends=True), patched.splitlines(keepends=True),
                                      fromfile="a/" + str(relative), tofile="b/" + str(relative)))
    assert patch == (here / "patches/rapier-0.36.1-zero-dt-join.patch").read_text()
    candidate_source = work / "rapier2d-0.36.1-zero-dt-join"
    shutil.copytree(source, candidate_source, dirs_exist_ok=True)
    (candidate_source / relative).write_text(patched)
    candidate = work / "candidate-fixture"
    candidate.mkdir(exist_ok=True)
    shutil.copytree(here / "src", candidate / "src", dirs_exist_ok=True)
    shutil.copy2(here / "Cargo.lock", candidate / "Cargo.lock")
    (candidate / "Cargo.toml").write_text(manifest.read_text() +
        "\n[patch.crates-io]\nrapier2d = { path = " + json.dumps(str(candidate_source)) + " }\n")
    checked([args.cargo, "metadata", "--offline", "--format-version", "1", "--manifest-path",
             str(candidate / "Cargo.toml")], "candidate-metadata")

    def checkpoint() -> None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        pending = args.output.with_suffix(".pending.json")
        pending.write_text(json.dumps({
            "schema":"rapier-backend-kernel-matrix-v1", "status":"IN_PROGRESS",
            "observed_utc":dt.datetime.now(dt.timezone.utc).isoformat(),
            "host":{"system":platform.system(),"machine":platform.machine(),
                    "cargo":compiler["stdout"].strip(),"rustc":rustc["stdout"].strip()},
            "baseline_lock_sha256":sha((here / "Cargo.lock").read_bytes()),
            "patch_sha256":sha(patch.encode()),"builds":builds,"cases":cases,
            "summary":{"cases_observed":len(cases),"oracle_matches":sum(c["oracle_pass"] for c in cases),
                       "timeouts":sum(c["timed_out"] for c in cases)}},indent=2)+"\n")
        pending.replace(args.output)

    checkpoint()

    def execute(binary: Path, name: str, arguments: list[str], oracle: str) -> None:
        item = process([str(binary), *arguments], raw, name)
        stdout, stderr = item.pop("stdout"), item.pop("stderr")
        item.update(name=name, oracle=oracle, binary_sha256=sha(binary.read_bytes()),
                    observed=None, oracle_pass=False)
        if item["exit_code"] == 0 and not item["timed_out"]:
            try:
                data = json.loads(stdout)
                item["observed"] = data
                if oracle == "released-zero-dt-miss":
                    item["oracle_pass"] = (data["rows"][0]["bvh_leaves"] == 0
                        and data["rows"][0]["live_position_hits"] == 0
                        and not data["rows"][0]["query_contract_pass"]
                        and all(row["query_contract_pass"] for row in data["rows"][1:]))
                elif oracle == "all-queries-visible":
                    item["oracle_pass"] = all(row["query_contract_pass"] for row in data["rows"])
                    if data["mode"] == "query-overlay":
                        item["oracle_pass"] &= data["overlay_next_step_snapshot_equal_to_no_query_control"]
                elif oracle == "exact-bvh-and-pair-order":
                    item["oracle_pass"] = all(row["serialized_bvh_equal"] and row["pair_sequence_equal"]
                        and row["changed_pair_sequence_equal"] for row in data["rows"])
                elif oracle == "serial-kernel-does-not-help-unrelated":
                    item["oracle_pass"] = (not data["unrelated_job_executed_before_serial_kernel_return"]
                                           and data["sentinel_completed_after_release"])
            except (ValueError, KeyError, TypeError) as exc:
                item["parse_error"] = str(exc)
        if stderr:
            item["stderr_excerpt"] = stderr[-4000:]
        cases.append(item)
        checkpoint()
        print(name, "ORACLE_MATCH" if item["oracle_pass"] else "UNEXPECTED", flush=True)

    for variant, current in [("released", manifest), ("zero-dt-join", candidate / "Cargo.toml")]:
        for feature in ["sequential", "parallel"]:
            command = [args.cargo, "build", "--release", "--locked", "--manifest-path", str(current),
                       "--target-dir", str(target)]
            if feature == "parallel":
                command += ["--features", "parallel"]
            build = checked(command, variant + "-" + feature + "-build")
            builds.append({k: v for k, v in build.items() if k not in {"stdout", "stderr"}})
            profiles = [1] if feature == "sequential" else [1, 2, 4]
            suffix = ".exe" if platform.system() == "Windows" else ""
            query_bin = target / ("release/query-boundaries" + suffix)
            bvh_bin = target / ("release/bvh-kernels" + suffix)
            for threads in profiles:
                modes = ["zero-dt", "collision-only", "positive-dt", "query-overlay"] \
                    if variant == "released" else ["zero-dt"]
                for count in [2, 640]:
                    for kind in ["fixed", "kinematic", "dynamic"]:
                        for mode in modes:
                            name = f"{variant}-{feature}-t{threads}-{mode}-n{count}-{kind}"
                            oracle = "released-zero-dt-miss" if variant == "released" and mode == "zero-dt" \
                                else "all-queries-visible"
                            execute(query_bin, name, [mode, str(count), str(count // 2), kind, "3", str(threads)], oracle)
                if variant == "released":
                    for count in [1, 512, 513, 2048, 2049, 8192]:
                        execute(bvh_bin, f"{variant}-{feature}-t{threads}-bvh-n{count}",
                                ["compare", str(count), str(threads)], "exact-bvh-and-pair-order")
            if variant == "released" and feature == "parallel":
                for count in [2048, 8192]:
                    execute(bvh_bin, f"serial-queue-witness-n{count}", ["queued-job", str(count), "2"],
                            "serial-kernel-does-not-help-unrelated")

    payload = {
        "schema": "rapier-backend-kernel-matrix-v1", "status":"COMPLETE",
        "observed_utc": dt.datetime.now(dt.timezone.utc).isoformat(),
        "host": {"system": platform.system(), "machine": platform.machine(), "python":platform.python_version(),
                 "cargo":compiler["stdout"].strip(), "rustc":rustc["stdout"].strip()},
        "build_environment":{key:os.environ.get(key) for key in ["CARGO_BUILD_JOBS", "RUSTFLAGS",
            "CARGO_PROFILE_RELEASE_OPT_LEVEL", "CARGO_PROFILE_RELEASE_CODEGEN_UNITS"]},
        "dependency_versions": {p["name"]:p["version"] for p in packages if p["name"] in
            ["rapier2d", "parry2d", "rayon", "rayon-core", "glam", "wide", "bincode", "serde"]},
        "source_hashes": {str(p.relative_to(here)):sha(p.read_bytes()) for p in sorted(here.rglob("*"))
            if p.is_file() and p.suffix in {".rs", ".toml", ".lock", ".py", ".patch"}},
        "published_rapier_vcs":json.loads((source / ".cargo_vcs_info.json").read_text()),
        "baseline_lock_sha256":sha((here / "Cargo.lock").read_bytes()),
        "candidate_lock_sha256":sha((candidate / "Cargo.lock").read_bytes()),
        "patch_sha256":sha(patch.encode()), "builds":builds, "cases":cases,
        "summary":{"cases":len(cases), "oracle_matches":sum(c["oracle_pass"] for c in cases),
                   "timeouts":sum(c["timed_out"] for c in cases),
                   "retained_expected_negative_controls":sum(c["oracle"] == "released-zero-dt-miss" for c in cases)},
        "limits":["Native host software execution only; no Godot or browser execution.",
                  "No benchmark or reliability probability follows from these finite fixtures.",
                  "The one-line candidate is an isolated core experiment, not a production repair.",
                  "Collision-only refresh is not qualified as an interchangeable dynamics operation.",
                  "The query overlay is a public-core-API analogue of the addon, not execution of its FFI."]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, indent=2) + "\n")
    print(json.dumps(payload["summary"], sort_keys=True), flush=True)
    if payload["summary"]["oracle_matches"] != len(cases):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
