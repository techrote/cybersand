#!/usr/bin/env python3
"""Explicit experimental CCD admission for the unchanged adversarial harness.

The backend source checkout and current application checkout are independently
identified. Production admission is never weakened or changed. Only the frozen
harness's existing disposable-runtime override receives this experimental build.
"""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
APPARATUS = "research/rapier-backend-repair-001"
HEX256 = re.compile(r"[0-9a-f]{64}\Z")


def load_admission(target):
    path = target / "tools/rapier_production/run_candidate_adversarial.py"
    committed = subprocess.check_output(["git", "show", "HEAD:" + path.relative_to(target).as_posix()], cwd=target)
    if path.read_bytes() != committed:
        raise ValueError("Uncommitted current application admission helper")
    spec = importlib.util.spec_from_file_location("experimental_ccd_base_admission", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def verify(base, source_root, target, manifest_path, expected_source, engine,
           build_workspace, baseline_workspace, baseline_path):
    require, digest, strict = base.require, base.digest, base.strict_json
    require(bool(base.SHA1.fullmatch(expected_source)), "Full backend source identity required")
    manifest_path, baseline_path = (p.resolve(strict=True) for p in (manifest_path, baseline_path))
    m, baseline = strict(manifest_path), strict(baseline_path)
    require(type(m.get("schema_version")) is int and m["schema_version"] == 1
            and m.get("variant") == "experimental-translated-ccd",
            "Only the explicit experimental CCD variant is admitted")
    require(m.get("source_sha") == expected_source and
            m.get("source_tree") == base.git(source_root, "rev-parse", expected_source + "^{tree}"),
            "Experimental backend source/tree mismatch")
    require(baseline.get("variant") == "production-repair" and not baseline.get("experimental_translated_ccd"),
            "Immutable reference must be the nonexperimental cumulative backend")
    platform = "windows" if sys.platform == "win32" else "linux" if sys.platform.startswith("linux") else "unsupported"
    require(platform != "unsupported" and m.get("platform") == baseline.get("platform") == platform,
            "Experimental/reference platform mismatch")
    for record in (m, baseline):
        require(type(record.get("schema_version")) is int and record["schema_version"] == 1
                and type(record.get("join_regression_exit")) is int and record["join_regression_exit"] == 0
                and type(record.get("core_probe_exit")) is int and record["core_probe_exit"] == 0
                and record.get("core_probe_variant") == "boundary-repair", "Unqualified core/join boundary")
        require(all(record.get(k) is True for k in ("addon_patch_applied", "retirement_patch_applied",
                "boundary_patches_applied", "production_patches_applied")), "Cumulative correction attribution")
        require(record.get("godot_version") == "4.7.stable.official.5b4e0cb0f" and
                record.get("godot_sha256") == digest(engine), "Selected engine identity mismatch")
        require(isinstance(record.get("rustc"), str) and "release: 1.98.0" in record["rustc"],
                "Selected compiler identity missing")
    experimental = m.get("experimental_translated_ccd")
    require(isinstance(experimental, dict) and experimental.get("status") == "EXPERIMENTAL_NOT_ADOPTED",
            "Missing explicit experimental disposition")
    current_source = base.git(source_root, "rev-parse", "HEAD")
    experiment_path = APPARATUS + "/experimental-ccd-applicability.json"
    experiment = json.loads(base.blob(source_root, expected_source, experiment_path))
    require(experiment.get("status") == "EXPERIMENTAL_NOT_ADOPTED" and
            experiment.get("core_version") == "0.35.1" and
            experiment.get("requires_variant") == "production-repair", "Experimental applicability mismatch")
    builder_path = APPARATUS + "/build_experimental.py"
    paths = base.source_inputs(source_root, expected_source, True) + [experiment_path, builder_path]
    paths += [APPARATUS + "/patches/" + base.safe_relative(name) for name in experiment["patches"]]
    inputs = {}
    for relative in sorted(set(paths)):
        built = base.blob(source_root, expected_source, relative)
        require(built == base.blob(source_root, current_source, relative)
                and built == (source_root / relative).read_bytes(), "Stale/uncommitted backend input: " + relative)
        inputs[relative] = hashlib.sha256(built).hexdigest()
    lock = strict(source_root / base.LOCK)
    require(m["build_inputs"] == baseline["build_inputs"] == lock and
            m["build_lock_sha256"] == inputs[base.LOCK] and lock["crate_version"] == "0.35.1"
            and lock["addon_tag"] == "v0.35.2", "Selected backend lock drift")
    identical = ("build_lock_sha256", "upstream_cargo_lock_sha256", "resolved_cargo_lock_sha256",
                 "join_source_sha256", "addon_patch_sha256", "retirement_patch_sha256",
                 "boundary_patch_sha256", "production_patch_sha256", "production_applicability_sha256",
                 "boundary_addon_result_sha256", "production_addon_result_sha256",
                 "boundary_core_result_sha256", "core_probe_sha256", "rustc", "godot_sha256")
    require(all(m.get(k) == baseline.get(k) for k in identical), "Experiment changed an undeclared baseline input")
    require(m["join_source_sha256"] == lock["patched_join_source_sha256"]
            and m["upstream_cargo_lock_sha256"] == lock["upstream_cargo_lock_sha256"], "Selected join/lock mismatch")
    production = strict(source_root / APPARATUS / "production-applicability.json")
    boundary = strict(source_root / APPARATUS / "patch-applicability.json")
    for record, key in ((production, "production_patch_sha256"), (boundary, "boundary_patch_sha256")):
        require(m[key] == {name: inputs[APPARATUS + "/patches/" + name] for name in record["patches"]},
                "Declared cumulative patch map mismatch")
    require(experimental.get("builder_sha256") == inputs[builder_path]
            and experimental.get("applicability_sha256") == inputs[experiment_path]
            and experimental.get("patch_sha256") == experiment["patch_sha256"] ==
            {name: inputs[APPARATUS + "/patches/" + name] for name in experiment["patches"]},
            "Experimental patch/applicability bytes differ")
    require(experimental.get("baseline_manifest_sha256") == digest(baseline_path)
            == digest(manifest_path.parent / "experimental-baseline-rapier-build.json"),
            "Immutable baseline manifest mismatch")
    require(experimental.get("baseline_source_sha") == baseline["source_sha"]
            and experimental.get("baseline_source_tree") == baseline["source_tree"], "Baseline source/tree mismatch")
    expected_runtime = {name: value for name, value in baseline["artifacts"].items() if name.endswith((".so", ".dll"))}
    require(experimental.get("baseline_runtime_sha256") == expected_runtime, "Baseline runtime pin mismatch")
    for root, record in ((manifest_path.parent, m), (baseline_path.parent, baseline)):
        require(isinstance(record.get("artifacts"), dict) and "Cargo.lock" in record["artifacts"],
                "Missing artifact inventory")
        for name, expected in record["artifacts"].items():
            require(Path(base.safe_relative(name)).name == name and bool(HEX256.fullmatch(expected)),
                    "Invalid artifact identity")
            require(digest(root / name) == expected, "Artifact bytes differ: " + name)
        require(digest(root / "Cargo.lock") == record["resolved_cargo_lock_sha256"], "Artifact graph mismatch")
    core_results = experimental.get("core_result_sha256")
    require(isinstance(core_results, dict) and set(core_results) == set(experiment["core_sources"]),
            "Missing or undeclared experimental core result")
    # Reapply the committed patch to the pinned baseline source privately. This
    # checks the result independently instead of trusting a plausible hash field.
    with tempfile.TemporaryDirectory(prefix="rapier-ccd-admission-") as temporary:
        copy = Path(temporary)
        for relative, expected_blob in experiment["core_sources"].items():
            base.safe_relative(relative)
            original = baseline_workspace / "rapier2d" / relative
            require(subprocess.check_output(["git", "hash-object", str(original)], cwd=source_root,
                                            text=True).strip() == expected_blob, "Baseline core source differs")
            destination = copy / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(original, destination)
        for name in experiment["patches"]:
            patch = source_root / APPARATUS / "patches" / name
            subprocess.run(["git", "apply", "--check", str(patch)], cwd=copy, check=True, capture_output=True)
            subprocess.run(["git", "apply", str(patch)], cwd=copy, check=True, capture_output=True)
        for relative, expected in core_results.items():
            require(bool(HEX256.fullmatch(expected)) and digest(copy / relative) == expected
                    == digest(build_workspace / "rapier2d" / relative), "Experimental resulting core differs")
    for mapping in ("boundary_addon_result_sha256", "production_addon_result_sha256"):
        require(all(digest(build_workspace / "addon" / relative) == expected for relative, expected in m[mapping].items()),
                "Built addon source differs")
    require(all(digest(build_workspace / "rapier2d" / relative) == expected
                for relative, expected in m["boundary_core_result_sha256"].items()), "Built base core differs")
    require(digest(build_workspace / "rapier2d/src/pipeline/physics_pipeline/mod.rs") == m["join_source_sha256"],
            "Built cooperative join differs")
    require(digest(build_workspace / "addon/Cargo.lock") == m["resolved_cargo_lock_sha256"], "Built dependency graph differs")
    name = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if platform == "windows"
            else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    library = manifest_path.parent / name
    require(name in m["artifacts"] and library.stat().st_size > 1024, "Incomplete experimental library")
    target_source = base.git(target, "rev-parse", "HEAD")
    return {"schema": "cybersand.rapier-experimental.translated-ccd-admission.v1",
            "candidate_source": target_source, "candidate_tree": base.git(target, "rev-parse", "HEAD^{tree}"),
            "backend_build_source": expected_source, "backend_build_tree": m["source_tree"],
            "backend_source_checkout": current_source, "backend_input_sha256": inputs,
            "variant": m["variant"], "platform": platform, "manifest_sha256": digest(manifest_path),
            "manifest": m, "runtime_path": "addons/godot-rapier2d/bin/" + name,
            "runtime_sha256": digest(library), "runtime_size": library.stat().st_size, "library": str(library),
            "production_admission": False, "accepted_runtime_publication": False, "owner_physical_acceptance": False,
            "scope": "Experimental backend over independently identified current application source; frozen corpus and controls unchanged"}


def main():
    parser = argparse.ArgumentParser(description=__doc__, add_help=False)
    parser.add_argument("--backend-source-root", type=Path, required=True)
    parser.add_argument("--build-workspace", type=Path, required=True)
    parser.add_argument("--baseline-workspace", type=Path, required=True)
    parser.add_argument("--baseline-manifest", type=Path, required=True)
    parser.add_argument("--target-root", type=Path, required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--admission-only", type=Path)
    args, remaining = parser.parse_known_args()
    target, source_root = (p.resolve(strict=True) for p in (args.target_root, args.backend_source_root))
    base = load_admission(target)
    admission = verify(base, source_root, target, args.rapier_build, args.expected_build_source, args.godot,
                       args.build_workspace.resolve(), args.baseline_workspace.resolve(), args.baseline_manifest)
    admission["adapter_source"] = base.git(source_root, "rev-parse", "HEAD")
    relative = Path(__file__).resolve().relative_to(source_root).as_posix()
    base.require(Path(__file__).read_bytes() == base.blob(source_root, admission["adapter_source"], relative),
                 "Uncommitted experimental admission adapter")
    admission["adapter_sha256"] = base.digest(Path(__file__))
    if args.admission_only is not None:
        args.admission_only.parent.mkdir(parents=True, exist_ok=True)
        with args.admission_only.open("x") as stream:
            json.dump({k: v for k, v in admission.items() if k != "library"}, stream, indent=2)
            stream.write("\n")
        return 0
    # Substitute only this separate wrapper's already-verified admission result.
    # The original production verifier and files remain unchanged.
    def experimental_override(root, manifest, source, engine):
        base.require(root == target and manifest.resolve() == args.rapier_build.resolve()
                     and source == args.expected_build_source and engine == args.godot.resolve(),
                     "Unexpected experimental admission request")
        return admission
    base.verify_build = experimental_override
    return base.main(["--target-root", str(target), "--rapier-build", str(args.rapier_build),
                      "--expected-build-source", args.expected_build_source, "--godot", str(args.godot)] + remaining)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print("EXPERIMENTAL CCD ADMISSION REFUSED:", error, file=sys.stderr)
        raise SystemExit(2)
