#!/usr/bin/env python3
"""Build isolated desktop 0.36.1 candidates; never install into the game."""
from __future__ import annotations
import argparse
import difflib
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
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LOCK = json.loads((HERE / "lineage.json").read_text(encoding="utf-8"))
UP = LOCK["upstream"]
PLATFORM = "windows" if os.name == "nt" else "linux"

def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def blob(text):
    data = text.encode("utf-8")
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

def save(path, data):
    Path(path).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

def run(command, cwd, env=None, timeout=2700):
    args = [str(v) for v in command]
    print("+", subprocess.list2cmdline(args), flush=True)
    subprocess.run(args, cwd=cwd, env=env, timeout=timeout, check=True)

def output(command, cwd, env=None, timeout=60):
    return subprocess.check_output([str(v) for v in command], cwd=cwd, env=env,
                                   timeout=timeout, text=True).strip()

def download(url, destination, expected):
    with urllib.request.urlopen(url, timeout=120) as response, destination.open("wb") as target:
        shutil.copyfileobj(response, target)
    require(digest(destination) == expected, f"Download identity mismatch: {destination.name}")

def acquire_godot(work):
    pin = LOCK["godot"][PLATFORM]
    archive = work / pin["archive"]
    download("https://github.com/godotengine/godot-builds/releases/download/4.7-stable/" +
             pin["archive"], archive, pin["sha256"])
    target = work / "engine"
    target.mkdir()
    with zipfile.ZipFile(archive) as package:
        for name, expected in pin["members"].items():
            binary = target / name
            with package.open(name) as src, binary.open("wb") as dst:
                shutil.copyfileobj(src, dst)
            require(digest(binary) == expected, "Wrong Godot binary: " + name)
            binary.chmod(0o755)
    godot = target / pin["console"]
    require(output([godot, "--version"], work) == LOCK["toolchain"]["godot"], "Wrong Godot version")
    return godot

def replace_once(text, before, after):
    require(text.count(before) == 1, "Patch anchor must occur exactly once")
    return text.replace(before, after, 1)

def prepare_core(work, addon, evidence):
    archive = work / "rapier2d.crate"
    download("https://static.crates.io/crates/rapier2d/rapier2d-0.36.1.crate", archive,
             UP["core_crate_sha256"])
    with tarfile.open(archive) as package:
        package.extractall(work, filter="data")
    core = work / "rapier2d-0.36.1"
    mod = core / "src/pipeline/physics_pipeline/mod.rs"
    old = mod.read_text(encoding="utf-8")
    require(blob(old) == UP["core_join_blob"], "Wrong core join source")
    helper = (HERE / "cooperative-helper.rs").read_text(encoding="utf-8")
    updated = replace_once(old, "\nmod quarantine;\n", "\n" + helper + "\nmod quarantine;\n")
    updated = replace_once(updated, 'let task = rx.recv().expect("the deferred BVH optimization task died");',
                           "let task = receive_deferred_bvh(rx);")
    mod.write_text(updated, encoding="utf-8", newline="\n")
    (evidence / "cooperative-port.diff").write_text(
        "".join(difflib.unified_diff(old.splitlines(True), updated.splitlines(True),
                 fromfile="a/src/pipeline/physics_pipeline/mod.rs",
                 tofile="b/src/pipeline/physics_pipeline/mod.rs")), encoding="utf-8")
    run(["git", "init", core], work)
    for root, filename, key in [(core, "zero-dt-join.patch", "zero_dt_patch_blob"),
                                (addon, "compound-refresh.patch", "compound_patch_blob")]:
        patch = HERE / filename
        require(blob(patch.read_text(encoding="utf-8")) == LOCK["donors"][key], "Donor patch drift")
        run(["git", "apply", "--check", patch], root)
        run(["git", "apply", patch], root)
    return core, {"join_before_blob": blob(old), "join_after_sha256": digest(mod),
                  "zero_dt_source_sha256": digest(core / "src/pipeline/physics_pipeline/substep.rs"),
                  "compound_source_sha256": digest(addon / "src/bodies/rapier_collision_object_impl.rs")}

