#!/usr/bin/env python3
"""Build an external pinned addon worktree and retain a separate research artifact."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import time

LAB = Path(__file__).resolve().parent
DEFINITION = LAB / "addon-build-definition.json"
ROOT = LAB.parents[2]

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def utc():
    return datetime.now(timezone.utc).isoformat()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "target", "output", "toolchain-bin"):
        p.add_argument("--" + name, required=True, type=Path)
    p.add_argument("--variant", required=True, choices=("stock", "removal", "placement", "refresh"))
    p.add_argument("--low-memory", action="store_true")
    a = p.parse_args()
    definition = LAB / ("addon-build-definition-" + a.variant + ".json") if a.variant in ("placement", "refresh") else DEFINITION
    d = json.loads(definition.read_text())
    source = a.source.resolve()
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=source, text=True).strip()
    if git("rev-parse", "HEAD") != d["source_sha"]:
        raise ValueError("Unexpected addon source commit")
    diff = git("diff", "--binary", "HEAD")
    patch = ROOT / d["patch"]
    if sha(patch) != d["patch_sha256"]:
        raise ValueError("Research patch hash mismatch")
    if a.variant == "stock" and diff:
        raise ValueError("Stock source is modified")
    if a.variant != "stock":
        if git("diff", "--name-only", "HEAD").splitlines() != [d["patched_file"]] or sha(source / d["patched_file"]) != d["patched_file_sha256"]:
            raise ValueError("Candidate differs from the exact registered repair")
    a.output.mkdir(parents=True, exist_ok=False)
    env = os.environ.copy()
    env["PATH"] = str(a.toolchain_bin.resolve()) + os.pathsep + env.get("PATH", "")
    env["CARGO_TARGET_DIR"] = str(a.target.resolve())
    rustc = subprocess.check_output(["rustc", "-Vv"], env=env, text=True)
    if not rustc.startswith("rustc " + d["compiler"] + " "):
        raise ValueError("Research compiler version mismatch")
    command = ["cargo", "build", "--locked", "--release", "--jobs", "1", "--features", ",".join(d["features"])]
    if a.low_memory:
        command += ["--config", "profile.release.lto=false", "--config", "profile.release.codegen-units=16", "--config", "profile.release.package.godot-core.opt-level=0"]
    record = {"schema": "rapier-addon-research-build/v1", "definition": d, "definition_sha256": sha(definition),
              "runner_sha256": sha(__file__), "variant": a.variant, "started_at_utc": utc(), "command": command,
              "rustc": rustc, "host": platform.platform(), "source_tree": git("rev-parse", "HEAD^{tree}"),
              "source_diff": diff, "cargo_lock_sha256": sha(source / "Cargo.lock"), "low_memory_profile": a.low_memory,
              "completed": False}
    destination = a.output / "build.json"
    destination.write_text(json.dumps(record, indent=2) + "\n")
    started = time.monotonic()
    with (a.output / "build.log").open("w") as log:
        try:
            run = subprocess.run(command, cwd=source, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=1800)
            record.update(returncode=run.returncode, timed_out=False)
        except subprocess.TimeoutExpired:
            record.update(returncode=124, timed_out=True)
    record.update(wall_seconds=time.monotonic()-started, completed_at_utc=utc(), log_sha256=sha(a.output / "build.log"))
    record["source_unchanged"] = git("diff", "--binary", "HEAD") == diff and sha(source / "Cargo.lock") == record["cargo_lock_sha256"]
    record["completed"] = record["returncode"] == 0 and record["source_unchanged"]
    if record["completed"]:
        artifact = a.output / ("libgodot_rapier-" + a.variant + ".so")
        shutil.copy2(a.target.resolve() / "release/libgodot_rapier.so", artifact)
        record["artifact"] = {"filename": artifact.name, "sha256": sha(artifact), "bytes": artifact.stat().st_size}
        record["dynamic_linkage"] = subprocess.run(["readelf", "-d", str(artifact)], capture_output=True, text=True).stdout
    destination.write_text(json.dumps(record, indent=2) + "\n")
    print(json.dumps({k: record.get(k) for k in ("variant", "returncode", "completed", "wall_seconds", "artifact")}))
    return 0 if record["completed"] else 1

if __name__ == "__main__":
    raise SystemExit(main())
