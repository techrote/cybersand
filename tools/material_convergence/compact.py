#!/usr/bin/env python3
"""Additive ordinary evaluator derived from the unchanged engineering ZIP.

The complete raw parent inventory is checked before canonical source inputs.
The retained desktop verifier owns offline integrity. This layout changes no
native bytes, qualification gates or full engineering-package launchers.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import tempfile
import zipfile
import publication as pub

ROOT = pub.ROOT
MANIFEST = "candidate-manifest.json"
MISSION = "MATERIAL-RENAISSANCE-ADMISSION-CLOSURE-003"
OWNER = "tools/material_convergence/compact_owner.ps1"
GUIDE = "docs/audits/material-renaissance-admission-closure-003/compact-owner-evaluator.md"
PARENT = "qualification/engineering-package-manifest.json"
CANDIDATE = "qualification/candidate/" + pub.custody.MANIFEST
NATIVE = pub.custody.RUNTIMES["windows"]
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
VERIFIER = "tools/acceptance/gentek80_owner.ps1"
ROOT_FILES = frozenset(("Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe",
    "Godot-COPYRIGHT.txt", "Godot-LICENSE.txt", "vcruntime140.dll", "vc-runtime-provenance.json",
    "Microsoft-Visual-C-Runtime-LICENSE.docx", "Microsoft-Visual-Studio-2022-LICENSE.docx"))
SOURCE_FILES = frozenset((OWNER, GUIDE, VERIFIER, "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
    "docs/operations/gentek80-physical-owner-acceptance.md", "third_party/godot-runtime.lock.json",
    "third_party/native-toolchain.lock.json", "third_party/rapier-bvh-build.lock.json",
    "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch"))
GENERATED = frozenset((PARENT, "source-built-candidate-provenance.json", "Open Workbench.cmd",
    "Verify and Open Workbench.cmd", "READ-ME.md", "OWNER-ACCEPTANCE.md"))


def safe_name(name):
    pub.custody.require(isinstance(name, str) and bool(name), "Nonempty member required")
    path = PurePosixPath(name)
    pub.custody.require(str(path) == name and bool(path.parts) and not path.is_absolute() and
        all(part not in (".", "..") and not part.endswith((".", " ")) and
            not re.match(r"(?i)^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)", part) for part in path.parts) and
        not re.search(r'[\\:\x00-\x1f\x7f<>"|?*]', name), "Unsafe compact member: " + name)


def layout(inventory):
    pub.custody.require(isinstance(inventory, dict) and inventory, "Complete engineering inventory required")
    result = {}
    for original, digest in inventory.items():
        safe_name(original)
        pub.custody.require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest), "Invalid parent member hash")
        target = None
        if original in ROOT_FILES or original in (CANDIDATE, "qualification/candidate/toolchain.txt"):
            target = original
        elif original.startswith("source/"):
            relative = original.removeprefix("source/")
            if relative in SOURCE_FILES or relative.startswith(("godot/", "examples/worldgen/", "materials/")):
                target = relative
                if "/bin/" in relative and relative not in (NATIVE, RAPIER): target = None
                if relative == "godot/addons/cybersand_native/runtime-provenance.json":
                    target = "godot/addons/cybersand_native/retained-runtime-provenance.reference.json"
        if target is not None:
            pub.custody.require(target not in result and target not in GENERATED, "Overlapping compact member")
            result[target] = original
    mandatory = ROOT_FILES | SOURCE_FILES | {NATIVE, RAPIER, CANDIDATE, "godot/project.godot",
        "materials/catalogue/catalogue.json", "examples/worldgen/gen007-deepworks.json",
        "examples/worldgen/gen007-qualification.json"}
    pub.custody.require(mandatory.issubset(result), "Missing compact dependencies: " + ", ".join(sorted(mandatory - result.keys())))
    pub.custody.require(len({name.casefold() for name in result}) == len(result), "Case-conflicting compact members")
    return dict(sorted(result.items()))


def launcher(source):
    return ('@echo off\r\nsetlocal\r\ncd /d "%~dp0"\r\nset "material_probe="\r\n'
        'if /i "%~1"=="--qualification" set "material_probe=-QualificationProbe"\r\n'
        'if not "%~1"=="" if not defined material_probe exit /b 2\r\n'
        '"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoLogo -NoProfile '
        '-ExecutionPolicy Bypass -File "%~dp0' + OWNER.replace("/", "\\") + '" '
        '-PackageRoot "%~dp0." -ExpectedSource ' + source + ' %material_probe%\r\n'
        'set "material_exit=%errorlevel%"\r\n'
        'if not "%material_exit%"=="0" if not defined material_probe pause\r\n'
        'exit /b %material_exit%\r\n').encode()


def proof(candidate, digest):
    return {"source_commit": candidate["source_commit"], "source_tree": candidate["source_tree"],
        "sha256": candidate["native_sha256"], "original_material_candidate": CANDIDATE,
        "original_material_candidate_sha256": digest,
        "scope": "Desktop verifier view; unchanged original material candidate owns full build custody."}


def files(root):
    result = {}
    for path in sorted(root.rglob("*")):
        pub.custody.require(not path.is_symlink(), "Compact payload cannot contain aliases")
        if path.is_file() and path != root / MANIFEST:
            name = path.relative_to(root).as_posix()
            safe_name(name)
            result[name] = pub.custody.sha(path)
    return result


def verify(root, source=None):
    value = pub.read(root / MANIFEST)
    source = source or value.get("source_commit")
    pub.custody.require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source), "Full compact source required")
    pub.custody.require(value.get("schema") == 1 and value.get("mission") == MISSION and
        value.get("owner_acceptance") == "HOLD" and value.get("source_commit") == source and
        value.get("godot_version") == pub.custody.VERSION and value.get("runtime_publication_eligible") is False and
        value.get("engineering_package_required_for_qualification") is True, "Compact source or disposition changed")
    pub.custody.require(value.get("files_sha256") == files(root), "Compact inventory changed")
    parent, candidate = pub.read(root / PARENT), pub.read(root / CANDIDATE)
    selected = layout(parent["files_sha256"])
    pub.custody.require(value.get("parent_members") == selected and
        set(value["files_sha256"]) == set(selected) | GENERATED, "Compact dependency closure changed")
    pub.custody.require(parent.get("source_commit") == candidate.get("source_commit") == source and
        parent.get("source_tree") == candidate.get("source_tree") == value.get("source_tree") and
        parent.get("native_sha256") == candidate.get("native_sha256") == value.get("native_sha256") and
        candidate.get("platform") == "windows" and candidate.get("artifact") == NATIVE, "Original candidate identity differs")
    relation = value.get("engineering_archive", {})
    pub.custody.require(re.fullmatch(r"[0-9a-f]{64}", relation.get("sha256", "")) and
        relation.get("manifest_sha256") == pub.custody.sha(root / PARENT), "Original engineering identity changed")
    for target, original in selected.items():
        pub.custody.require(pub.custody.sha(root / target) == parent["files_sha256"][original], "Raw parent member changed: " + target)
        key = original.removeprefix("source/")
        if original.startswith("source/") and key in candidate["execution_inputs"]:
            content, path = (root / target).read_bytes(), Path(key)
            if path.suffix in pub.custody.TEXT_SUFFIXES or path.name in pub.custody.TEXT_FILENAMES:
                content = content.replace(b"\r\n", b"\n")
            pub.custody.require(hashlib.sha256(content).hexdigest() == candidate["execution_inputs"][key], "Canonical source input changed: " + key)
    pub.custody.require(pub.custody.sha(root / NATIVE) == candidate["native_sha256"] and
        (root / NATIVE).stat().st_size == candidate["native_bytes"] and pub.custody.binary_kind(root / NATIVE, "windows"), "Native bytes changed")
    pub.custody.require(pub.read(root / "source-built-candidate-provenance.json") == proof(candidate, pub.custody.sha(root / CANDIDATE)), "Desktop view changed")
    for name in ("Open Workbench.cmd", "Verify and Open Workbench.cmd"):
        pub.custody.require((root / name).read_bytes() == launcher(source), "Shipped launcher changed")
    for name in ("READ-ME.md", "OWNER-ACCEPTANCE.md"):
        pub.custody.require((root / name).read_bytes() == (root / GUIDE).read_bytes(), "Committed guide changed")
    return value


def build(archive, archive_sha, manifest_sha, source, output):
    pub.custody.require(not output.exists(), "Choose a fresh compact directory")
    initial = pub.custody.source_identity(ROOT)
    pub.custody.require(initial["source_commit"] == source, "Use the exact clean source")
    raw_review = pub.evaluator.verify_archive_payload(archive, archive_sha, source, manifest_sha)
    with zipfile.ZipFile(archive) as zipped, tempfile.TemporaryDirectory(prefix="material-compact-") as temporary:
        parent_bytes = zipped.read(pub.evaluator.MANIFEST)
        parent = json.loads(parent_bytes)
        selected = layout(parent["files_sha256"])
        candidate_directory = Path(temporary)
        candidate = json.loads(zipped.read(CANDIDATE))
        names = [pub.custody.MANIFEST, Path(NATIVE).name]
        if "toolchain_sha256" in candidate: names.append("toolchain.txt")
        for name in names:
            (candidate_directory / name).write_bytes(zipped.read("qualification/candidate/" + name))
        candidate = pub.custody.verify(ROOT, candidate_directory, "windows")
        pub.verify_archive_source_inputs(zipped, parent, candidate, pub.custody)
        output.mkdir(parents=True)
        for target, original in selected.items():
            path = output / target
            path.parent.mkdir(parents=True, exist_ok=True)
            with zipped.open(original) as reader, path.open("xb") as writer: shutil.copyfileobj(reader, writer)
        (output / PARENT).write_bytes(parent_bytes)
        pub.custody.write(output / "source-built-candidate-provenance.json", proof(candidate, pub.custody.sha(output / CANDIDATE)))
        for name in ("Open Workbench.cmd", "Verify and Open Workbench.cmd"): (output / name).write_bytes(launcher(source))
        for name in ("READ-ME.md", "OWNER-ACCEPTANCE.md"): (output / name).write_bytes((output / GUIDE).read_bytes())
        pub.custody.write(output / MANIFEST, {"schema": 1, "mission": MISSION, "source_commit": source,
            "source_tree": candidate["source_tree"], "native_sha256": candidate["native_sha256"],
            "godot_version": pub.custody.VERSION, "owner_acceptance": "HOLD", "disposition": "Draft/HOLD",
            "runtime_publication_eligible": False, "engineering_package_required_for_qualification": True,
            "launcher": "Open Workbench.cmd", "parent_members": selected,
            "engineering_archive": {"sha256": archive_sha, "bytes": archive.stat().st_size,
                "manifest_sha256": manifest_sha, "raw_revalidation": raw_review},
            "source_authoring_and_benchmarks": "Use the unchanged complete engineering evaluator.",
            "execution_status": "BOTH_ACTUAL_WINDOWS_CONSUMERS_PENDING", "physical_owner_acceptance": False,
            "files_sha256": files(output)})
    pub.custody.require(pub.custody.sha(archive) == archive_sha and pub.custody.source_identity(ROOT) == initial, "Original archive/source changed")
    return verify(output, source)


def verify_archive(archive, expected_sha, source):
    pub.custody.require(archive.is_file() and not archive.is_symlink() and pub.custody.sha(archive) == expected_sha, "Compact archive changed")
    with zipfile.ZipFile(archive) as zipped:
        pub.evaluator.safe_members(zipped)
        names = [item.filename for item in zipped.infolist() if not item.is_dir()]
        for name in names: safe_name(name)
        pub.custody.require(len({name.casefold() for name in names}) == len(names), "Case-conflicting ZIP")
        raw = zipped.read(MANIFEST)
        value = json.loads(raw)
        pub.custody.require(value.get("source_commit") == source and set(names) == set(value["files_sha256"]) | {MANIFEST}, "ZIP inventory/source changed")
        for name, expected in value["files_sha256"].items():
            with zipped.open(name) as member: digest = hashlib.file_digest(member, "sha256").hexdigest()
            pub.custody.require(digest == expected, "ZIP raw member changed: " + name)
    return {"archive_sha256": expected_sha, "archive_bytes": archive.stat().st_size, "source_commit": source,
        "manifest_sha256": hashlib.sha256(raw).hexdigest(), "payload_files": len(names) - 1, "status": "passed"}


def seal(output, archive):
    value = verify(output)
    sidecar = archive.with_suffix(".identity.json")
    pub.custody.require(not archive.exists() and not sidecar.exists() and archive.suffix == ".zip" and
        not archive.resolve().is_relative_to(output.resolve()), "Choose a fresh ZIP outside payload")
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zipped:
        for name in [MANIFEST, *value["files_sha256"]]: zipped.write(output / name, name)
    result = verify_archive(archive, pub.custody.sha(archive), value["source_commit"])
    pub.custody.require(verify(output) == value, "Payload changed during sealing")
    pub.custody.write(sidecar, {**result, "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
        "execution_status": "BOTH_ACTUAL_WINDOWS_CONSUMERS_PENDING"})
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "verify", "seal"))
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--archive", type=Path)
    for key in ("archive-sha256", "manifest-sha256", "source-sha"): parser.add_argument("--" + key)
    args = parser.parse_args()
    if args.command == "build":
        pub.custody.require(all((args.archive, args.archive_sha256, args.manifest_sha256, args.source_sha)), "Exact engineering identity required")
        result = build(args.archive, args.archive_sha256, args.manifest_sha256, args.source_sha, args.output)
    elif args.command == "seal":
        pub.custody.require(args.archive is not None, "ZIP path required")
        result = seal(args.output, args.archive)
    else: result = verify(args.output, args.source_sha)
    print(json.dumps({key: result.get(key) for key in ("source_commit", "archive_sha256", "payload_files")}))


if __name__ == "__main__": main()
