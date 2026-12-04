#!/usr/bin/env python3
"""Package qualified ordinary Workbench sessions for Draft/HOLD owner evaluation.

Reuses the established committed project, generator, dependency and import
stagers. No engine, native runtime, shared pointer or owner acceptance is changed.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_workbench_sessions as sessions
import run_windows_godot_regressions as windows
from verify_workbench_sessions import evidence_path, require, verify_campaign
from strata3_package_portable_verify import archive_member_name, extract_original, inspect_archive, snapshot
from package_explore001_candidate import committed_archive, stage_generator_profiles, stage_project_archive, verify_vc_runtime
from package_wave_flow_candidate import omit_regenerated_imports, REGENERATED_RAPIER_IMPORTS
from package_workbench_landscape_review import DEPENDENCIES

MANIFEST = "evaluation-manifest.json"
KIND = "workbench-session-reliability-owner-evaluation"
ARCHIVE_INPUTS = ["godot", "examples/worldgen", "third_party/godot-runtime.lock.json",
                  "third_party/native-toolchain.lock.json", "third_party/rapier-bvh-build.lock.json",
                  "third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md"]
OMITTED_PLATFORM = {"godot/tools/gentek_reciprocal", "godot/tools/swarm004-runtime.linux.json"}
sha = sessions.digest
write_json = sessions.write_json


def source_identity() -> dict:
    def git(*arguments):
        return subprocess.check_output(["git", *arguments], cwd=ROOT, text=True, timeout=60).strip()
    changed = sessions.git_names(ROOT, "diff", "--name-only", "HEAD") + sessions.untracked_source(ROOT)
    require(not changed, "Commit relevant application and packaging inputs before building an evaluator")
    return {"source_commit": git("rev-parse", "HEAD"), "source_tree": git("rev-parse", "HEAD^{tree}")}


def launcher_text(source: dict) -> str:
    # First run imports its archived project, then starts ordinary Workbench.
    # The real engine status is propagated; diagnostic arguments are explicit.
    return (
        '@echo off\nsetlocal\ncd /d "%~dp0"\n'
        'set "APPDATA=%~dp0userdata\\roaming"\nset "LOCALAPPDATA=%~dp0userdata\\local"\n'
        'set "XDG_DATA_HOME=%~dp0userdata\\roaming"\nset "XDG_CONFIG_HOME=%~dp0userdata\\config"\n'
        f'set "CYBERSAND_SOURCE_REVISION={source["source_commit"]}"\n'
        'set "WB_WORKBENCH_EVALUATOR=1"\n'
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --headless --audio-driver Dummy --path "%~dp0godot" --editor --quit\n'
        'set "workbench_import_exit=%errorlevel%"\n'
        'if not "%workbench_import_exit%"=="0" (\n'
        '  echo Workbench import exited with status %workbench_import_exit%. Keep this console output.\n'
        '  if not "%CYBERSAND_EVALUATOR_AUTOMATED%"=="1" pause\n'
        '  exit /b %workbench_import_exit%\n)\n'
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" %* -- --workbench\n'
        'set "workbench_exit=%errorlevel%"\n'
        'if not "%workbench_exit%"=="0" (\n'
        '  echo Workbench exited with status %workbench_exit%. Keep this console output.\n'
        '  if not "%CYBERSAND_EVALUATOR_AUTOMATED%"=="1" pause\n)\nexit /b %workbench_exit%\n')


def owner_guide(source: dict, campaign: dict) -> str:
    return f"""# CyberSand Workbench session evaluator

Draft/HOLD maintenance candidate. Application source `{source['source_commit']}`,
tree `{source['source_tree']}`. The selected Godot 4.7, native and Rapier builds
retain their original identities in `evaluation-manifest.json`; they are not new builds.
The embedded Windows campaign completed {campaign['summary']['executed_processes']} ordinary
fixture processes in {campaign['repeats']} fixed repetitions. This is hosted functional
qualification, separate from physical owner acceptance and long-term reliability.

## Open and close

