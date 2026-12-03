#!/usr/bin/env python3
"""Read-only audit of the actual Q5 evaluator and original evidence bindings.

This helper hashes bytes, reads Git objects and runs objdump only. It never
launches Godot or a packaged PE image. Original functional acceptance is replayed
separately with the unchanged Q5 readers.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath, PureWindowsPath
import re
import shutil
import struct
import subprocess
import sys
import zipfile

SOURCE = "d22128df5ee785d6b08e5515467a26228d8b7da1"
TREE = "589eb82b62f8311a7cb20312a06f3c73a5f9b517"
RUN = "47023753750"
ARCHIVE_SHA256 = "691135a6208cb20b7122d9c2a5c4d29f6bf739ee7dadc8ea3931a4d69895f90e"
ARCHIVE_BYTES = 99362347
MANIFEST_SHA256 = "c0370a1f4123e8b7eb67f4bf7ced9ecceb9b3a338b71007d1353c27177666ab8"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
RUNTIME_MANIFESTS = (
    ("godot/addons/cybersand_native/runtime-provenance.json", 115),
    ("godot/addons/godot-rapier2d/runtime-provenance.windows.json", 4),
)
EXTRA_SOURCE = {
    "docs/operations/workbench-production-002-evaluation.md",
    "tools/package_workbench_production_002.py", "tools/pubpres_mainline/common.py",
}
TOOL_ROOTS = ("tools/ci", "tools/wb_ergonomics", "tools/wb_production")
VC_FILES = {
    "vcruntime140.dll": (124544, "d5e4d9a3e835fa679450145d6a7d94e36573a509317111904d9b3712c30d9066"),
    "Microsoft-Visual-C-Runtime-LICENSE.docx": (39644, "f1e3d56ceb2ad68aae0711b910375009e651ac5530fa0760f0dea6e81e54fae1"),
    "Microsoft-Visual-Studio-2022-LICENSE.docx": (63513, "9c0cd52b20db9d081854c75bd1b50c75514b8f8cb09c8cad15e89d90b97b5bf3"),
}
LANES = {
    "persistence": ("persistence/qualification.json", "qualification/persistence.json"),
    "ergonomics": ("ergonomics/qualification.json", "qualification/ergonomics.json"),
    "creative-headless": ("creative-headless/summary.json", "qualification/headless.json"),
    "creative-displayed": ("creative-displayed/summary.json", "qualification/displayed.json"),
}
LFS = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")
SHA256 = re.compile(r"[0-9a-f]{64}")
REPORT = {}


def need(value, message):
    if not value:
        raise ValueError(message)


def sha_bytes(raw):
    return hashlib.sha256(raw).hexdigest()


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def blob_id(raw):
    return hashlib.sha1(b"blob " + str(len(raw)).encode() + b"\0" + raw).hexdigest()


def member(root, relative):
    need(isinstance(relative, str) and bool(relative), "Empty relative path")
    posix = PurePosixPath(relative)
    need(not posix.is_absolute() and "\\" not in relative and ":" not in relative
         and all(part not in ("", ".", "..") for part in relative.split("/")),
         "Invalid relative path: " + relative)
    path = root / relative
    need(path.is_file() and not path.is_symlink()
         and path.resolve().is_relative_to(root.resolve()), "Missing or escaping file: " + relative)
    return path


def json_file(path):
    return json.loads(path.read_bytes())


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def committed(root, relative):
    return git(root, "show", SOURCE + ":" + relative)


def unique(root, pattern):
    found = sorted(root.rglob(pattern))
    need(len(found) == 1, "Expected one " + pattern + " below " + str(root))
    return found[0]


def audit_archive(args, manifest):
    archive = unique(args.producer_directory, "*.zip")
    need(archive.stat().st_size == ARCHIVE_BYTES and digest(archive) == ARCHIVE_SHA256,
         "Actual produced inner archive differs")
    sidecar = archive.with_suffix(".zip.sha256")
    fields = sidecar.read_text(encoding="utf-8").strip().split()
    need(fields == [ARCHIVE_SHA256, archive.name], "Actual archive checksum sidecar differs")
    producer_path = unique(args.producer_directory, "workbench-production-002-producer.json")
    producer = json_file(producer_path)
    need(producer.get("schema") == "workbench-production-002-producer-v1"
         and producer.get("source_commit") == SOURCE and producer.get("source_tree") == TREE
         and producer.get("archive_sha256") == ARCHIVE_SHA256
         and producer.get("archive_bytes") == ARCHIVE_BYTES, "Producer source/archive binding differs")
    observed = producer.get("producer", {})
    need(observed.get("repository") == "techrote/cybersand"
         and str(observed.get("run_id")) == RUN and str(observed.get("run_attempt")) == "1"
         and observed.get("job") == "windows-source", "Producer run/attempt/job differs")
    expected = {args.package_root.name + "/" + name for name in manifest["files_sha256"]}
    expected.add(args.package_root.name + "/candidate-manifest.json")
    with zipfile.ZipFile(archive) as zipped:
        entries = zipped.infolist()
        need(len(entries) == len(expected) and {entry.filename for entry in entries} == expected,
             "Archive has missing, duplicate or extra declared members")
        need(zipped.testzip() is None, "Original archive CRC check failed")
        for relative, wanted in manifest["files_sha256"].items():
            with zipped.open(args.package_root.name + "/" + relative) as stream:
                actual = hashlib.file_digest(stream, "sha256").hexdigest()
            need(actual == wanted, "Original archive member differs: " + relative)
        need(zipped.read(args.package_root.name + "/candidate-manifest.json")
             == (args.package_root / "candidate-manifest.json").read_bytes(),
             "Extracted manifest is not the original archive manifest")
    REPORT["archive"] = {
        "sha256": ARCHIVE_SHA256, "bytes": ARCHIVE_BYTES, "declared_members": len(expected),
        "all_member_hashes_and_crc_verified": True, "producer": producer,
        "producer_sha256": digest(producer_path), "checksum_sidecar_sha256": digest(sidecar),
    }


def audit_inventory(args):
    root = args.package_root
    path = member(root, "candidate-manifest.json")
    need(digest(path) == MANIFEST_SHA256, "Actual final manifest identity differs")
    manifest = json_file(path)
    need(manifest.get("source_commit") == SOURCE and manifest.get("source_tree") == TREE
         and manifest.get("programme") == "WORKBENCH-PRODUCTION-COMPLETION-002"
         and manifest.get("schema") == "art-workbench-final-evaluator-v1"
         and manifest.get("workbench_package_schema") == "workbench-production-002-package-extension-v1"
         and manifest.get("status") == "Draft/HOLD" and manifest.get("automatic_model_requests") is False,
         "Manifest source, programme or operating disposition differs")
    files = manifest.get("files_sha256")
    need(isinstance(files, dict) and len(files) == 2054 and "candidate-manifest.json" not in files,
         "Actual immutable inventory count differs")
    rows = []
    for relative, expected in sorted(files.items()):
        need(isinstance(expected, str) and SHA256.fullmatch(expected), "Invalid file digest")
        payload = member(root, relative)
        need(digest(payload) == expected, "Immutable file differs: " + relative)
        rows.append({"path": relative, "sha256": expected, "bytes": payload.stat().st_size})
    REPORT["inventory"] = {"manifest_sha256": MANIFEST_SHA256, "immutable_file_count": len(rows),
                           "files": rows}
    audit_archive(args, manifest)
    return manifest


def audit_source_and_runtime(args, manifest):
    source = args.source_checkout
    need(git(source, "rev-parse", "HEAD").decode().strip() == SOURCE
         and git(source, "rev-parse", "HEAD^{tree}").decode().strip() == TREE,
         "Source checkout differs from frozen Q5")
    names = git(source, "ls-tree", "-r", "--name-only", SOURCE, "--", *TOOL_ROOTS).decode().splitlines()
    tools = sorted(name for name in names if Path(name).suffix in (".py", ".json", ".sh", ".ps1"))
    need(manifest.get("qualification_tool_files") == tools, "Qualification tool perimeter differs from Git")
    inputs = {}
    required = set(EXTRA_SOURCE) | set(tools) | {name for name, _count in RUNTIME_MANIFESTS}
    for relative, count in RUNTIME_MANIFESTS:
        record = json_file(member(args.package_root, relative))
        need(isinstance(record.get("source_inputs"), dict) and len(record["source_inputs"]) == count,
             "Native/Rapier input count differs")
        inputs[relative] = record
        required.update(record["source_inputs"])
    source_files = manifest.get("source_files_sha256")
    need(isinstance(source_files, dict) and len(source_files) == 443 and set(source_files) == required,
         "The full 443-file committed source/input perimeter differs")
    rows = []
    committed_data = {}
    for name, expected in sorted(source_files.items()):
        raw = committed(source, name)
        actual = member(args.package_root, name).read_bytes()
        need(raw == actual and sha_bytes(raw) == expected == manifest["files_sha256"].get(name),
             "Packaged source differs from committed Q5 bytes: " + name)
        committed_data[name] = raw
        rows.append({"path": name, "git_blob": blob_id(raw), "sha256": expected, "bytes": len(raw)})
    REPORT["committed_source"] = {"source_commit": SOURCE, "source_tree": TREE,
                                "count": len(rows), "files": rows}
    pointers = manifest.get("committed_runtime_pointers")
    need(isinstance(pointers, dict) and set(pointers) == {NATIVE, RAPIER}, "Expected two runtime pointers")
    runtime_rows, total = [], 0
    for relative, count in RUNTIME_MANIFESTS:
        record = inputs[relative]
        checks = []
        for name, expected in sorted(record["source_inputs"].items()):
            actual = sha_bytes(committed_data[name].replace(b"\r\n", b"\n"))
            need(actual == expected, "Runtime build input differs from frozen source: " + name)
            checks.append({"path": name, "normalized_sha256": actual})
        total += len(checks)
        artifact = record["artifact"]
        payload = member(args.package_root, artifact)
        pointer = pointers.get(artifact, {})
        raw = committed(source, artifact)
        parsed = LFS.fullmatch(raw)
        need(parsed is not None and pointer.get("pointer_utf8") == raw.decode("utf-8")
             and pointer.get("pointer_sha256") == sha_bytes(raw)
             and pointer.get("oid_sha256") == parsed[1].decode() == record["sha256"] == digest(payload)
             and pointer.get("size") == int(parsed[2]) == record["size"] == payload.stat().st_size,
             "Actual runtime is not the exact committed LFS payload: " + artifact)
        runtime_rows.append({
            "manifest": relative, "manifest_sha256": digest(args.package_root / relative),
            "artifact": artifact, "sha256": record["sha256"], "bytes": record["size"],
            "pointer_git_blob": blob_id(raw), "pointer_sha256": sha_bytes(raw),
            "input_count": count, "source_inputs": checks,
            "build_commit": record.get("build_commit", record.get("source_commit")),
        })
    need(total == 119, "The complete retained runtime input count differs")
    REPORT["runtime"] = {"total_input_comparisons": total, "pointer_count": 2, "records": runtime_rows}


def cumulative(root, scope):
    choices = []
    for path in sorted(root.rglob("cumulative-qualification.json")):
        record = json_file(path)
        if record.get("scope") == scope:
            choices.append((path, record))
    need(len(choices) == 1, "Expected one original cumulative " + scope + " receipt")
    path, record = choices[0]
    need(record.get("source_commit") == SOURCE and record.get("source_tree") == TREE
         and record.get("platform") == "windows"
         and record.get("schema") == "workbench-production-completion-002-v1"
         and record.get("passed") is True, "Original cumulative source/scope/completion differs")
    need([row.get("name") for row in record.get("components", [])] == list(LANES),
         "Original four-lane cumulative binding differs")
    return path, record


def audit_evidence_bindings(args):
    rows = {}
    for label, root, scope in (("source", args.source_evidence, "source"),
                               ("installed", args.installed_evidence, "independent-extracted")):
        path, record = cumulative(root, scope)
        lanes = []
        for row in record["components"]:
            name = row["name"]
            relative, bundled = LANES[name]
            need(row.get("receipt") == relative, "Unexpected original lane receipt path")
            proof_path = member(path.parent, relative)
            need(row.get("receipt_sha256") == digest(proof_path), "Original lane receipt hash differs")
            proof = json_file(proof_path)
            if label == "source":
                need(proof_path.read_bytes() == member(args.package_root, bundled).read_bytes(),
                     "Bundled source proof is not the exact original: " + name)
            elif name.startswith("creative-"):
                need(proof.get("source", {}).get("inventory_sha256") == MANIFEST_SHA256,
                     "Installed creative original observed another package manifest: " + name)
            lanes.append({"name": name, "summary_sha256": digest(proof_path),
                          "exact_bundled_source_proof": label == "source",
                          "installed_manifest_bound": label == "installed" and name.startswith("creative-")})
        rows[label] = {"cumulative_sha256": digest(path), "scope": scope, "lanes": lanes}
    REPORT["evidence_bindings"] = rows



def audit_launcher_and_transfer(args):
    smoke_reader = "tools/package_art_workbench_final.py"
    smoke_bytes = committed(args.source_checkout, smoke_reader)
    need(member(args.package_root, smoke_reader).read_bytes() == smoke_bytes,
         "The shipped smoke reader differs from its exact committed source")
    transfer_path = unique(args.installed_evidence, "archive-transfer.json")
    transfer = json_file(transfer_path)
    need(transfer.get("schema") == "workbench-production-002-independent-transfer-v1"
         and str(transfer.get("artifact_id")) == "15682949186"
         and transfer.get("producer") == REPORT["archive"]["producer"]
         and transfer.get("actual_archive_sha256") == ARCHIVE_SHA256
         and transfer.get("actual_archive_bytes") == ARCHIVE_BYTES,
         "Installed transfer does not bind the actual producer artifact")
    consumer = transfer.get("consumer", {})
    need(str(consumer.get("run_id")) == RUN and str(consumer.get("run_attempt")) == "1"
         and consumer.get("job") == "extracted-windows", "Installed consumer run/attempt/job differs")
    result_path = unique(args.installed_evidence, "installed-result.json")
    directory = result_path.parent
    result = json_file(result_path)
    execution = json_file(member(directory, "installed-execution.json"))
    timing = json_file(member(directory, "art-responsiveness.json"))
    need(result.get("status") == "passed" and result.get("actual_launcher") is True
         and result.get("source_commit") == SOURCE and result.get("automatic_model_requests") is False,
         "Original shipped-launcher result differs")
    need(execution.get("source_commit") == SOURCE and execution.get("exit_code") == 0
         and execution.get("timed_out") is False and execution.get("watchdog_seconds") == 240,
         "Actual launcher did not complete naturally within its original process bound")
    caller_text = execution.get("launcher_working_directory", "")
    package_text = execution.get("package_directory", "")
    caller, package = PureWindowsPath(caller_text), PureWindowsPath(package_text)
    need(caller.is_absolute() and package.is_absolute()
         and ".." not in caller.parts and ".." not in package.parts
         and " " in caller_text and " " in package_text and not caller.is_relative_to(package)
         and package.name == args.package_root.name
         and execution.get("launcher_working_directory_outside_package") is True,
         "Recorded Windows launcher cwd was not an unrelated spaced directory")
    need(timing.get("source_commit") == SOURCE and isinstance(timing.get("display"), str)
         and timing["display"] != "headless" and result.get("display") == timing["display"]
         and any(isinstance(row, dict) and row.get("event") == "workbench_ready"
                 for row in timing.get("events", []))
         and timing.get("teardown_completed") is True,
         "Original launcher lacks source-matched displayed readiness or orderly teardown")
    logs = sorted(directory.glob("*.log"))
    need(member(directory, "workbench.log") in logs, "Original Workbench launcher log is absent")
    for path in logs:
        text = path.read_text(encoding="utf-8", errors="replace")
        need("SCRIPT ERROR:" not in text and "Parse Error:" not in text,
             "Original launcher log contains an error: " + path.name)
    preserved = args.output.parent / (args.output.stem + "-launcher-originals")
    preserved.mkdir(parents=True, exist_ok=False)
    originals = [result_path, member(directory, "installed-execution.json"),
                 member(directory, "art-responsiveness.json"),
                 member(directory, "installed-import-descriptors.json"), *logs, transfer_path]
    records = []
    for original in originals:
        need(not original.is_symlink(), "Original launcher evidence must be a regular file")
        target = preserved / original.name
        need(not target.exists(), "Duplicate preserved launcher record name")
        shutil.copyfile(original, target)
        need(digest(target) == digest(original), "Original launcher record changed during preservation")
        records.append({"name": original.name, "bytes": original.stat().st_size,
                        "sha256": digest(original)})
    REPORT["installed_launcher"] = {
        "result": result, "execution": execution, "timing": timing, "transfer": transfer,
        "originals": records, "preserved_directory": preserved.name,
        "windows_caller_independently_compared": True,
        "source_smoke_reader": {"path": smoke_reader, "git_blob": blob_id(smoke_bytes),
                                "sha256": sha_bytes(smoke_bytes), "entrypoint": "smoke"},
        "scope": "Decode the actual original Windows shipped-CMD execution. No new launcher execution; "
                 "the ordinary Workbench intentionally starts with Art closed.",
    }

def audit_vc(args, manifest):
    root = args.package_root
    provenance_path = member(root, "vc-runtime-provenance.json")
    record = json_file(provenance_path)
    need(record.get("schema") == 1 and record.get("kind") == "app-local-microsoft-visual-c-runtime"
         and record.get("architecture") == "x86_64", "VC provenance kind differs")
    runtime = record.get("runtime", {})
    need(runtime.get("file") == "vcruntime140.dll" and runtime.get("size") == VC_FILES["vcruntime140.dll"][0]
         and runtime.get("sha256") == VC_FILES["vcruntime140.dll"][1]
         and runtime.get("file_version", "").strip() == "14.44.35211.0"
         and runtime.get("pe_machine") == "AMD64 (0x8664)"
         and runtime.get("source_relative_redist_path") ==
             "VC/Redist/MSVC/14.44.35112/x64/Microsoft.VC143.CRT/vcruntime140.dll",
         "VC release artifact provenance differs")
    vs = record.get("visual_studio", {})
    need(vs.get("product_id") == "Microsoft.VisualStudio.Product.Enterprise"
         and vs.get("installation_version") == "17.14.37906.3"
         and vs.get("is_prerelease") is False, "Producer Visual Studio release provenance differs")
    runner = record.get("runner", {})
    need(runner.get("source_commit") == SOURCE and str(runner.get("workflow_run")) == RUN
         and str(runner.get("workflow_attempt")) == "1"
         and runner.get("runner_os") == "Windows", "VC producer identity differs")
    signature = record.get("authenticode", {})
    need(signature.get("status") == "Valid"
         and re.search(r'(?:^|,\s*)O="?Microsoft Corporation"?(?:,|$)', signature.get("signer_subject", "")),
         "VC producer signature observation differs")
    licensing = record.get("licensing", {})
    need(licensing.get("runtime_end_user_license") == "Microsoft-Visual-C-Runtime-LICENSE.docx"
         and licensing.get("developer_license") == "Microsoft-Visual-Studio-2022-LICENSE.docx",
         "VC licence provenance differs")
    files = []
    for name, (size, expected) in sorted(VC_FILES.items()):
        path = member(root, name)
        need(path.stat().st_size == size and digest(path) == expected
             and record.get("files_sha256", {}).get(name) == expected
             and manifest["files_sha256"].get(name) == expected, "VC or licence bytes differ: " + name)
        files.append({"path": name, "bytes": size, "sha256": expected})
    need(manifest.get("vc_runtime_sha256") == VC_FILES["vcruntime140.dll"][1],
         "Manifest VC dependency binding differs")
    REPORT["visual_c_runtime"] = {
        "provenance_sha256": digest(provenance_path), "files": files, "producer_record": record,
        "scope": "Rehashed actual package bytes and authenticated producer-recorded Windows staging observations. "
                 "This Linux reader does not re-execute Authenticode verification or decide licence rights.",
    }


def audit_pe(args):
    executable = shutil.which("objdump")
    need(executable is not None, "objdump is unavailable for the requested static PE review")
    version = subprocess.check_output([executable, "--version"], text=True, timeout=30).splitlines()[0]
    log_root = args.output.parent / (args.output.stem + "-pe")
    log_root.mkdir(parents=True, exist_ok=False)
    names = ("Godot_v4.7-stable_win64.exe", "Godot_v4.7-stable_win64_console.exe",
             NATIVE, RAPIER, "godot/tools/gentek_reciprocal.exe", "vcruntime140.dll")
    rows = []
    root_imports = {path.name.casefold(): path.relative_to(args.package_root).as_posix()
                    for path in args.package_root.iterdir() if path.is_file()}
    for index, name in enumerate(names):
        path = member(args.package_root, name)
        inventory_names = dict(root_imports)
        inventory_names.update({item.name.casefold(): item.relative_to(args.package_root).as_posix()
                                for item in path.parent.iterdir() if item.is_file()})
        with path.open("rb") as stream:
            header = stream.read(64)
            need(len(header) == 64 and header[:2] == b"MZ", "Missing DOS/PE header: " + name)
            offset = struct.unpack_from("<I", header, 0x3c)[0]
            need(64 <= offset <= path.stat().st_size - 24, "Invalid PE offset: " + name)
            stream.seek(offset)
            pe = stream.read(24)
        machine = struct.unpack_from("<H", pe, 4)[0]
        allowed = (0x014c, 0x8664) if name == "godot/tools/gentek_reciprocal.exe" else (0x8664,)
        need(pe[:4] == b"PE\0\0" and machine in allowed,
             "Unexpected PE machine for this Windows package image: " + name)
        completed = subprocess.run([executable, "-p", str(path)], stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, timeout=60, check=False)
        log = log_root / (str(index) + "-" + Path(name).name + ".txt")
        log.write_bytes(completed.stdout)
        need(completed.returncode == 0, "Static objdump failed: " + name)
        text = completed.stdout.decode("utf-8", errors="replace")
        imports = sorted(set(re.findall(r"^\s*DLL Name:\s*(\S+)\s*$", text, flags=re.MULTILINE)),
                         key=str.casefold)
        need(imports, "No static imports were decoded: " + name)
        required_vc = [item for item in imports
                       if re.fullmatch(r"(?:vcruntime|msvcp|concrt)\d+[a-z0-9_]*\.dll", item, re.I)]
        missing = [item for item in required_vc if item.casefold() not in inventory_names]
        need(not missing, "MSVC-family direct import is absent from the application: " + repr(missing))
        need(not any(re.search(r"\d+d\.dll$", item, re.I) for item in required_vc),
             "Debug VC dependency is not an ordinary release dependency")
        rows.append({
            "path": name, "sha256": digest(path), "bytes": path.stat().st_size,
            "pe_machine": {0x8664: "AMD64 (0x8664)", 0x014c: "I386 (0x014c)"}[machine], "imports": imports,
            "application_local_imports": {item: inventory_names[item.casefold()] for item in imports
                                          if item.casefold() in inventory_names},
            "host_imports_not_loader_executed": [item for item in imports
                                                if item.casefold() not in inventory_names],
            "objdump_exit_code": completed.returncode, "log": log.name, "log_sha256": digest(log),
        })
    REPORT["pe_imports"] = {"tool": executable, "tool_version": version, "files": rows,
                           "scope": "Static direct import tables and files present beside the importing image or at the "
                                    "application root only; no Windows loader search execution, transitive host "
                                    "validation or physical owner observation."}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("source-checkout", "producer-directory", "package-root", "source-evidence",
                 "installed-evidence", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    for name in vars(args):
        setattr(args, name, getattr(args, name).resolve())
    need(not args.output.exists(), "Use a fresh supplemental audit receipt")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    raw = Path(__file__).read_bytes()
    REPORT.update(schema="workbench-q5-independent-package-audit-v1", status="failed",
                  source_commit=SOURCE, source_tree=TREE, original_run_id=RUN, original_attempt=1,
                  reader_sha256=sha_bytes(raw), reader_git_blob=blob_id(raw),
                  engine_processes_started=0, physical_owner_acceptance=False,
                  scope="Actual package byte/source/runtime/provenance custody and static PE inspection; "
                        "original A/B/C acceptance is replayed separately by the unchanged Q5 readers.")
    try:
        manifest = audit_inventory(args)
        audit_source_and_runtime(args, manifest)
        audit_evidence_bindings(args)
        audit_launcher_and_transfer(args)
        audit_vc(args, manifest)
        audit_pe(args)
        REPORT["status"] = "passed"
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        REPORT["error"] = str(error)
    finally:
        args.output.write_text(json.dumps(REPORT, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({key: REPORT.get(key) for key in
                      ("status", "source_commit", "source_tree", "reader_git_blob", "error")}, sort_keys=True))
    return int(REPORT["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
