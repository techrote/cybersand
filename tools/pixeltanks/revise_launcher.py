#!/usr/bin/env python3
"""Reseal one committed launcher change over a verified, unchanged runtime candidate.

The native/application source identity remains the original candidate. The
packaging revision has its own Git identity and explicit byte-level delta.
No native build or application qualification identity is rewritten.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
from types import SimpleNamespace
import zipfile

ROOT = Path(__file__).resolve().parents[2]
LAUNCHER = "tools/pixeltanks/launch.ps1"
BASE_SOURCE = "0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8"
BASE_ARCHIVE = "13fea1d785eba3c111b9697e45b96d92d9ee31d6260cfd969caf9bc5f66bb5f1"

def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=root)

def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False)+"\n", encoding="utf-8")

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("runtime-repo","candidate","archive","receipt","output","revised-archive"):
        parser.add_argument("--"+name, type=Path, required=True)
    args = parser.parse_args()
    runtime = args.runtime_repo.resolve(strict=True)
    old = json.loads(args.receipt.read_text(encoding="utf-8"))
    if old.get("source_commit") != BASE_SOURCE or old.get("archive_sha256") != BASE_ARCHIVE or sha(args.archive) != BASE_ARCHIVE:
        raise ValueError("Launcher revision requires the exact retained failed archive")
    if git(runtime,"rev-parse","HEAD").decode().strip() != BASE_SOURCE:
        raise ValueError("Original runtime checkout identity changed")
    revision = git(ROOT,"rev-parse","HEAD").decode().strip()
    revision_tree = git(ROOT,"rev-parse","HEAD^{tree}").decode().strip()
    changed = set(git(ROOT,"diff","--name-only",BASE_SOURCE,revision).decode().splitlines())
    allowed = {LAUNCHER, "tools/pixeltanks/revise_launcher.py", ".github/workflows/pixeltanks-package-followup.yml"}
    unexpected = [p for p in changed if p not in allowed and not p.startswith(("docs/","evidence/")) and p != "tools/pixeltanks/baseline.json"]
    if unexpected:
        raise ValueError("Runtime source changed outside the declared packaging revision: "+repr(unexpected))
    if args.output.exists() or args.revised_archive.exists():
        raise ValueError("Revision output must be fresh")
    sys.path.insert(0, str(runtime/"tools/pixeltanks"))
    spec = importlib.util.spec_from_file_location("pixeltanks_original_package", runtime/"tools/pixeltanks/package.py")
    package = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(package)
    package.extract(SimpleNamespace(candidate=args.candidate,archive=args.archive,receipt=args.receipt,
                                    output=args.output,expected_source=BASE_SOURCE))
    candidate = package.custody.candidate(args.candidate,"windows")
    manifest_path = args.output/"candidate-manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    old_files = dict(manifest["files_sha256"])
    actual_paths = {p.relative_to(args.output).as_posix() for p in args.output.rglob("*") if p.is_file() and p != manifest_path}
    if actual_paths != set(old_files):
        raise ValueError("Original payload file membership differs from its seal")
    launcher_bytes = git(ROOT,"show","HEAD:"+LAUNCHER)
    new_hash = hashlib.sha256(launcher_bytes).hexdigest()
    if new_hash == old_files[LAUNCHER] or b"Get-PixelTanksSha256" not in launcher_bytes:
        raise ValueError("Expected committed launcher correction is absent")
    (args.output/LAUNCHER).write_bytes(launcher_bytes)
    actual = {p:sha(args.output/p) for p in sorted(old_files)}
    delta = [p for p in actual if actual[p] != old_files[p]]
    if delta != [LAUNCHER]:
        raise ValueError("Launcher revision changed other application bytes: "+repr(delta))
    revision_record = {
        "kind":"launcher-only-package-revision",
        "source_commit":revision,"source_tree":revision_tree,
        "runtime_source_commit":BASE_SOURCE,"runtime_source_tree":old["source_tree"],
        "base_archive_sha256":BASE_ARCHIVE,"base_manifest_sha256":old["manifest_sha256"],
        "reason":"Replace unavailable Windows PowerShell Get-FileHash with the verifier's equivalent streaming .NET SHA256 calculation",
        "changed_payloads":{LAUNCHER:{"before_sha256":old_files[LAUNCHER],"after_sha256":new_hash}},
        "unchanged_payload_files":len(old_files)-1,
        "native_and_application_bytes_unchanged":True,
        "owner_accepted":False
    }
    manifest["files_sha256"] = actual
    manifest["packaging_revision"] = revision_record
    write(manifest_path,manifest)
    package.custody.verify_package(args.output.resolve(),candidate)
    args.revised_archive.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(args.revised_archive,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as output:
        for path in sorted(args.output.rglob("*")):
            if path.is_file():
                output.write(path,path.relative_to(args.output).as_posix())
    receipt = dict(old)
    receipt.update(archive=args.revised_archive.name,archive_bytes=args.revised_archive.stat().st_size,
                   archive_sha256=sha(args.revised_archive),manifest_sha256=sha(manifest_path),
                   packaging_revision=revision_record,extracted_execution="pending",owner_accepted=False)
    write(args.revised_archive.with_suffix(".json"),receipt)
    print(json.dumps(receipt,sort_keys=True))

if __name__ == "__main__":
    main()
