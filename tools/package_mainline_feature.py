#!/usr/bin/env python3
"""Assemble the cumulative Draft/HOLD evaluator from committed, pinned inputs.

This constructs an immutable inner ZIP. It does not qualify Windows execution,
publish a runtime, or admit mainline. The independent qualifier consumes the
downloaded Actions envelope and exercises the delivered launcher and A–F suite.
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
import stat
import struct
import subprocess
import sys
import tarfile
import zipfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
import native_candidate_identity as native
import package_explore001_candidate as retained
from package_native_creative_authoring import GODOT_NOTICES

SCHEMA = "mainline-feature-portable-v1"
BUILD_SCHEMA = "mainline-feature-pinned-windows-build-v1"
MANIFEST = "candidate-manifest.json"
GUIDE = "docs/operations/mainline-feature-evaluation.md"
BUILD_RECEIPT = "mainline-feature-build.json"
SOURCE_PROOF = "provenance/candidate-provenance.json"
RUNTIME_PROOF = "provenance/runtime-identity.json"
BUILD_PROOF = "provenance/" + BUILD_RECEIPT
RUNTIME_VIEW = "godot/addons/cybersand_native/runtime-provenance.json"
HEX40 = re.compile(r"[0-9a-f]{40}")
HEX64 = re.compile(r"[0-9a-f]{64}")
ARCHIVE_SCOPES = (
    "godot", "native/include", "native/src", "examples/worldgen", "materials",
    "tools/mainline_feature", "tools/ci", "tools/water_dynamics", "tools/pubpres_playability",
    "tools/pubpres_playability_build", "tools/pubpres_final_observers", "tools/wb_ergonomics",
    "tools/package_mainline_feature.py", "tools/package_native_creative_authoring.py",
    "tools/package_explore001_candidate.py", "tools/material_catalogue", "third_party/native-toolchain.lock.json",
    "third_party/godot-runtime.lock.json", "third_party/workbench-godot.lock.json",
    "third_party/workbench-godot-evaluation.lock.json", "third_party/rapier-bvh-build.lock.json",
    "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
    "third_party/patches/godot-egl-current-window.patch", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
    ".github/workflows/mainline-runtime-publication.yml", "tools/package_mainline_convergence.py",
    "tools/package_production_convergence.py",
    "docs/audits/mainline-feature-mergedown-001",
)
BUILD_SCRIPTS = ("tools/build_native_extension_windows.sh", "tools/build_pinned_godot_cpp.sh")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def sha(path, algorithm="sha256"):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def read(path):
    value = json.loads(Path(path).read_text(encoding="utf-8"))
    require(isinstance(value, dict), "Expected JSON object: " + str(path))
    return value


def write(path, value):
    Path(path).write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")


def git(*args, root=ROOT):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=90).decode().strip()


def safe(name):
    require(isinstance(name, str) and bool(name), "Empty payload path")
    path = PurePosixPath(name)
    require(bool(path.parts) and str(path) == name and not path.is_absolute() and ".." not in path.parts
            and "\\" not in name, "Non-canonical payload path: " + name)
    require(all(not re.search(r'[<>:"|?*\x00-\x1f]', part) and not part.endswith((".", " "))
                and not re.fullmatch(r"(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\..*)?", part)
                for part in path.parts), "Windows-incompatible payload path: " + name)
    return Path(*path.parts)


def regular(path):
    require(path.is_file() and not path.is_symlink() and path.resolve() == path.absolute(),
            "Missing or linked payload: " + str(path))


def files(root, *, omit_manifest=True, omit_cache=False):
    inventory = {}
    for path in sorted(root.rglob("*")):
        relative = path.relative_to(root).as_posix()
        require(not path.is_symlink() and path.resolve() == path.absolute(), "Linked payload: " + relative)
        if omit_cache and relative.startswith("godot/.godot/"):
            continue
        if not path.is_file() or omit_manifest and relative == MANIFEST:
            continue
        safe(relative)
        inventory[relative] = sha(path)
    require(len(inventory) == len({name.casefold() for name in inventory}), "Case-colliding payload")
    return inventory


def pe_x64(path):
    with path.open("rb") as stream:
        header = stream.read(64)
        require(len(header) == 64 and header[:2] == b"MZ", "Expected Windows PE: " + str(path))
        stream.seek(struct.unpack_from("<I", header, 0x3C)[0])
        require(stream.read(6) == b"PE\0\0\x64\x86", "Expected x64 Windows PE: " + str(path))


def locked_dependencies(root=ROOT):
    return {entry["name"]: entry for entry in read(root / "third_party/native-toolchain.lock.json")["artifacts"]}


def validate_build(source, runtime, receipt, root=ROOT):
    pins = locked_dependencies(root)
    require(receipt.get("schema") == BUILD_SCHEMA and receipt.get("complete") is True
            and receipt.get("toolchain_drift") is False, "Incomplete pinned build attestation")
    for value in (runtime, receipt):
        require(value.get("source_commit") == source["source_commit"]
                and value.get("source_tree") == source["source_tree"], "Build/source identity differs")
    require(runtime.get("schema") == "cybersand-mainline-native-candidate-v1"
            and runtime.get("target") == "windows" and runtime.get("production_promotion") is False
            and runtime.get("artifact") == native.NATIVE
            and runtime.get("source_inputs") == source["source_inputs"]
            and runtime.get("sha256") == source["sha256"] and runtime.get("size") == source["size"],
            "Runtime identity differs from exact source-built candidate")
    require(receipt.get("native_sha256") == source["sha256"]
            and receipt.get("toolchain_lock_sha256") == runtime.get("toolchain_lock_sha256")
            == sha(root / "third_party/native-toolchain.lock.json"), "Build/runtime pins differ")
    require(receipt.get("compiler") == runtime.get("compiler")
            and "23.1.0" in runtime.get("compiler", {}).get("version", "")
            and HEX64.fullmatch(runtime.get("compiler", {}).get("sha256", "")), "Missing production compiler identity")
    require(receipt.get("godot_cpp") == runtime.get("godot_cpp")
            and runtime.get("godot_cpp", {}).get("commit") == pins["godot-cpp"]["version"]
            and HEX64.fullmatch(runtime.get("godot_cpp", {}).get("static_library_sha256", "")), "godot-cpp identity differs")
    require(receipt.get("llvm_mingw_archive_sha256") == pins["llvm-mingw"]["sha256"]
            and receipt.get("scons_wheel_sha256") == pins["SCons"]["sha256"]
            and receipt.get("scons_version") == pins["SCons"]["version"], "Unpinned build dependencies")
    require(set(receipt.get("build_scripts", {})) == set(BUILD_SCRIPTS)
            and set(receipt.get("build_logs", {})) == {"godot-cpp", "extension"}, "Incomplete native build custody")
    for name, digest in receipt["build_scripts"].items():
        require(sha(root / safe(name)) == digest, "Build script differs: " + name)
    require(all(HEX64.fullmatch(row.get("sha256", "")) and row.get("bytes", 0) > 0
                for row in receipt["build_logs"].values()), "Missing actual build logs")


def runtime_view(source):
    # Preserve the Workbench's existing runtime identity/readback route. This
    # package-local declaration is not a production pointer or mapped-code proof.
    return dict(source, schema="mainline-feature-evaluator-runtime-view-v1",
                platform="windows", status="source-built-experimental-runtime",
                disposition="Draft/HOLD", mainline_promotion=False, owner_physical_acceptance=False,
                build_inputs=dict(source["source_inputs"]),
                observation_scope="Native file and declared source only; mapped module and executed script binding remain unverified")


def retain_build_log(source, destination, expected):
    """Retain the attested bytes, including logs already at their final path."""
    source, destination = Path(source), Path(destination)
    regular(source.resolve())
    require(sha(source) == expected["sha256"] and source.stat().st_size == expected["bytes"],
            "Build log changed before retention: " + str(source))
    if source.resolve() != destination.resolve():
        if destination.exists():
            regular(destination.absolute())
        shutil.copyfile(source, destination)
    regular(destination.resolve())
    require(sha(destination) == expected["sha256"] and destination.stat().st_size == expected["bytes"],
            "Retained build log differs: " + str(destination))


def attest_build(args):
    require(os.environ.get("CYBERSAND_ALLOW_TOOLCHAIN_DRIFT", "0") == "0"
            and os.environ.get("CYBERSAND_DRY_RUN", "0") == "0", "Distribution refuses toolchain drift or dry run")
    source = native.verify(ROOT, args.native_candidate)
    git("diff", "--exit-code", "HEAD", "--", *BUILD_SCRIPTS, "tools/package_mainline_feature.py")
    runtime_path = args.native_candidate / "runtime-identity.json"
    runtime = read(runtime_path)
    pins = locked_dependencies()
    require(sha(args.llvm_mingw_archive) == pins["llvm-mingw"]["sha256"]
            and args.llvm_mingw_archive.stat().st_size == pins["llvm-mingw"]["size"], "LLVM-MinGW archive differs")
    require(sha(args.scons_wheel) == pins["SCons"]["sha256"]
            and args.scons_wheel.stat().st_size == pins["SCons"]["size"], "SCons wheel differs")
    version = subprocess.check_output([str(args.scons_python), "-c", "import SCons; print(SCons.__version__)"],
                                      text=True, timeout=30).strip()
    compiler = Path(runtime["compiler"]["path"])
    require(sha(compiler) == runtime["compiler"]["sha256"]
            and subprocess.check_output([str(compiler), "--version"], text=True, timeout=30).strip()
            == runtime["compiler"]["version"], "Actual compiler changed after native build")
    # Bind the actual compiler executable to the authenticated toolchain archive.
    with tarfile.open(args.llvm_mingw_archive) as archive:
        members = archive.getmembers()
        candidates = [item for item in members if item.isfile()
                      and "/bin/" in item.name and Path(item.name).name in {compiler.name, compiler.resolve().name}]
        require(any(hashlib.sha256(archive.extractfile(item).read()).hexdigest() == sha(compiler)
                    for item in candidates), "Compiler bytes are absent from the pinned toolchain archive")
        # Compiler aliases may be wrappers. Verify the complete installed pin
        # so a matching wrapper cannot conceal a different clang or linker.
        toolchain_root = compiler.absolute().parent.parent
        prefixes = {PurePosixPath(item.name).parts[0] for item in members}
        require(len(prefixes) == 1, "Unexpected toolchain archive root")
        for item in members:
            parts = PurePosixPath(item.name).parts[1:]
            if not parts:
                continue
            target = toolchain_root / safe("/".join(parts))
            if item.isfile():
                require(target.is_file() and sha(target) ==
                        hashlib.sha256(archive.extractfile(item).read()).hexdigest(),
                        "Installed toolchain input differs: " + item.name)
            elif item.issym():
                require(target.is_symlink() and os.readlink(target) == item.linkname,
                        "Installed toolchain alias differs: " + item.name)
            elif item.islnk():
                require(target.is_file() and sha(target) ==
                        hashlib.sha256(archive.extractfile(item).read()).hexdigest(),
                        "Installed toolchain hardlink differs: " + item.name)
    logs = {"godot-cpp": args.godot_cpp_log, "extension": args.extension_log}
    for label, path in logs.items():
        regular(path.resolve())
        text = path.read_text(encoding="utf-8", errors="replace")
        marker = "Pinned godot-cpp windows build command:" if label == "godot-cpp" else "Windows GDExtension build command:"
        require(marker in text and not re.search(r"(?mi)(fatal error:|^error:|scons: \*\*\*)", text),
                "Absent or failed actual build command: " + label)
    receipt = {"schema": BUILD_SCHEMA, "complete": True, "toolchain_drift": False,
               "source_commit": source["source_commit"], "source_tree": source["source_tree"],
               "native_sha256": source["sha256"], "runtime_identity_sha256": sha(runtime_path),
               "compiler": runtime["compiler"], "godot_cpp": runtime["godot_cpp"],
               "toolchain_lock_sha256": sha(ROOT / "third_party/native-toolchain.lock.json"),
               "llvm_mingw_archive_sha256": sha(args.llvm_mingw_archive),
               "scons_wheel_sha256": sha(args.scons_wheel), "scons_version": version,
               "build_scripts": {name: sha(ROOT / name) for name in BUILD_SCRIPTS},
               "build_logs": {label: {"sha256": sha(path), "bytes": path.stat().st_size} for label, path in logs.items()},
               "workflow": runtime.get("workflow", {}),
               "scope": "Producer attestation after successful pinned build; no application or owner acceptance"}
    validate_build(source, runtime, receipt)
    require(not (args.native_candidate / BUILD_RECEIPT).exists(), "Build attestation already exists")
    for label, path in logs.items():
        retain_build_log(path, args.native_candidate / (label + "-build.log"), receipt["build_logs"][label])
    write(args.native_candidate / BUILD_RECEIPT, receipt)
    print("MAINLINE_FEATURE_BUILD_ATTESTED " + json.dumps({"source_commit": source["source_commit"],
          "native_sha256": source["sha256"], "receipt_sha256": sha(args.native_candidate / BUILD_RECEIPT)}))


def verify(root, expected_source=None, expected_tree=None, expected_manifest=None):
    root = Path(root).resolve()
    regular(root / MANIFEST)
    if expected_manifest:
        require(sha(root / MANIFEST) == expected_manifest, "Immutable manifest identity differs")
    identity = read(root / MANIFEST)
    require(identity.get("schema") == SCHEMA and identity.get("disposition") == "Experimental / Draft / HOLD"
            and HEX40.fullmatch(identity.get("source_commit", "")) and HEX40.fullmatch(identity.get("source_tree", "")),
            "Wrong cumulative package identity")
    require(expected_source is None or identity["source_commit"] == expected_source, "Wrong source commit")
    require(expected_tree is None or identity["source_tree"] == expected_tree, "Wrong source tree")
    require(files(root) == identity.get("files_sha256"), "Complete immutable payload ledger differs")
    source, runtime, build = read(root / SOURCE_PROOF), read(root / RUNTIME_PROOF), read(root / BUILD_PROOF)
    require(source.get("schema_version") == 1 and source.get("kind") == "source-built-windows-candidate"
            and source.get("source_commit") == identity["source_commit"]
            and source.get("source_tree") == identity["source_tree"]
            and source.get("sha256") == identity.get("native_sha256") == sha(root / native.NATIVE)
            and source.get("artifact") == native.NATIVE and source.get("build_commit") == identity["source_commit"]
            and source.get("source_inputs") == identity.get("native_source_inputs")
            and source.get("size") == (root / native.NATIVE).stat().st_size, "Packaged native/source join differs")
    require(read(root / RUNTIME_VIEW) == runtime_view(source), "Package-local native observation view differs")
    for name, digest in source["source_inputs"].items():
        require(hashlib.sha256((root / safe(name)).read_bytes().replace(b"\r\n", b"\n")).hexdigest() == digest,
                "Native source input differs: " + name)
    validate_build(source, runtime, build, root)
    require(build.get("runtime_identity_sha256") == sha(root / RUNTIME_PROOF), "Runtime/build receipt join differs")
    require(identity.get("native_build_provenance") == {"path": BUILD_PROOF, "sha256": sha(root / BUILD_PROOF)},
            "Manifest build-provenance reference differs")
    for label, row in build["build_logs"].items():
        log = root / "provenance" / (label + "-build.log")
        require(sha(log) == row["sha256"] and log.stat().st_size == row["bytes"], "Build log changed: " + label)
    engine = identity.get("engine", {})
    reference = read(root / "third_party/workbench-godot.lock.json")["official_reference"]
    require(engine.get("selection") == "foundation-official" and engine.get("version") == reference["version"]
            and engine.get("archive_sha512") == reference["sha512"], "Unselected Godot runtime")
    for role in ("gui", "console"):
        require(engine.get(role) == reference[role] and sha(root / engine[role]) == reference[role + "_sha256"],
                "Pinned Godot executable differs: " + role)
        pe_x64(root / engine[role])
    for name, digest in GODOT_NOTICES.items():
        require(sha(root / ("Godot-" + name)) == digest, "Godot notice differs: " + name)
    pe_x64(root / native.NATIVE)
    require(sha(root / retained.RAPIER) == identity.get("rapier_sha256"), "Rapier runtime differs")
    require(retained.verify_vc_runtime(root)["files_sha256"]["vcruntime140.dll"] == identity.get("vc_runtime_sha256"),
            "App-local VC runtime differs")
    require(identity.get("primary_launcher") == "Open CyberSand.cmd"
            and identity.get("authoring_launch_modes") == {"Open CyberSand.cmd": "scalar",
                "Open Native Single.cmd": "native-single", "Open Native Burst.cmd": "native-burst"},
            "Ordinary default or explicit authoring launch selections differ")
    require(identity.get("owner_guide") == GUIDE and (root / GUIDE).is_file(), "Owner guide absent")
    return identity


def inspect_zip(archive, expected_sha=None):
    if expected_sha:
        require(HEX64.fullmatch(expected_sha) and sha(archive) == expected_sha, "Archive SHA-256 mismatch")
    inventory, seen, total = {}, set(), 0
    with zipfile.ZipFile(archive) as bundle:
        for item in bundle.infolist():
            require(item.orig_filename == item.filename, "Non-canonical archive member")
            name = item.filename[:-1] if item.is_dir() else item.filename
            safe(name)
            require(name.casefold() not in seen
                    and not stat.S_ISLNK(item.external_attr >> 16) and not item.flag_bits & 1,
                    "Duplicate, linked or encrypted archive member")
            seen.add(name.casefold())
            if item.is_dir():
                continue
            total += item.file_size
            require(total <= 16 * 1024**3 and item.file_size <= 8 * 1024**3, "Unexpected evaluator archive extent")
            with bundle.open(item) as stream:
                inventory[item.filename] = hashlib.file_digest(stream, "sha256").hexdigest()
    return inventory


def extract_zip(archive, destination, inventory):
    require(not destination.exists(), "Extraction directory must be absent")
    destination.mkdir(parents=True)
    with zipfile.ZipFile(archive) as bundle:
        for name in inventory:
            target = destination / safe(name)
            target.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(name) as source, target.open("xb") as output:
                shutil.copyfileobj(source, output, 1024 * 1024)
    require(files(destination, omit_manifest=False) == inventory, "Extracted bytes differ from downloaded archive")


def documentation_inputs():
    names = git("ls-files", "--", "docs").splitlines()
    parents = {"docs/operations", "docs/systems", "docs/architecture", "docs/reference"}
    return [name for name in names if name.endswith(".md") and str(PurePosixPath(name).parent) in parents] + ["docs/README.md"]


def windows_launcher_cmd(source_commit, mode):
    """Exact delivered CMD entry, also exercised by the Windows path control."""
    require(HEX40.fullmatch(source_commit) and mode in ("scalar", "native-single", "native-burst"),
            "Invalid launcher source or authoring mode")
    return ('@echo off\nsetlocal\n'
        '"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass '
        '-File "%~dp0Run-CyberSand.ps1" -ExpectedSource ' + source_commit + ' -Mode ' + mode + ' %*\n'
        'set "feature_exit=%errorlevel%"\nif not "%feature_exit%"=="0" echo CyberSand failed. See adjacent CyberSand-Runs diagnostics.\n'
        'exit /b %feature_exit%\n')


def build(args):
    require(os.name == "nt", "Assembler must verify the actual Windows runtime on Windows")
    require(args.engine_selection == "foundation-official", "Select the authenticated foundation engine explicitly")
    require(not args.output.exists() and not args.archive.exists(), "Use new output and archive paths")
    source = native.verify(ROOT, args.native_candidate)
    runtime = read(args.native_candidate / "runtime-identity.json")
    build_receipt = read(args.native_candidate / BUILD_RECEIPT)
    validate_build(source, runtime, build_receipt)
    require(build_receipt["runtime_identity_sha256"] == sha(args.native_candidate / "runtime-identity.json"),
            "Build attestation and actual runtime receipt differ")
    paths = sorted(set(ARCHIVE_SCOPES + BUILD_SCRIPTS + (GUIDE,) + tuple(documentation_inputs())))
    subprocess.run(["git", "diff", "--exit-code", "HEAD", "--", *[p for p in paths if p != "godot"]], cwd=ROOT, check=True)
    # Application source comes solely from the canonical committed archive.
    # Working runtime replacements are admitted separately by native/LFS custody.
    reference = read(ROOT / "third_party/workbench-godot.lock.json")["official_reference"]
    require(sha(args.engine_archive, "sha512") == reference["sha512"], "Official Godot archive differs from foundation pin")
    with zipfile.ZipFile(args.engine_archive) as bundle:
        require(bundle.testzip() is None, "Godot archive CRC failure")
        for role in ("gui", "console"):
            data = bundle.read(reference[role])
            require(hashlib.sha256(data).hexdigest() == reference[role + "_sha256"], "Godot binary differs from foundation pin")
    for name, digest in GODOT_NOTICES.items():
        require(sha(args.engine_notices / name) == digest, "Godot notice mismatch")
    retained.verify_vc_runtime(args.vc_runtime)
    args.output.mkdir(parents=True)
    retained.stage_project_archive(retained.committed_archive(paths), args.native_candidate, args.output, ROOT)
    require(sha(args.output / "tools/package_mainline_feature.py") == sha(Path(__file__)),
            "Executing assembler differs from the committed packaged assembler")
    profiles = retained.stage_generator_profiles(args.output)
    require((args.output / GUIDE).is_file(), "Commit the cumulative owner guide before assembly")
    with zipfile.ZipFile(args.engine_archive) as bundle:
        for role in ("gui", "console"):
            (args.output / reference[role]).write_bytes(bundle.read(reference[role]))
    version = subprocess.check_output([str(args.output / reference["console"]), "--version"], text=True, timeout=30).strip()
    require(version == reference["version"], "Actual Windows Godot version differs")
    for name in GODOT_NOTICES:
        shutil.copyfile(args.engine_notices / name, args.output / ("Godot-" + name))
    vc = retained.stage_vc_runtime(args.vc_runtime, args.output)
    require(isinstance(vc, str) and HEX64.fullmatch(vc) and vc == sha(args.output / "vcruntime140.dll"),
            "VC runtime stager did not return the staged DLL SHA-256")
    proof = args.output / "provenance"
    proof.mkdir()
    for name in (native.NAME, "runtime-identity.json", BUILD_RECEIPT, "godot-cpp-build.log", "extension-build.log"):
        shutil.copyfile(args.native_candidate / name, proof / name)
    old = args.output / RUNTIME_VIEW
    if old.exists():
        old.rename(old.with_name("retained-runtime-provenance.reference.json"))
    write(old, runtime_view(source))
    shutil.copyfile(args.output / GUIDE, args.output / "READ-ME.md")
    (args.output / "Run-CyberSand.ps1").write_text(LAUNCHER, encoding="utf-8", newline="\r\n")
    modes = {"Open CyberSand.cmd": "scalar", "Open Native Single.cmd": "native-single", "Open Native Burst.cmd": "native-burst"}
    for name, mode in modes.items():
        (args.output / name).write_text(windows_launcher_cmd(source["source_commit"], mode),
                                       encoding="utf-8", newline="\r\n")
    identity = {"schema": SCHEMA, "disposition": "Experimental / Draft / HOLD", "source_commit": source["source_commit"],
        "source_tree": source["source_tree"], "native_sha256": source["sha256"], "native_source_inputs": source["source_inputs"],
        "native_build_provenance": {"path": BUILD_PROOF, "sha256": sha(args.output / BUILD_PROOF)},
        "engine": {"selection": args.engine_selection, "version": version, "gui": reference["gui"], "console": reference["console"],
                   "archive_sha512": sha(args.engine_archive, "sha512"),
                   "selection_authority": [".github/workflows/mainline-runtime-publication.yml", "tools/package_mainline_convergence.py",
                                           "tools/package_production_convergence.py", "tools/package_explore001_candidate.py"],
                   "custom_workbench_engine": "Retained independently; no custom-engine substitution or qualification claimed"},
        "godot_version": version, "rapier_sha256": sha(args.output / retained.RAPIER), "vc_runtime_sha256": vc,
        "generator_profiles": profiles, "primary_launcher": "Open CyberSand.cmd", "authoring_launch_modes": modes,
        "owner_guide": GUIDE, "experimental_policies": {"scalar_default": True, "native_single_opt_in": True,
            "native_burst_opt_in": True, "native_span_experiment_enabled": False, "water_defaults": "inherited ordinary --workbench"},
        "workflow": {key: os.environ.get(key) for key in ("GITHUB_REPOSITORY", "GITHUB_SHA", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT")},
        "files_sha256": files(args.output)}
    write(args.output / MANIFEST, identity)
    verify(args.output, source["source_commit"], source["source_tree"])
    require(git("rev-parse", "HEAD") == source["source_commit"] and git("rev-parse", "HEAD^{tree}") == source["source_tree"],
            "Source changed during assembly")
    args.archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive, "x", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name in sorted([*identity["files_sha256"], MANIFEST]):
            archive.write(args.output / name, name)
    inventory = inspect_zip(args.archive)
    require(inventory == files(args.output, omit_manifest=False), "Inner ZIP differs from sealed payload")
    assembly = {"schema": "mainline-feature-portable-assembly-v1", "status": "assembled-not-execution-qualified",
        "source_commit": source["source_commit"], "source_tree": source["source_tree"], "native_sha256": source["sha256"],
        "archive_filename": args.archive.name, "archive_sha256": sha(args.archive), "archive_bytes": args.archive.stat().st_size,
        "manifest_sha256": sha(args.output / MANIFEST), "immutable_files": len(identity["files_sha256"]),
        "engine": identity["engine"], "workflow": identity["workflow"]}
    write(args.archive.with_suffix(".assembly.json"), assembly)
    args.archive.with_suffix(".zip.sha256").write_text(assembly["archive_sha256"] + "  " + args.archive.name + "\n", encoding="utf-8")
    print("MAINLINE_FEATURE_PORTABLE_ASSEMBLED " + json.dumps(assembly))


LAUNCHER = r'''[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ExpectedSource,
      [ValidateSet('scalar','native-single','native-burst')][string]$Mode='scalar',
      [ValidateSet('Open','Verify','Smoke')][string]$Action='Open',
      [string]$EvidenceRoot='')
Set-StrictMode -Version Latest
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSCommandPath
function Hash([string]$path) {
 $hasher=[Security.Cryptography.SHA256]::Create(); $stream=$null
 try { $stream=[IO.File]::OpenRead($path); return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-','').ToLowerInvariant() }
 finally { if ($null -ne $stream) { $stream.Dispose() }; $hasher.Dispose() }
}
$manifestPath=Join-Path $root 'candidate-manifest.json'
$manifestHash=Hash $manifestPath
$manifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($manifest.schema -cne 'mainline-feature-portable-v1' -or $manifest.source_commit -cne $ExpectedSource -or
    $manifest.disposition -cne 'Experimental / Draft / HOLD' -or $manifest.engine.selection -cne 'foundation-official') { throw 'Unexpected evaluator identity or runtime selection' }
function Verify([string]$directory) {
 if ((Hash (Join-Path $directory 'candidate-manifest.json')) -cne $manifestHash) { throw 'Immutable manifest changed' }
 $expected=@{'candidate-manifest.json'=$true}
 foreach ($entry in $manifest.files_sha256.PSObject.Properties) {
  $name=[string]$entry.Name
  if ($name.Contains([char]92) -or $name -match '(^/|:|(^|/)[.][.](/|$))' -or [string]$entry.Value -notmatch '^[0-9a-f]{64}$') { throw "Unsafe payload path: $name" }
  $expected[$name]=$true; $path=Join-Path $directory $name
  if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Hash $path) -cne $entry.Value) { throw "Immutable payload differs: $name" }
 }
 foreach ($item in (Get-ChildItem -LiteralPath $directory -Recurse -Force)) {
  if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Linked evaluator payload' }
  if (!$item.PSIsContainer) {
   $relative=$item.FullName.Substring($directory.Length+1).Replace([char]92,[char]47)
   if (!$expected.ContainsKey($relative)) { throw "Unlisted payload file: $relative" }
  }
 }
}
Verify $root
if ($Action -eq 'Verify') { Write-Output "MAINLINE_FEATURE_PAYLOAD_VERIFIED $ExpectedSource"; exit 0 }
$runBase=Join-Path (Split-Path -Parent $root) ('CyberSand-Runs-'+$ExpectedSource.Substring(0,12))
[IO.Directory]::CreateDirectory($runBase) | Out-Null
if ($EvidenceRoot) {
 $run=[IO.Path]::GetFullPath($EvidenceRoot)
 if (Test-Path -LiteralPath $run) { throw 'Use a fresh evidence directory' }
} else { $run=Join-Path $runBase ([DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N')) }
if ($run.StartsWith($root+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Evidence must be outside the sealed evaluator' }
[IO.Directory]::CreateDirectory($run) | Out-Null
$runtime=Join-Path $run 'runtime'
[IO.Directory]::CreateDirectory($runtime) | Out-Null
foreach ($entry in $manifest.files_sha256.PSObject.Properties) {
 $destination=Join-Path $runtime $entry.Name
 [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination)) | Out-Null
 [IO.File]::Copy((Join-Path $root $entry.Name),$destination,$false)
}
[IO.File]::Copy($manifestPath,(Join-Path $runtime 'candidate-manifest.json'),$false)
Verify $runtime
Get-ChildItem Env: | Where-Object { $_.Name.StartsWith('CYBERSAND_') } | ForEach-Object { [Environment]::SetEnvironmentVariable($_.Name,$null,'Process') }
$env:CYBERSAND_SOURCE_REVISION=$ExpectedSource; $env:CYBERSAND_SOURCE_TREE=$manifest.source_tree
$env:CYBERSAND_PAINT_NATIVE_SLICES=if ($Mode -eq 'scalar') {'0'} else {'1'}
$env:CYBERSAND_PAINT_NATIVE_BURST=if ($Mode -eq 'native-burst') {'1'} else {'0'}
$env:CYBERSAND_PAINT_HOTPATH_004='0'; $env:CYBERSAND_PAINT_CONTRACT_GATES='0'; $env:CYBERSAND_PAINT_CONTRACT_SAME_CYCLE='0'
$featureUserdataBase=if ($Action -eq 'Smoke') { Join-Path $run 'userdata' } else { Join-Path $runBase 'userdata' }
foreach ($variable in @('APPDATA','LOCALAPPDATA')) {
 $featureUserdataPath=Join-Path $featureUserdataBase $variable; [IO.Directory]::CreateDirectory($featureUserdataPath) | Out-Null
 [Environment]::SetEnvironmentVariable($variable,$featureUserdataPath,'Process')
}
$engine=Join-Path $runtime $manifest.engine.console
$project=Join-Path $runtime 'godot'
function Invoke-Godot([string]$label,[string[]]$arguments,[int]$seconds) {
 $p=New-Object Diagnostics.Process
 $p.StartInfo.FileName=$engine
 foreach ($argument in $arguments) { if ($argument.Contains('"') -or $argument.EndsWith('\')) { throw 'Unsupported process argument spelling' } }
 $p.StartInfo.Arguments=($arguments | ForEach-Object {'"'+$_+'"'}) -join ' '
 $p.StartInfo.WorkingDirectory=$run
 $p.StartInfo.UseShellExecute=$false; $p.StartInfo.CreateNoWindow=$true
 $p.StartInfo.RedirectStandardOutput=$true; $p.StartInfo.RedirectStandardError=$true
 $out=[IO.File]::Open((Join-Path $run ($label+'.stdout.log')),[IO.FileMode]::CreateNew)
 $err=[IO.File]::Open((Join-Path $run ($label+'.stderr.log')),[IO.FileMode]::CreateNew)
 $started=$false
 try {
  if (!$p.Start()) { throw 'Godot could not start' }; $started=$true
  $outTask=$p.StandardOutput.BaseStream.CopyToAsync($out); $errTask=$p.StandardError.BaseStream.CopyToAsync($err)
  if ($seconds -eq 0) { $p.WaitForExit() } elseif (!$p.WaitForExit($seconds*1000)) { throw "Godot timeout: $label" }
  $p.WaitForExit(); $null=$outTask.GetAwaiter().GetResult(); $null=$errTask.GetAwaiter().GetResult()
  if (!$p.HasExited -or $null -eq $p.ExitCode -or $p.ExitCode -ne 0) { throw "Godot did not exit naturally with zero: $label" }
 } finally {
  if ($started -and !$p.HasExited) { & taskkill.exe /PID $p.Id /T /F | Out-Null; $null=$p.WaitForExit(10000) }
  $out.Dispose(); $err.Dispose(); $p.Dispose()
 }
 if (Select-String -LiteralPath (Join-Path $run ($label+'.stdout.log')),(Join-Path $run ($label+'.stderr.log')) -Pattern 'ERROR:|Parse Error:|Compile Error:|Failed to load script' -Quiet) { throw "Engine or script failure: $label" }
}
$success=$false
try {
 $actualVersion=(& $engine --version).Trim()
 if ($LASTEXITCODE -ne 0 -or $actualVersion -cne $manifest.godot_version) { throw 'Godot version changed' }
 Invoke-Godot 'import' @('--headless','--audio-driver','Dummy','--path',$project,'--editor','--import') 600
 $env:CYBERSAND_LAUNCH_READY_RECEIPT=Join-Path $run 'ordinary-ready.json'
 if ($Action -eq 'Smoke') { $env:CYBERSAND_LAUNCH_QUIT_AFTER_READY='1' }
 $arguments=@('--rendering-method','gl_compatibility','--resolution','1920x1080','--path',$project)
 if ($Action -eq 'Smoke') { $arguments+=@('--rendering-driver','opengl3_angle','--audio-driver','Dummy') }
 $arguments+=@('--','--workbench')
 Invoke-Godot 'ordinary-workbench' $arguments $(if ($Action -eq 'Smoke') {600} else {0})
 $ready=Get-Content -LiteralPath (Join-Path $run 'ordinary-ready.json') -Raw -Encoding UTF8 | ConvertFrom-Json
 if (!$ready.ok -or !$ready.workbench_installed -or !$ready.first_requested_world_drawn -or $ready.source -cne $ExpectedSource) { throw 'Ordinary Workbench did not visibly install its authoritative World' }
 if ($Action -eq 'Smoke') {
  $observed=$ready.native_water
  $policy=$observed.policy; $waterStatus=$observed.status; $construction=$waterStatus.construction_options
  $assignments=@($policy.assignments | Where-Object { $_.material -eq 3 })
  if ($ready.launch_arguments.Count -ne 1 -or $ready.launch_arguments[0] -cne '--workbench' -or
      $observed.schema -cne 'mainline-feature-native-water-observation-v1' -or
      $observed.world_generation -ne $ready.world_generation -or $observed.snapshot_serial -le 0 -or
      $policy.session_generation -le 0 -or $policy.session_generation -ne $waterStatus.session_generation -or
      $waterStatus.healthy -ne $true -or $waterStatus.enabled -ne $false -or
      $assignments.Count -ne 1 -or $assignments[0].applied_family -cne 'pressure_flow_v1' -or
      $assignments[0].applied_variant -cne 'cached_dormant' -or $policy.maximum_rule_radius -ne 2 -or
      $construction.pressure_bulk_transport -ne $true -or $construction.pressure_bulk_ballistic_pour -ne 8 -or
      $construction.pressure_bulk_inertia -ne $true -or $construction.workbench_ballistic -ne $true) {
   throw 'Actual primary --workbench native Water defaults differ from the accepted foundation'
  }
 }
 Verify $root
 @{schema='mainline-feature-owner-launch-v1';source_commit=$ExpectedSource;source_tree=$manifest.source_tree;native_sha256=$manifest.native_sha256;
   mode=$Mode;action=$Action;natural_exit=$true;payload_unchanged=$true;ready=$ready;run=$run} |
   ConvertTo-Json -Depth 20 | Set-Content -LiteralPath (Join-Path $run 'launch.json') -Encoding UTF8
 $success=$true
 Write-Output "MAINLINE_FEATURE_ORDINARY_EXIT $run"
} finally { Verify $root; if (!$success) { Write-Output "Failed execution retained: $run" } }
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    attest = sub.add_parser("attest-build")
    for flag in ("native-candidate", "llvm-mingw-archive", "scons-wheel", "scons-python", "godot-cpp-log", "extension-log"):
        attest.add_argument("--" + flag, type=Path, required=True)
    assemble = sub.add_parser("build")
    for flag in ("native-candidate", "engine-archive", "engine-notices", "vc-runtime", "output", "archive"):
        assemble.add_argument("--" + flag, type=Path, required=True)
    assemble.add_argument("--engine-selection", choices=("foundation-official",), required=True)
    verify_parser = sub.add_parser("verify")
    verify_parser.add_argument("--package", type=Path, required=True)
    verify_parser.add_argument("--expected-source", required=True)
    verify_parser.add_argument("--expected-tree", required=True)
    verify_parser.add_argument("--manifest-sha256", required=True)
    args = parser.parse_args()
    try:
        if args.command == "attest-build":
            attest_build(args)
        elif args.command == "build":
            build(args)
        else:
            identity = verify(args.package, args.expected_source, args.expected_tree, args.manifest_sha256)
            print("MAINLINE_FEATURE_PAYLOAD_VERIFIED " + identity["source_commit"])
        return 0
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        print("MAINLINE_FEATURE_PACKAGE_REJECTED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
