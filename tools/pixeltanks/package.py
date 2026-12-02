#!/usr/bin/env python3
"""Seal or freshly extract an attested PixelTanks Windows evaluator."""
from __future__ import annotations
import argparse
import json
from pathlib import Path, PurePosixPath
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT / "tools/ci"))
import native_candidate_identity as native
import run_workbench_actor_qualification as custody
from qualify import FOCUSED, REGRESSIONS, sha, verify_report, write


def build(args) -> None:
    candidate = custody.candidate(args.candidate,"windows")
    report = verify_report(args.qualification,require_graphical=True,required=FOCUSED + REGRESSIONS)
    if report.get("candidate") != candidate or report.get("source_commit") != candidate["source_commit"]:
        raise ValueError("Qualification belongs to another source/runtime")
    native.verify(ROOT,args.candidate)
    if args.archive.exists() or args.output.exists():
        raise ValueError("Package and archive outputs must be new")
    subprocess.run([sys.executable,str(ROOT / "tools/package_explore001_candidate.py"),
        "--engine",str(args.engine),"--engine-notices",str(args.notices),"--vc-runtime",str(args.vc_runtime),
        "--native-candidate",str(args.candidate),"--output",str(args.output),
        "--readme","docs/operations/pixeltanks-mechanogenesis-evaluation.md"],cwd=ROOT,check=True)
    launcher = args.output / "tools/pixeltanks/launch.ps1"
    launcher.parent.mkdir(parents=True)
    launcher.write_bytes(subprocess.check_output(["git","show","HEAD:tools/pixeltanks/launch.ps1"],cwd=ROOT))
    entries = (("Open PixelTanks.cmd","Tanks","expedition"),
               ("Open Quarry Works.cmd","Tanks","quarry_works"),
               ("Open Floodplain.cmd","Tanks","floodplain"),
               ("Open Vertical Frontier.cmd","Tanks","vertical_frontier"),
               ("Open Proving Ground.cmd","Tanks","proving_ground"),
               ("Open Sandbox.cmd","Tanks","open_sandbox"),
               ("Open Track Lab.cmd","TrackLab","expedition"),
               ("Open Machinery Lab.cmd","MachineryLab","expedition"),
               ("Open Shared Workbench.cmd","Workbench","expedition"),
               ("Open Workbench.cmd","Workbench","expedition"),
               ("Verify and Open Workbench.cmd","Workbench","expedition"))
    for name,mode,world in entries:
        (args.output / name).write_text('@echo off\nsetlocal\ncd /d "%~dp0"\n'
            'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File '
            '"%~dp0tools\\pixeltanks\\launch.ps1" '
            f'-ExpectedSource {candidate["source_commit"]} -Mode {mode} -World {world} %*\n'
            'set "RC=%errorlevel%"\n'
            'if not "%RC%"=="0" (echo Launch failed; retain this message and logs. & if "%CI%"=="" pause)\n'
            'exit /b %RC%\n',
            encoding="utf-8",newline="\r\n")
    # Replace the shared packager's historical programme checklist with this mission's committed owner guide.
    (args.output / "OWNER-ACCEPTANCE.md").write_bytes(subprocess.check_output(
        ["git","show","HEAD:docs/operations/pixeltanks-mechanogenesis-owner-checklist.md"],cwd=ROOT))
    # Mutable editor import descriptors are regenerated in the execution copy.
    for descriptor in (args.output / "godot").rglob("*.import"):
        descriptor.unlink()
    manifest_path = args.output / "candidate-manifest.json"
    manifest = json.loads(manifest_path.read_text())
    manifest.update(purpose="PIXELTANKS-MECHANOGENESIS-001 Windows owner evaluation; Draft/HOLD",
                    qualification_report_sha256=sha(args.qualification),owner_accepted=False,
                    entry_points=[entry[0] for entry in entries])
    manifest["files_sha256"] = {p.relative_to(args.output).as_posix():sha(p)
        for p in sorted(args.output.rglob("*")) if p.is_file() and p != manifest_path}
    write(manifest_path,manifest)
    custody.verify_package(args.output.resolve(),candidate)
    args.archive.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(args.archive,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as archive:
        for path in sorted(args.output.rglob("*")):
            if path.is_file(): archive.write(path,path.relative_to(args.output).as_posix())
    record={"schema":"cybersand-pixeltanks-package-v1","source_commit":candidate["source_commit"],
            "source_tree":candidate["source_tree"],"native_sha256":candidate["sha256"],
            "archive":args.archive.name,"archive_sha256":sha(args.archive),
            "archive_bytes":args.archive.stat().st_size,"manifest_sha256":sha(manifest_path),
            "qualification_sha256":sha(args.qualification),"extracted_execution":"pending","owner_accepted":False}
    write(args.archive.with_suffix(".json"),record)
    print(json.dumps(record,sort_keys=True))


def extract(args) -> None:
    record=json.loads(args.receipt.read_text())
    if record.get("schema") != "cybersand-pixeltanks-package-v1" or args.output.exists() \
            or record.get("source_commit") != args.expected_source \
            or sha(args.archive) != record.get("archive_sha256"):
        raise ValueError("Fresh extraction source or archive identity mismatch")
    candidate=custody.candidate(args.candidate,"windows")
    if candidate["source_commit"] != args.expected_source or candidate["source_tree"] != record.get("source_tree") \
            or candidate["sha256"] != record.get("native_sha256"):
        raise ValueError("Package receipt and attested candidate identities differ")
    with zipfile.ZipFile(args.archive) as archive:
        seen=set()
        total=0
        for item in archive.infolist():
            name=PurePosixPath(item.filename)
            if name.is_absolute() or ".." in name.parts or "\\" in item.filename or ":" in item.filename \
                    or item.filename.casefold() in seen or (item.external_attr >> 16) & 0xf000 == 0xa000:
                raise ValueError("Unsafe, duplicate or linked archive member")
            seen.add(item.filename.casefold())
            total += item.file_size
        if len(seen)>20000 or total>4*1024**3:
            raise ValueError("Package exceeds bounded extraction capacity")
        archive.extractall(args.output)
    manifest_path=args.output / "candidate-manifest.json"
    if sha(manifest_path) != record["manifest_sha256"]:
        raise ValueError("Extracted manifest differs from sealed archive")
    custody.verify_package(args.output.resolve(),candidate)
    print(json.dumps({"status":"verified","source_commit":args.expected_source,
                      "archive_sha256":record["archive_sha256"],"path":str(args.output)}))


def main() -> None:
    parser=argparse.ArgumentParser(description=__doc__)
    commands=parser.add_subparsers(dest="command",required=True)
    build_parser=commands.add_parser("build")
    for name in ("candidate","qualification","engine","notices","vc-runtime","output","archive"):
        build_parser.add_argument("--"+name,type=Path,required=True)
    extract_parser=commands.add_parser("extract")
    for name in ("candidate","archive","receipt","output"):
        extract_parser.add_argument("--"+name,type=Path,required=True)
    extract_parser.add_argument("--expected-source",required=True)
    args=parser.parse_args()
    (build if args.command=="build" else extract)(args)


if __name__=="__main__": main()
