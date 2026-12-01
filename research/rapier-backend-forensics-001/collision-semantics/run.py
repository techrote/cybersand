#!/usr/bin/env python3
"""Bounded joint-filter controls for collision-only, full-step and query overlay.

Builds a scratch package from the kernel fixture's exact lock. It does not alter
the baseline146 matrix or inject a production Rapier/Godot implementation.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import sys

KERNEL = Path(__file__).resolve().parent.parent / "kernel-parallelism"
sys.path.insert(0, str(KERNEL))
from run_matrix import process


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def assess(data: dict, mode: str, kind: str, enabled: bool, parallel: bool, threads: int) -> list[str]:
    errors: list[str] = []

    def require(condition: bool, message: str) -> None:
        if not condition:
            errors.append(message)

    if not isinstance(data, dict):
        return ["output is not a JSON object"]
    require(data.get("schema") == "rapier-backend-collision-refresh-v1", "wrong schema")
    require(data.get("rapier") == "0.36.1", "wrong core version")
    require(data.get("mode") == mode and data.get("joint_kind") == kind, "wrong fixture inputs")
    require(data.get("joint_contacts_enabled") is enabled, "wrong joint contact policy")
    require(data.get("parallel_feature") is parallel and data.get("threads") == threads, "wrong build/pool profile")
    require(data.get("locked_joint_axes") == 0, "fixture introduced joint constraints")
    require(data.get("initial_snapshot_equal_to_control") is True, "initial control differs")
    require(data.get("authoritative_steps_after_edit") == (2 if mode == "full-step" else 1), "wrong step count")
    states = data.get("states")
    if not isinstance(states, list) or len(states) != 3:
        return errors + ["missing or wrong number of state boundaries"]
    stages = ["initial", "after-refresh", "after-authoritative-step"]
    expected_active = [enabled, enabled or mode == "collision-only", enabled]
    expected_events = [["Started"] if enabled else [],
                       ["Started"] if not enabled and mode == "collision-only" else [],
                       ["Stopped"] if not enabled and mode == "collision-only" else []]
    for index, state in enumerate(states):
        if not isinstance(state, dict):
            return errors + ["state observation is not an object"]
        stage = stages[index]
        require(state.get("stage") == stage, "wrong state observation order")
        require(state.get("bvh_leaves") == 2 and state.get("live_position_hits") == 2, stage + ": query visibility failed")
        require(state.get("active_contact") is expected_active[index], stage + ": unexpected active-contact state")
        count = state.get("solver_contacts")
        require(type(count) is int and (count > 0 if expected_active[index] else count == 0),
                stage + ": unexpected solver-contact count")
        events = state.get("collision_events")
        if not isinstance(events, list) or any(not isinstance(event, dict) for event in events):
            return errors + [stage + ": invalid event observations"]
        require([event.get("kind") for event in events] == expected_events[index], stage + ": unexpected Started/Stopped sequence")
        require(all(event.get("expected_pair") is True for event in events), stage + ": event has wrong collider pair")
        bits = state.get("body_bits")
        require(isinstance(bits, list) and len(bits) == 2
                and all(isinstance(row, list) and len(row) == 5 for row in bits), stage + ": missing body-state observations")
    if mode == "query-overlay":
        require(data.get("narrowphase_unchanged_by_refresh") is True, "query overlay changed the narrowphase")
    if mode in {"query-overlay", "full-step"}:
        require(data.get("next_step_snapshot_equal_to_no_refresh_control") is True, "next-step snapshot differs from matched control")
        require(data.get("next_step_body_bits_equal_to_no_refresh_control") is True, "next-step body bits differ from matched control")
    return errors


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work-dir", type=Path, required=True)
    parser.add_argument("--target-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cargo", default="cargo")
    parser.add_argument("--build-timeout", type=int, default=600)
    parser.add_argument("--case-timeout", type=int, default=20)
    args = parser.parse_args()
    here = Path(__file__).resolve().parent
    work = args.work_dir.resolve()
    if work == here or here in work.parents:
        parser.error("work-dir must be outside the committed experiment directory")
    if args.build_timeout <= 0 or args.case_timeout <= 0:
        parser.error("deadlines must be positive")
    if args.output.exists():
        parser.error("preserve the previous receipt and choose a new output path")
    raw = work / "raw"
    raw.mkdir(parents=True, exist_ok=True)
    scratch = work / "fixture"
    scratch.mkdir(exist_ok=True)
    shutil.copytree(KERNEL / "src", scratch / "src", dirs_exist_ok=True)
    shutil.copy2(here / "src/main.rs", scratch / "src/collision_semantics.rs")
    (scratch / "Cargo.lock").write_text((KERNEL / "Cargo.lock").read_text(encoding="utf-8"),
                                        encoding="utf-8", newline="\n")
    manifest = scratch / "Cargo.toml"
    manifest.write_text((KERNEL / "Cargo.toml").read_text() +
        '\n[[bin]]\nname = "collision-semantics"\npath = "src/collision_semantics.rs"\n',
        encoding="utf-8", newline="\n")
    payload = {"schema":"rapier-backend-collision-refresh-matrix-v1", "status":"PREPARING",
        "host":{"system":platform.system(),"machine":platform.machine(),"python":platform.python_version()},
        "build_environment":{key:os.environ.get(key) for key in ["CARGO_BUILD_JOBS", "RUSTFLAGS",
            "CARGO_PROFILE_RELEASE_OPT_LEVEL", "CARGO_PROFILE_RELEASE_CODEGEN_UNITS"]},
        "source_hashes":{name:sha(here / name) for name in
            ["src/main.rs", "run.py", "../kernel-parallelism/Cargo.toml", "../kernel-parallelism/Cargo.lock", "../kernel-parallelism/run_matrix.py", "../kernel-parallelism/case_oracles.py"]},
        "builds":[], "cases":[], "limits":[
            "Raw native core fixture; no Godot or browser FFI execution.",
            "Two dynamic bodies and a zero-constraint joint isolate contact-filter policy.",
            "Configured pool size is not a measurement of constraint-solver participation.",
            "The collision-only policy mismatch is an expected negative control, not a physics pass."]}

    def save() -> None:
        payload["observed_utc"] = dt.datetime.now(dt.timezone.utc).isoformat()
        cases = payload["cases"]
        payload["summary"] = {"cases":len(cases), "oracle_matches":sum(c["oracle_pass"] for c in cases),
            "timeouts":sum(c["timed_out"] for c in cases),
            "expected_policy_mismatch_controls":sum(c["expected_policy_mismatch"] for c in cases)}
        args.output.parent.mkdir(parents=True, exist_ok=True)
        pending = args.output.with_suffix(".pending.json")
        pending.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8", newline="\n")
        pending.replace(args.output)

    def checked(command: list[str], name: str) -> dict:
        item = process(command, raw, name, args.build_timeout)
        if item["exit_code"] != 0:
            payload["status"] = "PREPARATION_FAILED"
            payload["preparation_failure"] = {key:value for key,value in item.items() if key not in {"stdout","stderr"}}
            payload["preparation_failure"]["stderr_excerpt"] = item["stderr"][-4000:]
            save()
            raise RuntimeError(name + " failed; partial receipt and raw outputs preserved")
        return item

    save()
    payload["host"]["cargo"] = checked([args.cargo,"--version"],"cargo-version")["stdout"].strip()
    payload["host"]["rustc"] = checked(["rustc","-vV"],"rustc-version")["stdout"].strip()
    metadata = checked([args.cargo,"metadata","--all-features","--locked","--format-version","1",
                        "--manifest-path",str(manifest)],"metadata")
    packages = json.loads(metadata["stdout"])["packages"]
    payload["dependency_versions"] = [{"name":p["name"],"version":p["version"],"source":p["source"]} for p in packages]
    rapier = next(p for p in packages if p["name"] == "rapier2d")
    upstream_file = Path(rapier["manifest_path"]).parent / "src/pipeline/physics_pipeline/substep.rs"
    payload["upstream_file_sha256"] = sha(upstream_file)
    assert rapier["version"] == "0.36.1"
    assert payload["upstream_file_sha256"] == "c8afc37889439dcb59ffaaae0f0cd040c652b76b32af1452ef5e156b805e7447"
    assert (scratch / "Cargo.lock").read_text(encoding="utf-8") == (KERNEL / "Cargo.lock").read_text(encoding="utf-8"), "scratch graph changed"
    payload["baseline_lock_sha256"] = sha(KERNEL / "Cargo.lock")
    payload["compiled_lock_sha256"] = sha(scratch / "Cargo.lock")
    payload["lock_line_ending_note"] = "Scratch lock is normalized to LF; logical content is verified against the frozen sibling lock."
    for parallel, threads in [(False,1),(True,2)]:
        feature = "parallel" if parallel else "sequential"
        command = [args.cargo,"build","--release","--locked","--manifest-path",str(manifest),
                   "--target-dir",str(args.target_dir.resolve()),"--bin","collision-semantics"]
        if parallel:
            command += ["--features","parallel"]
        build = checked(command,feature + "-build")
        payload["builds"].append({key:value for key,value in build.items() if key not in {"stdout","stderr"}})
        payload["status"] = "IN_PROGRESS"
        save()
        binary = args.target_dir.resolve() / ("release/collision-semantics.exe" if platform.system()=="Windows"
                                              else "release/collision-semantics")
        binary_sha256 = sha(binary)
        for kind in ["impulse","multibody"]:
            for enabled in [False,True]:
                for mode in ["collision-only","full-step","query-overlay"]:
                    name = f"{feature}-t{threads}-{kind}-contacts{str(enabled).lower()}-{mode}"
                    item = process([str(binary),mode,kind,str(enabled).lower(),str(threads)],raw,name,args.case_timeout)
                    out, err = item.pop("stdout"), item.pop("stderr")
                    item.update(name=name,binary_sha256=binary_sha256,observed=None,oracle_pass=False,
                                expected_policy_mismatch=not enabled and mode=="collision-only")
                    if out.strip():
                        try:
                            data = json.loads(out)
                            item["observed"] = data
                            item["oracle_errors"] = assess(data,mode,kind,enabled,parallel,threads)
                            item["oracle_pass"] = item["exit_code"]==0 and not item["timed_out"] and not item["oracle_errors"]
                        except (ValueError,KeyError,TypeError,IndexError) as exc:
                            item["parse_error"] = str(exc)
                    if err:
                        item["stderr_excerpt"] = err[-4000:]
                    payload["cases"].append(item)
                    save()
                    print(name,"ORACLE_MATCH" if item["oracle_pass"] else "UNEXPECTED",flush=True)
    payload["status"] = "COMPLETE"
    save()
    print(json.dumps(payload["summary"],sort_keys=True),flush=True)
    if payload["summary"]["oracle_matches"] != 24:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
