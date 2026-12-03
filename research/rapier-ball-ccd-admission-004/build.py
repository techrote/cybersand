#!/usr/bin/env python3
"""Compile one isolated patch over an independently built, immutable production baseline."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from admission import HERE, ROOT, VARIANT, inventory, production, require, sha, source_inputs, verify


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("baseline-workspace", "baseline-manifest", "workspace", "output", "target-cache", "godot"):
        p.add_argument("--" + name, type=Path, required=True)
    a = p.parse_args()
    old, baseline_path, workspace, output, cache, godot = (x.resolve() for x in (
        a.baseline_workspace, a.baseline_manifest, a.workspace, a.output, a.target_cache, a.godot))
    require(not workspace.exists() and not output.exists(), "New source and output directories required")
    require(ROOT not in workspace.parents and ROOT != workspace and ROOT not in cache.parents and ROOT != cache,
            "Keep experimental source and build cache outside the repository")
    roots = (old, workspace, output, cache, baseline_path.parent)
    require(all(x != y and x not in y.parents and y not in x.parents
                for i, x in enumerate(roots) for y in roots[i + 1:]), "Overlapping build/source/output directories")
    baseline = production.verify_build(ROOT, baseline_path, production.git(ROOT, "rev-parse", "HEAD"), godot)
    m = baseline["manifest"]
    require(m["variant"] == "production-repair", "Complete selected production baseline required")
    before = inventory(old)
    inputs = source_inputs()
    rule = production.strict_json(HERE / "applicability.json")
    require(sha(old / "rapier2d" / rule["core_path"]) == rule["base_sha256"]
            and sha(HERE / "ball-fixed-refinement.patch") == rule["patch_sha256"], "Patch applicability mismatch")
    workspace.mkdir(parents=True)
    output.mkdir(parents=True)
    for name in ("addon", "rapier2d"):
        shutil.copytree(old / name, workspace / name, ignore=shutil.ignore_patterns(".git", "target"))
    source, core = workspace / "addon", workspace / "rapier2d"
    toml = source / "Cargo.toml"
    old_path, new_path = json.dumps((old / "rapier2d").as_posix()), json.dumps(core.as_posix())
    content = toml.read_text()
    require(content.count(old_path) == 1, "Unique pinned core path override required")
    toml.write_text(content.replace(old_path, new_path), newline="\n")
    patch = HERE / "ball-fixed-refinement.patch"
    for flags in (("--check",), ()):
        subprocess.run(["git", "apply", *flags, str(patch)], cwd=core, check=True)
    require(sha(core / rule["core_path"]) == rule["result_sha256"], "Unexpected patched source")
    env = os.environ.copy()
    env.update(m["build_inputs"]["release_overrides"])
    env.update(GDRUST_GODOT_BIN=str(godot), CARGO_BUILD_JOBS="2", CARGO_TARGET_DIR=str(cache))
    compiler = "+" + m["build_inputs"]["rust_toolchain"]
    require(subprocess.check_output(["rustc", compiler, "-Vv"], text=True) == m["rustc"], "Compiler changed")
    def run(name, command, cwd=source, timeout=2400):
        with (output / (name + ".log")).open("wb") as log:
            code = subprocess.run(command, cwd=cwd, env=env, stdout=log, stderr=subprocess.STDOUT,
                                  timeout=timeout).returncode
        require(code == 0, name + " failed; original diagnostic retained")
        require(sha(source / "Cargo.lock") == m["resolved_cargo_lock_sha256"], "Dependency graph changed")
        return code
    features = ",".join(m["build_inputs"]["features"])
    join_exit = run("join-regression", ["cargo", compiler, "test", "--locked", "--", "--nocapture"],
                    cwd=old / "join-regression", timeout=300)
    run("candidate-build", ["cargo", compiler, "build", "--locked", "--offline", "--release", "--features", features])
    core_exit = run("core-boundary", ["cargo", compiler, "run", "--locked", "--offline", "--release", "--features", features,
                    "--example", "cybersand_boundary_probe", "--", "boundary-repair", str(output / "core-boundary.json")], timeout=600)
    library = Path(baseline["library"]).name
    built_name = "godot_rapier.dll" if sys.platform == "win32" else "libgodot_rapier.so"
    shutil.copy2(cache / "release" / built_name, output / library)
    if sys.platform == "win32":
        shutil.copy2(cache / "release/godot_rapier.pdb", output / "godot_rapier.pdb")
    shutil.copy2(source / "Cargo.lock", output / "Cargo.lock")
    shutil.copy2(baseline_path, output / "baseline-rapier-build.json")
    shutil.copy2(patch, output / patch.name)
    require(inventory(old) == before, "Immutable baseline source or evidence changed")
    require(source_inputs() == inputs, "Source changed during experiment")
    result = {**m, "variant": VARIANT, "ball_fixed_experiment": {
        "status": "EXPERIMENTAL_NOT_ADOPTED", "source_inputs": inputs,
        "baseline_manifest_sha256": sha(baseline_path), "baseline_runtime_sha256": baseline["runtime_sha256"],
        "baseline_source_unchanged": True, "core_probe_exit": core_exit, "join_regression_exit": join_exit,
        "core_result_sha256": rule["result_sha256"], "scope": rule["scope"]},
        "artifacts": {p.name: sha(p) for p in output.iterdir() if p.is_file()}}
    manifest = output / "rapier-build.json"
    manifest.write_text(json.dumps(result, indent=2) + "\n")
    verify(manifest, baseline_path, old, workspace, godot)
    print(json.dumps({"variant": VARIANT, "library_sha256": sha(output / library), "verified": True}))


if __name__ == "__main__":
    main()
