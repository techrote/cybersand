#!/usr/bin/env python3
"""Authenticate candidate backend/native overlays for the unchanged adversarial reader.

The target checkout keeps its committed runtimes. Only the disposable project
receives the verified candidate. This does not publish an accepted runtime.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
APPARATUS = "research/rapier-backend-repair-001"
LOCK = "third_party/rapier-bvh-build.lock.json"
SHA1 = re.compile(r"[0-9a-f]{40}\Z")
SHA256 = re.compile(r"[0-9a-f]{64}\Z")
VARIANTS = ("selected-control", "shape-repair", "ownership-repair", "boundary-repair", "production-repair")


def sha(data):
    return hashlib.sha256(data).hexdigest()


def digest(path):
    return sha(Path(path).read_bytes())


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def strict_json(path):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    def constant(value):
        raise ValueError("Nonfinite JSON: " + value)
    result = json.loads(Path(path).read_text(encoding="utf-8"), object_pairs_hook=pairs, parse_constant=constant)
    json.dumps(result, allow_nan=False)
    return result


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def safe_relative(value):
    require(isinstance(value, str) and bool(value) and "\\" not in value and "\0" not in value, "Invalid repository path")
    path = Path(value)
    require(not path.is_absolute() and not any(p in (".", "..") for p in path.parts) and path.as_posix() == value,
            "Unsafe repository path: " + value)
    return value


def blob(root, commit, relative):
    safe_relative(relative)
    return subprocess.check_output(["git", "-C", str(root), "show", commit + ":" + relative])


def source_inputs(root, source, production):
    paths = [LOCK, APPARATUS + "/build.py", APPARATUS + "/patch-applicability.json", APPARATUS + "/core_boundary_probe.rs"]
    lock = json.loads(blob(root, source, LOCK))
    paths.append(safe_relative(lock["patch"]))
    boundary = json.loads(blob(root, source, APPARATUS + "/patch-applicability.json"))
    names = ["addon-0.35.2-shape-replacement-ownership.patch", "addon-0.35.2-retired-object-shape-owners.patch"] + boundary["patches"]
    if production:
        paths.append(APPARATUS + "/production-applicability.json")
        names.extend(json.loads(blob(root, source, APPARATUS + "/production-applicability.json"))["patches"])
    paths.extend(APPARATUS + "/patches/" + safe_relative(name) for name in names)
    return sorted(set(paths))


def verify_build(root, manifest_path, expected_source, godot):
    require(bool(SHA1.fullmatch(expected_source)), "Build source must be a full lowercase commit")
    manifest_path = manifest_path.resolve(strict=True)
    m = strict_json(manifest_path)
    require(type(m.get("schema_version")) is int and m["schema_version"] == 1, "Unsupported backend manifest")
    require(m.get("source_sha") == expected_source, "Backend build-source mismatch")
    variant = m.get("variant")
    require(variant in VARIANTS, "Unsupported backend variant")
    build_tree = git(root, "rev-parse", expected_source + "^{tree}")
    if "source_tree" in m or variant == "production-repair":
        require(m.get("source_tree") == build_tree, "Backend build tree mismatch")
    platform = "windows" if sys.platform == "win32" else "linux" if sys.platform.startswith("linux") else "unsupported"
    require(m.get("platform") == platform and platform != "unsupported", "Backend platform mismatch")
    require(type(m.get("join_regression_exit")) is int and m["join_regression_exit"] == 0, "Cooperative join was not successfully qualified")
    if variant in ("selected-control", "boundary-repair", "production-repair"):
        require(type(m.get("core_probe_exit")) is int and m["core_probe_exit"] == 0, "Raw-core witness was not successfully executed")
    require(m.get("boundary_patches_applied") is (variant in ("boundary-repair", "production-repair")), "Boundary-patch attribution")
    require(m.get("addon_patch_applied") is (variant != "selected-control"), "Shape-patch attribution")
    require(m.get("retirement_patch_applied") is (variant in ("ownership-repair", "boundary-repair", "production-repair")), "Retirement-patch attribution")
    require(m.get("production_patches_applied", False) is (variant == "production-repair"), "Production-patch attribution")
    require(isinstance(m.get("rustc"), str) and "release:" in m["rustc"], "Compiler identity missing")
    require(m.get("godot_version") == "4.7.stable.official.5b4e0cb0f", "Wrong selected Godot version")
    require(m.get("godot_sha256") == digest(godot), "Engine differs from backend generation input")
    candidate = git(root, "rev-parse", "HEAD")
    inputs = {}
    for relative in source_inputs(root, expected_source, variant == "production-repair"):
        built, current = blob(root, expected_source, relative), blob(root, candidate, relative)
        require(built == current, "Backend build input differs from candidate source: " + relative)
        require((root / relative).read_bytes() == current, "Uncommitted backend build input: " + relative)
        inputs[relative] = sha(built)
    lock = strict_json(root / LOCK)
    require(m.get("build_inputs") == lock and m.get("build_lock_sha256") == inputs[LOCK], "Backend lock mismatch")
    require(m.get("join_source_sha256") == lock["patched_join_source_sha256"], "Cooperative join source mismatch")
    require(m.get("upstream_cargo_lock_sha256") == lock["upstream_cargo_lock_sha256"], "Upstream Cargo lock mismatch")
    for key, filename in (("addon_patch_sha256", "addon-0.35.2-shape-replacement-ownership.patch"),
                          ("retirement_patch_sha256", "addon-0.35.2-retired-object-shape-owners.patch")):
        require(m.get(key) == inputs[APPARATUS + "/patches/" + filename], "Backend patch hash mismatch: " + key)
    require(m.get("core_probe_sha256") == inputs[APPARATUS + "/core_boundary_probe.rs"], "Core probe input mismatch")
    boundary = strict_json(root / APPARATUS / "patch-applicability.json")
    require(m.get("boundary_patch_sha256") == {name: inputs[APPARATUS + "/patches/" + name] for name in boundary["patches"]}, "Boundary patch hashes")
    if variant == "production-repair":
        production = strict_json(root / APPARATUS / "production-applicability.json")
        expected = {name: inputs[APPARATUS + "/patches/" + name] for name in production["patches"]}
        require(m.get("production_patch_sha256") == expected == production["patch_sha256"], "Production patch hashes")
        require(m.get("production_applicability_sha256") == inputs[APPARATUS + "/production-applicability.json"], "Production applicability hash")
        require(m.get("core_probe_variant") == "boundary-repair", "Production backend must retain unchanged corrected-core oracle")
        results = m.get("production_addon_result_sha256")
        require(isinstance(results, dict) and set(results) == set(production["addon_sources"])
                and all(isinstance(x, str) and SHA256.fullmatch(x) for x in results.values()), "Production result hashes missing")
    name = "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if platform == "windows" else "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"
    library = manifest_path.parent / name
    artifacts = m.get("artifacts", {})
    require(isinstance(artifacts, dict) and name in artifacts and "Cargo.lock" in artifacts, "Missing build artifact inventory")
    for filename, expected in artifacts.items():
        require(Path(safe_relative(filename)).name == filename, "Build artifacts require flat filenames")
        require(isinstance(expected, str) and bool(SHA256.fullmatch(expected)), "Invalid artifact digest")
        require(digest(manifest_path.parent / filename) == expected, "Build artifact mismatch: " + filename)
    require(digest(manifest_path.parent / "Cargo.lock") == m.get("resolved_cargo_lock_sha256"), "Resolved Cargo lock mismatch")
    require(library.stat().st_size > 1024, "Backend artifact is incomplete or a pointer")
    return {"schema": "cybersand.rapier-production.runtime-admission.v1", "candidate_source": candidate,
            "candidate_tree": git(root, "rev-parse", "HEAD^{tree}"), "backend_build_source": expected_source,
            "backend_build_tree": build_tree,
            "backend_input_sha256": inputs, "variant": variant, "platform": platform,
            "manifest_sha256": digest(manifest_path), "manifest": m,
            "runtime_path": "addons/godot-rapier2d/bin/" + name,
            "runtime_sha256": digest(library), "runtime_size": library.stat().st_size,
            "library": str(library), "accepted_runtime_publication": False, "owner_physical_acceptance": False}


def committed_runtime(root, project, commit, relative):
    raw = blob(root, commit, "godot/" + safe_relative(relative))
    require(raw.startswith(b"version https://git-lfs.github.com/spec/v1\n"), "Expected committed runtime LFS pointer")
    fields = dict(line.split(" ", 1) for line in raw.decode().splitlines())
    expected = fields["oid"].split(":", 1)[1]
    require(digest(project / relative) == expected and (project / relative).stat().st_size == int(fields["size"]), "Unchanged runtime differs from committed bytes: " + relative)
    return {"sha256": expected, "size": int(fields["size"])}


def install_hooks(lab, target, admission, native_admission=None):
    original_verify, original_stage, original_write = lab.verify_lfs, lab.stage, lab.write_json
    overrides = {admission["runtime_path"]: admission}
    if native_admission is not None:
        require(native_admission["candidate_source"] == admission["candidate_source"]
                and native_admission["candidate_tree"] == admission["candidate_tree"],
                "Backend and native admissions describe different candidate sources")
        require(native_admission["runtime_path"] not in overrides, "Duplicate candidate runtime path")
        overrides[native_admission["runtime_path"]] = native_admission
    staged = set()
    retained = {}

    def stage(root, output):
        require(root.resolve() == target, "Unexpected target checkout")
        # Retained selected bytes remain independently bound to their original
        # pointers, even when both runtime paths receive candidate overlays.
        retained.update(original_verify(root, root / "godot", admission["candidate_source"]))
        project = original_stage(root, output)
        for runtime, record in overrides.items():
            destination = project / runtime
            # The historical stager may hardlink immutable selected bytes.
            # Unlink first so neither original runtime is truncated or edited.
            destination.unlink()
            shutil.copy2(record["library"], destination)
            require(digest(destination) == record["runtime_sha256"]
                    and destination.stat().st_size == record["runtime_size"], "Staged candidate changed")
        staged.add(project.resolve())
        original_write(output / "runtime-admission.json", dict(admission,
                       retained_runtime_references=retained,
                       native_candidate=native_admission))
        return project

    def verify(root, project, commit):
        require(root.resolve() == target and commit == admission["candidate_source"], "Unexpected candidate source during staging")
        if project.resolve() == (target / "godot").resolve():
            return original_verify(root, project, commit)
        require(project.resolve() in staged, "Unregistered disposable project")
        result = {}
        for relative in lab.runtime_paths():
            if relative not in overrides:
                result[relative] = committed_runtime(root, project, commit, relative)
            else:
                record = overrides[relative]
                path = project / relative
                require(digest(path) == record["runtime_sha256"] and path.stat().st_size == record["runtime_size"], "Candidate runtime changed after admission")
                result[relative] = {"sha256": record["runtime_sha256"], "size": record["runtime_size"],
                                    "candidate_override": True,
                                    "build_manifest_sha256": record["manifest_sha256"]}
                if relative == admission["runtime_path"]:
                    result[relative]["backend_build_source"] = admission["backend_build_source"]
                else:
                    result[relative]["native_build_source"] = record["manifest"]["source_commit"]
        return result

    def write(path, value):
        if isinstance(value, dict) and value.get("schema") == "cybersand.rapier-adversarial.identity.v1":
            value = dict(value, candidate_runtime_admission={k: v for k, v in admission.items() if k != "library"},
                         retained_runtime_references=dict(retained))
            if native_admission is not None:
                value["candidate_native_runtime_admission"] = {k: v for k, v in native_admission.items() if k != "library"}
        return original_write(path, value)

    lab.stage, lab.verify_lfs, lab.write_json = stage, verify, write
    return original_verify, original_stage, original_write


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, add_help=False)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--native-build", type=Path,
                        help="Explicit source-exact native candidate; retained native provenance is preserved")
    parser.add_argument("--target-root", type=Path, default=ROOT)
    parser.add_argument("--godot", required=True)
    args, remaining = parser.parse_known_args(argv)
    target = args.target_root.resolve(strict=True)
    godot = Path(shutil.which(args.godot) or args.godot).resolve(strict=True)
    admission = verify_build(target, args.rapier_build, args.expected_build_source, godot)
    native_admission = None
    if args.native_build is not None:
        import native_runtime
        native_admission = native_runtime.verify(target, args.native_build.resolve(strict=True), admission["platform"])
    sys.path.insert(0, str(ROOT / "tools/ci"))
    import run_rapier_adversarial as lab
    originals = install_hooks(lab, target, admission, native_admission)
    try:
        return lab.main(["--target-root", str(target), "--godot", str(godot)] + remaining)
    finally:
        lab.verify_lfs, lab.stage, lab.write_json = originals


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print("RAPIER CANDIDATE ADMISSION REFUSED:", error, file=sys.stderr)
        raise SystemExit(2)
