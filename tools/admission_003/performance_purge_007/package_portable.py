#!/usr/bin/env python3
"""Assemble an explicitly experimental, source-exact Windows comparison arm.

This is the owner's early playable route. It does not use or relax the existing
qualified-publication packager: no qualification, publication or merge receipt
is asserted. Delivered runtime bytes must match the source's committed pointers
and original manifests. Subsequent Windows execution is a separate receipt.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tarfile
import zipfile

HERE = Path(__file__).resolve().parent
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
CLI = "godot/tools/gentek_reciprocal.exe"
ENGINE = {
    "Godot_v4.7-stable_win64.exe": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
    "Godot_v4.7-stable_win64_console.exe": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
}
POINTER = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
BOOTSTRAP = {"godot/.godot/.gdignore", "godot/.godot/extension_list.cfg", "godot/.godot/global_script_class_cache.cfg"}


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path: Path, value) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def git(repo: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(repo), *args], env={**os.environ, "GIT_LFS_SKIP_SMUDGE": "1"}, timeout=180)


def source_payload(repo: Path, source: str):
    # No historical evidence archives, unrelated native campaigns or host caches.
    names = ["godot", "examples/worldgen", "materials/catalogue/generated", "third_party",
             "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md", "README.md",
             "docs/operations/workbench-water-lab.md", "docs/reference/configuration-reference.md"]
    raw = git(repo, "-c", "core.autocrlf=false", "-c", "core.eol=lf", "archive", source, "--", *names)
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        for entry in archive:
            if not entry.isfile():
                continue
            path = PurePosixPath(entry.name)
            if path.is_absolute() or ".." in path.parts:
                raise ValueError("Unsafe Git archive member")
            if entry.name.startswith("godot/.godot/") and entry.name not in BOOTSTRAP:
                continue
            if entry.name.endswith(".import") or ("/bin/" in entry.name and entry.name not in (NATIVE, RAPIER)):
                continue
            if entry.name in ("godot/tools/gentek_reciprocal", "godot/tools/swarm004-runtime.linux.json"):
                continue
            yield entry.name, archive.extractfile(entry).read()


def hydrate(data: bytes, path: str, args) -> tuple[bytes, dict | None]:
    pointer = POINTER.fullmatch(data)
    if pointer is None:
        return data, None
    digest, size = pointer[1].decode(), int(pointer[2])
    if path == NATIVE and getattr(args, "verified_native_overlay", None):
        overlay = args.verified_native_overlay["receipt"]
        return args.native.read_bytes(), {"sha256": overlay["sha256"], "bytes": overlay["bytes"],
                                          "committed_pointer": False, "original_pointer_sha256": digest,
                                          "explicit_producer_overlay": True}
    direct = {NATIVE: args.native, RAPIER: args.rapier, CLI: args.cli}
    candidates = [direct[path]] if path in direct else []
    for root in args.hydrate_root:
        candidates += [root / path, root / ".git/lfs/objects" / digest[:2] / digest[2:4] / digest]
    for candidate in candidates:
        if candidate is not None and candidate.is_file() and candidate.stat().st_size == size and sha(candidate) == digest:
            return candidate.read_bytes(), {"sha256": digest, "bytes": size, "committed_pointer": True}
    raise ValueError("Exact committed LFS object unavailable: " + path + " " + digest)


def stage_engine(archive_path: Path, output: Path, *, notices: Path | None = None,
                 vc_runtime: Path | None = None) -> dict:
    receipts = {}
    with zipfile.ZipFile(archive_path) as archive:
        for name, expected in ENGINE.items():
            with archive.open(name) as source, (output / name).open("xb") as target:
                shutil.copyfileobj(source, target)
            if sha(output / name) != expected:
                raise ValueError("Pinned Godot executable differs: " + name)
            receipts[name] = {"sha256": expected, "bytes": (output / name).stat().st_size}
        names = ["Godot-LICENSE.txt", "Godot-COPYRIGHT.txt", "vcruntime140.dll", "vc-runtime-provenance.json",
                 "Microsoft-Visual-C-Runtime-LICENSE.docx", "Microsoft-Visual-Studio-2022-LICENSE.docx"]
        for name in names:
            if name.startswith("Godot-") and notices is not None:
                shutil.copyfile(notices / name.removeprefix("Godot-"), output / name)
            elif not name.startswith("Godot-") and vc_runtime is not None:
                shutil.copyfile(vc_runtime / name, output / name)
            else:
                (output / name).write_bytes(archive.read(name))
    for name, expected in {"Godot-LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
                           "Godot-COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"}.items():
        if sha(output / name) != expected:
            raise ValueError("Pinned Godot licence notice differs: " + name)
    runtime = json.loads((output / "vc-runtime-provenance.json").read_text(encoding="utf-8-sig"))
    for name, expected in runtime["files_sha256"].items():
        if sha(output / name) != expected:
            raise ValueError("Bundled Visual C runtime/licence differs: " + name)
    return receipts


def source_input_equivalence(repo: Path, source: str, record: dict, kind: str) -> dict:
    expected = dict(record.get("source_inputs", record.get("native_definition_inputs_sha256", {})))
    if not expected:
        raise ValueError("Original input inventory is missing: " + kind)
    # Derive the complete native implementation inventory from the selected tree,
    # including new files; matching only the old inventory would miss additions.
    if kind == "native":
        suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
        names = git(repo, "ls-tree", "-r", "--name-only", source, "--", "native/include", "native/src", "godot/native_extension").decode().splitlines()
        actual_names = {name for name in names if Path(name).suffix in suffixes}
        if actual_names != set(expected):
            raise ValueError("Native implementation inventory differs from compiled source")
    build = record.get("build_record", record)
    if kind == "native":
        expected.update(build.get("build_inputs", {}))
    custody_receipt = None
    if kind == "native" and record.get("build_custody"):
        # Exact original producer receipt, authenticated by the immutable runtime
        # manifest. Bind the whole compiled-input scope, including added files.
        custody_file = HERE / "native-inputs" / (record["sha256"] + ".json")
        custody_digest = record["build_custody"]["files_sha256"]["native-input-custody.json"]
        if not custody_file.is_file() or sha(custody_file) != custody_digest:
            raise ValueError("Original complete native build custody unavailable")
        custody = json.loads(custody_file.read_text())
        if custody["native_sha256"] != record["sha256"] or custody["source_commit"] != record["build_commit"]:
            raise ValueError("Original complete native build custody identity differs")
        scoped = set(git(repo, "ls-tree", "-r", "--name-only", source, "--", *custody["scopes"]).decode().splitlines())
        if scoped != set(custody["inputs"]):
            raise ValueError("Complete native build input inventory changed")
        expected.update({name: item["sha256"] for name, item in custody["inputs"].items()})
        custody_receipt = {"sha256": custody_digest, "input_count": len(scoped),
                           "original_compiled_source": custody["source_commit"], "scopes": custody["scopes"]}
    actual = {}
    # Keep Windows command lines bounded even for the older 1,419-file ledger.
    groups, group, length = [], [], 0
    for name in sorted(expected):
        if group and length + len(name) > 12000:
            groups.append(group)
            group, length = [], 0
        group.append(name)
        length += len(name) + 3
    if group:
        groups.append(group)
    for group in groups:
        payload = git(repo, "-c", "core.autocrlf=false", "archive", source, "--", *group)
        with tarfile.open(fileobj=io.BytesIO(payload)) as archive:
            for entry in archive:
                if entry.isfile():
                    data = archive.extractfile(entry).read()
                    actual[entry.name] = hashlib.sha256(data.replace(b"\r\n", b"\n")).hexdigest()
    if actual != expected:
        raise ValueError("Selected source differs from original compiled inputs: " + kind)
    return {"matched": True, "input_count": len(actual), "complete_original_custody": custody_receipt,
            "sha256": hashlib.sha256(json.dumps(actual, sort_keys=True).encode()).hexdigest()}


def verify_runtime(output: Path, repo: Path, source: str) -> dict:
    results = {}
    for kind, binary, manifest in [
        ("native", NATIVE, "godot/addons/cybersand_native/runtime-provenance.json"),
        ("rapier", RAPIER, "godot/addons/godot-rapier2d/runtime-provenance.windows.json"),
        ("gentek", CLI, "godot/tools/swarm004-runtime.windows.json"),
    ]:
        record = json.loads((output / manifest).read_text())
        expected_size = record.get("size", record.get("bytes"))
        if record.get("sha256") != sha(output / binary) or expected_size != (output / binary).stat().st_size:
            raise ValueError("Original runtime manifest does not identify delivered bytes: " + kind)
        results[kind] = {"path": binary, "sha256": record["sha256"], "bytes": expected_size,
                         "original_compiled_source": record.get("build_commit", record.get("source_commit")),
                         "original_manifest": manifest, "original_manifest_sha256": sha(output / manifest),
                         "relevant_input_equivalence": source_input_equivalence(repo, source, record, kind)}
    return results


def make_package(args) -> dict:
    if not re.fullmatch(r"[0-9a-f]{40}", args.source):
        raise ValueError("A complete source commit is required")
    if args.output.exists():
        raise ValueError("Preserve prior packages: output must be new")
    tree = git(args.repo, "rev-parse", args.source + "^{tree}").decode().strip()
    overlay = None
    if getattr(args, "native_overlay", None):
        if args.native_overlay == "006b02ee":
            import native_overlay
            overlay = native_overlay.verify(args.repo, args.source, args.native, git, sha, source_input_equivalence)
        elif args.native_overlay == "constructor007":
            import constructor_native_overlay
            overlay = constructor_native_overlay.verify(args.repo, args.source, args.native, git, sha, source_input_equivalence)
        else:
            raise ValueError("Unknown native producer overlay")
    args.verified_native_overlay = overlay
    args.output.mkdir(parents=True)
    source_files, hydrated = {}, {}
    for name, data in source_payload(args.repo, args.source):
        data, receipt = hydrate(data, name, args)
        target = args.output / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        source_files[name] = hashlib.sha256(data).hexdigest()
        if receipt:
            hydrated[name] = receipt
    # Keep canonical recipes and standalone copies byte-identical.
    for recipe in sorted((args.output / "examples/worldgen").glob("*.json")):
        target = args.output / "godot/authoring/worldgen" / recipe.name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(recipe, target)
    if overlay:
        original = args.output / "provenance/source-original"
        original.mkdir(parents=True)
        original.joinpath("native-runtime-pointer.txt").write_bytes(git(args.repo, "show", args.source + ":" + NATIVE))
        native_manifest = args.output / "godot/addons/cybersand_native/runtime-provenance.json"
        shutil.copyfile(native_manifest, original / "native-runtime-provenance.json")
        producer = args.output / "provenance/native-runtime-producer"
        shutil.copytree(overlay["producer_directory"], producer)
        shutil.copyfile(producer / "candidate-provenance.json", native_manifest)
        write_json(args.output / "provenance/native-runtime-overlay.json", overlay["receipt"])
        if args.native_overlay == "constructor007":
            # Delivered candidate provenance is an explicit transformation; keep
            # the original Git record and pointer as independently hashed files.
            original_source_record = {
                "source_commit":args.source,
                "original_manifest_path":"godot/addons/cybersand_native/runtime-provenance.json",
                "original_manifest_sha256":sha(original / "native-runtime-provenance.json"),
                "original_pointer_sha256":sha(original / "native-runtime-pointer.txt"),
                "delivered_manifest_sha256":sha(native_manifest),
                "compiled_source":overlay["receipt"]["compiled_source"],
                "accepted_runtime_publication":False}
            source_files["godot/addons/cybersand_native/runtime-provenance.json"] = sha(native_manifest)
            write_json(args.output / "provenance/native-original-source-record.json", original_source_record)
            write_json(args.output / "provenance/native-producer-selection.json", overlay["selection"])
            shutil.copyfile(overlay["producer_archive_path"],
                            args.output / "provenance/native-producer-original.zip")
            write_json(args.output / "provenance/native-producer-original-members.json",
                       overlay["producer_archive_members"])
            shutil.copytree(overlay["verification_directory"],
                            args.output / "provenance/native-original-guard-verification")
    runtime = verify_runtime(args.output, args.repo, args.source)
    if overlay:
        runtime["native"]["explicit_producer_overlay"] = overlay["receipt"]
    engine = stage_engine(args.engine_package, args.output, notices=args.engine_notices, vc_runtime=args.vc_runtime)
    for name in ["Launch.ps1", "README-OWNER.md"]:
        shutil.copyfile(HERE / name, args.output / name)
    for name, switches in [("000PLAY.bat", ""), ("001CONFIGURE.bat", "-SelectProfile"),
                            ("002BENCHMARK.bat", "-Benchmark"), ("003VERIFY.bat", "-VerifyOnly")]:
        text = ('@echo off\r\nsetlocal\r\nset "PSModulePath="\r\n'
                'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" ' + switches + ' %*\r\n'
                'set "cybersand_exit=%errorlevel%"\r\n'
                'if not "%cybersand_exit%"=="0" pause\r\nexit /b %cybersand_exit%\r\n')
        (args.output / name).write_bytes(text.encode("utf-8"))
    observer = HERE / "gameplay_probe.gd"
    if observer.exists():
        destination = args.output / "godot/mission007"
        destination.mkdir()
        shutil.copyfile(observer, destination / observer.name)
    if (HERE / "collect_windows_metrics.ps1").exists():
        shutil.copyfile(HERE / "collect_windows_metrics.ps1", args.output / "collect_windows_metrics.ps1")
    profiles = [{"name": "literal", "description": "Original source defaults; no optional donor switches", "environment": {}}]
    default_profile = "literal"
    if args.profiles:
        supplied = json.loads(args.profiles.read_text())
        if isinstance(supplied, dict):
            profiles = supplied["profiles"]
            default_profile = supplied["default_profile"]
        else:
            profiles += supplied
    names = [profile["name"] for profile in profiles]
    if len(names) != len(set(names)) or default_profile not in names or "literal" not in names:
        raise ValueError("Profile identities or literal reference mode are invalid")
    for profile in profiles:
        if not re.fullmatch(r"[a-z0-9-]+", profile["name"]) or any(not re.fullmatch(r"CYBERSAND_[A-Z0-9_]+", key) for key in profile["environment"]):
            raise ValueError("Invalid profile setting")
    write_json(args.output / "profiles.json", profiles)
    immutable = {p.relative_to(args.output).as_posix(): sha(p) for p in sorted(args.output.rglob("*"))
                 if p.is_file() and p.relative_to(args.output).as_posix() not in BOOTSTRAP}
    manifest = {"schema": "cybersand.performance-purge007.portable.v1", "arm": args.arm,
                "source_commit": args.source, "source_tree": tree, "source_files": source_files,
                "runtime": runtime, "engine": engine, "hydrated_lfs": hydrated,
                "default_profile": default_profile,
                "packager_sha256": sha(Path(__file__)), "files_sha256": immutable,
                "bootstrap_files": sorted(BOOTSTRAP), "disposition": "Experimental / Draft / HOLD",
                "windows_execution": False, "physical_gpu_acceptance": False, "merge_authorized": False,
                "scope": "Early source-exact comparison package. Existing qualification and source guards unchanged.",
                "source_transformations": ["Non-Windows runtimes excluded", "Generated import descriptors omitted",
                    "Canonical top-level generator JSON recipes copied to godot/authoring/worldgen",
                    "Supplemental mission007 observer and portable launchers added outside production paths"],
                "frame_metric": "RenderingServer.frame_post_draw callback intervals; not measured scanout or GPU execution"}
    if overlay:
        if args.native_overlay == "constructor007":
            manifest["source_transformations"].append("Explicit fresh7e constructor producer DLL and unchanged candidate manifest; original B pointer/provenance retained and bound in provenance/native-original-source-record.json; full original163-input guards executed")
        else:
            manifest["source_transformations"].append("Explicit original 006B producer DLL/candidate-manifest overlay; committed stale B pointer and provenance preserved under provenance/source-original")
    write_json(args.output / "PACKAGE.json", manifest)
    (args.output / "PACKAGE.sha256").write_text(sha(args.output / "PACKAGE.json") + "\n")
    if args.zip:
        if args.zip.exists():
            raise ValueError("Archive already exists")
        with zipfile.ZipFile(args.zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=3) as archive:
            for path in sorted(args.output.rglob("*")):
                if path.is_file():
                    archive.write(path, path.relative_to(args.output).as_posix())
        print(json.dumps({"archive": str(args.zip), "sha256": sha(args.zip), "bytes": args.zip.stat().st_size}))
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--arm", required=True)
    parser.add_argument("--native", type=Path, required=True)
    parser.add_argument("--native-overlay", choices=["006b02ee", "constructor007"])
    parser.add_argument("--rapier", type=Path, required=True)
    parser.add_argument("--cli", type=Path, required=True)
    parser.add_argument("--engine-package", type=Path, required=True)
    parser.add_argument("--engine-notices", type=Path)
    parser.add_argument("--vc-runtime", type=Path)
    parser.add_argument("--hydrate-root", type=Path, action="append", default=[])
    parser.add_argument("--profiles", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--zip", type=Path)
    args = parser.parse_args()
    result = make_package(args)
    print(json.dumps({"source": result["source_commit"], "tree": result["source_tree"],
                      "files": len(result["files_sha256"]), "runtime": result["runtime"], "output": str(args.output)}))


if __name__ == "__main__":
    main()
