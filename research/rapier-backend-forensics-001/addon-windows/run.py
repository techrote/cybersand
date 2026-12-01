#!/usr/bin/env python3
"""Run the unchanged addon physics controls through an audited Windows apparatus."""
from __future__ import annotations

import argparse
import ast
from datetime import datetime, timezone
import difflib
import hashlib
import json
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time
import zipfile

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "addon-removal"


def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def save(path, value):
    Path(path).write_bytes((json.dumps(value, indent=2) + "\n").encode())


def function_text(source, name):
    node = next(n for n in ast.parse(source).body
                if isinstance(n, ast.FunctionDef) and n.name == name)
    return ast.get_source_segment(source, node)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--work-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--prepare-only", action="store_true")
    args = parser.parse_args()
    args.source, args.work_dir, args.output = [
        p.resolve() for p in (args.source, args.work_dir, args.output)]
    if not args.prepare_only and platform.system() != "Windows":
        parser.error("Execution requires Windows x64; source preparation is portable")
    recipe_path = HERE / "portability.json"
    recipe = json.loads(recipe_path.read_text())
    args.output.mkdir(parents=True, exist_ok=True)
    apparatus = args.work_dir / "apparatus"
    if apparatus.exists():
        parser.error("Use a fresh work directory to preserve previous observations")
    apparatus.mkdir(parents=True)
    audit = {"schema": "rapier-addon-windows-preparation/v1",
             "recipe_sha256": sha(recipe_path), "runner_sha256": sha(Path(__file__)),
             "base_commit": recipe["base_commit"], "host": platform.platform(),
             "created_utc": datetime.now(timezone.utc).isoformat(), "files": {},
             "scope": recipe["scope"], "commands": []}
    diffs = []
    for name, expected in recipe["base_sha256"].items():
        source = BASE / name
        if sha(source) != expected:
            raise SystemExit("Frozen apparatus input mismatch: " + name)
        old = source.read_text(encoding="utf-8")
        new = old
        for before, after in recipe["replacements"].get(name, []):
            if new.count(before) != 1:
                raise SystemExit("Ambiguous portability change: " + name)
            new = new.replace(before, after)
        target = apparatus / name
        target.write_bytes(new.encode("utf-8"))
        audit["files"][name] = {"before_sha256": expected,
                                "after_sha256": sha(target), "changed": old != new}
        diffs.extend(difflib.unified_diff(old.splitlines(True), new.splitlines(True),
                                        fromfile="a/" + name, tofile="b/" + name, n=0))
    baseline = (BASE / "run.py").read_text()
    prepared = (apparatus / "run.py").read_text()
    audit["unchanged_case_and_oracle_definitions"] = all(
        function_text(baseline, name) == function_text(prepared, name)
        for name in ["cases", "product_oracle"])
    assert audit["unchanged_case_and_oracle_definitions"]
    assert sha(BASE / "probe.gd") == sha(apparatus / "probe.gd")
    patch = args.output / "windows-apparatus.patch"
    patch.write_bytes("".join(diffs).encode())
    audit["patch_sha256"] = sha(patch)
    receipt = args.output / "apparatus-preparation.json"
    save(receipt, audit)
    if args.prepare_only:
        print(json.dumps({"prepared": True, "files": len(audit["files"]),
                          "unchanged_case_and_oracle_definitions": True}))
        return 0

    def execute(command, name, timeout):
        out, err = args.output / (name + ".stdout"), args.output / (name + ".stderr")
        started = time.monotonic()
        row = {"name": name, "command": command, "timeout_seconds": timeout,
               "timed_out": False}
        with out.open("wb") as stdout, err.open("wb") as stderr:
            try:
                result = subprocess.run(command, stdout=stdout, stderr=stderr,
                                        timeout=timeout, check=False)
                row["returncode"] = result.returncode
            except subprocess.TimeoutExpired:
                row.update(returncode=None, timed_out=True)
        row.update(elapsed_seconds=time.monotonic() - started,
                   stdout_sha256=sha(out), stderr_sha256=sha(err))
        audit["commands"].append(row)
        save(receipt, audit)
        print(json.dumps(row), flush=True)
        if row["returncode"] != 0:
            raise SystemExit(1)

    godot = recipe["godot"]
    godot_dir = args.work_dir / "godot"
    godot_dir.mkdir()
    archive = godot_dir / "godot.zip"
    execute(["curl.exe", "--fail", "--location", "--retry", "2",
             "--connect-timeout", "30", "--max-time", "300", "--output",
             str(archive), godot["url"]], "acquire-godot", 1000)
    if sha(archive) != godot["zip_sha256"] or archive.stat().st_size != godot["zip_bytes"]:
        raise SystemExit("Pinned Godot Windows archive mismatch")
    with zipfile.ZipFile(archive) as package:
        for name, expected in godot["members"].items():
            target = godot_dir / name
            with package.open(name) as src, target.open("wb") as dst:
                shutil.copyfileobj(src, dst)
            if sha(target) != expected["sha256"] or target.stat().st_size != expected["bytes"]:
                raise SystemExit("Pinned Godot Windows member mismatch: " + name)
    save(args.output / "godot-acquisition.json", godot)
    execute([sys.executable, str(apparatus / "build_and_run.py"),
             "--source", str(args.source), "--godot", str(godot_dir / godot["console"]),
             "--work-dir", str(args.work_dir / "build"),
             "--output", str(args.output / "campaign"),
             "--profile", "upstream-release", "--repeat", "3", "--workers", "1,4"],
            "four-source-variants", 4200)
    audit["apparatus_completed"] = True
    save(receipt, audit)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
