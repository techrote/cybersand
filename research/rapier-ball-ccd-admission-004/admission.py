#!/usr/bin/env python3
"""Authenticate one explicitly experimental backend without changing production admission."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import run_candidate_adversarial as production

VARIANT = "experimental-ball-fixed-ccd"
sha = production.digest
require = production.require


def inventory(root):
    return {p.relative_to(root).as_posix(): sha(p) for p in sorted(root.rglob("*"))
            if p.is_file() and ".git" not in p.relative_to(root).parts
            and "target" not in p.relative_to(root).parts}


def source_inputs():
    source = production.git(ROOT, "rev-parse", "HEAD")
    paths = production.source_inputs(ROOT, source, True)
    paths += [p.relative_to(ROOT).as_posix() for p in HERE.iterdir()
              if p.is_file() and (p.name == ".gitattributes"
                  or p.suffix in (".py", ".gd", ".rs", ".json", ".patch", ".md"))]
    result = {}
    for relative in sorted(paths):
        actual = (ROOT / relative).read_bytes()
        committed = production.blob(ROOT, source, relative)
        require(actual == committed, "Uncommitted experiment/build input: " + relative
                + " (worktree " + production.sha(actual) + ", committed " + production.sha(committed) + ")")
        result[relative] = sha(ROOT / relative)
    return result


def verify(manifest_path, baseline_path, baseline_workspace, workspace, godot):
    source = production.git(ROOT, "rev-parse", "HEAD")
    baseline = production.verify_build(ROOT, baseline_path, source, godot)
    original = baseline["manifest"]
    manifest = production.strict_json(manifest_path)
    rule = production.strict_json(HERE / "applicability.json")
    require(manifest.get("variant") == VARIANT, "Only explicit ball experiment admitted")
    require(manifest.get("source_sha") == source and manifest.get("source_tree") == original["source_tree"],
            "Experimental source/tree mismatch")
    experiment = manifest.get("ball_fixed_experiment", {})
    require(experiment.get("status") == "EXPERIMENTAL_NOT_ADOPTED"
            and experiment.get("source_inputs") == source_inputs(), "Experimental input identity mismatch")
    require(experiment.get("baseline_manifest_sha256") == sha(baseline_path)
            == sha(manifest_path.parent / "baseline-rapier-build.json"), "Original baseline receipt changed")
    require(experiment.get("baseline_runtime_sha256") == baseline["runtime_sha256"], "Baseline runtime changed")
    changed = {"variant", "artifacts", "ball_fixed_experiment"}
    require(set(manifest) == set(original) | {"ball_fixed_experiment"}
            and all(manifest[k] == original[k] for k in original if k not in changed),
            "Undeclared original manifest change")
    require(sha(HERE / "ball-fixed-refinement.patch") == rule["patch_sha256"], "Unreviewed experimental patch")
    core_path = rule["core_path"]
    original_core = baseline_workspace / "rapier2d" / core_path
    require(sha(original_core) == rule["base_sha256"], "Baseline core differs")
    with tempfile.TemporaryDirectory(prefix="ball-ccd-independent-patch-") as td:
        stage = Path(td)
        target = stage / core_path
        target.parent.mkdir(parents=True)
        shutil.copy2(original_core, target)
        for mode in ("--check", None):
            command = ["git", "apply"] + ([mode] if mode else []) + [str(HERE / "ball-fixed-refinement.patch")]
            subprocess.run(command, cwd=stage, check=True, capture_output=True)
        require(sha(target) == rule["result_sha256"] == sha(workspace / "rapier2d" / core_path),
                "Experimental resulting core differs")
    old_core, new_core = inventory(baseline_workspace / "rapier2d"), inventory(workspace / "rapier2d")
    require(old_core.keys() == new_core.keys()
            and [p for p in old_core if old_core[p] != new_core[p]] == [core_path],
            "Experiment changed undeclared core files")
    old_addon, new_addon = inventory(baseline_workspace / "addon"), inventory(workspace / "addon")
    # Raw examples are qualification inputs added after the frozen addon build.
    old_addon = {k: v for k, v in old_addon.items() if not k.startswith("examples/cybersand_ball_")}
    new_addon = {k: v for k, v in new_addon.items() if not k.startswith("examples/cybersand_ball_")}
    require(old_addon.keys() == new_addon.keys()
            and [p for p in old_addon if old_addon[p] != new_addon[p]] == ["Cargo.toml"],
            "Experiment changed undeclared addon source")
    expected_toml = (baseline_workspace / "addon/Cargo.toml").read_text().replace(
        json.dumps((baseline_workspace / "rapier2d").as_posix()),
        json.dumps((workspace / "rapier2d").as_posix()))
    require((workspace / "addon/Cargo.toml").read_text() == expected_toml,
            "Candidate Cargo override changed more than the explicit local core path")
    require(experiment.get("core_result_sha256") == rule["result_sha256"], "Declared resulting core differs")
    require(all(type(experiment.get(k)) is int and experiment[k] == 0
                for k in ("core_probe_exit", "join_regression_exit")),
            "Candidate core and unchanged-join executions required")
    library = manifest_path.parent / Path(baseline["library"]).name
    expected = {"join-regression.log", "candidate-build.log", "core-boundary.log", "core-boundary.json",
                "Cargo.lock", "baseline-rapier-build.json", "ball-fixed-refinement.patch", library.name}
    if sys.platform == "win32":
        expected.add("godot_rapier.pdb")
    require(set(manifest["artifacts"]) == expected, "Incomplete or extra candidate artifact inventory")
    for name, expected in manifest["artifacts"].items():
        require(Path(production.safe_relative(name)).name == name
                and sha(manifest_path.parent / name) == expected, "Candidate artifact differs: " + name)
    require(library.name in manifest["artifacts"] and library.stat().st_size > 1024, "Missing candidate library")
    return {**baseline, "schema": "cybersand.rapier-ball-fixed.admission.v1",
            "variant": VARIANT, "manifest": manifest, "manifest_sha256": sha(manifest_path),
            "library": str(library), "runtime_sha256": sha(library), "runtime_size": library.stat().st_size,
            "production_admission": False, "accepted_runtime_publication": False,
            "experimental_source_inputs": experiment["source_inputs"],
            "scope": rule["scope"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__, add_help=False)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument("--baseline-manifest", type=Path, required=True)
    parser.add_argument("--baseline-workspace", type=Path, required=True)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--admission-only", type=Path)
    args, remaining = parser.parse_known_args()
    candidate = verify(*(p.resolve() for p in (args.manifest, args.baseline_manifest,
                       args.baseline_workspace, args.workspace, args.godot)))
    if args.admission_only:
        args.admission_only.write_text(json.dumps(candidate, indent=2) + "\n")
        return 0
    original = production.verify_build
    def explicit_override(root, manifest, source, godot):
        require(root == ROOT and manifest.resolve() == args.manifest.resolve()
                and source == candidate["backend_build_source"] and godot == args.godot.resolve(),
                "Unexpected experimental override request")
        return candidate
    production.verify_build = explicit_override
    try:
        return production.main(["--target-root", str(ROOT), "--rapier-build", str(args.manifest.resolve()),
                                "--expected-build-source", candidate["backend_build_source"],
                                "--godot", str(args.godot.resolve()), *remaining])
    finally:
        production.verify_build = original


if __name__ == "__main__":
    raise SystemExit(main())
