#!/usr/bin/env python3
"""Verify downloaded controls against their committed source and build ledgers."""
from __future__ import annotations
import argparse
import hashlib
from importlib.util import module_from_spec, spec_from_file_location
import json
from pathlib import Path
import subprocess

import mainline_convergence_request as request

_spec = spec_from_file_location("_mainline_control_builder", Path(__file__).parents[1] / "simulation_qualification/build.py")
_builder = module_from_spec(_spec)
_spec.loader.exec_module(_builder)
TARGET_INPUTS = _builder.TARGETS


def verify(directory: Path, source: str, platform: str, include_verify: bool) -> dict:
    expected = dict(request.REQUIRED_ANCESTORS, cumulative=source)
    if include_verify:
        expected["cumulative_verify"] = source
    required = {"engine_bench", "world_lifecycle", "test_epoch_wrap", "test_wave_mask_extremes"}
    suffix = ".exe" if platform == "windows" else ""
    result = {}
    for role, commit in expected.items():
        root = directory / role
        value = json.loads((root / "build.json").read_text(encoding="utf-8"))
        targets = {"engine_bench", "test_epoch_wrap", "test_wave_mask_extremes"} if role == "cumulative_verify" else required
        mode = "verify" if role == "cumulative_verify" else "release"
        request.require(value.get("status") == "passed" and value.get("source_commit") == commit
                        and value.get("harness_commit") == source
                        and value.get("source_worktree_status") == ""
                        and value.get("target_platform") == platform and value.get("mode") == mode
                        and set(value.get("targets", [])) == targets
                        and set(value.get("executables", {})) == targets,
                        "Incomplete or foreign control build: " + role)
        inputs = value.get("source_inputs")
        request.require(isinstance(inputs, dict) and bool(inputs), "Missing source input ledger: " + role)
        native_paths = subprocess.check_output(
            ["git", "-C", str(request.ROOT), "ls-tree", "-r", "--name-only", commit,
             "--", "native/include", "native/src"], text=True, timeout=60).splitlines()
        expected_inputs = set(native_paths) | {
            "harness:" + path for target in targets for path in TARGET_INPUTS[target]}
        request.require(bool(native_paths) and set(inputs) == expected_inputs,
                        "Incomplete source input ledger: " + role)
        request.require(value.get("physical_hash_oracle", False) is False
                        and not any("CYBERSAND_PHYSICAL_HASH_ORACLE" in flag for flag in value.get("flags", [])),
                        "Performance/control binary enables the fingerprint oracle: " + role)
        for relative, expected_hash in inputs.items():
            input_commit, path = (source, relative[8:]) if relative.startswith("harness:") else (commit, relative)
            data = subprocess.check_output(["git", "-C", str(request.ROOT), "show", input_commit + ":" + path],
                                           stderr=subprocess.PIPE, timeout=60)
            actual = hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()
            request.require(actual == expected_hash, "Control input differs from committed source: " + role + "/" + relative)
        for target, expected_hash in value["executables"].items():
            request.require(hashlib.sha256((root / (target + suffix)).read_bytes()).hexdigest() == expected_hash,
                            "Control executable differs from its build ledger: " + role + "/" + target)
        result[role] = {"source_commit": commit, "mode": mode, "executables": value["executables"],
                        "input_count": len(inputs)}
    return {"source_sha": source, "platform": platform, "controls": result,
            "status": "verified", "scope": "source and executable identity; execution remains separate"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--platform", choices=("linux", "windows"), required=True)
    parser.add_argument("--include-verify", action="store_true")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = verify(args.directory, args.source_sha, args.platform, args.include_verify)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps(value, sort_keys=True))


if __name__ == "__main__":
    main()
