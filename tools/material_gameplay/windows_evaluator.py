#!/usr/bin/env python3
"""Build one Draft/HOLD laboratory evaluator from unchanged published runtimes.

The existing validators and staging functions retain their original contracts.
This tool records a separate, deliberately bounded application observation; it
does not call a complete-registry packager or rewrite runtime publication.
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
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[2]
BRANCH = "research/material-interaction-gameplay-laboratory-001"
MANUAL_BRANCHES = ("codex/admit-creative", "codex/admit-refinement", "codex/admit-web", "codex/admit-wave", "codex/admit-assists", "codex/admit-drain", "codex/admit-tracks", "codex/admit-split", "codex/admit-tower", "codex/recover-air", "codex/m5-loaded-support", "codex/m5-tower-tie", "codex/workbench-sky-hud", "codex/boat-driver-phase", "codex/grey-area-recovery", "codex/m5-debris-sleep", "codex/m5-exact-settle", "codex/track-coupling-004", "codex/harbour-controls-004", "codex/m5-awake-dependencies", "codex/m5-sleep-load-001", "codex/m5-lever-holds-001")
WORKFLOW = ".github/workflows/material-gameplay-laboratory-windows.yml"
REQUEST = ".github/material-gameplay-laboratory-windows-request.json"
GUIDE = "docs/operations/material-interaction-gameplay-laboratory-001"
SCENE = "mig001_saltworks_reservoir"
TICKS = 1200
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
CLI = "godot/tools/gentek_reciprocal.exe"
SOURCES = (
    "godot", "native/include", "native/src", "examples/worldgen", "examples/material_gameplay_lab",
    "materials/catalogue", GUIDE, "docs/systems/material-behaviour-primitives.md",
    "docs/systems/materials-and-rule-kernels.md", "THIRD_PARTY_NOTICES.md", "LICENSE_STATUS.md",
    "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
    "third_party/rapier-bvh-build.lock.json",
)
NOTICE_HASHES = {
    "LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d",
}


def require(value: object, message: str) -> None:
    if not value:
        raise ValueError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True, timeout=90).strip()


def safe_name(value: str) -> str:
    path = PurePosixPath(value)
    require(value and not path.is_absolute() and path.as_posix() == value
            and ".." not in path.parts and "\\" not in value and ":" not in value,
            "Unsafe package path: " + value)
    return value


def inventory(directory: Path) -> dict[str, str]:
    result = {}
    for path in sorted(directory.rglob("*")):
        require(not path.is_symlink(), "Package cannot contain a symlink: " + str(path))
        if path.is_file():
            result[path.relative_to(directory).as_posix()] = sha(path)
    return result


def verify_files(directory: Path, expected: dict[str, str], *, exact: bool = False) -> dict[str, str]:
    for name, digest in expected.items():
        safe_name(name)
        path = directory / name
        require(re.fullmatch(r"[0-9a-f]{64}", digest) and path.is_file()
                and not path.is_symlink() and sha(path) == digest,
                "Missing or changed immutable package file: " + name)
    current = inventory(directory)
    if exact:
        require(current == expected, "Extracted package has missing or additional files")
    return {name: digest for name, digest in current.items() if name not in expected}


def validate_request(record: dict, environment: dict, expected_source: str, actual_source: str) -> dict:
    require(re.fullmatch(r"[0-9a-f]{40}", expected_source) and actual_source == expected_source,
            "Checkout is not the exact requested event source")
    require(record.get("schema") == "cybersand-material-gameplay-windows-request-v1"
            and record.get("mission") == "MATERIAL-INTERACTION-AND-GAMEPLAY-LABORATORY-001"
            and re.fullmatch(r"mig001-windows-evaluator-[A-Za-z0-9._-]+", str(record.get("request_id", "")))
            and record.get("branch") == BRANCH and record.get("source_selection") == "exact-event-head"
            and record.get("representative_scene") == SCENE and record.get("required_completed_tick") == TICKS
            and record.get("disposition") == "Experimental / Draft / HOLD",
            "Unexpected explicit laboratory request")
    require(all(record.get(key) is False for key in (
        "native_rebuild", "runtime_publication", "complete_registry_claim", "owner_physical_acceptance")),
        "This request must preserve the bounded Draft/HOLD scope")
    ref = environment.get("GITHUB_REF", "")
    event = environment.get("GITHUB_EVENT_NAME")
    allowed = ref == "refs/heads/" + BRANCH or (
        event == "workflow_dispatch" and ref in {"refs/heads/" + branch for branch in MANUAL_BRANCHES})
    require(environment.get("GITHUB_REPOSITORY") == "techrote/cybersand"
            and allowed
            and environment.get("GITHUB_SHA") == expected_source
            and environment.get("GITHUB_WORKFLOW_REF") == "techrote/cybersand/" + WORKFLOW + "@" + ref
            and environment.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch")
            and str(environment.get("GITHUB_RUN_ID", "")).isdecimal()
            and str(environment.get("GITHUB_RUN_ATTEMPT", "")).isdecimal()
            and int(environment["GITHUB_RUN_ATTEMPT"]) > 0,
            "Actual hosted laboratory workflow context differs; no context substitution is permitted")
    # The retained request names its donor registration. Delivery evidence must
    # identify the actual authenticated event branch, without rewriting either.
    return {"repository": environment["GITHUB_REPOSITORY"], "ref": ref,
            "branch": ref.removeprefix("refs/heads/"), "event": event,
            "workflow_ref": environment["GITHUB_WORKFLOW_REF"], "source": expected_source,
            "run_id": environment["GITHUB_RUN_ID"], "run_attempt": environment["GITHUB_RUN_ATTEMPT"]}


def request(expected_source: str) -> dict:
    record = json.loads((ROOT / REQUEST).read_text(encoding="utf-8"))
    validate_request(record, dict(os.environ), expected_source, git("rev-parse", "HEAD"))
    return record


def extract_exact(archive: Path, destination: Path, expected: dict[str, str]) -> None:
    require(not destination.exists(), "Preserve previous independent extraction")
    destination.mkdir(parents=True)
    with zipfile.ZipFile(archive) as bundle:
        require(bundle.testzip() is None, "Package ZIP integrity failure")
        names = bundle.namelist()
        require(len(names) == len(set(names)) and set(names) == set(expected),
                "Archive entry population differs from the sealed payload")
        for member in bundle.infolist():
            name = safe_name(member.filename)
            require(not member.is_dir() and (member.external_attr >> 16) & 0o170000 != 0o120000,
                    "Archive contains a directory or symlink entry")
            path = destination / name
            path.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(member) as source, path.open("wb") as target:
                shutil.copyfileobj(source, target)
    verify_files(destination, expected, exact=True)


def validate_application(record: dict, evidence: Path, source: str, native_sha: str) -> dict:
    require(record.get("schema") == "cybersand-material-gameplay-application-v1"
            and record.get("checks", 0) > 0 and record.get("failures") == []
            and record.get("preview_only") is False and record.get("display") != "headless"
            and record.get("owner_physical_acceptance") is False,
            "Missing successful actual graphical laboratory observation")
    identity = record.get("source_identity", {})
    require(identity.get("application_source") == source and identity.get("os") == "Windows"
            and identity.get("native_sha256") == native_sha, "Actual application source/platform/runtime differs")
    scenes = record.get("observations", [])
    require(len(scenes) == 1 and scenes[0].get("scene_id") == SCENE, "Representative scene population differs")
    scene = scenes[0]
    require(scene.get("samples") and int(scene["samples"][0]["tick"]) == 0
            and max(int(sample["tick"]) for sample in scene["samples"]) >= TICKS,
            "Representative scene did not complete its physical observation horizon")
    events = scene.get("interventions", [])
    require(len(events) == 3 and all(event.get("receipt", {}).get("status") == "completed"
            and event.get("same_generation") is True for event in events),
            "All three ordinary PAINT interventions must genuinely complete")
    frames = record.get("frames", []) + record.get("comparison_frames", [])
    require(len(frames) >= 8, "Missing initial, intervention and evolved framebuffer population")
    for frame in frames:
        name = safe_name(frame["file"])
        require(Path(name).name == name and sha(evidence / name) == frame.get("sha256"),
                "Recorded actual framebuffer bytes differ")
    require(all("Linux software OpenGL" not in str(row.get("host", ""))
                for row in record.get("performance", [])),
            "Windows observations must not carry a hardcoded Linux host claim")
    return {"scene": SCENE, "completed_tick": max(int(s["tick"]) for s in scene["samples"]),
            "interventions": len(events), "frames": len(frames), "checks": record["checks"]}


def validate_persistence(record: dict, profile: Path, evidence: Path, mode: str,
                         prior: dict | None = None) -> dict:
    require(mode in ("write", "reopen") and record.get("checks", 0) > 0
            and record.get("failures") == [] and record.get("display") != "headless",
            "Actual graphical persistence process did not complete")
    observations = record.get("observations", [])
    require(len(observations) == 1, "Expected exactly one persistence observation")
    result = observations[0]
    require(result.get("persistence_mode") == mode
            and result.get("save_name") == "mig002-qualification-quarry"
            and result.get("native_region") == [438, 330, 118, 5]
            and result.get("save_preserved") is True and result.get("old_intervention_refused") is True,
            "Persistence witness population or owner fence differs")
    fields = ("save_sha256", "initial_shelf_sha256", "edited_shelf_sha256", "restored_shelf_sha256")
    require(all(isinstance(result.get(key), str) and re.fullmatch(r"[0-9a-f]{64}", result[key])
                for key in fields), "Invalid persistence digest")
    require(result["initial_shelf_sha256"] == result["restored_shelf_sha256"]
            and result["initial_shelf_sha256"] != result["edited_shelf_sha256"],
            "Reset must restore the original native region, distinct from the edit")
    if mode == "reopen":
        require(prior is not None and all(result[key] == prior.get(key) for key in fields),
                "Fresh process does not match the actual producer receipt")
    else:
        require(prior is None, "Writer cannot consume a prior save")
    matches = list(profile.rglob("setup-mig002-qualification-quarry.json"))
    require(len(matches) == 1 and sha(matches[0]) == result["save_sha256"],
            "Actual isolated authored save bytes differ from process receipt")
    retained = evidence / "saved-authored-start.json"
    shutil.copyfile(matches[0], retained)
    require(sha(retained) == result["save_sha256"], "Retained authored save copy differs")
    return result


def validate_owner_preparation(record: dict, evidence: Path, package: Path, source: str,
                               manifest_sha: str, console_sha: str) -> None:
    require(record.get("schema") == "cybersand-material-gameplay-owner-preparation-v1"
            and record.get("status") == "PASS" and record.get("exit_code") == 0
            and record.get("timed_out") is False and record.get("cache_present_before") is False
            and record.get("immutable_verified_before") is True
            and record.get("immutable_verified_after") is True
            and record.get("owner_physical_acceptance") is False,
            "Owner preparation must actually complete from a cold extracted package")
    require(record.get("application_source") == source
            and record.get("package_manifest_sha256") == manifest_sha
            and record.get("console_sha256") == console_sha
            and Path(record.get("project", "")).resolve() == (package / "godot").resolve(),
            "Owner preparation source, engine or extracted project differs")
    require(record.get("arguments") == ["--headless", "--path", '"' + str(package / "godot") + '"',
                                       "--editor", "--import", "--quit"],
            "Owner preparation did not execute the ordinary import path")
    require(set(record.get("logs", {})) == {"import.stdout.log", "import.stderr.log"},
            "Both original owner import streams must be retained")
    for name, digest in record["logs"].items():
        require(sha(evidence / name) == digest, "Owner import log differs: " + name)


def terminal_record(raw: str, marker: str) -> dict:
    rows = [json.loads(line[len(marker):]) for line in raw.splitlines() if line.startswith(marker)]
    require(len(rows) == 1 and rows[0].get("checks", 0) > 0 and rows[0].get("failures") == [],
            "Missing or failed laboratory process terminal: " + marker)
    return rows[0]


def stage_owner_files(target: Path, source: str) -> None:
    shutil.copyfile(ROOT / "tools/material_gameplay/Verify-And-Open.ps1", target / "Verify-And-Open.ps1")
    for name, switches in (("Open Material Laboratory.cmd", ""), ("Verify Laboratory.cmd", " -VerifyOnly")):
        (target / name).write_bytes((
            '@echo off\r\nsetlocal\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass '
            '-File "%~dp0Verify-And-Open.ps1"' + switches + '\r\n'
            'set "cybersand_lab_exit=%errorlevel%"\r\n'
            'if not "%cybersand_lab_exit%"=="0" pause\r\nexit /b %cybersand_lab_exit%\r\n'
        ).encode("ascii"))
    text = f"""# CyberSand material gameplay laboratory

