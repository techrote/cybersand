#!/usr/bin/env python3
"""Source-bound MATERIAL-RENAISSANCE-001 native and ordinary Workbench gates.

The existing audition custody helpers own runtime/source/dependency identity.
Renaissance execution has its own report and real four-scene pixel witnesses;
build success, headless success and graphical success remain separate claims.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools"))
import run_material_audition_qualification as custody
import package_material_audition_candidate as audition_package

SCHEMA = "cybersand.material-renaissance.execution"
MARKER = "MATERIAL_RENAISSANCE_RESULT"
RAMCACHE_MARKER = "MATERIAL_RENAISSANCE_RAMCACHE_RESULT"
PRESENTATION_ATLAS = "material-id-slots-000-160.png"
PRESENTATION_SIZE = (576, 336)
PRESENTATION_MARKER = re.compile(r"^MATERIAL_PRESENTATION_RENDER: actual pixels passed \([^\n]*all 161 ID slots,[^\n]*\)$", re.M)
SCENES = ("material-industrial-bench", "material-programmable-garden",
          "material-living-terrarium", "material-mixed-playground")
NATIVE_TESTS = ("test_material_renaissance_quality", "test_material_renaissance_exotic",
                "test_material_renaissance_living", "test_material_renaissance_persistence")
SUPPORT = ("native/src/material_rules.cpp", "native/src/scheduler_geometry.cpp",
           "native/src/settled_world_discovery.cpp")


def source_text_sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def inventory(directory: Path, exclude: tuple[str, ...] = ("execution.json",)) -> dict:
    return {p.relative_to(directory).as_posix(): custody.sha(p)
            for p in sorted(directory.rglob("*")) if p.is_file() and
            p.relative_to(directory).as_posix() not in exclude and
            not any("userdata" in part for part in p.relative_to(directory).parts)}


def verify_inventory(directory: Path, values: dict) -> None:
    custody.require(isinstance(values, dict) and bool(values), "Missing original evidence inventory")
    for name, expected in values.items():
        relative = Path(name)
        custody.require(not relative.is_absolute() and ".." not in relative.parts,
                        "Unsafe evidence path")
        custody.require(custody.sha(directory / relative) == expected,
                        "Original evidence changed: " + name)


def verify_completion(directory: Path, value: dict, graphical: bool) -> None:
    custody.require(value.get("native_backend") is True, "Renaissance requires the actual native World")
    if not graphical:
        return
    custody.require(value.get("display") not in (None, "", "headless"),
                    "Graphical Renaissance evidence actually used a headless display")
    frames = value.get("frames", [])
    custody.require(isinstance(frames, list) and len(frames) == len(SCENES) and
                    {f.get("name") for f in frames} == set(SCENES),
                    "All four ordinary Workbench showcases require framebuffer evidence")
    for frame in frames:
        custody.require(frame.get("file") == frame["name"] + ".png", "Unexpected showcase frame path")
        path = directory / "frames" / frame["file"]
        header = path.read_bytes()[:24]
        custody.require(len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and
                        header[12:16] == b"IHDR", "Showcase frame is not a PNG")
        width, height = struct.unpack(">II", header[16:24])
        custody.require((width, height) == (frame.get("width"), frame.get("height")) and
                        width >= 400 and height >= 300 and custody.sha(path) == frame.get("sha256"),
                        "Showcase pixel dimensions or byte identity changed")


def verify_execution(directory: Path, candidate: dict, graphical: bool,
                     godot_digest: str | None = None) -> dict:
    report = json.loads((directory / "execution.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == SCHEMA and report.get("status") == "passed" and
                    report.get("graphical") is graphical and report.get("platform") == candidate["platform"],
                    "Missing successful target-platform Renaissance execution")
    for key in ("source_commit", "source_tree", "native_sha256"):
        custody.require(report.get(key) == candidate.get(key), "Renaissance source/runtime identity mismatch: " + key)
    custody.require(report.get("candidate_sha256") ==
                    hashlib.sha256(custody.canonical(candidate)).hexdigest(),
                    "Renaissance candidate manifest changed")
    custody.require(report.get("godot_version") == custody.VERSION and
                    isinstance(report.get("godot_sha256"), str) and
                    re.fullmatch(r"[0-9a-f]{64}", report["godot_sha256"]) is not None and
                    (godot_digest is None or report["godot_sha256"] == godot_digest),
                    "Renaissance engine identity mismatch")
    verify_inventory(directory, report.get("files_sha256"))
    rows = report.get("cases", [])
    custody.require(len(rows) == 3 and {r.get("name") for r in rows} == {
                        "import", "material_renaissance_ramcache_test", "material_renaissance_test"},
                    "Renaissance execution omitted or duplicated a required process")
    for row in rows:
        name = row["name"]
        receipt = json.loads((directory / (name + ".receipt.json")).read_text(encoding="utf-8"))
        custody.require(receipt == {k: v for k, v in row.items() if k != "name"} and
                        receipt.get("status") == "passed" and receipt.get("exit_code") == 0,
                        "Renaissance process receipt mismatch")
        log = directory / (name + ".log")
        text = log.read_text(encoding="utf-8", errors="replace")
        custody.require(receipt.get("log_sha256") == custody.sha(log) and not custody.ERRORS.search(text),
                        "Renaissance original process log changed or failed")
        if name == "material_renaissance_test":
            value = custody.completion(text, MARKER)
            custody.require(value == receipt.get("completion"), "Renaissance completion changed")
            verify_completion(directory, value, graphical)
        elif name == "material_renaissance_ramcache_test":
            value = custody.completion(text, RAMCACHE_MARKER)
            custody.require(value == receipt.get("completion") and value.get("native_backend") is True and
                            value.get("native_sha256") == candidate["native_sha256"],
                            "RAMCACHE completion lacks the authenticated native owner")
    return report


def execute_scene(root: Path, candidate_directory: Path, godot: Path, evidence: Path,
                  graphical: bool = False, inherited_environment: dict | None = None) -> dict:
    root, candidate_directory, godot, evidence = (p.resolve() for p in (root, candidate_directory, godot, evidence))
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    custody.require(not evidence.exists(), "Execution evidence is immutable; choose a new directory")
    version = subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip()
    custody.require(version == custody.VERSION, "Renaissance requires the exact repository Godot pin")
    runtime = root / custody.RUNTIMES[target]
    custody.require(custody.sha(runtime) == candidate["native_sha256"], "Installed runtime differs from source candidate")
    evidence.mkdir(parents=True)
    environment = dict(inherited_environment or os.environ)
    environment.update(APPDATA=str(evidence / "userdata"), XDG_DATA_HOME=str(evidence / "userdata"),
                       CYBERSAND_SOURCE_REVISION=candidate["source_commit"],
                       MATERIAL_RENAISSANCE_EVIDENCE_DIR=str(evidence / "frames"),
                       MATERIAL_RENAISSANCE_EXPECTED_NATIVE_SHA256=candidate["native_sha256"])
    for key in ("MATERIAL_LAB_CACHED_ONLY", "MATERIAL_LAB_SKIP_COMPILE"):
        environment.pop(key, None)
    report = {"schema": SCHEMA, "schema_version": 1, "status": "running", "cases": [],
              "platform": target, "platform_detail": platform.platform(), "graphical": graphical,
              "source_commit": candidate["source_commit"], "source_tree": candidate["source_tree"],
              "native_sha256": candidate["native_sha256"],
              "candidate_sha256": custody.sha(candidate_directory / custody.MANIFEST),
              "godot_version": version, "godot_sha256": custody.sha(godot)}
    prefix = [str(godot), "--audio-driver", "Dummy", "--path", str(root / "godot")]
    try:
        report["cases"].append({"name": "import", **custody.run_process(
            prefix + ["--headless", "--editor", "--quit"], evidence / "import.log", environment, 900)})
        report["cases"].append({"name": "material_renaissance_ramcache_test", **custody.run_process(
            prefix + ["--headless", "--script", "res://tests/material_renaissance_ramcache_test.gd"],
            evidence / "material_renaissance_ramcache_test.log", environment, 300, RAMCACHE_MARKER)})
        args = prefix + (["--rendering-method", "gl_compatibility", "--max-fps", "30"] if graphical else ["--headless"])
        if graphical and target == "windows":
            args += ["--rendering-driver", "opengl3_angle"]
        args += ["--script", "res://tests/material_renaissance_test.gd"]
        row = custody.run_process(args, evidence / "material_renaissance_test.log", environment, 1200, MARKER)
        report["cases"].append({"name": "material_renaissance_test", **row})
        verify_completion(evidence, row["completion"], graphical)
        custody.verify(root, candidate_directory, target)
        custody.require(custody.sha(runtime) == candidate["native_sha256"], "Runtime changed during execution")
        report["status"] = "passed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = inventory(evidence)
        custody.write(evidence / "execution.json", report)
    return verify_execution(evidence, candidate, graphical, custody.sha(godot))


def execute(root: Path, candidate: Path, godot: Path, evidence: Path, graphical: bool = False) -> dict:
    custody.require(not evidence.exists(), "Choose a new complete qualification directory")
    evidence.mkdir(parents=True)
    custody.execute(root, candidate, godot, evidence / "audition", graphical=graphical)
    scenes = execute_scene(root, candidate, godot, evidence / "renaissance", graphical)
    report = {"schema": "cybersand.material-renaissance.qualification", "status": "passed",
              "source_commit": scenes["source_commit"], "graphical": graphical,
              "audition_sha256": custody.sha(evidence / "audition/execution.json"),
              "renaissance_sha256": custody.sha(evidence / "renaissance/execution.json")}
    custody.write(evidence / "qualification.json", report)
    return report


def verify_presentation(evidence: Path, candidate: dict, godot_digest: str | None = None) -> dict:
    report = json.loads((evidence / "presentation.json").read_text(encoding="utf-8"))
    custody.require(report.get("schema") == "cybersand.material-renaissance.presentation" and
                    report.get("status") == "passed" and report.get("graphical") is True and
                    report.get("platform") == candidate["platform"] and
                    all(report.get(key) == candidate[key] for key in ("source_commit", "source_tree", "native_sha256")) and
                    report.get("candidate_sha256") == hashlib.sha256(custody.canonical(candidate)).hexdigest(),
                    "Presentation execution is not the qualified graphical source/runtime")
    custody.require(report.get("godot_version") == custody.VERSION and
                    isinstance(report.get("godot_sha256"), str) and re.fullmatch(r"[0-9a-f]{64}", report["godot_sha256"]) and
                    (godot_digest is None or report["godot_sha256"] == godot_digest), "Presentation engine identity changed")
    verify_inventory(evidence, report.get("files_sha256"))
    process = json.loads((evidence / "material-presentation.receipt.json").read_text())
    log = evidence / "material-presentation.log"
    custody.require(process == report.get("process") and process.get("status") == "passed" and
                    type(process.get("exit_code")) is int and process["exit_code"] == 0 and
                    process.get("log_sha256") == custody.sha(log), "Presentation process receipt is failed or inconsistent")
    text = log.read_text(encoding="utf-8", errors="replace")
    custody.require(not custody.ERRORS.search(text) and not re.search(r"SHADER ERROR|Shader compilation failed", text) and
                    len(PRESENTATION_MARKER.findall(text)) == 1,
                    "Presentation requires the unique full-catalogue actual-pixel completion, not a headless skip")
    atlas = evidence / "frames" / PRESENTATION_ATLAS
    header = atlas.read_bytes()[:24]
    custody.require(len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR" and
                    struct.unpack(">II", header[16:24]) == PRESENTATION_SIZE and report.get("atlas") == {
                        "file": "frames/" + PRESENTATION_ATLAS, "sha256": custody.sha(atlas),
                        "width": PRESENTATION_SIZE[0], "height": PRESENTATION_SIZE[1]},
                    "Presentation atlas is absent, truncated or differs from the complete tested slot grid")
    return report


def execute_presentation(root: Path, candidate_directory: Path, godot: Path, evidence: Path, *,
                         project: Path | None = None) -> dict:
    root, candidate_directory, godot, evidence = (p.resolve() for p in (root, candidate_directory, godot, evidence))
    target = "windows" if os.name == "nt" else "linux"
    candidate = custody.verify(root, candidate_directory, target)
    selected_project = project.resolve() if project is not None else root / "godot"
    if project is not None:
        custody.verify_project_inputs(selected_project, candidate, after_import=True)
    custody.require(not evidence.exists(), "Choose new immutable graphical presentation evidence")
    custody.require(subprocess.check_output([str(godot), "--version"], text=True, timeout=30).strip() == custody.VERSION,
                    "Presentation requires the pinned Godot engine")
    runtime = selected_project / custody.RUNTIMES[target].removeprefix("godot/")
    custody.require(custody.sha(runtime) == candidate["native_sha256"], "Presentation runtime differs from candidate")
    evidence.mkdir(parents=True)
    environment = dict(os.environ, APPDATA=str(evidence / "userdata"), XDG_DATA_HOME=str(evidence / "userdata"),
                       CYBERSAND_SOURCE_REVISION=candidate["source_commit"], CYBERSAND_PRESENTATION_EVIDENCE=str(evidence / "frames"))
    command = [str(godot), "--audio-driver", "Dummy", "--path", str(selected_project),
               "--rendering-method", "gl_compatibility", "--max-fps", "30"]
    if target == "windows": command += ["--rendering-driver", "opengl3_angle"]
    command += ["--script", "res://tests/test_material_presentation_render.gd"]
    report = {"schema": "cybersand.material-renaissance.presentation", "status": "running", "graphical": True,
              "platform": target, **{key: candidate[key] for key in ("source_commit", "source_tree", "native_sha256")},
              "candidate_sha256": custody.sha(candidate_directory / custody.MANIFEST),
              "godot_version": custody.VERSION, "godot_sha256": custody.sha(godot)}
    try:
        report["process"] = custody.run_process(command, evidence / "material-presentation.log", environment, 1200)
        atlas = evidence / "frames" / PRESENTATION_ATLAS
        report["atlas"] = {"file": "frames/" + PRESENTATION_ATLAS, "sha256": custody.sha(atlas),
                           "width": PRESENTATION_SIZE[0], "height": PRESENTATION_SIZE[1]}
        custody.verify(root, candidate_directory, target)
        if project is not None:
            custody.verify_project_inputs(selected_project, candidate, after_import=True)
        custody.require(custody.sha(runtime) == candidate["native_sha256"], "Presentation runtime changed during execution")
        report["status"] = "passed"
        report["files_sha256"] = inventory(evidence, ("presentation.json",))
        custody.write(evidence / "presentation.json", report)
        verify_presentation(evidence, candidate, custody.sha(godot))
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        report["files_sha256"] = inventory(evidence, ("presentation.json",))
        custody.write(evidence / "presentation.json", report)
    return verify_presentation(evidence, candidate, custody.sha(godot))


def native_build(root: Path, output: Path, compiler: str, target: str, sanitizers: bool = False) -> dict:
    root, output = root.resolve(), output.resolve()
    custody.require(not output.exists(), "Native build evidence is immutable")
    custody.require(not sanitizers or target == "linux", "Sanitizers are a separate Linux lane")
    identity = custody.source_identity(root)
    output.mkdir(parents=True)
    compiler_version = subprocess.check_output([compiler, "--version"], text=True, timeout=30)
    flags = ["-std=c++20", "-O1", "-Wall", "-Wextra", "-Wpedantic", "-pthread", "-I", str(root / "native/include")]
    if target == "windows":
        # LLVM-MinGW needs full static linkage to close libc++ and winpthread.
        flags += ["-static", "-Wl,--no-undefined", "-Wl,--stack,8388608"]
    if sanitizers:
        flags += ["-g", "-fno-omit-frame-pointer", "-fsanitize=address,undefined"]
    report = {"schema": "cybersand.material-renaissance.native-build", "status": "building",
              "platform": target, "sanitizers": sanitizers, "compiler_version": compiler_version,
              "source_commit": identity["source_commit"], "source_tree": identity["source_tree"],
              "native_inputs": identity["native_inputs"], "tests": []}
    try:
        for name in NATIVE_TESTS:
            source = root / "native/tests" / (name + ".cpp")
            tracked = custody.git(root, "show", "HEAD:native/tests/" + name + ".cpp").replace(b"\r\n", b"\n")
            custody.require(hashlib.sha256(tracked).hexdigest() == source_text_sha(source),
                            "Native test is not the committed source: " + name)
            text = source.read_text(encoding="utf-8")
            sources = [str(source), *(str(root / p) for p in SUPPORT)]
            if '#include "../src/world.cpp"' not in text:
                sources.append(str(root / "native/src/world.cpp"))
            binary = output / (name + (".exe" if target == "windows" else ""))
            row = custody.run_process([compiler, *flags, *sources, "-o", str(binary)],
                                      output / (name + ".build.log"), dict(os.environ), 900)
            report["tests"].append({"name": name, "source_sha256": source_text_sha(source),
                                    "binary": binary.name, "binary_sha256": custody.sha(binary), "build": row})
        report["status"] = "built-not-executed"
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        custody.write(output / "native-build.json", report)
    return report


def native_run(root: Path, suite: Path, evidence: Path) -> dict:
    root, suite, evidence = root.resolve(), suite.resolve(), evidence.resolve()
    build = json.loads((suite / "native-build.json").read_text(encoding="utf-8"))
    target = "windows" if os.name == "nt" else "linux"
    identity = custody.source_identity(root)
    custody.require(build.get("status") == "built-not-executed" and build.get("platform") == target,
                    "Native suite must execute on its actual target OS")
    for key in ("source_commit", "source_tree", "native_inputs"):
        custody.require(build.get(key) == identity[key], "Native suite source mismatch: " + key)
    rows = build.get("tests", [])
    custody.require(len(rows) == len(NATIVE_TESTS) and {r.get("name") for r in rows} == set(NATIVE_TESTS),
                    "Native suite omitted or duplicated a test")
    custody.require(not evidence.exists(), "Native execution evidence is immutable")
    evidence.mkdir(parents=True)
    result = {"schema": "cybersand.material-renaissance.native-execution", "status": "running",
              "platform": target, "platform_detail": platform.platform(), "source_commit": identity["source_commit"],
              "source_tree": identity["source_tree"], "build_sha256": custody.sha(suite / "native-build.json"), "tests": []}
    environment = dict(os.environ)
    if build.get("sanitizers"):
        environment.update(ASAN_OPTIONS="detect_leaks=1:halt_on_error=1", UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1")
    try:
        for row in rows:
            name, filename = row["name"], row["binary"]
            custody.require(filename == name + (".exe" if target == "windows" else ""), "Unexpected native binary path")
            binary = suite / filename
            custody.require(custody.sha(binary) == row["binary_sha256"] and
                            source_text_sha(root / "native/tests" / (name + ".cpp")) == row["source_sha256"],
                            "Native test source or executable changed")
            if os.name != "nt":
                # GitHub artifact transport omits POSIX executable mode. Restore
                # only the authenticated test binary's owner-execute bit.
                binary.chmod(binary.stat().st_mode | 0o100)
            process = custody.run_process([str(binary)], evidence / (name + ".log"), environment, 1200)
            result["tests"].append({"name": name, "binary_sha256": row["binary_sha256"], **process})
        result["status"] = "passed"
    except BaseException as error:
        result.update(status="failed", error=str(error))
        raise
    finally:
        result["files_sha256"] = inventory(evidence, ("native-execution.json",))
        custody.write(evidence / "native-execution.json", result)
    return result


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("command", choices=("record", "verify", "run", "presentation", "native-build", "native-run"))
    p.add_argument("--root", type=Path, default=ROOT)
    p.add_argument("--candidate", type=Path)
    p.add_argument("--runtime", type=Path)
    p.add_argument("--toolchain", type=Path)
    p.add_argument("--platform", choices=("linux", "windows"))
    p.add_argument("--godot", type=Path)
    p.add_argument("--evidence", type=Path)
    p.add_argument("--graphical", action="store_true")
    p.add_argument("--compiler", default="g++")
    p.add_argument("--output", type=Path)
    p.add_argument("--suite", type=Path)
    p.add_argument("--sanitizers", action="store_true")
    a = p.parse_args()
    if a.command == "record":
        custody.require(a.platform and a.runtime and a.candidate, "Record requires platform, runtime, candidate")
        result = custody.record(a.root, a.platform, a.runtime, a.candidate, a.toolchain)
    elif a.command == "verify":
        custody.require(a.candidate is not None, "Verify requires candidate")
        result = custody.verify(a.root, a.candidate, a.platform)
    elif a.command == "run":
        custody.require(a.candidate and a.godot and a.evidence, "Run requires candidate, Godot, evidence")
        result = execute(a.root, a.candidate, a.godot, a.evidence, a.graphical)
    elif a.command == "presentation":
        custody.require(a.candidate and a.godot and a.evidence, "Presentation requires candidate, Godot and evidence")
        result = execute_presentation(a.root, a.candidate, a.godot, a.evidence)
    elif a.command == "native-build":
        custody.require(a.output and a.platform, "Native build requires output and platform")
        result = native_build(a.root, a.output, a.compiler, a.platform, a.sanitizers)
    else:
        custody.require(a.suite and a.evidence, "Native run requires suite and evidence")
        result = native_run(a.root, a.suite, a.evidence)
    print(json.dumps({"status": result["status"], "source_commit": result["source_commit"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
