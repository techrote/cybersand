#!/usr/bin/env python3
"""Compare the actual cumulative Workbench with the exact Claude #922 source.

The external witness runs unchanged in both projects. All simulator readback and
trajectory fields retain exact equality; a diagnostic mismatch is a failed
comparison, not permission to weaken an admission gate.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pubpres_playability_build"))
from process_owner import bounded_process

REFERENCE_SHA = "27d41d8b8512bab6220be3e6ae707499a44ba84c"
REFERENCE_TREE = "9bbcecd916194401354f71018fdb64ea80dc0d9f"
FIXTURE = "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"
FIXTURE_SHA256 = "10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276"
PROBE = "tools/water_dynamics/claude_fidelity_probe.gd"
DESTINATION = "godot/tests/claude_fidelity_probe.gd"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def fixture_checkout_kind(checked_out: bytes, canonical: bytes) -> str:
    if checked_out == canonical:
        return "exact"
    if checked_out.replace(b"\r\n", b"\n") == canonical:
        return "git-checkout-crlf-only"
    raise ValueError("checked-out owner canvas differs beyond CRLF conversion")


def identity(root: Path) -> dict:
    runtimes = {}
    for filename in ("cybersand_native.windows.x86_64.dll", "libcybersand_native.linux.x86_64.so"):
        path = root / "godot/addons/cybersand_native/bin" / filename
        if path.is_file():
            data = path.read_bytes()
            runtimes[filename] = {"sha256": digest(data), "bytes": len(data),
                                  "materialized": not data.startswith(b"version https://git-lfs.github.com/spec/")}
    source_delta = git(root, "diff", "--name-only", "HEAD", "--", "native/src", "native/include",
                       "godot/scripts", "godot/native_extension", "godot/project.godot",
                       "godot/*.gd", "godot/*.tscn").decode().splitlines()
    return {"commit": git(root, "rev-parse", "HEAD").decode().strip(),
            "tree": git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
            "runtime_files": runtimes, "source_delta": source_delta,
            "runtime_identity_scope": "Files on disk; loaded-module/source coverage is a separate delivery gate."}


def same_recorded_inputs(before: dict, after: dict) -> bool:
    return not before["source_delta"] and not after["source_delta"] and all(
        before[key] == after[key] for key in ("commit", "tree", "runtime_files"))


def one_marker(log: str, marker: str) -> object:
    rows = [json.loads(line[len(marker):]) for line in log.splitlines() if line.startswith(marker)]
    if len(rows) != 1:
        raise ValueError(f"marker {marker!r}: expected one row, observed {len(rows)}")
    return rows[0]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("reference", type=Path)
    parser.add_argument("godot", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--timeout", type=int, default=900)
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("timeout must be positive")
    candidate, reference, engine, out = (path.resolve() for path in
                                         (args.candidate, args.reference, args.godot, args.output))
    out.mkdir(parents=True, exist_ok=False)
    roots = {"reference": reference, "candidate": candidate}
    report = {"schema": "cumulative-010a-water-fidelity-v1", "pass": False,
              "fixture_sha256": FIXTURE_SHA256, "sources": {}, "runs": {}, "modes": {}, "errors": []}
    installed = []
    probe_bytes = b""

    def run(label: str, lane: str, mode: str, flags: list[str], script: str | None) -> dict:
        work = out / label
        work.mkdir()
        environment = os.environ.copy()
        for name in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
            path = work / name
            path.mkdir()
            environment[name] = str(path)
        environment["CLAUDE_PARITY_MODE"] = mode
        environment["CLAUDE_PARITY_FIXTURE"] = str(out / "original-owner-canvas.txt")
        environment["CLAUDE_PARITY_SETUP_EXPORT"] = str(work / "setup-claude-water-silly-adv2.json")
        command = [str(engine), "--headless", "--path", str(roots[lane] / "godot")]
        command += ["--script", script, "--", *flags] if script else ["--editor", "--quit"]
        result = {"label": label, "lane": lane, "mode": mode, "command": command, "pass": False}
        started = time.monotonic()
        try:
            with (work / "stdout.log").open("w", encoding="utf-8") as stream:
                code, timed_out = bounded_process(command, stdout=stream, env=environment, timeout=args.timeout)
            result.update(returncode=code, timed_out=timed_out, owned_process_tree=True)
            log = (work / "stdout.log").read_text(encoding="utf-8", errors="replace")
            result["stdout_sha256"] = digest((work / "stdout.log").read_bytes())
            if code or timed_out or "ERROR:" in log or "Parse Error:" in log:
                raise RuntimeError(f"process or Godot error, exit {code}, timeout {timed_out}; retain stdout.log")
            if script == "res://tests/claude_fidelity_probe.gd":
                final = one_marker(log, "CLAUDE_FIDELITY_RESULT ")
                if final["failures"] or final["mode"] != mode:
                    raise RuntimeError(str(final))
                if mode == "pf-default":
                    result["config"] = one_marker(log, "CLAUDE_FIDELITY_PF_DEFAULT ")
                else:
                    result.update(launch=one_marker(log, "CLAUDE_FIDELITY_LAUNCH "),
                                  config=one_marker(log, "CLAUDE_FIDELITY_CANVAS_CONFIG "),
                                  trajectory=one_marker(log, "CLAUDE_FIDELITY_TRAJECTORY "))
                    if [row["tick"] for row in result["trajectory"]] != [0, 60, 120, 300]:
                        raise RuntimeError("incomplete trajectory")
            elif script and "WAVE_FAST_LIP: 0 failures" not in log:
                raise RuntimeError("original Apply witness lacks its success terminal")
            result["pass"] = True
        except BaseException as error:
            result["error"] = str(error)
            report["errors"].append(f"{label}: {error}")
            if not isinstance(error, Exception):
                report["pass"] = False
                write_json(work / "result.json", result)
                report["runs"][label] = result
                raise
        result["elapsed_seconds"] = time.monotonic() - started
        write_json(work / "result.json", result)
        report["runs"][label] = result
        print(label, "PASS" if result["pass"] else "FAIL", flush=True)
        return result

    try:
        report["godot_file_sha256"] = digest(engine.read_bytes())
        probe_bytes = (candidate / PROBE).read_bytes()
        report["probe_sha256"] = digest(probe_bytes)
        canonical = None
        for lane, checkout in roots.items():
            source = identity(checkout)
            report["sources"][lane] = source
            if source["source_delta"]:
                raise RuntimeError(f"{lane}: uncommitted application/native source changes: {source['source_delta']}")
            if lane == "reference" and (source["commit"] != REFERENCE_SHA or source["tree"] != REFERENCE_TREE):
                raise RuntimeError("reference must be the original #922 commit and tree")
            blob = git(checkout, "show", f"{source['commit']}:{FIXTURE}")
            if digest(blob) != FIXTURE_SHA256:
                raise RuntimeError(f"{lane}: original Git owner-canvas bytes differ")
            checked_out = (checkout / FIXTURE).read_bytes()
            source["fixture_checkout_sha256"] = digest(checked_out)
            source["fixture_checkout_kind"] = fixture_checkout_kind(checked_out, blob)
            canonical = blob
            destination = checkout / DESTINATION
            if destination.exists():
                raise RuntimeError(f"external witness already exists: {destination}")
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(probe_bytes)
            installed.append(destination)
            if digest(destination.read_bytes()) != report["probe_sha256"]:
                raise RuntimeError("external witness byte identity mismatch")
        (out / "original-owner-canvas.txt").write_bytes(canonical)
        write_json(out / "input-identities.json", {key: report[key] for key in
                   ("sources", "fixture_sha256", "probe_sha256", "godot_file_sha256")})
        imported = {lane: run(lane + "-import", lane, "", [], None)["pass"] for lane in roots}
        if all(imported.values()):
            run("reference-original-apply", "reference", "", [],
                "res://tests/test_wave_fast_lip_workbench_apply.gd")
            records = {}
            for mode, order in (("launch", ("reference", "candidate")),
                                ("pf-return", ("candidate", "reference"))):
                for lane in order:
                    flags = ["--workbench"] + (["--claude-fast-lip"] if lane == "candidate" else [])
                    records[lane, mode] = run(lane + "-" + mode, lane, mode, flags,
                                              "res://tests/claude_fidelity_probe.gd")
                a, b = records["reference", mode], records["candidate", mode]
                equality = {key: a.get(key) == b.get(key) and key in a and key in b
                            for key in ("launch", "config", "trajectory")}
                report["modes"][mode] = {"equality": equality}
            report["pf_default"] = run("candidate-pf-default", "candidate", "pf-default", ["--workbench"],
                                        "res://tests/claude_fidelity_probe.gd")
            report["pass"] = not report["errors"] and all(
                all(mode["equality"].values()) for mode in report["modes"].values())
    except Exception as error:
        report["errors"].append(str(error))
    finally:
        for destination in installed:
            if destination.exists() and destination.read_bytes() == probe_bytes:
                destination.unlink()
            else:
                report["errors"].append(f"external witness changed before cleanup: {destination}")
                report["pass"] = False
        report["sources_after"] = {}
        for lane, before in report["sources"].items():
            try:
                after = identity(roots[lane])
                after["fixture_checkout_sha256"] = digest((roots[lane] / FIXTURE).read_bytes())
                report["sources_after"][lane] = after
                if not same_recorded_inputs(before, after):
                    raise RuntimeError("source/runtime input changed during original comparison")
                if "fixture_checkout_sha256" in before and before["fixture_checkout_sha256"] != after["fixture_checkout_sha256"]:
                    raise RuntimeError("original owner fixture checkout changed during comparison")
            except Exception as error:
                report["errors"].append(f"{lane}: final input custody: {error}")
                report["pass"] = False
        if "godot_file_sha256" in report:
            try:
                report["godot_file_sha256_after"] = digest(engine.read_bytes())
                if report["godot_file_sha256_after"] != report["godot_file_sha256"]:
                    raise RuntimeError("engine input changed during original comparison")
            except Exception as error:
                report["errors"].append(f"final engine custody: {error}")
                report["pass"] = False
        fixture = out / "original-owner-canvas.txt"
        if fixture.exists():
            report["fixture_sha256_after"] = digest(fixture.read_bytes())
            if report["fixture_sha256_after"] != FIXTURE_SHA256:
                report["errors"].append("materialized original owner input changed during comparison")
                report["pass"] = False
        write_json(out / "parity.json", report)
    print("CUMULATIVE_WATER_FIDELITY", json.dumps({key: report[key] for key in ("pass", "modes", "errors")}), flush=True)
    return 0 if report["pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
