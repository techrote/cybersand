#!/usr/bin/env python3
"""Build one pinned core lab from an immutable source snapshot, with custody."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import time

from run_godot_lab import HERE, command_output, host_identity, identity


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cargo", type=Path, required=True)
    parser.add_argument("--rustc", type=Path, required=True)
    parser.add_argument("--cargo-home", type=Path, required=True)
    parser.add_argument("--target-dir", type=Path, required=True)
    parser.add_argument("--snapshot", type=Path, required=True)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--feature", choices=["baseline", "modern"], required=True)
    parser.add_argument("--receipt", type=Path, required=True)
    parser.add_argument("--timeout", type=float, default=900)
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()
    for name in ("cargo", "rustc", "cargo_home", "target_dir", "snapshot", "binary", "receipt"):
        setattr(args, name, getattr(args, name).resolve())
    if args.snapshot.exists() or args.binary.exists():
        raise ValueError("Use new source snapshot and binary paths; builds do not overwrite evidence")
    core = HERE / "core"
    sources = sorted(core.rglob("*.rs")) + [core / "Cargo.toml", core / "Cargo.lock"]
    args.snapshot.mkdir(parents=True)
    source_receipt = []
    for source in sources:
        destination = args.snapshot / source.relative_to(core)
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
        source_receipt.append({"relative_path": str(source.relative_to(core)), **identity(destination)})
    environment = os.environ.copy()
    environment.update({"RUSTC": str(args.rustc), "CARGO_HOME": str(args.cargo_home),
                        "CARGO_TARGET_DIR": str(args.target_dir), "CARGO_INCREMENTAL": "0",
                        "PATH": str(args.cargo.parent) + os.pathsep + environment.get("PATH", "")})
    command = [str(args.cargo), "build", "--release", "--locked", "--jobs", "1",
               "--no-default-features", "--features", args.feature,
               "--manifest-path", str(args.snapshot / "Cargo.toml")]
    if args.offline: command.append("--offline")
    receipt = {"schema_version": 1, "experiment": "RAPIER-RENAISSANCE-001", "status": "Draft/HOLD",
               "started_utc": datetime.now(timezone.utc).isoformat(), "feature": args.feature,
               "source": source_receipt, "cargo": identity(args.cargo), "rustc_binary": identity(args.rustc),
               "rustc_version": command_output([str(args.rustc), "-Vv"]),
               "cargo_version": command_output([str(args.cargo), "-V"]),
               "builder": identity(Path(__file__)), "host": host_identity(), "command": command,
               "environment": {name: environment[name] for name in ("RUSTC", "CARGO_HOME", "CARGO_TARGET_DIR", "CARGO_INCREMENTAL")},
               "watchdog_seconds": args.timeout}
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    args.receipt.write_text(json.dumps(receipt, indent=2) + "\n")
    started = time.perf_counter()
    process = subprocess.Popen(command, env=environment, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               text=True, start_new_session=os.name != "nt")
    timed_out = False
    try:
        stdout, stderr = process.communicate(timeout=args.timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        if os.name == "nt":
            subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True, check=False)
        else:
            os.killpg(process.pid, signal.SIGKILL)
        stdout, stderr = process.communicate()
    receipt.update({"returncode": process.returncode, "timed_out": timed_out,
                    "wall_seconds": time.perf_counter() - started, "stdout": stdout, "stderr": stderr})
    after = [{"relative_path": item["relative_path"], **identity(args.snapshot / item["relative_path"])}
             for item in source_receipt]
    receipt["source_unchanged"] = after == source_receipt
    if process.returncode == 0 and receipt["source_unchanged"]:
        built = args.target_dir / "release" / ("rapier-renaissance-core-lab.exe" if os.name == "nt" else "rapier-renaissance-core-lab")
        args.binary.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(built, args.binary)
        receipt["binary"] = identity(args.binary)
    receipt["finished_utc"] = datetime.now(timezone.utc).isoformat()
    args.receipt.write_text(json.dumps(receipt, indent=2) + "\n")
    print(json.dumps({"feature": args.feature, "returncode": process.returncode,
                      "timed_out": timed_out, "source_unchanged": receipt["source_unchanged"],
                      "binary": receipt.get("binary"), "wall_seconds": receipt["wall_seconds"]}), flush=True)
    if process.returncode != 0: print(stderr[-12000:])
    return int(process.returncode != 0 or not receipt["source_unchanged"])


if __name__ == "__main__":
    raise SystemExit(main())