Extract the complete archive into a writable folder. Double-click
**Open Workbench.cmd**. The launcher checks/imports the packaged resources before
each ordinary opening and starts Workbench directly. An unsuccessful process exit
keeps the console open so you can copy its output before pressing a key. Your
preferences and saved starting maps stay inside this extracted folder's
`userdata` directory.

The intended owner environment is Windows 11, Ryzen 5 5600X, TITAN RTX and
1920×1080 using the existing Compatibility renderer. Keep the supplied runtime
files together when evaluating this exact package.

## Evaluate everyday sessions

1. Open Workbench, select an environment, switch between the supported modes and
   confirm the active material, camera and simulation controls remain usable.
2. Preview and Place a generated environment. Try Reset and Restore. Cancel a
   second preview and verify the installed World remains available.
3. Enter a name beside **Save start [Ctrl+S]** and save before returning through
   **Workspace → Feature launcher… [F2]**, then confirming **Return without saving**.
   This saves the supported authored starting map, not the complete
   evolved simulation. Open **Development workbench** again, enter the same name
   and choose **Load start**; complete the preview/Place route if shown. Check the
   starting materials. Close the whole application and repeat the reopen using
   the same extracted package.
4. In Engine Lab, choose and save a worker request. Editing or saving leaves the
   active worker unchanged. Return through **Workspace → Feature launcher… [F2]**,
   confirm **Return without saving**, and open a new Workbench
   to apply it; reopening the same package also preserves the saved request. An
   Advanced saved value such as 32 must reopen as 32 with Advanced enabled.
   Record the request separately from observed active workers.
5. With a flyer selected under **Pilot** and Play active, start **Measure while I
   fly**, use **Cancel capture**, then retry and allow the new request its own
   ten-second interval. For **Trace poses: manual**, **Stop trace** saves the
   partial trace; **Cancel capture** marks it cancelled. Pause during an active
   capture and check cancellation before resuming. Use these ordinary controls;
   the separate **TEST IT** launcher support is not included in this compact
   evaluator.
6. Repeat the Menu/F2 return and reopen route, then close the application normally.
   Exercise Liquid, Wave and supported equipment controls as ordinary evaluation;
   forthcoming physics, vehicle and material programmes remain separate.

Closing only the Engine Lab window hides it: active capture and current-session
settings remain. **Restore baseline** restores baseline rates, coupling and ACK
without changing the saved worker request. Returning to the launcher closes the
Workbench session and restores its entry frame-rate cap, VSync and Rapier cadence.
The latest reported action result remains below separate live counters until
another operation reports a result; numerical field changes need not replace it.

## Report an unexpected result