Experimental / Draft / HOLD. Application source: {source}.

Extract this complete ZIP to a writable folder. Double-click Open Material
Laboratory.cmd. It verifies the immutable payload, initializes Godot's project
imports with the bundled console engine, verifies the payload again, then opens
the ordinary Workbench. Import output and its result are retained under the
owner-preparation folder. A failed import prevents GUI launch.
Open Materials Lab, choose Gameplay lab, select an environment and
Load. Starts are paused. Read the question and suggested interventions, then
use the ordinary Play/Pause and laboratory intervention buttons. Reload / reset
reconstructs the initial geometry; use ordinary named Save start / Load start
for authored edits. A saved start does not capture evolved live state.
Water controls
remain available and use the application's accepted defaults.

Cinderwater Foundry needs several thousand native ticks for its long cooling
route; Saltworks Reservoir exposes both successful loose-salt chemistry and a
retained configuration-dependent static-contact gap. The full owner guide is
docs/operations/material-interaction-gameplay-laboratory-001/README.md.

Verify Laboratory.cmd checks the package without opening the application.
Godot may create its ordinary .godot cache and generated resource sidecars.
Authored saves and the current app profile remain ordinary application data.

The associated workflow artifact also contains evidence/FINAL.json and actual
Windows framebuffer captures. That separate receipt binds this exact archive
hash and records the outcome; the package manifest itself grants no inherited
application acceptance from the retained native producer. A failed observation
remains a failure even if this inspectable ZIP is present.

