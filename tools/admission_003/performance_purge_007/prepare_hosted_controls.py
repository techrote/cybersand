#!/usr/bin/env python3
"""Materialize exact Windows qualification inputs from the authenticated 005 product.

This performs no application test, native build, source substitution, profile
promotion or original-gate acceptance. The original case adapters own execution.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import urllib.parse
import urllib.request
import zipfile

SOURCE = "cb372da107f94e37d151ad29543889fec035fc38"
TREE = "9d606375f66f302450c3b725839c341a6dc55152"
GODOT_TREE = "b6c50acd27c115ea18d8c56f998c42236b405fb6"
ARTIFACT = 16473380349
OUTER_SHA = "cdf3f72ed976088263c5d1889192a1ba6f9745b90d49e91379f6c96398618b46"
MEMBER = "packages/CYBERSAND-007-selected-007-Windows.zip"
INNER_SHA = "4f36154e39b34efca489192242af4789e74f9aa3043aac5a32ff8e351d13a1b7"
MANIFEST_SHA = "f62464f1d239dcc52c27e9363ecd01618143fc9d881fda47afc7caf7fb368d1d"
FROZEN_SOURCE = "fdcf4f6ae761a148efed41cd722ab8d75d6922cd"
FROZEN_PATH = "godot/shaders/material_palette.gdshader"
FROZEN_SHA = "d1e8e7d7a4a28ed600d89d10b4e8350d93d6710fa8c1ba8234e4c8856d2d6a2b"
RUNTIMES = (
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/tools/gentek_reciprocal.exe",
)
POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
ENGINE_URL = "https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip"

def require(value, message):
    if not value:
        raise ValueError(message)

def sha_stream(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()

def sha(path):
    with path.open("rb") as stream:
        return sha_stream(stream)

def git(repo, *arguments):
    return subprocess.check_output(["git", "-C", str(repo), *arguments], timeout=180)

class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        redirected = super().redirect_request(request, fp, code, message, headers, newurl)
        if redirected is not None and urllib.parse.urlsplit(request.full_url).netloc != urllib.parse.urlsplit(newurl).netloc:
            redirected.remove_header("Authorization")
        return redirected

def download(url, path, authenticated=False):
    headers = {"User-Agent": "cybersand007-exact-focused-inputs"}
    if authenticated:
        require(bool(os.environ.get("GITHUB_TOKEN")), "Read-only Actions token is missing")
        headers.update(Authorization="Bearer " + os.environ["GITHUB_TOKEN"],
                       Accept="application/vnd.github+json")
    request = urllib.request.Request(url, headers=headers)
    with urllib.request.build_opener(SafeRedirect).open(request, timeout=120) as response, path.open("xb") as target:
        shutil.copyfileobj(response, target, 1024 * 1024)


def install_inputs(repo, inputs, expected_receipt_sha):
    """Install only the original authenticated runtimes into an exact checkout."""
    require(re.fullmatch(r"[0-9a-f]{64}", expected_receipt_sha or "") is not None,
            "Expected producer receipt SHA is required")
    receipt_path = inputs / "qualification-inputs.json"
    require(sha(receipt_path) == expected_receipt_sha, "Shared input receipt differs from producer output")
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    require(receipt["status"] == "prepared_not_executed" and receipt["source"] == SOURCE
            and receipt["tree"] == TREE and receipt["godot_tree"] == GODOT_TREE
            and receipt["outer_sha256"] == OUTER_SHA and receipt["inner_sha256"] == INNER_SHA
            and receipt["source_manifest_sha256"] == MANIFEST_SHA
            and receipt["immutable_files_verified"] == 1920, "Input receipt custody differs")
    require(git(repo, "rev-parse", "HEAD").decode().strip() == SOURCE
            and git(repo, "rev-parse", "HEAD^{tree}").decode().strip() == TREE
            and git(repo, "rev-parse", "HEAD:godot").decode().strip() == GODOT_TREE,
            "Consumer source checkout differs")
    for name in RUNTIMES:
        pointer = POINTER.fullmatch(git(repo, "show", "HEAD:" + name))
        require(pointer is not None, "Consumer runtime pointer missing: " + name)
        source = inputs / "runtimes" / name
        row = receipt["materialized_runtimes"][name]
        require(row["sha256"] == pointer[1].decode() and row["bytes"] == int(pointer[2])
                and sha(source) == row["sha256"] and source.stat().st_size == row["bytes"],
                "Shared original runtime differs: " + name)
        target = repo / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    require(sha(inputs / "godot-4.7.zip") == receipt["engine_archive"]["sha256"],
            "Shared engine archive differs")
    require(sha(inputs / "frozen-p3.gdshader") == FROZEN_SHA, "Shared frozen P3 differs")
    for name, expected in receipt["engine_dependencies"].items():
        require(Path(name).name == name and "/" not in name and "\\" not in name
                and name.lower().endswith(".dll"), "Unsafe original engine dependency")
        require(sha(inputs / "godot-4.7" / name) == expected, "Original engine dependency differs: " + name)
    print(json.dumps({"status": "inputs_installed_not_executed", "source": SOURCE,
                      "producer_receipt_sha256": expected_receipt_sha, "runtimes": len(RUNTIMES)}))
    return 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--inputs", type=Path)
    parser.add_argument("--expected-receipt-sha")
    args = parser.parse_args()
    repo = args.repo.resolve(strict=True)
    if args.inputs is not None:
        require(args.output is None, "Choose input preparation or installation")
        return install_inputs(repo, args.inputs.resolve(strict=True), args.expected_receipt_sha)
    require(args.output is not None, "Preparation output is required")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    require(git(repo, "rev-parse", "HEAD").decode().strip() == SOURCE, "Qualification checkout source differs")
    require(git(repo, "rev-parse", "HEAD^{tree}").decode().strip() == TREE, "Qualification checkout tree differs")
    require(git(repo, "rev-parse", "HEAD:godot").decode().strip() == GODOT_TREE, "Qualification production tree differs")
    receipt = {"schema": "cybersand007.authenticated-focused-inputs.v1",
               "source": SOURCE, "tree": TREE, "godot_tree": GODOT_TREE,
               "artifact": ARTIFACT, "outer_sha256": OUTER_SHA, "inner_sha256": INNER_SHA,
               "source_manifest_sha256": MANIFEST_SHA,
               "native_build_performed": False, "application_execution": False,
               "physical_acceptance": False, "status": "preparing"}
    receipt_path = output / "qualification-inputs.json"
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    outer = output / "original005.zip"
    download(f"https://api.github.com/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip", outer, True)
    require(sha(outer) == OUTER_SHA, "Original 005 artifact SHA differs")
    inner = output / "selected-original005.zip"
    with zipfile.ZipFile(outer) as archive:
        require(archive.namelist().count(MEMBER) == 1, "Selected original member is missing or ambiguous")
        with archive.open(MEMBER) as src, inner.open("xb") as dst:
            shutil.copyfileobj(src, dst, 1024 * 1024)
    require(inner.stat().st_size == 103643779 and sha(inner) == INNER_SHA, "Selected original package differs")
    with zipfile.ZipFile(inner) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "Duplicate portable members")
        for name in names:
            path = PurePosixPath(name)
            require(not path.is_absolute() and ".." not in path.parts and "\\" not in name,
                    "Unsafe portable path")
        manifest_bytes = archive.read("PACKAGE.json")
        require(hashlib.sha256(manifest_bytes).hexdigest() == MANIFEST_SHA, "Original manifest differs")
        require(archive.read("PACKAGE.sha256").decode().strip() == MANIFEST_SHA, "Original manifest join differs")
        manifest = json.loads(manifest_bytes)
        require(manifest["source_commit"] == SOURCE and manifest["source_tree"] == TREE,
                "Original package belongs to another source")
        require(len(manifest["files_sha256"]) == 1920, "Original immutable inventory differs")
        for name, expected in manifest["files_sha256"].items():
            with archive.open(name) as stream:
                require(sha_stream(stream) == expected, "Original immutable file differs: " + name)
        require(archive.testzip() is None, "Original portable CRC failure")
        receipt["immutable_files_verified"] = len(manifest["files_sha256"])
        receipt["materialized_runtimes"] = {}
        for name in RUNTIMES:
            pointer = POINTER.fullmatch(git(repo, "show", "HEAD:" + name))
            require(pointer is not None, "Expected exact committed LFS pointer: " + name)
            data = archive.read(name)
            require(hashlib.sha256(data).hexdigest() == pointer[1].decode()
                    and len(data) == int(pointer[2]), "Original runtime differs from committed LFS: " + name)
            target = repo / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            retained = output / "runtimes" / name
            retained.parent.mkdir(parents=True, exist_ok=True)
            retained.write_bytes(data)
            receipt["materialized_runtimes"][name] = {
                "sha256": pointer[1].decode(), "bytes": len(data), "original_package_member": name}
        # Preserve any originally bundled MSVC dependencies alongside the
        # original official engine extraction. No changed or newly built DLLs.
        dependencies = output / "godot-4.7"
        dependencies.mkdir()
        receipt["engine_dependencies"] = {}
        for name in manifest["files_sha256"]:
            if "/" not in name and name.lower().endswith(".dll"):
                target = dependencies / name
                with archive.open(name) as src, target.open("xb") as dst:
                    shutil.copyfileobj(src, dst, 1024 * 1024)
                receipt["engine_dependencies"][name] = sha(target)
    frozen = git(repo, "show", FROZEN_SOURCE + ":" + FROZEN_PATH)
    require(hashlib.sha256(frozen).hexdigest() == FROZEN_SHA, "Frozen P3 shader differs")
    (output / "frozen-p3.gdshader").write_bytes(frozen)
    receipt["frozen_reference"] = {"source": FROZEN_SOURCE, "path": FROZEN_PATH,
                                   "sha256": FROZEN_SHA, "bytes": len(frozen)}
    engine_archive = output / "godot-4.7.zip"
    download(ENGINE_URL, engine_archive)
    # The unchanged Windows runner subsequently authenticates original SHA512,
    # exact console/runtime hashes and --version before any application test.
    receipt["engine_archive"] = {"path": str(engine_archive), "sha256": sha(engine_archive),
                                "original_sha512_admission": "required by original Windows runner"}
    receipt["status"] = "prepared_not_executed"
    receipt_path.write_text(json.dumps(receipt, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as stream:
            stream.write("receipt_sha=" + sha(receipt_path) + "\n")
    print(json.dumps({key: receipt[key] for key in ("status", "source", "immutable_files_verified", "native_build_performed")}))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
