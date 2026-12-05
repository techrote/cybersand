#!/usr/bin/env python3
"""Assemble and execute the source-matched production-convergence evaluator.

The existing desktop packager owns engine, native, LFS and VC runtime custody.
This adapter supplies the normal Shared Workbench launcher and a complete payload
manifest. The old dedicated Wave fixture remains in the payload for regression
use but is no longer the human evaluation entry point.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import shutil
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ci"))
import production_runtime_publication as publication
MISSION = "PRODUCTION-CONVERGENCE-CLOSEOUT-001"
OWNER_GUIDE = "docs/operations/production-convergence-closeout.md"
OWNER_SCRIPT = "tools/acceptance/production_convergence_owner.ps1"
PURPOSE = "Production performance candidate; Draft/HOLD pending explicit owner physical acceptance"
EXECUTION_SCHEMA = "production-convergence-windows-package-execution-v1"
QUALIFY_GRAPHICAL = False
REQUIRE_SPACE_PATH = False
COMPLETE_COMPLEX_PROCESS_BUDGET = False


def complex_case_seconds(policy):
    return (policy.complex_process_seconds() if COMPLETE_COMPLEX_PROCESS_BUDGET
            else policy.watchdog_seconds("complex_fixture_seconds"))


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def files(root: Path) -> dict[str, str]:
    return {path.relative_to(root).as_posix(): sha(path)
            for path in sorted(root.rglob("*"))
            if path.is_file() and path != root / "candidate-manifest.json"}


def archive_environment() -> dict[str, str]:
    environment = os.environ.copy()
    count = environment.get("GIT_CONFIG_COUNT", "0")
    publication.engine.require(count.isdecimal(), "Invalid inherited Git environment configuration count")
    offset = int(count)
    # git archive applies working-tree conversion, including host autocrlf.
    # Append child-only overrides; preserve preceding configuration and explicit
    # .gitattributes eol settings (for example the intended CRLF launchers).
    for key, value in (("core.autocrlf", "false"), ("core.eol", "lf")):
        environment[f"GIT_CONFIG_KEY_{offset}"] = key
        environment[f"GIT_CONFIG_VALUE_{offset}"] = value
        offset += 1
    environment["GIT_CONFIG_COUNT"] = str(offset)
    # Archive pointers without downloading excluded platform libraries. The
    # inherited packager copies and verifies only admitted, materialized LFS.
    environment["GIT_LFS_SKIP_SMUDGE"] = "1"
    return environment


def stage_runtime_evidence(bundle: Path, destination: Path, identity: dict) -> dict:
    provenance = publication.engine.verify_bundle(
        bundle, "windows", identity["source_commit"], validated=True)
    publication.engine.require(provenance["sha256"] == identity["native_sha256"]
                               == sha(destination / publication.engine.RUNTIMES["windows"]),
                               "Validated runtime differs from the packaged DLL")
    provenance_name = "source-built-runtime-provenance.json"
    evidence = "qualification/runtime/"
    log_names = [name + ".log" for name in ["import", *publication.engine.CASE_MARKERS]]
    report = json.loads((bundle / "validation.json").read_text(encoding="utf-8"))
    supplemental = report.get("supplemental_files_sha256", {})
    inputs = {provenance_name: publication.engine.manifest_path(bundle, "windows"),
              evidence + "validation.json": bundle / "validation.json"}
    inputs.update({evidence + name: bundle / name for name in log_names})
    inputs.update({evidence + name: bundle / name for name in supplemental})
    payload = {name: path.read_bytes() for name, path in inputs.items()}
    # Bind the exact bytes being copied to the admitted report, including all
    # required focused logs and import. Keep the verifier's real platform/source
    # checks; copying a compiler string alone cannot qualify a runtime.
    publication.engine.require(json.loads(payload[provenance_name]) == provenance,
                               "Validated runtime provenance changed before packaging")
    publication.engine.require(hashlib.sha256(payload[evidence + "validation.json"]).hexdigest()
                               == provenance["validation_sha256"], "Validated report changed before packaging")
    report = json.loads(payload[evidence + "validation.json"])
    for name in log_names:
        publication.engine.require(hashlib.sha256(payload[evidence + name]).hexdigest()
                                   == report["log_sha256"][name], "Validated log changed before packaging: " + name)
    for name, expected_digest in supplemental.items():
        publication.engine.require(hashlib.sha256(payload[evidence + name]).hexdigest() == expected_digest,
                                   "Validated supplemental custody changed before packaging: " + name)
    for name in payload:
        publication.engine.require(not (destination / name).exists(), "Runtime evidence destination already exists: " + name)
    for name, data in payload.items():
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    result = {"provenance": provenance_name, "validation": evidence + "validation.json",
              "logs": [evidence + name for name in log_names]}
    if supplemental:
        result["supplemental"] = [evidence + name for name in supplemental]
    return result


def stage_workbench_launcher(output: Path, console: str, source_commit: str, packaged_start: str | None) -> None:
    publication.engine.require(packaged_start is None, "Production evaluator has no substituted authored scene")
    # Keep sealed source immutable. Import and execution use private copies.
    sys.path.insert(0, str(ROOT / "tools"))
    import package_explore001_candidate as desktop
    payload = desktop.committed_archive(["native/include", "native/src", OWNER_SCRIPT])
    desktop.stage_project_archive(payload, None, output)
    launcher = (
        '@echo off\nsetlocal\ncd /d "%~dp0"\nset "convergence_smoke="\n'
        'if /i "%~1"=="--headless" set "convergence_smoke=-HeadlessSmoke"\n'
        'if /i "%~1"=="--graphical-smoke" set "convergence_smoke=-GraphicalSmoke"\n'
        '"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoLogo -NoProfile '
        '-ExecutionPolicy Bypass -File "%~dp0' + OWNER_SCRIPT.replace("/", "\\") + '" '
        '-PackageRoot "%~dp0." -ExpectedSource ' + source_commit + ' -ExpectedMission ' + MISSION + ' %convergence_smoke%\n'
        'set "convergence_exit=%errorlevel%"\n'
        'if not "%convergence_exit%"=="0" if "%convergence_smoke%"=="" pause\n'
        'exit /b %convergence_exit%\n'
    )
    for name in ("Open Workbench.cmd", "Verify and Open Workbench.cmd"):
        (output / name).write_text(launcher, encoding="utf-8", newline="\r\n")


def build(args) -> None:
    command = [sys.executable, str(ROOT / "tools/package_explore001_candidate.py"),
               "--engine", str(args.engine), "--engine-notices", str(args.engine_notices),
               "--native-candidate", str(args.native_candidate),
               "--vc-runtime", str(args.vc_runtime), "--output", str(args.output),
               "--readme", OWNER_GUIDE]
    subprocess.run(command, cwd=ROOT, check=True, timeout=600, env=archive_environment())
    path = args.output / "candidate-manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))
    publication.engine.require(manifest.get("files_sha256") == files(args.output),
                               "Desktop package changed before production adaptation")
    qualification = stage_runtime_evidence(args.native_candidate, args.output, manifest)
    shutil.copyfile(publication.engine.manifest_path(args.native_candidate, "windows"),
                    args.output / "godot/addons/cybersand_native/runtime-provenance.json")
    omitted = {}  # Preserve authored sidecars; import modifies only private copies.
    console = args.engine.with_name(args.engine.stem + "_console.exe").name
    packaged_start = None
    stage_workbench_launcher(args.output, console, manifest["source_commit"], packaged_start)
    manifest.update(mission=MISSION, owner_acceptance="HOLD", purpose=PURPOSE,
                    launcher="Open Workbench.cmd", regenerated_imports_sha256=omitted,
                    runtime_qualification=qualification,
                    files_sha256=files(args.output))
    path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(path)


def verify(package: Path) -> dict:
    path = package / "candidate-manifest.json"
    manifest = json.loads(path.read_text(encoding="utf-8"))
    publication.engine.require(manifest.get("mission") == MISSION
                               and manifest.get("owner_acceptance") == "HOLD", "Wrong evaluator disposition")
    publication.engine.require(manifest.get("launcher") == "Open Workbench.cmd",
                               "Wrong evaluation launcher")
    publication.engine.require(manifest.get("files_sha256") == files(package),
                               "Extracted evaluation payload differs from its SHA-256 manifest")
    publication.engine.require(sha(package / publication.engine.RUNTIMES["windows"])
                               == manifest.get("native_sha256"), "Evaluation native runtime changed")
    return manifest


def verify_original_payload(package: Path, manifest: dict, manifest_sha256: str) -> None:
    publication.engine.require(sha(package / "candidate-manifest.json") == manifest_sha256,
                               "Package manifest changed during qualification")
    # Import and owner play occur in private copies. Every original delivered
    # file, including authored sidecars, must remain byte-exact.
    for name, digest in manifest["files_sha256"].items():
        publication.engine.require((package / name).is_file() and sha(package / name) == digest,
                                   "Packaged input changed during execution: " + name)


def qualify(args) -> None:
    publication.engine.require(sys.platform == "win32", "Windows package must execute on Windows")
    package, output = args.package.resolve(), args.output.resolve()
    phase = getattr(args, "phase", "all")
    publication.engine.require(phase in ("all", "headless", "graphical")
                               and (phase != "graphical" or QUALIFY_GRAPHICAL), "Unregistered evaluator execution phase")
    publication.engine.require(not REQUIRE_SPACE_PATH or " " in str(package),
                               "Independent cumulative extraction must exercise a path containing spaces")
    manifest = verify(package)
    expected = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
    publication.engine.require(manifest.get("source_commit") == expected,
                               "Evaluation source differs from qualification checkout")
    publication.engine.require(not output.is_relative_to(package), "Evidence must be outside the sealed payload")
    output.mkdir(parents=True, exist_ok=False)
    godot = package / "Godot_v4.7-stable_win64_console.exe"
    runner = publication.engine.runner
    stage = output / "test-source"
    shutil.copytree(package, stage)
    unrelated = output / "unrelated-working-directory"
    unrelated.mkdir()
    # The profile isolates environments; the underlying runner owns command globals.
    underlying = publication._runner
    ordinary_root = underlying.ROOT
    underlying.ROOT = stage
    ordinary_command = underlying.case_command

    def package_command(binary, case, platform=sys.platform):
        if case.name in ("launcher", "launcher_graphical"):
            # The shared runner retains process-tree cleanup, telemetry and the
            # full watchdog. Its cwd is unrelated to the extracted package, so
            # CMD exercises the delivered launcher's own path and import logic.
            flag = "--graphical-smoke" if case.name == "launcher_graphical" else "--headless"
            return ["cmd.exe", "/d", "/c", "call", str(package / "Open Workbench.cmd"), flag]
        return ordinary_command(binary, case, platform)

    underlying.case_command = package_command
    policy = runner.execution_policy
    cases = [
        runner.Case("import", ("--editor", "--quit"), policy.watchdog_seconds("godot_import_seconds"), 3),
        runner.Case("test_wave_flow", ("--script", "res://tests/test_wave_flow.gd"),
                    complex_case_seconds(policy), 60),
        runner.Case("test_workbench_canvas", ("--script", "res://tests/test_workbench_canvas.gd"),
                    complex_case_seconds(policy), 60),
        runner.Case("test_workbench_wave", ("--script", "res://tests/test_workbench_wave.gd"),
                    complex_case_seconds(policy), 60),
        runner.Case("launcher", (),
                    policy.watchdog_seconds("ordinary_case_seconds"), 10),
    ]
    if QUALIFY_GRAPHICAL and phase != "headless":
        graphical = [
            runner.Case("test_workbench_canvas_graphical", ("--rendering-driver", "opengl3_angle",
                        "--script", "res://tests/test_workbench_canvas.gd"),
                        complex_case_seconds(policy), 60, requires_display=True),
            runner.Case("launcher_graphical", (),
                        policy.watchdog_seconds("ordinary_case_seconds"), 10, requires_display=True),
        ]
        cases = [cases[0], *graphical] if phase == "graphical" else [*cases, *graphical]
    report = {"schema": EXECUTION_SCHEMA, "source_commit": expected,
              "native_sha256": manifest["native_sha256"], "manifest_sha256": sha(package / "candidate-manifest.json"),
              "package_path": str(package), "launcher_working_directory": str(unrelated),
              "graphical_required": QUALIFY_GRAPHICAL, "owner_acceptance": "HOLD",
              "execution_phase": phase, "required_case_names": [case.name for case in cases],
              "complete_budget_seconds": sum(case.timeout + policy.godot_process_cleanup_seconds() for case in cases)
                  + policy.watchdog_seconds("godot_setup_seconds") + policy.watchdog_seconds("godot_metadata_seconds"),
              "status": "running", "cases": []}
    try:
        for case in cases:
            underlying.ROOT = unrelated if case.name.startswith("launcher") else stage
            kwargs = {}
            if case.name == "test_workbench_canvas_graphical":
                kwargs["env"] = dict(os.environ, CYBERSAND_WORKBENCH_CAPTURE=str(output / "workbench-canvas.png"))
            result, failed = runner.run_case(str(godot), case, output,
                                             "preflight" if case.name == "import" else "case", **kwargs)
            if case.name.startswith("launcher"):
                # The delivered launcher chooses its persistent evaluator profile.
                result = dict(result)
                result.pop("user_data_isolation", None)
                result["owner_profile_scope"] = "private-per-source-runtime; paths in " + case.name + ".log"
                result["working_directory"] = str(unrelated)
            report["cases"].append(result)
            (output / "qualification.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
            publication.engine.require(not failed and result.get("skip_messages") == [],
                                       "Extracted evaluation execution failed: " + case.name)
            if case.name in publication.engine.CASE_MARKERS:
                publication.engine.require(len(re.findall(publication.engine.CASE_MARKERS[case.name],
                    (output / (case.name + ".log")).read_text(encoding="utf-8"))) == 1,
                    "Missing or ambiguous actual test result: " + case.name)
            if case.name in ("test_workbench_canvas", "test_workbench_canvas_graphical"):
                publication.engine.require(len(re.findall(r"(?m)^WORKBENCH_CANVAS [1-9][0-9]* checks, 0 failures\s*$",
                    (output / (case.name + ".log")).read_text(encoding="utf-8"))) == 1,
                    "Missing or ambiguous completed canvas result")
            if case.name == "test_workbench_canvas_graphical":
                capture = output / "workbench-canvas.png"
                publication.engine.require(capture.is_file() and capture.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
                                           and capture.stat().st_size > 1024,
                                           "Graphical canvas did not retain its drawn-frame capture")
                report["drawn_frame_sha256"] = sha(capture)
            if case.name.startswith("launcher"):
                publication.engine.require("SHARED_WORKBENCH_LAUNCH_READY" in (output / (case.name + ".log")).read_text(encoding="utf-8"),
                                           "Launcher did not enter the Shared Workbench")
        verify_original_payload(package, manifest, report["manifest_sha256"])
        verify(package)
    except Exception as error:
        report["status"] = "failed"
        report["failure"] = type(error).__name__ + ": " + str(error)
        report["log_sha256"] = {path.name: sha(path) for path in output.glob("*.log")}
        (output / "qualification.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        raise
    finally:
        underlying.ROOT = ordinary_root
        underlying.case_command = ordinary_command
    # Retain failed execution copies; successful evidence only needs the logs.
    try:
        shutil.rmtree(stage)
        report["temporary_project_removed"] = True
    except OSError as error:
        report["temporary_project_removed"] = False
        report["temporary_project_cleanup_error"] = str(error)
    report["status"] = "passed"
    report["payload_unchanged"] = True
    report["log_sha256"] = {path.name: sha(path) for path in output.glob("*.log")}
    (output / "qualification.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("build")
    for name in ("engine", "engine-notices", "native-candidate", "vc-runtime", "output"):
        create.add_argument("--" + name, type=Path, required=True)
    check = commands.add_parser("qualify")
    check.add_argument("--package", type=Path, required=True)
    check.add_argument("--output", type=Path, required=True)
    check.add_argument("--phase", choices=("all", "headless", "graphical"), default="all")
    args = parser.parse_args()
    {"build": build, "qualify": qualify}[args.command](args)


if __name__ == "__main__":
    main()
