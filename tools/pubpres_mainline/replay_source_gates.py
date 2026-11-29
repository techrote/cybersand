#!/usr/bin/env python3
"""Recheck retained exact-source frozen and Water controls before M/P/C capture.

This is a receipt/source-identity replay, not a rerun of the hosted correctness
tests. It refuses to borrow CC82 application results for a later candidate:
both supplied summaries must match the candidate application commit and tree.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(ROOT / "tools/pubpres_playability"),
                str(ROOT / "tools/pubpres003"), str(ROOT / "tools/pubpres_final"),
                str(ROOT / "tools/pubpres_final_recovery")]

from measurement_inputs import (  # noqa: E402
    BASELINE_CONTROL_COMMIT,
    BASELINE_CONTROL_TREE,
    InputError,
    inspect_runtime_folder,
    lfs_object_sha,
    read_json,
    require,
    sha256_file,
    source_snapshot,
    validate_candidate_ancestry,
    validate_summary,
)
from retained_runtime import validate_runtime  # noqa: E402
from run_campaign import source_identity  # noqa: E402
from run_focus import ENGINE_SHA256  # noqa: E402


def validate_reuse_link(summary_path: Path, binding_path: Path, *, candidate: str,
                        candidate_tree: str, runtime_sha256: str) -> dict:
    summary = read_json(summary_path)
    native = summary.get("native", {})
    recorded = native.get("native_input_reuse", {})
    binding = read_json(binding_path)
    require(recorded.get("record") == binding,
            "Source gate does not carry the exact C runtime reuse record")
    require(recorded.get("sha256") == sha256_file(binding_path),
            "Source gate does not match the actual C runtime reuse bytes")
    require(binding.get("application") == {"source_commit": candidate, "source_tree": candidate_tree}
            and binding.get("binary_sha256") == runtime_sha256,
            "Native-input reuse is bound to another candidate or binary")
    return binding


def replay(source_root: Path, frozen_summary: Path, water_summary: Path,
           runtime_root: Path, engine: Path, candidate: str) -> dict:
    if os.name != "nt":
        raise InputError("This source-gate replay is pinned to Windows hosted evidence")
    source_root, runtime_root, engine = source_root.resolve(), runtime_root.resolve(), engine.resolve()
    app = source_snapshot(source_root, detached=True, clean=True)
    require(app["commit"] == candidate, "Detached C checkout does not equal --candidate-commit")
    validate_candidate_ancestry(source_root, candidate)
    require(engine.is_file(), f"Pinned Windows Godot executable is missing: {engine}")
    engine_sha = sha256_file(engine)
    require(engine_sha == ENGINE_SHA256["windows"], "Engine does not match official pinned Windows Godot 4.7")

    runtime = inspect_runtime_folder(runtime_root)
    manifest = runtime["manifest"]
    require(manifest.get("production_runtime_promotion") is False
            and manifest.get("toolchain_drift_allowed") is False,
            "Archived native build is not a retained non-promoted runtime")
    source = source_identity(source_root)
    native = validate_runtime(source_root, source, runtime_root, False)
    require(native.get("application_commit") == candidate,
            "Native runtime input-reuse evidence does not bind the selected C application")
    reuse = native.get("native_input_reuse", {})
    binding_path = runtime_root / "PUBPRES-NATIVE-INPUT-REUSE.json"
    require(binding_path.is_file() and reuse.get("sha256") == sha256_file(binding_path),
            "Validated native-input binding bytes differ from the runtime artifact")
    binding = read_json(binding_path)
    require(binding.get("application") == {"source_commit": candidate, "source_tree": app["tree"]}
            and binding.get("original_build", {}).get("source_commit") == manifest.get("source_commit")
            and binding.get("binary_sha256") == runtime["binary_sha256"],
            "Retained native binary is not tied to this candidate through an explicit input binding")

    controls = {}
    for focus, path in (("frozen", frozen_summary.resolve()), ("water", water_summary.resolve())):
        control = validate_summary(path, focus=focus, source=app,
                                   engine_sha256=engine_sha,
                                   runtime_sha256=runtime["binary_sha256"],
                                   repository=source_root)
        validate_reuse_link(path, binding_path, candidate=candidate,
                            candidate_tree=app["tree"], runtime_sha256=runtime["binary_sha256"])
        controls[focus] = control

    return {
        "schema": "pubpres-mainline-source-gates-replay-v1",
        "candidate": {"commit": app["commit"], "tree": app["tree"], "checkout": app["path"],
                      "detached": True, "clean": True},
        "controls": controls,
        "native_runtime": {"application_commit": candidate,
                           "original_build_commit": manifest["source_commit"],
                           "binary_sha256": runtime["binary_sha256"],
                           "manifest_sha256": runtime["manifest_sha256"],
                           "reuse_binding_sha256": sha256_file(binding_path),
                           "native_input_compatibility_scope": binding.get("scope")},
        "engine": {"path": str(engine), "sha256": engine_sha,
                   "identity": "official Windows Godot 4.7; stock renderer; Safe render thread"},
        "source_matched_application_controls": True,
        "original_cc82_control_retention": {
            "commit": BASELINE_CONTROL_COMMIT,
            "tree": BASELINE_CONTROL_TREE,
            "rule": "CC82 controls remain a separate baseline; a later candidate requires its own frozen and Water summaries.",
        },
        "tests_rerun": False,
        "scope": "Validates previously completed source-bound controls and native runtime custody. It does not rerun tests, grant physical acceptance, or infer full-package qualification.",
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="Explicit detached C application checkout")
    parser.add_argument("frozen_summary", type=Path, help="Source-matched frozen correctness artifact SUMMARY.json")
    parser.add_argument("water_summary", type=Path, help="Source-matched Water correctness artifact SUMMARY.json")
    parser.add_argument("runtime", type=Path, help="C Windows native runtime folder with explicit reuse binding")
    parser.add_argument("engine", type=Path, help="Pinned official Godot 4.7 Windows executable")
    parser.add_argument("candidate", help="Full exact C application commit")
    args = parser.parse_args(argv)
    try:
        result = replay(args.source, args.frozen_summary, args.water_summary,
                        args.runtime, args.engine, args.candidate)
    except (InputError, OSError, KeyError, TypeError, ValueError) as error:
        print(f"source-gate replay refused: {error}", file=sys.stderr)
        return 2
    print(json.dumps(result, sort_keys=True, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