Keep the original archive, `evaluation-manifest.json`, the console output and
your exact steps. Include which project/environment, requested worker count,
panel/request state and whether the application closed normally. Preserve saved
projects before retrying. A successful test footer does not replace a successful
complete process outcome. This evaluator performs no automatic diagnostic cohort,
installation, merge or runtime publication.
"""


def archived_inventory(folder: Path) -> dict[str, str]:
    """Verify each declared application byte against this exact committed archive."""
    result = {}
    selected = {windows.NATIVE, windows.RAPIER}
    with tarfile.open(fileobj=io.BytesIO(committed_archive(ARCHIVE_INPUTS, root=ROOT))) as archive:
        for entry in archive:
            if not entry.isfile() or entry.name.startswith("godot/.godot/") or entry.name in OMITTED_PLATFORM:
                continue
            if ("/bin/" in entry.name and entry.name not in selected) or entry.name in REGENERATED_RAPIER_IMPORTS:
                continue
            path = evidence_path(folder, entry.name)
            data = archive.extractfile(entry).read()
            if data.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
                match = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", data)
                require(match is not None and sha(path) == match[1].decode() and path.stat().st_size == int(match[2]),
                        "Materialized package asset differs from committed bytes: " + entry.name)
                result[entry.name] = match[1].decode()
            else:
                expected = hashlib.sha256(data).hexdigest()
                require(sha(path) == expected, "Archived source differs from the qualified commit: " + entry.name)
                result[entry.name] = expected
    return result


def copy_evidence(source: Path, destination: Path, campaign: dict) -> None:
    names = {"session-results.json", "identity.json", "preflight/" + campaign["preflight"]["log"]}
    parent = campaign.get("parent_budget", {}).get("identity", {})
    names.update(entry["file"] for entry in parent.get("retained_files", {}).values())
    names.update(row["evidence_directory"] + "/" + row["process"]["log"] for row in campaign["results"])
    names.update(row["evidence_directory"] + "/" + row["phase_context"]["file"] for row in campaign["results"])
    names.update(row["evidence_directory"] + "/" + name
                 for row in campaign["results"] for name in row.get("screenshots", {}))
    for name in sorted(names):
        original = evidence_path(source, name)
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(original, target)


def verify(folder: Path, *, pristine: bool = False) -> dict:
    record = json.loads(evidence_path(folder, MANIFEST).read_text(encoding="utf-8"))
    require(record.get("schema_version") == 1 and record.get("kind") == KIND and record.get("draft_hold") is True,
            "Wrong Workbench session evaluator manifest")
    source = source_identity()
    require(all(record.get(key) == value for key, value in source.items()), "Evaluator belongs to another source checkpoint")
    files = record.get("files_sha256")
    require(isinstance(files, dict) and files, "Missing evaluator inventory")
    for name, expected in files.items():
        archive_member_name(name)
        require(sha(evidence_path(folder, name)) == expected, "Original evaluator file changed: " + name)
    required = {*DEPENDENCIES, "vcruntime140.dll", "vc-runtime-provenance.json", "Open Workbench.cmd", "OWNER-EVALUATION.md",
                "qualification/session-results.json", "godot/project.godot", windows.NATIVE, windows.RAPIER}
    require(required <= set(files), "Evaluator omits required source, launchers, evidence or dependencies")
    require(record.get("archived_files_sha256") == archived_inventory(folder), "Contradictory source archive inventory")
    require(record.get("regenerated_imports_sha256") == REGENERATED_RAPIER_IMPORTS, "Changed import-regeneration contract")
    profiles = {path.name: sha(path) for path in (folder / "examples/worldgen").glob("*.json")}
    require(record.get("generator_profiles_sha256") == profiles and all(
        sha(evidence_path(folder, "godot/authoring/worldgen/" + name)) == value for name, value in profiles.items()),
        "Standalone generation profiles differ from archived recipes")
    for name, expected in DEPENDENCIES.items():
        require(files[name] == expected, "Changed pinned dependency: " + name)
    require(record.get("vc_runtime_sha256") == verify_vc_runtime(folder)["files_sha256"]["vcruntime140.dll"],
            "Contradictory VC runtime identity")
    campaign = verify_campaign(folder / "qualification", **source, platform="win32", graphical=True)
    require(record.get("qualification_sha256") == sha(folder / "qualification/session-results.json")
            and record.get("qualification_summary") == campaign["summary"], "Contradictory embedded qualification")
    require((folder / "Open Workbench.cmd").read_text(encoding="utf-8") == launcher_text(source)
            and (folder / "OWNER-EVALUATION.md").read_text(encoding="utf-8") == owner_guide(source, campaign),
            "Launcher or owner instructions differ from the qualified package contract")
    require(record.get("engine_version") == windows.GODOT_VERSION, "Wrong declared engine version")
    for key, relative in (("native", windows.NATIVE), ("rapier", windows.RAPIER)):
        require(campaign["identity"][key]["sha256"] == files[relative], "Tested runtime differs from shipped runtime")
    require(campaign["identity"]["engine"]["sha256"] in (files[name] for name in DEPENDENCIES if name.endswith(".exe")),
            "Tested engine differs from shipped engine")
    tested_engines = {name.replace("\\", "/").rsplit("/", 1)[-1]: value
                      for name, value in campaign["identity"]["engine"].get("files", {}).items()}
    expected_engines = {name: files[name] for name in DEPENDENCIES if name.endswith(".exe")}
    require(tested_engines == expected_engines, "Both actual Windows engine executables require qualification identity")
    runtime = record.get("runtime", {})
    for key, relative in (("cybersand_runtime", windows.NATIVE), ("rapier_runtime", windows.RAPIER)):
        require(runtime.get(key, {}).get("path") == relative and runtime[key].get("sha256") == files[relative]
                and runtime[key].get("size") == (folder / relative).stat().st_size,
                "Declared runtime differs from the authenticated package bytes")
    if pristine:
        require(snapshot(folder) == {**files, MANIFEST: sha(folder / MANIFEST)}, "Unlisted or generated file in fresh evaluator")
    return record


def build(args) -> dict:
    source = source_identity()
    campaign = verify_campaign(args.qualification, **source, platform="win32", graphical=True,
                               current_inputs=sessions.source_inputs())
    runtime = windows.verify_retained_runtime(ROOT)
    dependencies = args.dependencies.resolve(strict=True)
    for name, expected in DEPENDENCIES.items():
        require(sha(dependencies / name) == expected, "Pinned package dependency differs: " + name)
    vc = verify_vc_runtime(dependencies)
    output = args.output.resolve()
    require(not output.exists(), "Use a new evaluator output directory")
    require(args.archive is None or not args.archive.exists(), "Do not replace an existing evaluator archive")
    require(args.archive is None or not args.archive.with_suffix(".receipt.json").exists(),
            "Do not replace an existing evaluator archive receipt")
    output.mkdir(parents=True)
    stage_project_archive(committed_archive(ARCHIVE_INPUTS, root=ROOT), None, output, root=ROOT)
    profiles = stage_generator_profiles(output)
    omitted = omit_regenerated_imports(output)
    for name in (*DEPENDENCIES, "vcruntime140.dll", "vc-runtime-provenance.json"):
        shutil.copyfile(dependencies / name, output / name)
    (output / "Open Workbench.cmd").write_text(launcher_text(source), encoding="utf-8", newline="\r\n")
    (output / "OWNER-EVALUATION.md").write_text(owner_guide(source, campaign), encoding="utf-8", newline="\n")
    copy_evidence(args.qualification, output / "qualification", campaign)
    record = {"schema_version": 1, "kind": KIND, "draft_hold": True, **source, "runtime": runtime,
              "engine_version": windows.GODOT_VERSION, "generator_profiles_sha256": profiles,
              "regenerated_imports_sha256": omitted, "vc_runtime_sha256": vc["files_sha256"]["vcruntime140.dll"],
              "qualification_sha256": sha(output / "qualification/session-results.json"),
              "qualification_summary": campaign["summary"], "archived_files_sha256": archived_inventory(output),
              "files_sha256": snapshot(output)}
    write_json(output / MANIFEST, record)
    verify(output, pristine=True)
    require(source_identity() == source and windows.verify_retained_runtime(ROOT) == runtime,
            "Source or runtime changed during packaging")
    if args.archive is not None:
        args.archive.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(args.archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for name in sorted([*record["files_sha256"], MANIFEST]):
                archive.write(output / name, name)
        write_json(args.archive.with_suffix(".receipt.json"), {
            **source, "archive": args.archive.name, "sha256": sha(args.archive), "bytes": args.archive.stat().st_size,
            "manifest_sha256": sha(output / MANIFEST), "disposition": "Draft/HOLD; downloaded execution still required"})
    return record


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    make = commands.add_parser("build")
    for name in ("dependencies", "qualification", "output"):
        make.add_argument("--" + name, type=Path, required=True)
    make.add_argument("--archive", type=Path)
    check = commands.add_parser("verify")
    check.add_argument("package", type=Path)
    check.add_argument("--pristine", action="store_true")
    extract = commands.add_parser("extract")
    extract.add_argument("--archive", type=Path, required=True)
    extract.add_argument("--sha256", required=True)
    extract.add_argument("--manifest-sha256", required=True)
    extract.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.command == "build":
        record = build(args)
    elif args.command == "verify":
        record = verify(args.package, pristine=args.pristine)
    else:
        _, files, _ = inspect_archive(args.archive, args.sha256, args.manifest_sha256)
        extract_original(args.archive, args.output, files)
        record = verify(args.output, pristine=True)
    print(json.dumps({"source_commit": record["source_commit"], "kind": record["kind"], "draft_hold": record["draft_hold"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
