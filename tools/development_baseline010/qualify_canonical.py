#!/usr/bin/env python3
"""Execute the unchanged complete canonical application registry.

The original committed runtime selection authenticates both producer archives.
The resulting original artifacts can be consumed by runtime_publication.prepare.
This runner never writes a runtime, manifest, branch or mainline ref.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
import sys
import common as c


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    platform = "windows" if os.name == "nt" else "linux"
    output = args.output.resolve()
    c.require(not output.exists(), "Preserve previous canonical application evidence")
    output.mkdir(parents=True)
    selection_path = c.ROOT / "tools/cumulative_mechanical/runtime-selection.json"
    selected = json.loads(selection_path.read_text())["platforms"][platform]
    record = {"schema": "cybersand-baseline010-canonical-registry-v1", "status": "FAIL", "platform": platform,
              "source": c.git("rev-parse", "HEAD"), "selection_sha256": c.sha(selection_path),
              "original_registry_unchanged": True, "production_publication_performed": False}
    try:
        subprocess.run([sys.executable, "tools/rapier_production/fetch_builds.py", "--selection", str(selection_path),
                        "--platform", platform, "--output", str(output / "candidates")], cwd=c.ROOT, check=True, timeout=900)
        paths = {}
        for kind in ("backend", "native"):
            member = PurePosixPath(selected[kind]["manifest_member"])
            c.require(not member.is_absolute() and ".." not in member.parts, "Invalid selected manifest member")
            paths[kind] = output / "candidates" / kind / member
        subprocess.run([sys.executable, "tools/cumulative_runtime_preflight/custody.py", "verify", "--record",
                        str(paths["native"].parent / "native-input-custody.json"), "--manifest", str(paths["native"]),
                        "--platform", platform], cwd=c.ROOT, check=True, timeout=300)
        result = subprocess.run([sys.executable, "tools/rapier_production/qualify_application.py",
            "--godot", str(args.godot.resolve()), "--rapier-build", str(paths["backend"]),
            "--native-build", str(paths["native"]), "--expected-source", record["source"],
            "--expected-build-source", selected["backend"]["source"],
            "--output", str(output / "application"), "--wall-budget", "3600"], cwd=c.ROOT, timeout=3900)
        record["returncode"] = result.returncode
        c.require(result.returncode == 0, "The unchanged complete application registry did not pass")
        report = json.loads((output / "application/application-qualification.json").read_text())
        c.require(report.get("ok") is True and report.get("complete_case_registry") is True and report.get("complete") is True,
                  "Incomplete original application qualification")
        record.update(status="PASS", original_receipt_sha256=c.sha(output / "application/application-qualification.json"),
                      process_count=len(report["rows"]))
    except Exception as error:
        record["error"] = type(error).__name__ + ": " + str(error)
    c.write(output / "CANONICAL-REGISTRY.json", record)
    print(json.dumps(record))
    return int(record["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
