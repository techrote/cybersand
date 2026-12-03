#!/usr/bin/env python3
"""Compact, source-bound ordinary Workbench evaluator over the creative package.

Complete original qualification evidence stays in CI artifacts. Checked Windows
summaries and the runtime source perimeter accompany the portable installation.
Independent archive execution and physical owner acceptance remain later gates.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile

import package_creative_workflow_003 as creative

ROOT = Path(__file__).resolve().parents[1]
retained = creative.retained
PROGRAMME = "WORKBENCH-PRODUCTION-COMPLETION-002"
SCHEMA = "workbench-production-002-package-extension-v1"
GUIDE = "docs/operations/workbench-production-002-evaluation.md"
NATIVE = "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER = "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
RUNTIME_MANIFESTS = (
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
)
EXTRA = (GUIDE, "tools/package_workbench_production_002.py", "tools/pubpres_mainline/common.py")
TOOL_ROOTS = ("tools/ci", "tools/wb_ergonomics", "tools/wb_production")
PERSISTENCE_CASES = (
    "test_workbench_material_baseline", "test_architectural_generator_ui",
    "test_workbench_generator_discovery", "test_paint_editor_history",
    "test_paint_editor_history-reopen", "test_workbench_canvas",
    "test_workbench_canvas-reopen", "test_explore001_generated_workbench",
    "test_explore001_generated_workbench-reopen",
)
AUTHORED_POPULATION = (
    ("shared-helper", "injected-and-native-boundaries", None),
    *((kind, evidence, fault) for kind in ("ordinary", "generated", "project")
      for evidence, fault in (("real-writer-fresh-process-reload", None), ("real-os-failure", "locked-target"))),
    ("helper", "real-os-failure", "locked-source-with-unlocked-destination"),
    ("helper", "real-process-termination", "process-termination-before-commit"),
    ("helper", "real-concurrent-processes", None),
)
PROFILE_POPULATION = tuple((kind, evidence, fault)
    for kind in ("worldgen", "material-lab", "transport", "water")
    for evidence, fault in (("real-public-caller", "none"),
                            ("public-admission-refusal", "invalid-input"), ("real-os-failure", "locked-target")))
ERGONOMICS_CASES = (
    "numeric-focus", "input-camera", "native-pixel-camera", "commands",
    "professional-workspace", "preferences-seed", "preferences-reopen",
    "liquid-edges", "workspace-layout", "canvas-save-load", "canvas-reopen",
    "deferred-paint", "actor-interaction", "actor-manipulation", "strata-document",
    "art-architecture", "persistent-launcher", "persistent-reflow",
    "persistent-travel-refusal", "ramcache-strata-boundaries", "failure-containment",
)
LFS = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def read_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def same_source(value: dict, commit: str, tree: str) -> None:
    require(value.get("source_commit") == commit and value.get("source_tree") == tree,
            "Maintenance proof belongs to another application source")


def committed_bytes(relative: str) -> bytes:
    return subprocess.check_output(["git", "show", "HEAD:" + relative], cwd=ROOT)


def required_source_files(root: Path, tool_files: list[str]) -> set[str]:
    paths = set(EXTRA) | set(RUNTIME_MANIFESTS) | set(tool_files)
    for name in RUNTIME_MANIFESTS:
        paths.update(read_json(root / name)["source_inputs"])
    return paths


def validate_persistence(value: dict, commit: str, tree: str, runtime: dict) -> dict:
    """Require the registered Windows population, not a top-level pass alone."""
    same_source(value, commit, tree)
    require(value.get("host") == "win32" and value.get("status") == "passed"
            and value.get("completed") is True and value.get("errors") == [],
            "Persistence proof is incomplete, failed or not Windows")
    require(value.get("import", {}).get("exit_code") == 0, "Persistence import did not complete")
    engine, native = value.get("engine", {}), value.get("runtime", {})
    # The Windows receipt separately identifies the invoked console wrapper and
    # its GUI engine. Creative engine_sha256 identifies the console wrapper.
    require(engine.get("version") == runtime["version"]
            and engine.get("console_sha256") == runtime["engine_sha256"], "Persistence executed another engine")
    require(native.get("native_sha256") == runtime["payloads"][NATIVE]
            and native.get("rapier_sha256") == runtime["payloads"][RAPIER],
            "Persistence executed another native or Rapier runtime")
    cases = value.get("cases", [])
    require([row.get("name") for row in cases] == list(PERSISTENCE_CASES),
            "Persistence authored-workflow population is incomplete or reordered")
    for row in cases:
        require(row.get("status") == "passed" and type(row.get("returncode")) is int
                and row["returncode"] == 0 and row.get("natural_completion") is True
                and not row.get("skip_messages") and not row.get("diagnostic_error"),
                "Persistence contains an unsuccessful original process")
    for name, schema, population in (("authored", "workbench-save-qualification-v1", AUTHORED_POPULATION),
                                     ("profiles", "profile-save-qualification-v1", PROFILE_POPULATION)):
        part = value.get(name, {})
        require(part.get("schema") == schema and part.get("source_head") == commit
                and part.get("platform") == "win32" and part.get("status") == "passed"
                and part.get("completed") is True,
                "Persistence lacks the complete original " + name + " matrix")
        require(tuple((row.get("kind"), row.get("evidence_class"), row.get("fault"))
                      for row in part.get("cases", [])) == population,
                "Persistence " + name + " matrix is incomplete, duplicated or reordered")
        require(part.get("engine_version") == runtime["version"]
                and part.get("engine_sha256") == runtime["engine_sha256"]
                and bool(part.get("input_sha256")), "Persistence caller identity differs")
    require(value["authored"].get("native_sha256") == runtime["payloads"][NATIVE],
            "Authored persistence matrix executed another native runtime")
    return value


def validate_ergonomics(value: dict, commit: str, tree: str, runtime: dict, gui_engine_sha256: str) -> dict:
    same_source(value, commit, tree)
    require(value.get("schema") == "wb-maintenance-ergonomics-graphical-qualification-v1"
            and value.get("mission") == "WORKBENCH-MAINTENANCE-CONVERGENCE-001-B"
            and value.get("passed") is True and value.get("platform") == "windows",
            "Ergonomics proof is incomplete, failed or not Windows")
    # PID-bound restart qualification invokes the GUI executable directly;
    # creative qualification invokes the official console wrapper.
    require(value.get("engine") == {"version": runtime["version"], "sha256": gui_engine_sha256},
            "Ergonomics executed another engine")
    cases = value.get("cases", [])
    require(value.get("population") == list(ERGONOMICS_CASES)
            and [row.get("name") for row in cases] == list(ERGONOMICS_CASES),
            "Ergonomics population is incomplete or reordered")
    for row in cases:
        process = row.get("process", {})
        require(row.get("passed") is True and type(process.get("exit_code")) is int
                and process["exit_code"] == 0 and process.get("timed_out") is False,
                "Ergonomics contains an unsuccessful original process")
    records = value.get("runtime", {})
    require(set(records) == set(RUNTIME_MANIFESTS), "Ergonomics runtime perimeter differs")
    for manifest, artifact in zip(RUNTIME_MANIFESTS, (NATIVE, RAPIER)):
        require(records[manifest].get("artifact") == artifact
                and records[manifest].get("sha256") == runtime["payloads"][artifact],
                "Ergonomics executed another retained runtime")
    return value


def check_original_logs(value, directory: Path, *, result_marker: str | None = None) -> int:
    count = 0
    if isinstance(value, dict):
        if "log" in value or "log_sha256" in value:
            relative = value.get("log", "")
            require(isinstance(relative, str) and bool(relative), "Persistence log path is missing")
            path = directory / relative
            require(not Path(relative).is_absolute()
                    and path.resolve().is_relative_to(directory.resolve()) and path.is_file(),
                    "Persistence original log is missing or outside its evidence directory")
            require(retained.sha(path) == value.get("log_sha256"), "Persistence original log changed")
            if result_marker is not None:
                messages = [line[len(result_marker):] for line in path.read_text(encoding="utf-8").splitlines()
                            if line.startswith(result_marker)]
                require(len(messages) == 1, "Persistence original log lacks exactly one caller result")
                original = json.loads(messages[0])
                require(isinstance(original, dict) and bool(original), "Persistence original caller result is empty")
                observed = {key: value.get(key) for key in original}
                require(json.dumps(original, sort_keys=True) == json.dumps(observed, sort_keys=True),
                        "Persistence caller receipt differs from its original process result")
            count += 1
        for child in value.values():
            count += check_original_logs(child, directory, result_marker=result_marker)
    elif isinstance(value, list):
        for child in value:
            count += check_original_logs(child, directory, result_marker=result_marker)
    return count


def verify_build_originals(persistence_path: Path, ergonomics_path: Path,
                           persistence: dict, ergonomics: dict, engine: Path) -> dict:
    """Replay supplied source originals before packaging the compact receipts."""
    from run_godot_regressions import case_diagnostic_error
    sys.path.insert(0, str(ROOT / "tools/wb_ergonomics"))
    import qualification_maintenance as ergonomics_runner
    ergonomics_runner.verify(ROOT, engine, ergonomics_path.parent)
    require(read_json(ergonomics_path) == ergonomics, "Ergonomics proof changed during assembly")
    output = persistence_path.parent
    require(retained.sha(output / "import.log") == persistence["import"]["sha256"],
            "Persistence original import log changed")
    hashes = {"import.log": retained.sha(output / "import.log")}
    for row in persistence["cases"]:
        require(check_original_logs(row, output) == 1, "Persistence process lacks one original log")
        log = (output / row["log"]).read_text(encoding="utf-8", errors="replace")
        require(not case_diagnostic_error(row["name"], log, row["returncode"]),
                "Persistence original process no longer passes its diagnostic reader")
        hashes[row["log"]] = row["log_sha256"]
    for name in ("authored", "profiles"):
        part = persistence[name]
        require(read_json(output / name / "report.json") == part,
                "Persistence caller report differs from its enclosing proof")
        marker = "WORKBENCH_SAVE_RESULT " if name == "authored" else "PROFILE_SAVE_RESULT "
        require(check_original_logs(part["cases"], output / name, result_marker=marker) > 0,
                "Persistence matrix lacks original logs")
        for relative, expected in part["input_sha256"].items():
            require(retained.sha(ROOT / relative) == expected,
                    "Persistence executed a different caller source: " + relative)
        for log in sorted((output / name).glob("*.log")):
            hashes[log.relative_to(output).as_posix()] = retained.sha(log)
    require(read_json(persistence_path) == persistence, "Persistence proof changed during assembly")
    return {"persistence_original_logs_sha256": hashes,
            "ergonomics_original_inventory_sha256": hashlib.sha256(
                json.dumps(ergonomics["files_sha256"], sort_keys=True).encode()).hexdigest(),
            "scope": "Assembly replay of supplied source originals; independent installed execution remains a later gate"}


def verify(package: Path) -> dict:
    identity = creative.verify(package, expected_programme=PROGRAMME)
    require(identity.get("workbench_package_schema") == SCHEMA, "Unexpected Workbench package extension")
    for relative in ("qualification/persistence.json", "qualification/ergonomics.json", GUIDE):
        require(relative in identity["files_sha256"], "Workbench proof or guide is outside the immutable inventory")
    runtime = read_json(package / "qualification/headless.json")["runtime"]
    validate_persistence(read_json(package / "qualification/persistence.json"), identity["source_commit"], identity["source_tree"], runtime)
    validate_ergonomics(read_json(package / "qualification/ergonomics.json"), identity["source_commit"], identity["source_tree"], runtime,
                        retained.sha(package / "Godot_v4.7-stable_win64.exe"))
    files = identity.get("source_files_sha256", {})
    tool_files = identity.get("qualification_tool_files", [])
    require(bool(tool_files) and "tools/wb_production/package_identity.py" in tool_files,
            "Portable qualification tools are incomplete")
    require(set(files) == required_source_files(package, tool_files), "Portable source/input perimeter differs")
    for name, expected in files.items():
        require(identity["files_sha256"].get(name) == expected, "Portable source/input identity differs: " + name)
    pointers = identity.get("committed_runtime_pointers", {})
    require(set(pointers) == {NATIVE, RAPIER}, "Committed runtime pointers are incomplete")
    for artifact, record in pointers.items():
        pointer = str(record.get("pointer_utf8", "")).encode("utf-8")
        parsed = LFS.fullmatch(pointer)
        require(parsed is not None and hashlib.sha256(pointer).hexdigest() == record.get("pointer_sha256")
                and parsed[1].decode() == record.get("oid_sha256") == runtime["payloads"][artifact]
                and int(parsed[2]) == record.get("size") == (package / artifact).stat().st_size,
                "Materialized runtime differs from the saved committed pointer")
    require('set "WB_WORKBENCH_EVALUATOR=1"' in (package / "Open Workbench.cmd").read_text(encoding="utf-8"),
            "Ordinary Workbench launcher profile is missing")
    return identity


def build(args: argparse.Namespace) -> dict:
    commit, tree = retained.git("rev-parse", "HEAD"), retained.git("rev-parse", "HEAD^{tree}")
    headless = creative.validate_summary(read_json(args.headless), commit, tree, False)
    persistence_bytes, ergonomics_bytes = args.persistence.read_bytes(), args.ergonomics.read_bytes()
    persistence = validate_persistence(json.loads(persistence_bytes), commit, tree, headless["runtime"])
    ergonomics = validate_ergonomics(json.loads(ergonomics_bytes), commit, tree, headless["runtime"], retained.sha(args.engine))
    # Export tracked tool sources only: no profiles, archives, caches or outputs.
    tool_files = sorted(name for name in retained.git("ls-files", "--", *TOOL_ROOTS).splitlines()
                        if Path(name).suffix in (".py", ".json", ".sh", ".ps1"))
    require("tools/wb_production/package_identity.py" in tool_files,
            "Commit the independent installed-package reader before assembly")
    source_files = required_source_files(ROOT, tool_files)
    retained.check_source_inputs(sorted(source_files))
    checked = verify_build_originals(args.persistence, args.ergonomics, persistence, ergonomics, args.engine)
    identity = creative.build(args)
    output, exact_sources = args.output.resolve(), {}
    for relative in sorted(source_files):
        original = committed_bytes(relative)
        target = output / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(original)
        exact_sources[relative] = hashlib.sha256(original).hexdigest()
    pointers = {}
    for artifact in (NATIVE, RAPIER):
        raw = committed_bytes(artifact)
        parsed = LFS.fullmatch(raw)
        require(parsed is not None and parsed[1].decode() == retained.sha(output / artifact)
                and int(parsed[2]) == (output / artifact).stat().st_size,
                "Runtime does not match its committed LFS pointer")
        pointers[artifact] = {"pointer_utf8": raw.decode(), "pointer_sha256": hashlib.sha256(raw).hexdigest(),
                              "oid_sha256": parsed[1].decode(), "size": int(parsed[2])}
    for name, data in (("persistence", persistence_bytes), ("ergonomics", ergonomics_bytes)):
        (output / "qualification" / (name + ".json")).write_bytes(data)
    # The canonical guide lives beside the Art guide; the root READ-ME has a
    # different base directory and must point to that shipped document.
    readme = (output / GUIDE).read_text(encoding="utf-8").replace(
        "](" + Path(creative.GUIDE).name + ")", "](" + creative.GUIDE + ")")
    (output / "READ-ME.md").write_text(readme, encoding="utf-8")
    launcher = output / "Open Workbench.cmd"
    launcher.write_text(launcher.read_text(encoding="utf-8").replace(
        "setlocal\n", 'setlocal\nset "WB_WORKBENCH_EVALUATOR=1"\n', 1), encoding="utf-8", newline="\r\n")
    identity.update(programme=PROGRAMME, workbench_package_schema=SCHEMA,
                    underlying_creative_programme=creative.PROGRAMME, workflow_guide=GUIDE,
                    source_files_sha256=exact_sources, committed_runtime_pointers=pointers,
                    qualification_tool_files=tool_files, source_qualification_validation=checked,
                    qualification_scope="Exact Windows persistence, graphical ergonomics and creative source proofs; separate installed qualification required",
                    optional_netgraph={"admitted": False, "disposition": "Separate performance qualification"},
                    owner_acceptance="pending: physical Windows input, display scaling, responsiveness and creative preference")
    identity["files_sha256"] = {p.relative_to(output).as_posix(): retained.sha(p)
        for p in sorted(output.rglob("*")) if p.is_file() and p != output / retained.MANIFEST}
    (output / retained.MANIFEST).write_text(json.dumps(identity, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return verify(output)


def archive(package: Path) -> Path:
    identity = verify(package)
    output = package.with_suffix(".zip")
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zipped:
        for relative in sorted([*identity["files_sha256"], retained.MANIFEST]):
            zipped.write(package / relative, Path(package.name) / relative)
    output.with_suffix(".zip.sha256").write_text(retained.sha(output) + "  " + output.name + "\n", encoding="utf-8")
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("build", "verify", "zip", "smoke"))
    parser.add_argument("--output", type=Path, required=True)
    for name in ("engine", "engine-notices", "vc-runtime", "headless", "displayed", "persistence", "ergonomics", "evidence"):
        parser.add_argument("--" + name, type=Path)
    args = parser.parse_args()
    args.qualification_source = None
    if args.command == "build":
        require(all(getattr(args, name) is not None for name in
                    ("engine", "engine_notices", "vc_runtime", "headless", "displayed", "persistence", "ergonomics")),
                "Build requires the official engine, dependencies and all four source proof files")
        result = build(args)
        print(json.dumps({key: result[key] for key in ("programme", "source_commit", "source_tree", "status")}, indent=2))
    elif args.command == "verify":
        result = verify(args.output)
        print("Verified", len(result["files_sha256"]), "immutable payload files", result["source_commit"])
    elif args.command == "zip":
        print(archive(args.output))
    else:
        require(args.evidence is not None, "Smoke execution requires a fresh evidence directory")
        verify(args.output)
        retained.smoke(args)
        verify(args.output)


if __name__ == "__main__":
    main()