def prepare_lock(addon, core):
    path = addon / "Cargo.lock"
    upstream = path.read_text(encoding="utf-8")
    require(hashlib.sha256(upstream.encode()).hexdigest() == UP["cargo_lock_sha256"], "Upstream lock mismatch")
    packages = tomllib.loads(upstream)["package"]
    for name, version in UP["versions"].items():
        require(any(p["name"] == name and p["version"] == version for p in packages),
                f"Missing locked package: {name} {version}")
    blocks = upstream.split("[[package]]")
    indexes = [i for i, b in enumerate(blocks) if '\nname = "rapier2d"\n' in b and '\nversion = "0.36.1"\n' in b]
    require(len(indexes) == 1, "Ambiguous core lock entry")
    idx = indexes[0]
    blocks[idx] = re.sub(r"^(source|checksum) = .*\n", "", blocks[idx], flags=re.MULTILINE)
    resolved = "[[package]]".join(blocks)
    expected = [dict(p) for p in packages]
    target = next(p for p in expected if p["name"] == "rapier2d" and p["version"] == "0.36.1")
    require(target.pop("checksum") == UP["core_crate_sha256"], "Core crate checksum drift")
    target.pop("source")
    require(tomllib.loads(resolved)["package"] == expected, "Unexpected dependency changes")
    path.write_text(resolved, encoding="utf-8", newline="\n")
    manifest = addon / "Cargo.toml"
    original = manifest.read_text(encoding="utf-8")
    require("[patch.crates-io]" not in original, "Existing patch table requires review")
    manifest.write_text(original + '\n[patch.crates-io]\nrapier2d = { path = "../' +
                        core.name + '" }\n', encoding="utf-8", newline="\n")
    return resolved

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--work", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--profile", choices=("ordinary", "profiling"), required=True)
    args = parser.parse_args()
    work, evidence = args.work.resolve(), args.output.resolve()
    work.mkdir(parents=True, exist_ok=False)
    evidence.mkdir(parents=True, exist_ok=False)
    receipt = dict(schema=1, disposition="experimental-not-selected", status="incomplete",
                   source=output(["git", "rev-parse", "HEAD"], ROOT),
                   source_tree=output(["git", "rev-parse", "HEAD^{tree}"], ROOT),
                   profile=args.profile, platform=PLATFORM, upstream=UP,
                   inputs={p.name:digest(p) for p in HERE.iterdir() if p.is_file()})
    save(evidence / "build-receipt.json", receipt)
    try:
        godot = acquire_godot(work)
        addon = work / "addon"
        run(["git", "init", addon], work)
        run(["git", "config", "core.autocrlf", "false"], addon)
        run(["git", "remote", "add", "origin", UP["repository"]], addon)
        run(["git", "fetch", "--depth=1", "origin", UP["commit"]], addon)
        run(["git", "checkout", "--detach", "FETCH_HEAD"], addon)
        require(output(["git", "rev-parse", "HEAD"], addon) == UP["commit"], "Wrong addon commit")
        core, changes = prepare_core(work, addon, evidence)
        resolved = prepare_lock(addon, core)
        receipt["patch_results"] = changes
        save(evidence / "build-receipt.json", receipt)
        env = dict(os.environ, GDRUST_GODOT_BIN=str(godot), CARGO_BUILD_JOBS="2",
                   CARGO_INCREMENTAL="0")
        toolchain = "+" + LOCK["toolchain"]["rust"]
        features = "serde-serialize,parallel,single-dim2,api-custom,register-docs"
        if args.profile == "profiling":
            features += ",profiling"
        receipt.update(features=features.split(","), rustc=output(["rustc", toolchain, "-Vv"], addon),
                       godot=output([godot, "--version"], work))
        run(["cargo", toolchain, "fetch", "--locked"], addon, env)
        (evidence / "feature-tree.txt").write_text(
            output(["cargo", toolchain, "tree", "--locked", "-e", "features", "--features", features],
                   addon, env, 180) + "\n", encoding="utf-8")
        # The test harness uses the exact helper/tests and the upstream dependency graph.
        harness = work / "join-regression"
        (harness / "src").mkdir(parents=True)
        (harness / "src/lib.rs").write_text((HERE / "cooperative-helper.rs").read_text(),
                                          encoding="utf-8")
        (harness / "Cargo.toml").write_text('[package]\nname="migration-join-regression"\n'
            'version="0.0.0"\nedition="2024"\n[features]\ndefault=["parallel"]\nparallel=[]\n'
            '[dependencies]\nrayon="=1.12.0"\n', encoding="utf-8")
        run(["cargo", toolchain, "generate-lockfile", "--offline"], harness, env)
        allowed = tomllib.loads(resolved)["package"]
        require(all(p in allowed for p in tomllib.loads((harness / "Cargo.lock").read_text())["package"]
                    if "source" in p), "Join harness dependency drift")
        with (evidence / "join-tests.log").open("wb") as log:
            test = subprocess.run(["cargo", toolchain, "test", "--locked", "--", "--nocapture"],
                    cwd=harness, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=300)
        require(test.returncode == 0, "Cooperative join regression failed")
        receipt["join_tests_exit"] = test.returncode
        save(evidence / "build-receipt.json", receipt)
        run(["cargo", toolchain, "build", "--locked", "--release", "--no-default-features",
             "--features", features], addon, env)
        require((addon / "Cargo.lock").read_text(encoding="utf-8") == resolved, "Build changed lock")
        binary = addon / "target/release" / ("godot_rapier.dll" if PLATFORM == "windows" else "libgodot_rapier.so")
        shutil.copy2(binary, evidence / binary.name)
        shutil.copy2(addon / "Cargo.lock", evidence / "Cargo.lock")
        shutil.copy2(addon / "Cargo.toml", evidence / "Cargo.toml")
        if (addon / "LICENSE").exists():
            shutil.copy2(addon / "LICENSE", evidence / "RAPIER-LICENSE")
        receipt.update(status="built-not-qualified", godot_binary=str(godot), binary=binary.name,
                       binary_sha256=digest(evidence / binary.name),
                       resolved_lock_sha256=digest(evidence / "Cargo.lock"))
    except BaseException as error:
        receipt.update(status="failed", error=repr(error))
        raise
    finally:
        save(evidence / "build-receipt.json", receipt)

if __name__ == "__main__":
    main()
