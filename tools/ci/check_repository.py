#!/usr/bin/env python3
"""Check current docs, dependency pins and published runtime identity."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
from check_docs import check as check_docs
from execution_policy import watchdog_seconds
from check_swarm_runtime import ARTIFACTS as SWARM_ARTIFACTS, check as check_swarm_runtime

ROOT = Path(__file__).resolve().parents[2]
GODOT = "4.7.stable.official.5b4e0cb0f"
GODOT_CPP = "101ae38034304346a46ea9ea84ae156d3e860496"
PRODUCTION_SCHEMA = "cybersand.rapier-production.runtime-provenance.v1"


def is_production_provenance(manifest):
    return (manifest.get("schema") == PRODUCTION_SCHEMA
            or str(manifest.get("kind", "")).startswith("source-matched-rapier-production-"))


def verify_production_provenance(root, manifest, platform, kind):
    """Keep cumulative Draft evidence separate from the frozen legacy formats."""
    directory = str(Path(__file__).resolve().parents[1] / "rapier_production")
    if directory not in sys.path:
        sys.path.insert(0, directory)
    import runtime_publication
    verify = (runtime_publication.verify_backend_provenance if kind == "backend"
              else runtime_publication.verify_native_provenance)
    try:
        verify(root, manifest, platform)
    except ValueError as error:
        return [platform + " production " + kind + " provenance: " + str(error)]
    return []

def digest(data):
    return hashlib.sha256(data).hexdigest()

def verify_runtime(root, manifest):
    errors = []
    platform = manifest.get("validated_platform", "runtime")
    # A development record needs the full two-platform build and compiler
    # checks in addition to ordinary retained byte verification below. It
    # cannot supply an application qualification or a publication claim.
    if manifest.get("schema") == "cybersand.stockworks.desktop-development.v1" or manifest.get("kind") == "desktop-development":
        directory = str(Path(__file__).resolve().parents[1] / "rapier_production")
        if directory not in sys.path:
            sys.path.insert(0, directory)
        import development_pair
        try:
            development_pair.verify(root, manifest, platform)
        except (KeyError, ValueError, TypeError, OSError, subprocess.SubprocessError) as error:
            errors.append(f"{platform} development source binding: {error}")
    inputs = manifest.get("source_inputs")
    if not isinstance(inputs, dict) or not inputs:
        return [platform + " provenance requires a nonempty source_inputs object"]
    for relative, expected in inputs.items():
        path = root / relative
        if not path.is_file() or digest(path.read_bytes().replace(b"\r\n", b"\n")) != expected:
            errors.append(platform + " requires rebuild for source input: " + relative)
    data = (root / manifest["artifact"]).read_bytes()
    if data.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
        expected = f"oid sha256:{manifest['sha256']}\nsize {manifest['size']}\n".encode()
        if expected not in data:
            errors.append(platform + " LFS pointer differs from published runtime provenance")
    elif digest(data) != manifest["sha256"] or len(data) != manifest["size"]:
        errors.append(platform + " bytes differ from published provenance")
    return errors

def verify_rapier_overrides(root, lock):
    """Verify the selected desktop backport without rewriting release identities."""
    overrides = lock.get("runtime_overrides", {})
    if not overrides:
        return []
    if set(overrides) != {"windows", "linux"}:
        return ["Rapier backport must identify both selected x86_64 desktop runtimes"]
    errors = []
    build_lock_path = root / "third_party/rapier-bvh-build.lock.json"
    build_lock = json.loads(build_lock_path.read_text(encoding="utf-8"))
    inputs = {"third_party/rapier-bvh-build.lock.json", build_lock["patch"],
              "tools/ci/build_rapier_bvh_candidate.py", ".github/workflows/rapier-bvh-build.yml"}
    filenames = {"windows": "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
                 "linux": "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"}
    for platform, filename in filenames.items():
        relative = f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json"
        if overrides[platform] != relative:
            errors.append("Unexpected Rapier provenance path for " + platform)
            continue
        manifest = json.loads((root / relative).read_text(encoding="utf-8"))
        if is_production_provenance(manifest):
            errors.extend(verify_production_provenance(root, manifest, platform, "backend"))
            continue
        build = manifest["build_record"]
        if (manifest.get("schema_version") != 1
                or manifest.get("artifact") != "godot/addons/godot-rapier2d/bin/" + filename
                or set(manifest["source_inputs"]) != inputs
                or build.get("schema_version") != 1 or build.get("godot_version") != GODOT
                or build.get("variant") != "patched" or build.get("platform") != platform
                or build.get("source_sha") != manifest.get("build_commit")
                or build.get("build_inputs") != build_lock
                or build.get("build_lock_sha256") != digest(build_lock_path.read_bytes())
                or build.get("join_source_sha256") != build_lock["patched_join_source_sha256"]
                or build.get("upstream_cargo_lock_sha256") != build_lock["upstream_cargo_lock_sha256"]
                or build.get("join_regression_exit") != 0
                or not build.get("resolved_cargo_lock_sha256")
                or build.get("resolved_cargo_lock_sha256") != build.get("artifacts", {}).get("Cargo.lock")
                or not build.get("rustc", "").startswith("rustc " + build_lock["rust_toolchain"] + " ")
                or build.get("artifacts", {}).get(filename) != manifest.get("sha256")
                or build_lock["patch_sha256"] != digest((root / build_lock["patch"]).read_bytes())):
            errors.append("Invalid selected Rapier backport provenance for " + platform)
        errors.extend(verify_runtime(root, manifest))
    return errors

def check(root, require_materialized=False, *, operation_deadline=None):
    deadline = time.monotonic() + watchdog_seconds("operation_seconds")
    if operation_deadline is not None:
        deadline = min(deadline, operation_deadline)
    def remaining():
        seconds = deadline - time.monotonic()
        if seconds <= 0:
            raise TimeoutError("Repository provenance exhausted its shared operation allowance")
        return seconds
    docs = check_docs(root)
    errors = list(docs["errors"])
    materialized, pointers = [], []
    try:
        remaining()
        def load(name):
            return json.loads((root / name).read_text(encoding="utf-8"))
        native = load("third_party/native-toolchain.lock.json")
        godot = load("third_party/godot-runtime.lock.json")
        rapier = load("godot/third_party/rapier2d.lock.json")
        if godot["godot_version"] != GODOT:
            errors.append("current Godot dependency differs from the approved pin")
        if rapier["rapier_tag"] != "v0.35.2":
            errors.append("current Rapier dependency differs from the approved pin")
        errors.extend(verify_rapier_overrides(root, rapier))
        if not any(a.get("name") == "godot-cpp" and a.get("version") == GODOT_CPP for a in native["artifacts"]):
            errors.append("current godot-cpp dependency differs from the approved pin")
        development = set()
        for manifest_name in ("runtime-provenance.json", "runtime-provenance.linux.json"):
            manifest = load("godot/addons/cybersand_native/" + manifest_name)
            platform = "linux" if manifest_name.endswith(".linux.json") else "windows"
            if manifest.get("kind") == "desktop-development":
                development.add(platform)
                if manifest.get("validated_platform") != platform:
                    errors.append("Mismatched native development record for " + platform)
            if is_production_provenance(manifest):
                errors.extend(verify_production_provenance(root, manifest, platform, "native"))
            else:
                errors.extend(verify_runtime(root, manifest))
        if development and development != {"windows", "linux"}:
            errors.append("Both native desktop development records are required")
        if (root / "godot/scripts/workbench_reciprocal_protocol.gd").is_file():
            errors.extend(check_swarm_runtime(root, require_materialized)["errors"])
        tracked = subprocess.check_output(["git", "-C", str(root), "ls-files", "godot/addons", "godot/tools"], text=True, timeout=remaining()).splitlines()
        for relative in tracked:
            if not (relative.endswith((".dll", ".so", ".dylib", ".wasm")) or ".framework/libgodot_rapier." in relative
                    or relative in SWARM_ARTIFACTS.values()):
                continue
            committed = subprocess.check_output(["git", "-C", str(root), "show", "HEAD:" + relative], timeout=remaining())
            match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", committed)
            if not match:
                errors.append("required runtime is not a committed LFS pointer: " + relative)
                continue
            data = (root / relative).read_bytes()
            if data == committed:
                pointers.append(relative)
                if require_materialized:
                    errors.append("runtime object is not materialized: " + relative)
            elif digest(data) == match[1].decode() and len(data) == int(match[2]):
                materialized.append(relative)
            else:
                errors.append("runtime differs from committed LFS identity: " + relative)
        for relative in ("THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md", "godot/.godot/.gdignore",
                         "godot/.godot/extension_list.cfg", "godot/.godot/global_script_class_cache.cfg",
                         "godot/addons/godot-rapier2d/LICENSE", "godot/addons/godot-rapier2d/THIRDPARTY.txt",
                         "godot/addons/cybersand_native/LICENSE-godot-cpp.md"):
            if not (root / relative).is_file():
                errors.append("required notice/bootstrap file missing: " + relative)
        remaining()
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as exc:
        errors.append("current provenance check failed: " + str(exc))
    return {"status": "failed" if errors else "passed", "scope": "current source/documentation and artifact identity",
            "documentation": docs, "materialized_runtime_files": materialized, "unmaterialized_runtime_files": pointers,
            "errors": errors, "limitations": ["Identity is not execution evidence; read the dated runtime acceptance report",
            "Retained vendor binaries and platform execution have separate dated provenance",
            "Historical M11 integrity is checked separately by check_m11_consistency.py"]}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--require-materialized", action="store_true")
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()
    result = check(args.root.resolve(), args.require_materialized)
    output = json.dumps(result, indent=2) + "\n"
    if args.json:
        args.json.write_text(output, encoding="utf-8")
    print(output, end="")
    return int(result["status"] != "passed")

if __name__ == "__main__":
    raise SystemExit(main())
