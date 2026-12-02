#!/usr/bin/env python3
"""Build the isolated relative translational CCD experiment; never select or publish it.
Derived from tools/ci/build_rapier_bvh_candidate.py at 7b991938a2b66e3d82e062873eac654eada02282.
Never install, replace or publish an application runtime.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import tomllib
import urllib.request

ROOT = Path(__file__).resolve().parents[2]
LOCK = ROOT / "third_party/rapier-bvh-build.lock.json"


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(args, cwd, env=None, timeout=2400):
    print("+", subprocess.list2cmdline([str(a) for a in args]), flush=True)
    subprocess.run([str(a) for a in args], cwd=cwd, env=env, check=True, timeout=timeout)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--variant", choices=("experimental-relative-ccd",), required=True)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--target-cache", type=Path,
                        help="Optional Cargo target cache; source and artifact directories remain new and independently verified")
    parser.add_argument("--baseline-manifest", type=Path,
                        help="Required immutable cumulative backend manifest for the isolated CCD experimental variant")
    args = parser.parse_args()
    is_experimental = args.variant == "experimental-relative-ccd"
    base_variant = "production-repair" if is_experimental else args.variant
    if is_experimental != (args.baseline_manifest is not None):
        parser.error("Only the isolated CCD experiment requires --baseline-manifest")
    lock = json.loads(LOCK.read_text(encoding="utf-8"))
    build_source = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    build_tree = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT, text=True).strip()
    boundary_inputs = json.loads((Path(__file__).parent / "patch-applicability.json").read_text())
    production_inputs = json.loads((Path(__file__).parent / "production-applicability.json").read_text())
    relative_inputs = json.loads((Path(__file__).parent / "relative-ccd-applicability.json").read_text())
    input_paths = [LOCK, ROOT / lock["patch"], Path(__file__).resolve()]
    input_paths += [Path(__file__).parent / name for name in (
        "patch-applicability.json", "production-applicability.json", "relative-ccd-applicability.json", "core_boundary_probe.rs")]
    input_paths += [Path(__file__).parent / "patches" / name for name in (
        ["addon-0.35.2-shape-replacement-ownership.patch", "addon-0.35.2-retired-object-shape-owners.patch"]
        + boundary_inputs["patches"] + production_inputs["patches"] + relative_inputs["patches"])]
    frozen_inputs = {}
    for path in input_paths:
        relative = path.resolve().relative_to(ROOT).as_posix()
        committed = subprocess.check_output(["git", "show", build_source + ":" + relative], cwd=ROOT)
        if path.read_bytes() != committed:
            raise RuntimeError("Uncommitted build input: " + relative)
        frozen_inputs[relative] = digest(path)
    baseline = None
    if is_experimental:
        args.baseline_manifest = args.baseline_manifest.resolve(strict=True)
        baseline = json.loads(args.baseline_manifest.read_text(encoding="utf-8"))
        if (baseline["variant"] != "production-repair"
                or baseline.get("experimental_relative_ccd")
                or baseline["build_inputs"] != lock
                or baseline["join_regression_exit"] != 0
                or baseline["core_probe_exit"] != 0):
            raise RuntimeError("Experimental reference must be a qualified cumulative backend")
        for name, expected in baseline["artifacts"].items():
            if Path(name).name != name or digest(args.baseline_manifest.parent / name) != expected:
                raise RuntimeError("Experimental baseline artifact differs: " + name)
    patch = ROOT / lock["patch"]
    if digest(patch) != lock["patch_sha256"]:
        raise RuntimeError("Candidate patch differs from its lock")
    workspace, output = args.workspace.resolve(), args.output.resolve()
    if workspace == output or workspace in output.parents or output in workspace.parents:
        raise RuntimeError("Use separate new workspace and artifact directories")
    if ROOT == workspace or ROOT in workspace.parents or ROOT == output or ROOT in output.parents:
        # An output directory in the repository is permitted only under build/.
        if ROOT == workspace or ROOT in workspace.parents or not (ROOT / "build") in output.parents:
            raise RuntimeError("Use an external workspace and output, or output under repository build/")
    workspace.mkdir(parents=True, exist_ok=False)
    output.mkdir(parents=True, exist_ok=False)
    source, crate = workspace / "addon", workspace / "rapier2d"
    run(["git", "init", source], workspace)
    run(["git", "remote", "add", "origin", lock["addon_repository"]], source)
    run(["git", "fetch", "--depth=1", "origin", lock["addon_commit"]], source)
    run(["git", "config", "core.autocrlf", "false"], source)
    run(["git", "checkout", "--detach", "FETCH_HEAD"], source)
    actual = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=source, text=True).strip()
    if actual != lock["addon_commit"]:
        raise RuntimeError("Wrong addon source")
    godot_version = subprocess.check_output([str(args.godot.resolve()), "--version"], text=True, timeout=30).strip()
    if godot_version != "4.7.stable.official.5b4e0cb0f":
        raise RuntimeError("Wrong Godot API generation input: " + godot_version)
    shape_source = source / "src/bodies/rapier_collision_object_impl.rs"
    source_blob = subprocess.check_output(["git", "hash-object", str(shape_source)], cwd=source, text=True).strip()
    if source_blob != "eb098da26fbeb7df3960926cfe734342b0fa686b":
        raise RuntimeError("Wrong selected addon collision object source")
    addon_patch = Path(__file__).resolve().parent / "patches/addon-0.35.2-shape-replacement-ownership.patch"
    patch_blob = subprocess.check_output(["git", "hash-object", str(addon_patch)], cwd=ROOT, text=True).strip()
    if patch_blob != "241a1483c1a86650e628cc2e293384231cb5614e":
        raise RuntimeError("Wrong reviewed addon patch")
    retirement_source = source / "src/servers/rapier_physics_server_impl.rs"
    retirement_source_blob = subprocess.check_output(["git", "hash-object", str(retirement_source)], cwd=source, text=True).strip()
    if retirement_source_blob != "3bda2d705f0d8e81101e5d043f7465189ce12f0a":
        raise RuntimeError("Wrong selected addon server source")
    retirement_patch = addon_patch.parent / "addon-0.35.2-retired-object-shape-owners.patch"
    retirement_blob = subprocess.check_output(["git", "hash-object", str(retirement_patch)], cwd=ROOT, text=True).strip()
    if retirement_blob != "ad0026c518ba6bef8ab9bd21b2916b6461dd7d7f":
        raise RuntimeError("Wrong reviewed retirement patch")
    apparatus = Path(__file__).resolve().parent
    boundary = json.loads((apparatus / "patch-applicability.json").read_text(encoding="utf-8"))
    def verify_blob(root, relative, expected):
        actual = subprocess.check_output(["git", "hash-object", str(root / relative)], cwd=root, text=True).strip()
        if actual != expected:
            raise RuntimeError("Unexpected pinned file identity: " + relative)
    for relative, blob in boundary["addon_sources"].items():
        verify_blob(source, relative, blob)
    production = json.loads((apparatus / "production-applicability.json").read_text(encoding="utf-8"))
    experimental_ccd = None
    if is_experimental:
        experimental_ccd = json.loads((apparatus / "relative-ccd-applicability.json").read_text(encoding="utf-8"))
        if (experimental_ccd["status"] != "EXPERIMENTAL_NOT_ADOPTED"
                or experimental_ccd["core_version"] != "0.35.1"
                or experimental_ccd["requires_variant"] != base_variant):
            raise RuntimeError("Unexpected experimental CCD applicability")
        for name, expected in experimental_ccd["patch_sha256"].items():
            if digest(apparatus / "patches" / name) != expected:
                raise RuntimeError("Experimental CCD patch identity differs: " + name)
    for relative, blob in production["addon_sources"].items():
        verify_blob(source, relative, blob)
    for name, expected in production["patch_sha256"].items():
        if digest(apparatus / "patches" / name) != expected:
            raise RuntimeError("Production patch differs from its reviewed applicability record: " + name)
    expected_changed = []
    if base_variant in ("shape-repair", "ownership-repair", "boundary-repair", "production-repair"):
        run(["git", "apply", "--check", addon_patch], source)
        run(["git", "apply", addon_patch], source)
        expected_changed.append("src/bodies/rapier_collision_object_impl.rs")
    if base_variant in ("ownership-repair", "boundary-repair", "production-repair"):
        run(["git", "apply", "--check", retirement_patch], source)
        run(["git", "apply", retirement_patch], source)
        expected_changed.append("src/servers/rapier_physics_server_impl.rs")
    if base_variant in ("boundary-repair", "production-repair"):
        for name in ("addon-0.35.2-query-view.patch", "addon-0.35.2-pending-capture-guard.patch"):
            candidate = apparatus / "patches" / name
            run(["git", "apply", "--check", candidate], source)
            run(["git", "apply", candidate], source)
        expected_changed.extend(boundary["addon_sources"])
    if base_variant == "production-repair":
        for name in production["patches"]:
            candidate = apparatus / "patches" / name
            run(["git", "apply", "--check", candidate], source)
            run(["git", "apply", candidate], source)
        expected_changed.extend(production["addon_sources"])
    run(["git", "diff", "--check"], source)
    changed = subprocess.check_output(["git", "diff", "--name-only"], cwd=source, text=True).splitlines()
    if sorted(changed) != sorted(set(expected_changed)):
        raise RuntimeError("Unexpected addon patch scope: " + repr(changed))
    retirement_source_sha = digest(retirement_source)
    shape_source_sha = digest(shape_source)
    archive = workspace / "rapier.crate"
    with urllib.request.urlopen(lock["crate_url"], timeout=60) as response:
        archive.write_bytes(response.read())
    if digest(archive) != lock["crate_sha256"]:
        raise RuntimeError("Wrong crate archive")
    with tarfile.open(archive) as bundle:
        bundle.extractall(workspace / "crate", filter="data")
    shutil.move(workspace / "crate" / "rapier2d-0.35.1", crate)
    join = crate / "src/pipeline/physics_pipeline/mod.rs"
    if digest(join) != lock["base_join_source_sha256"]:
        raise RuntimeError("Wrong original join source")
    run(["git", "init"], crate)
    run(["git", "apply", "--check", patch], crate)
    run(["git", "apply", patch], crate)
    for relative, blob in boundary["core_tag_sources"].items():
        verify_blob(crate, relative, blob)
    if base_variant in ("boundary-repair", "production-repair"):
        for name in ("rapier-0.35.1-ccd-invalidation.patch", "rapier-0.35.1-pending-island-guard.patch"):
            candidate = apparatus / "patches" / name
            run(["git", "apply", "--check", candidate], crate)
            run(["git", "apply", candidate], crate)
    if experimental_ccd:
        for relative, blob in experimental_ccd["core_sources"].items():
            verify_blob(crate, relative, blob)
        for name in experimental_ccd["patches"]:
            candidate = apparatus / "patches" / name
            run(["git", "apply", "--check", candidate], crate)
            run(["git", "apply", candidate], crate)
        for relative, expected in experimental_ccd["core_result_sha256"].items():
            if digest(crate / relative) != expected:
                raise RuntimeError("Experimental result differs from reviewed source: " + relative)
    patched = join.read_text(encoding="utf-8")
    # git apply follows checkout EOL policy; make candidate source identity
    # identical on Windows and Linux before hashing or compiling.
    join.write_text(patched, encoding="utf-8", newline="\n")
    if digest(join) != lock["patched_join_source_sha256"]:
        raise RuntimeError("Patched join differs from its canonical LF source hash")
    helper_start = patched.index("// CYBERSAND_BVH_JOIN_BEGIN")
    helper_end = patched.index("// CYBERSAND_BVH_JOIN_END")
    helper = patched[helper_start:helper_end]
    tests = patched[patched.index("#[cfg(all(test, feature = \"parallel\"))]"):patched.index("mod quarantine;")]
    upstream_lock = (source / "Cargo.lock").read_text(encoding="utf-8")
    if hashlib.sha256(upstream_lock.encode()).hexdigest() != lock["upstream_cargo_lock_sha256"]:
        raise RuntimeError("Wrong upstream Cargo.lock")
    upstream_packages = tomllib.loads(upstream_lock)["package"]
    # A path override changes only the rapier2d source identity, never a version.
    block = next(b for b in upstream_lock.split("[[package]]") if '\nname = "rapier2d"\n' in b)
    changed = re.sub(r'^(source|checksum) = .*\n', '', block, flags=re.MULTILINE)
    resolved_lock = upstream_lock.replace(block, changed)
    (source / "Cargo.lock").write_text(resolved_lock, encoding="utf-8", newline="\n")
    with (source / "Cargo.toml").open("a", encoding="utf-8") as stream:
        stream.write('\n[patch.crates-io]\nrapier2d = { path = ' + json.dumps(crate.as_posix()) + ' }\n')
    env = os.environ.copy()
    env.update(lock["release_overrides"])
    env["GDRUST_GODOT_BIN"] = str(args.godot.resolve())
    env["CARGO_BUILD_JOBS"] = "2"
    target_cache = args.target_cache.resolve() if args.target_cache else source / "target"
    if args.target_cache:
        if (target_cache == ROOT or ROOT in target_cache.parents or target_cache == output
                or output in target_cache.parents or target_cache in output.parents):
            raise RuntimeError("Cargo target cache must be outside the checkout and artifact output")
    env["CARGO_TARGET_DIR"] = str(target_cache)
    toolchain = "+" + lock["rust_toolchain"]
    run(["cargo", toolchain, "fetch", "--locked"], source, env)
    # Compile the exact helper and its regression tests in a minimal harness.
    # All harness registry versions/checksums must match the upstream Cargo.lock.
    harness = workspace / "join-regression"
    harness.mkdir()
    (harness / "src").mkdir()
    (harness / "src/lib.rs").write_text(helper + tests, encoding="utf-8")
    (harness / "Cargo.toml").write_text('[package]\nname="cybersand-bvh-regression"\nversion="0.0.0"\nedition="2024"\n[features]\ndefault=["parallel"]\nparallel=[]\n[dependencies]\nrayon="=1.12.0"\n', encoding="utf-8")
    run(["cargo", toolchain, "generate-lockfile", "--offline"], harness, env)
    harness_lock = tomllib.loads((harness / "Cargo.lock").read_text(encoding="utf-8"))
    for package in harness_lock["package"]:
        if "source" in package and package not in upstream_packages:
            raise RuntimeError("Regression harness drifted from upstream dependency lock: " + package["name"])
    regression = subprocess.run(["cargo", toolchain, "test", "--locked", "--", "--nocapture"], cwd=harness, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=300)
    (output / "join-regression.log").write_text(regression.stdout, encoding="utf-8")
    print(regression.stdout, flush=True)
    expected = 0  # Both variants MUST retain the selected cooperative join.
    if regression.returncode != expected:
        raise RuntimeError(f"Unexpected join regression outcome: {regression.returncode}, expected {expected}")
    run(["cargo", toolchain, "build", "--locked", "--release", "--features", ",".join(lock["features"])], source, env)
    if (source / "Cargo.lock").read_text(encoding="utf-8") != resolved_lock:
        raise RuntimeError("Addon dependency lock changed during compilation")
    core_probe_exit = None
    core_probe_variant = "boundary-repair" if base_variant == "production-repair" else base_variant
    if base_variant in ("selected-control", "boundary-repair", "production-repair"):
        # Use the same addon manifest, resolved graph, features, compiler and patched core.
        examples = source / "examples"
        examples.mkdir(exist_ok=True)
        shutil.copy2(apparatus / "core_boundary_probe.rs", examples / "cybersand_boundary_probe.rs")
        command = ["cargo", toolchain, "run", "--locked", "--release", "--features", ",".join(lock["features"]), "--example", "cybersand_boundary_probe", "--", core_probe_variant, str(output / "core-boundary.json")]
        with (output / "core-boundary.log").open("wb") as log:
            try:
                core_probe_exit = subprocess.run(command, cwd=source, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=600).returncode
            except subprocess.TimeoutExpired:
                core_probe_exit = 124
        if (source / "Cargo.lock").read_text(encoding="utf-8") != resolved_lock:
            raise RuntimeError("Core probe changed the dependency lock")
    windows = sys.platform == "win32"
    filename = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if windows else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
    binary = target_cache / "release" / ("godot_rapier.dll" if windows else "libgodot_rapier.so")
    shutil.copy2(binary, output / filename)
    if windows:
        shutil.copy2(target_cache / "release/godot_rapier.pdb", output / "godot_rapier.pdb")
    shutil.copy2(source / "Cargo.lock", output / "Cargo.lock")
    shutil.copy2(addon_patch, output / addon_patch.name)
    shutil.copy2(retirement_patch, output / retirement_patch.name)
    for name in boundary["patches"]:
        shutil.copy2(apparatus / "patches" / name, output / name)
    for name in production["patches"]:
        shutil.copy2(apparatus / "patches" / name, output / name)
    experimental_record = None
    if experimental_ccd:
        for name in experimental_ccd["patches"]:
            shutil.copy2(apparatus / "patches" / name, output / name)
        experimental_record = {
            "status": experimental_ccd["status"],
            "builder_sha256": digest(Path(__file__).resolve()),
            "applicability_sha256": digest(apparatus / "relative-ccd-applicability.json"),
            "patch_sha256": experimental_ccd["patch_sha256"],
            "core_result_sha256": {path: digest(crate / path) for path in experimental_ccd["core_sources"]},
            "baseline_manifest_sha256": digest(args.baseline_manifest),
            "baseline_source_sha": baseline["source_sha"],
            "baseline_source_tree": baseline["source_tree"],
            "baseline_runtime_sha256": {name: value for name, value in baseline["artifacts"].items()
                                        if name.endswith((".so", ".dll"))},
        }
        shutil.copy2(args.baseline_manifest, output / "experimental-baseline-rapier-build.json")
    if subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip() != build_source:
        raise RuntimeError("Repository source moved during the build")
    for relative, expected in frozen_inputs.items():
        if digest(ROOT / relative) != expected:
            raise RuntimeError("Build input changed during compilation: " + relative)
    manifest = {"schema_version": 1, "frozen_build_inputs": frozen_inputs,
                "experimental_relative_ccd": experimental_record,
                "source_tree": build_tree,
                "production_patches_applied": base_variant == "production-repair",
                "production_patch_sha256": {name: digest(apparatus / "patches" / name) for name in production["patches"]},
                "production_addon_result_sha256": {path: digest(source / path) for path in production["addon_sources"]},
                "production_applicability_sha256": digest(apparatus / "production-applicability.json"),
                "core_probe_variant": core_probe_variant, "source_sha": build_source,
                "core_probe_sha256": digest(apparatus / "core_boundary_probe.rs"),
                "core_probe_exit": core_probe_exit,
                "boundary_patches_applied": base_variant in ("boundary-repair", "production-repair"),
                "boundary_patch_sha256": {name: digest(apparatus / "patches" / name) for name in boundary["patches"]},
                "boundary_addon_result_sha256": {path: digest(source / path) for path in boundary["addon_sources"]},
                "boundary_core_result_sha256": {path: digest(crate / path) for path in boundary["core_tag_sources"]},
                "variant": args.variant, "platform": "windows" if windows else "linux", "build_inputs": lock,
                "addon_patch_blob": patch_blob, "addon_patch_sha256": digest(addon_patch),
                "addon_patch_applied": base_variant in ("shape-repair", "ownership-repair", "boundary-repair", "production-repair"),
                "retirement_patch_blob": retirement_blob, "retirement_patch_sha256": digest(retirement_patch),
                "retirement_patch_applied": base_variant in ("ownership-repair", "boundary-repair", "production-repair"),
                "retirement_base_source_blob": retirement_source_blob, "retirement_result_source_sha256": retirement_source_sha,
                "addon_base_source_blob": source_blob, "addon_result_source_sha256": shape_source_sha,
                "build_lock_sha256": digest(LOCK), "upstream_cargo_lock_sha256": hashlib.sha256(upstream_lock.encode()).hexdigest(),
                "resolved_cargo_lock_sha256": digest(source / "Cargo.lock"), "join_source_sha256": digest(join),
                "godot_version": godot_version, "godot_sha256": digest(args.godot.resolve()),
                "rustc": subprocess.check_output(["rustc", toolchain, "-Vv"], text=True),
                "join_regression_exit": regression.returncode,
                "artifacts": {p.name: digest(p) for p in output.iterdir() if p.is_file()}}
    (output / "rapier-build.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    if core_probe_exit not in (None, 0):
        raise RuntimeError("Raw core boundary witness failed; binary and negative log retained")


if __name__ == "__main__":
    main()