This evaluator retains published native/backend binaries and their original
provenance. It does not rebuild or republish a runtime, qualify the complete
registry, change Water defaults, merge the PR or grant owner physical acceptance.
"""
    (target / "README-OWNER.md").write_text(text, encoding="utf-8")


def build_and_qualify(args) -> dict:
    require(os.name == "nt", "Construct and execute this evaluator on actual Windows")
    selection = request(args.expected_source)
    source_context = validate_request(selection, dict(os.environ), args.expected_source, git("rev-parse", "HEAD"))
    require(not args.output.exists(), "Preserve every previous laboratory output")
    output = args.output.resolve()
    evidence, product, staged = output / "evidence", output / "product", output / "staged"
    for directory in (evidence, product, staged):
        directory.mkdir(parents=True)
    report = {
        "schema": "cybersand-material-gameplay-windows-observation-v1", "status": "RUNNING",
        "application_source": args.expected_source, "application_tree": git("rev-parse", "HEAD^{tree}"),
        "request": selection, "run_id": os.environ.get("GITHUB_RUN_ID"),
        "source_context": source_context,
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
        "scope": "One exact-source Windows laboratory evaluator, gallery guards, representative scene and paired authored persistence processes",
        "native_rebuild": False, "runtime_publication": False, "complete_registry_claim": False,
        "owner_physical_acceptance": False, "merge_authorized": False, "cases": [], "errors": [],
    }
    started = time.monotonic()
    try:
        for relative in ("tools", "tools/ci", "tools/rapier_production"):
            sys.path.insert(0, str(ROOT / relative))
        import package_explore001_candidate as desktop
        import package_wave_flow_candidate as wave
        import run_windows_godot_regressions as windows
        import runtime_publication as publication
        runner = windows.runner

        require(not git("diff", "--name-only", "HEAD", "--", *SOURCES,
                        "tools/material_gameplay", "tools/ci", "tools/rapier_production",
                        "tools/package_explore001_candidate.py", "tools/package_wave_flow_candidate.py",
                        REQUEST, WORKFLOW), "Relevant source differs from the committed event")
        retained = windows.verify_retained_runtime(ROOT)
        proofs, declarations = {}, {}
        for kind in ("native", "backend"):
            path = publication.PROVENANCE[kind]["windows"]
            manifest = json.loads((ROOT / path).read_text(encoding="utf-8"))
            proofs[kind] = publication.verify_provenance(ROOT, manifest, "windows", kind)
            declarations[kind] = manifest
        console, engine = windows.prepare_godot(args.engine_archive.resolve())
        gui = console.with_name("Godot_v4.7-stable_win64.exe")
        require(all(manifest["godot_sha256"] in {engine["console_sha256"], engine["runtime_sha256"]}
                    for manifest in declarations.values()), "Pinned engine differs from retained qualification identity")
        report["retained_runtime_verification"] = retained
        report["publication_verification"] = proofs
        report["engine"] = engine
        write(evidence / "FINAL.json", report)

        desktop.stage_project_archive(desktop.committed_archive(list(SOURCES), root=ROOT), None, staged, root=ROOT)
        derived_profiles = desktop.stage_generator_profiles(staged)
        omitted_imports = wave.omit_regenerated_imports(staged)
        for binary in (console, gui):
            shutil.copyfile(binary, staged / binary.name)
        for name, expected in NOTICE_HASHES.items():
            original = args.dependencies / "notices" / name
            require(sha(original) == expected, "Pinned Godot notice differs: " + name)
            shutil.copyfile(original, staged / ("Godot-" + name))
        desktop.stage_vc_runtime(args.dependencies / "vc", staged)
        recovery = args.dependencies / "LICENSE-RECOVERY.json"
        require(sha(recovery) == sha(ROOT / "tools/pubpres_final/dependency-capture/LICENSE-RECOVERY.json"),
                "Retained licence recovery record differs")
        shutil.copyfile(recovery, staged / "LICENSE-RECOVERY.json")
        stage_owner_files(staged, args.expected_source)
        write(staged / "provenance/LABORATORY-SOURCE-RUNTIME-JOIN.json", {
            "application_source": args.expected_source, "application_tree": report["application_tree"],
            "native_and_backend_publication": proofs, "retained_native_inputs": retained,
            "engine": engine, "derived_worldgen_profiles": derived_profiles,
            "reviewed_regenerated_import_omissions": omitted_imports,
            "scope": "New application source bound separately to unchanged original published runtimes",
            "inherited_application_acceptance": False,
        })
        payload = inventory(staged)
        manifest = {
            "schema": "cybersand-material-gameplay-windows-package-v1",
            "application_source": args.expected_source, "application_tree": report["application_tree"],
            "disposition": "Experimental / Draft / HOLD",
            "source_context": source_context,
            "native_rebuild": False, "runtime_publication": False, "complete_registry_claim": False,
            "owner_physical_acceptance": False, "merge_authorized": False,
            "engine": engine, "native_producer": declarations["native"]["source_commit"],
            "native_sha256": declarations["native"]["sha256"],
            "backend_producer": declarations["backend"]["source_commit"],
            "backend_sha256": declarations["backend"]["sha256"],
            "execution_evidence": "Associated evidence/FINAL.json binds this archive and reports actual Windows outcome",
            "files_sha256": payload,
        }
        write(staged / "PACKAGE.json", manifest)
        (staged / "PACKAGE.sha256").write_text(sha(staged / "PACKAGE.json") + "\n", encoding="ascii")
        sealed = inventory(staged)
        archive = product / ("CyberSand-Material-Laboratory-" + args.expected_source[:12] + "-Windows.zip")
        with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED, compresslevel=3) as bundle:
            for name in sorted(sealed):
                bundle.write(staged / name, name)
        report["archive"] = {"file": archive.name, "sha256": sha(archive), "bytes": archive.stat().st_size}
        report["manifest_sha256"] = sha(staged / "PACKAGE.json")
        (product / "SHA256SUMS.txt").write_text(sha(archive) + "  " + archive.name + "\n", encoding="ascii")
        extracted = output / "Independent Windows laboratory"
        extract_exact(archive, extracted, sealed)
        report["independent_extraction_matches"] = True
        write(evidence / "FINAL.json", report)

        # Exercise the same cold owner preparation path before any scripted
        # Godot execution. No separately preimported route can qualify the kit.
        require(not (extracted / "godot/.godot").exists(),
                "Independent owner extraction unexpectedly contains an imported cache")
        owner_location = evidence / "owner-preparation"
        command = ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass",
                   "-File", str(extracted / "Verify-And-Open.ps1"), "-PrepareOnly",
                   "-ResultsDirectory", str(owner_location)]
        owner_timed_out = False
        owner_log = evidence / "owner-launcher.log"
        with owner_log.open("wb") as log:
            child = subprocess.Popen(command, cwd=extracted, stdout=log, stderr=subprocess.STDOUT,
                                     env=runner.isolated_engine_environment(output / "owner-profile"),
                                     creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
            try:
                owner_exit = child.wait(timeout=720)
            except subprocess.TimeoutExpired:
                owner_timed_out = True
                owner_exit = None
                runner._kill_process_tree(child)
        report["owner_preparation_process"] = {
            "returncode": owner_exit, "timed_out": owner_timed_out, "command": command,
            "log_sha256": sha(owner_log), "cold_extraction_before_launch": True,
        }
        write(evidence / "FINAL.json", report)
        raw_owner = owner_log.read_text(encoding="utf-8", errors="replace")
        require(owner_exit == 0 and not owner_timed_out
                and "MIG001_PACKAGE_VERIFIED " + args.expected_source in raw_owner
                and "MIG001_OWNER_PREPARED " + args.expected_source in raw_owner,
                "Actual extracted cold owner preparation did not pass")
        preparation = json.loads((owner_location / "PREPARATION.json").read_text(encoding="utf-8-sig"))
        validate_owner_preparation(preparation, owner_location, extracted, args.expected_source,
                                   report["manifest_sha256"], engine["console_sha256"])
        report["owner_preparation"] = preparation
        report["generated_files_after_owner_preparation"] = verify_files(extracted, sealed)
        write(evidence / "FINAL.json", report)

        runner.ROOT = extracted
        runner.execution_policy.ROOT = extracted
        runner.execution_policy.POLICY_PATH = extracted / "godot/tests/support/ci_execution_policy.json"
        packaged_console = extracted / console.name
        # A successful editor import alone does not establish that every script
        # in the extracted Workbench dependency chain can actually compile.
        report["parser_preflight"] = []
        for script in ("scripts/material_audition_controller.gd", "tests/material_gameplay_gallery_guards.gd",
                       "tests/material_gameplay_persistence.gd"):
            parser_log = evidence / ("parse-" + Path(script).stem + ".log")
            command = [str(packaged_console), "--headless", "--path", str(extracted / "godot"),
                       "--check-only", "--script", "res://" + script]
            with parser_log.open("wb") as log:
                parsed = subprocess.run(command, cwd=extracted, stdout=log, stderr=subprocess.STDOUT,
                                        env=runner.isolated_engine_environment(output / "parser-profile"), timeout=120)
            raw = parser_log.read_text(encoding="utf-8", errors="replace")
            diagnostics = [line for line in raw.splitlines() if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line)]
            row = {"script": script, "returncode": parsed.returncode, "log_sha256": sha(parser_log),
                   "diagnostics": diagnostics, "command": command}
            report["parser_preflight"].append(row)
            write(evidence / "FINAL.json", report)
            require(parsed.returncode == 0 and not diagnostics, "Extracted pinned Godot parser failed: " + script)
        cases = [
            ("mig001-gallery-guards", ("--rendering-driver", "opengl3_angle", "--script",
                "res://tests/material_gameplay_gallery_guards.gd"), 600, True, "MIG001_GALLERY_GUARDS "),
            ("mig001-saltworks-observation", ("--rendering-driver", "opengl3_angle", "--script",
                "res://tests/material_gameplay_application_observation.gd"), 1200, True, "MIG001_APPLICATION_RESULT "),
            ("mig002-persistence-write", ("--rendering-driver", "opengl3_angle", "--script",
                "res://tests/material_gameplay_persistence.gd"), 300, True, "MIG002_PERSISTENCE_RESULT "),
            ("mig002-persistence-reopen", ("--rendering-driver", "opengl3_angle", "--script",
                "res://tests/material_gameplay_persistence.gd"), 300, True, "MIG002_PERSISTENCE_RESULT "),
        ]
        persistence_profile = output / "persistence-profile"
        producer = None
        for name, flags, timeout, graphical, marker in cases:
            location = evidence / name
            location.mkdir()
            case = runner.Case(name, flags, timeout, 1.0, requires_display=graphical)
            env = dict(os.environ)
            for key in list(env):
                if key.startswith(("MIG001_", "MIG002_", "CYBERSAND_", "MATERIAL_RENAISSANCE_")):
                    del env[key]
            env.update(MIG001_SOURCE=args.expected_source, MIG001_WORKERS="1",
                       MIG001_SCENES=SCENE, MIG001_PREVIEW_ONLY="0", MIG001_OUTPUT=str(location),
                       CYBERSAND_SOURCE_REVISION=args.expected_source,
                       CYBERSAND_SOURCE_TREE=report["application_tree"])
            mode = name.removeprefix("mig002-persistence-") if name.startswith("mig002-persistence-") else None
            if mode:
                env = runner.isolated_engine_environment(persistence_profile, env)
                env["MIG002_PERSISTENCE_MODE"] = mode
                if mode == "reopen":
                    require(producer is not None, "Fresh reader requires successful producer process")
                    env.update(MIG002_EXPECTED_SAVE_SHA=producer["save_sha256"],
                               MIG002_EXPECTED_INITIAL_SHA=producer["initial_shelf_sha256"],
                               MIG002_EXPECTED_EDITED_SHA=producer["edited_shelf_sha256"])
            process, failed = runner.run_case(str(packaged_console), case, location, "laboratory-only",
                                             env=env, observe_process_tree=True)
            row = {"name": name, "process": process}
            report["cases"].append(row)
            write(location / "process.json", process)
            write(evidence / "FINAL.json", report)
            require(not failed and process.get("status") == "passed" and process.get("returncode") == 0
                    and process.get("natural_completion") is True, "Actual Windows process failed: " + name)
            if marker:
                row["terminal"] = terminal_record((location / process["log"]).read_text(
                    encoding="utf-8", errors="replace"), marker)
                readback = json.loads((location / "application-readback.json").read_text(encoding="utf-8"))
                require(readback["source_identity"]["application_source"] == args.expected_source
                        and readback["source_identity"]["native_sha256"] == declarations["native"]["sha256"]
                        and readback["source_identity"]["os"] == "Windows",
                        "Executed guard/application source or runtime differs")
                if name == "mig001-saltworks-observation":
                    row["physical_observation"] = validate_application(readback, location, args.expected_source,
                                                                       declarations["native"]["sha256"])
                if mode:
                    require(row["terminal"].get("mode") == mode, "Persistence process mode differs")
                    row["persistence"] = validate_persistence(readback, persistence_profile, location, mode, producer)
                    if mode == "write":
                        producer = row["persistence"]
            extra = verify_files(extracted, sealed)
            # Generated resources are recorded separately; none can replace a
            # sealed source file. The distributable ZIP remains the exact input.
            row["generated_files_after_execution"] = extra
            write(evidence / "FINAL.json", report)
        require(git("rev-parse", "HEAD") == args.expected_source, "Application checkout moved during qualification")
        verify_files(staged, sealed, exact=True)
        require(sha(archive) == report["archive"]["sha256"], "Distributable archive changed after execution")
        report["status"] = "PASS"
        report["application_payload_unchanged"] = True
    except Exception as error:
        report["status"] = "FAIL"
        report["errors"].append(type(error).__name__ + ": " + str(error))
        raise
    finally:
        report["elapsed_seconds"] = time.monotonic() - started
        write(evidence / "FINAL.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("check-request", "build-and-qualify"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--engine-archive", type=Path)
    parser.add_argument("--dependencies", type=Path)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "check-request":
            selection = request(args.expected_source)
            context = validate_request(selection, dict(os.environ), args.expected_source, git("rev-parse", "HEAD"))
            print(json.dumps({"status": "PASS", "request": selection, "source_context": context}))
        else:
            require(all(value is not None for value in (args.engine_archive, args.dependencies, args.output)),
                    "Engine archive, dependency directory and new output are required")
            result = build_and_qualify(args)
            print(json.dumps({"status": result["status"], "archive": result["archive"],
                              "source": result["application_source"], "owner_physical_acceptance": False}))
        return 0
    except Exception as error:
        print("MIG001_WINDOWS_FAILURE " + type(error).__name__ + ": " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
