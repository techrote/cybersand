#!/usr/bin/env python3
"""Source-pinned full-HD, fixed-input B/C/C/B palette execution experiment.

This additive component experiment keeps original B fixtures and HDR readers
unchanged. It never awards original Main60, cold90 or gameplay-FPS admission.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import sys
import zipfile

HERE = Path(__file__).resolve().parent
BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASELINE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
BASELINE_SHADER = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
EXTRA_ORIGINALS = ("tests/probe_foundation_palette_full_history.gd", "tests/probe_foundation_full_history_natural.gd")
SCENES = ("water", "botanical", "botanical-large", "mechanical", "workbench", "body-coverage-control",
          "legacy-plant-cells", "corrosion-panels")
EXTRA_FIXTURES = "tools/admission_003/shader_compiler_006a/execution/execution_fixtures.gd"
HISTORIES = ("ordinary", "full-grid", "full-raster")
LINUX_ARCHIVE_SHA256 = "0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c"
LINUX_EXE_SHA256 = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"


def strict_json(raw: bytes | str):
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result: raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result
    def number(value):
        result = float(value)
        if not __import__("math").isfinite(result): raise ValueError("Nonfinite JSON number")
        return result
    return json.loads(raw, object_pairs_hook=pairs, parse_float=number,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError("Nonfinite JSON: " + value)))


def load_module(path: Path, name: str):
    spec = importlib.util.spec_from_file_location(name, path)
    if spec is None or spec.loader is None: raise ValueError("Observer module unavailable")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


def source_file(repo: Path, helper, path: Path, expected: str | None) -> bytes:
    if path.is_symlink(): raise ValueError("Symlink observer source refused")
    path = path.resolve(strict=True)
    if not path.is_relative_to(repo): raise ValueError("Observer source outside checkout")
    raw = path.read_bytes()
    if expected is not None and raw != helper.git(repo, "show", expected + ":" + path.relative_to(repo).as_posix()):
        raise ValueError("Uncommitted or stale observer input: " + str(path))
    return raw


def construct(repo: Path, helper, registry_path: Path, candidate: str, baseline: bytes,
              expected: str | None) -> tuple[dict, list[tuple[bytes, dict]], dict]:
    raw = source_file(repo, helper, registry_path, expected)
    registry = strict_json(raw)
    if (set(registry) != {"schema", "baseline_commit", "baseline_shader_sha256", "candidates"}
            or registry["schema"] != "cybersand.006a.execution-candidate-registry.v1"
            or registry["baseline_commit"] != BASELINE or registry["baseline_shader_sha256"] != BASELINE_SHADER
            or helper.sha(baseline) != BASELINE_SHADER):
        raise ValueError("Exact B candidate registry required")
    entry = registry["candidates"].get(candidate)
    if not isinstance(entry, dict) or set(entry) != {"kind", "constructor", "programs"}:
        raise ValueError("Candidate is absent or registry fields differ")
    count = {"single": 1, "pair": 2}.get(entry["kind"])
    if count is None or not isinstance(entry["programs"], list) or len(entry["programs"]) != count:
        raise ValueError("Explicit one-program or complete two-program registry required")
    relative = Path(entry["constructor"])
    if (relative.is_absolute() or ".." in relative.parts
            or not relative.as_posix().startswith("tools/admission_003/shader_compiler_006a/")
            or relative.suffix != ".py"):
        raise ValueError("Unregistered constructor source path")
    path = repo / relative
    source_file(repo, helper, path, expected)
    for directory in (path.parent, repo / "tools/admission_003/shader_compiler_006a"):
        sys.path.insert(0, str(directory))
    module = load_module(path, "steady_registered_constructor")
    result = []
    seen = set()
    for program in entry["programs"]:
        if (set(program) != {"arm", "shader_sha256"} or not isinstance(program["arm"], str)
                or program["arm"] in seen or re.fullmatch(r"[0-9a-f]{64}", program["shader_sha256"]) is None):
            raise ValueError("Duplicate or malformed registered program")
        seen.add(program["arm"])
        shader, proof = module.generate_runtime_shader(baseline, program["arm"])
        if not isinstance(shader, bytes) or helper.sha(shader) != program["shader_sha256"]:
            raise ValueError("Constructor output differs from exact registered source")
        result.append((shader, proof))
    return entry, result, {"path": registry_path.relative_to(repo).as_posix(),
                           "sha256": helper.sha(raw), "registry": registry}


def stage(args, helper) -> dict:
    repo, output = args.repo, args.output
    if args.driver == "opengl3" and args.history != "ordinary":
        raise ValueError("Native historical domain is a single-draw ordinary control; no forced bounded/native conflation")
    if args.scene == "body-coverage-control" and args.history != "ordinary":
        raise ValueError("Explicit enlarged-body control is registered only for ordinary direct rendering")
    if args.scene == "botanical-large" and args.history != "ordinary":
        raise ValueError("Original large botanical fixture is explicitly registered as an ordinary direct companion")
    head = helper.git(repo, "rev-parse", "HEAD").decode().strip()
    if args.expected_source is not None and head != args.expected_source:
        raise ValueError("HEAD differs from source pin")
    if helper.git(repo, "rev-parse", BASELINE + "^{tree}").decode().strip() != BASELINE_TREE:
        raise ValueError("B tree mismatch")
    helper.git(repo, "merge-base", "--is-ancestor", BASELINE, head)
    baseline = helper.git(repo, "show", BASELINE + ":godot/shaders/material_palette.gdshader")
    entry, generated, registry = construct(repo, helper, args.candidate_registry, args.candidate,
                                           baseline, args.expected_source)
    output.mkdir(parents=True, exist_ok=False)
    project, frames = output / "project", output / "frames"
    project.mkdir()
    frames.mkdir()
    files = {}
    for name in (*helper.FILES, *EXTRA_ORIGINALS):
        raw = helper.git(repo, "show", BASELINE + ":godot/" + name)
        path = project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(raw)
        files[name] = {"sha256": helper.sha(raw), "bytes": len(raw), "source": BASELINE}
    for path in (HERE / "probe_steady_palette.gd", repo / "tools/admission_003/shader_compiler_006a/draw_pair/pair_adapter.gd",
                 repo / EXTRA_FIXTURES):
        raw = source_file(repo, helper, path, args.expected_source)
        target = project / "diagnostic" / path.name
        target.parent.mkdir(exist_ok=True)
        target.write_bytes(raw)
        files["diagnostic/" + path.name] = {"sha256": helper.sha(raw), "bytes": len(raw), "source": head}
    prefix = b"" if args.driver == "opengl3" else helper.BOUNDED + (helper.FULL if args.history != "ordinary" else b"")
    programs = []
    for index, ((raw, proof), program) in enumerate(zip(generated, entry["programs"], strict=True)):
        path = project / "diagnostic" / ("candidate-" + str(index) + ".gdshader")
        path.write_bytes(prefix + raw)
        programs.append({"path": "res://diagnostic/" + path.name, "arm": program["arm"],
                         "canonical_sha256": helper.sha(raw), "sha256": helper.sha(prefix + raw),
                         "proof": proof})
        files["diagnostic/" + path.name] = {"sha256": helper.sha(prefix + raw), "bytes": len(prefix + raw), "source": head}
    project_code = ('config_version=5\n[application]\nconfig/name="006A full-HD palette execution"\n'
                    '[display]\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\n'
                    '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    (project / "project.godot").write_text(project_code, encoding="utf-8", newline="\n")
    request = {"schema": "cybersand.006a.steady-palette-request.v1", "candidate": args.candidate,
               "kind": entry["kind"], "scene": args.scene, "history": args.history, "driver": args.driver,
               "output": str(frames), "programs": programs, "control_sha256": helper.sha(prefix + baseline),
               "output_size": [1920, 1080], "order": ["B", "C", "C", "B"],
               "input_size": [2048, 1024] if args.scene == "botanical-large" else [176, 96],
               "samples_per_block": 128, "warmup_frames": 24,
               "source_pin": head, "registry": registry}
    helper.write_json(output / "request.json", request)
    (output / "candidate-registry.json").write_bytes(args.candidate_registry.read_bytes())
    explicit = {}
    for path in (HERE / "run_steady_palette.py", HERE / "read_steady_palette.py", HERE / "probe_steady_palette.gd",
                 repo / EXTRA_FIXTURES):
        raw = source_file(repo, helper, path, args.expected_source)
        explicit[path.relative_to(repo).as_posix()] = helper.sha(raw)
    manifest = {"schema": "cybersand.006a.steady-palette-stage.v1", "baseline": BASELINE,
                "baseline_tree": BASELINE_TREE, "source_pin": head, "expected_source": args.expected_source,
                "files": files, "request": request, "request_sha256": helper.sha((output / "request.json").read_bytes()),
                "project_sha256": helper.sha(project_code.encode()), "explicit_source_inputs": explicit,
                "observer_inputs": helper.module_inputs(repo, args.expected_source),
                "scope": "matched displayed full-HD component; original admissions unchanged"}
    helper.write_json(output / "stage.json", manifest)
    return manifest


def engine(args, helper) -> tuple[Path, dict]:
    if args.godot is not None:
        return args.godot.resolve(strict=True), {"supplementary": True, "original_engine_admission": False}
    if os.name == "nt":
        sys.path.insert(0, str(args.repo / "tools/ci"))
        import run_windows_godot_regressions as windows
        with windows.metadata_budget():
            return windows.prepare_godot(args.godot_archive)
    raw = args.godot_archive.read_bytes()
    if helper.sha(raw) != LINUX_ARCHIVE_SHA256: raise ValueError("Original Godot4.7 Linux archive mismatch")
    directory = args.output / "engine"
    directory.mkdir()
    with zipfile.ZipFile(args.godot_archive) as archive:
        names = archive.namelist()
        if names != ["Godot_v4.7-stable_linux.x86_64"]: raise ValueError("Original Linux archive members differ")
        data = archive.read(names[0])
    if helper.sha(data) != LINUX_EXE_SHA256: raise ValueError("Original Linux executable differs")
    path = directory / names[0]
    path.write_bytes(data)
    path.chmod(0o755)
    return path, {"archive_sha256": helper.sha(raw), "executable_sha256": helper.sha(data),
                  "engine": "4.7.stable.official.5b4e0cb0f", "supplementary": False}


def execute(args, helper) -> dict:
    output, repo = args.output, args.repo
    project = output / "project"
    godot, identity = engine(args, helper)
    report = {"schema": "cybersand.006a.steady-palette-process.v1", "engine": identity,
              "engine_sha256": helper.sha(godot.read_bytes()), "observer_inputs_before": helper.module_inputs(repo, args.expected_source),
              "global_driver_cache_coldness": "unverified", "child_timeout_seconds": args.timeout}
    environment = helper.fresh_environment(output / "profile-import")
    report["cache_before_import"] = helper.cache_inventory(project, output / "profile-import")
    report["import"] = helper.run_child(repo, [str(godot), "--headless", "--path", str(project), "--editor", "--quit"],
                                       environment, project, output / "import.log", 180, args.expected_source)
    helper.write_json(output / "process.json", report)
    imported = report["import"]
    if not (imported["exit_code"] == 0 and imported["completed_before_watchdog"] and imported["tree_closed"] and not imported["had_survivors"]):
        return report
    environment = helper.fresh_environment(output / "profile-application")
    environment["CYBERSAND_006A_STEADY_REQUEST"] = str(output / "request.json")
    report["cache_before_application"] = helper.cache_inventory(project, output / "profile-application")
    if any(entry["files"] for entry in report["cache_before_application"]["roots"]):
        raise ValueError("Unexpected engine cache before experiment")
    command = [str(godot), "--path", str(project), "--rendering-method", "gl_compatibility", "--rendering-driver", args.driver,
               "--audio-driver", "Dummy", "--script", "res://diagnostic/probe_steady_palette.gd"]
    report["application"] = helper.run_child(repo, command, environment, project, output / "application.log", args.timeout, args.expected_source)
    report["cache_after_application"] = helper.cache_inventory(project, output / "profile-application")
    report["engine_sha256_after"] = helper.sha(godot.read_bytes())
    if "runtime_sha256" in identity:
        report["runtime_sha256_after"] = helper.sha((godot.parent / "Godot_v4.7-stable_win64.exe").read_bytes())
    helper.write_json(output / "process.json", report)
    if args.driver == "opengl3_angle":
        report["emission"] = helper.extract_standalone_programs(repo, output, report["application"], args.expected_source)
        report["emission_context"] = "same-process steady palette ABBA producer; no Main or compile API-count credit"
    report["observer_inputs_after"] = helper.module_inputs(repo, args.expected_source)
    helper.write_json(output / "process.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=HERE.parents[4])
    parser.add_argument("--expected-source")
    parser.add_argument("--candidate-registry", type=Path, required=True)
    parser.add_argument("--candidate", required=True)
    parser.add_argument("--scene", choices=SCENES, required=True)
    parser.add_argument("--history", choices=HISTORIES, default="ordinary")
    parser.add_argument("--driver", choices=("opengl3_angle", "opengl3"), default="opengl3_angle")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--timeout", type=int, default=1200, help="New component experiment deadline; cannot exceed1200s. Original clocks unchanged.")
    engines = parser.add_mutually_exclusive_group()
    engines.add_argument("--godot-archive", type=Path)
    engines.add_argument("--godot", type=Path, help="Supplementary parser/runtime only; never original engine qualification")
    args = parser.parse_args()
    args.repo = args.repo.resolve(strict=True)
    args.output = args.output.resolve()
    args.candidate_registry = args.candidate_registry.resolve(strict=True)
    if not 0 < args.timeout <= 1200: parser.error("new experiment timeout must be1..1200seconds")
    sys.path.insert(0, str(args.repo / "tools/admission_003/shader_compiler_006a/draw_pair"))
    helper = load_module(args.repo / "tools/admission_003/shader_compiler_006a/draw_pair/run_pair.py", "steady_process_helpers")
    reader = load_module(HERE / "read_steady_palette.py", "steady_reader")
    stage(args, helper)
    if args.godot is None and args.godot_archive is None: return 0
    if args.godot_archive: args.godot_archive = args.godot_archive.resolve(strict=True)
    report = execute(args, helper)
    if report.get("application", {}).get("exit_code") != 0: return 1
    try:
        result = reader.read(args.output, repo=args.repo, expected_source=args.expected_source)
        helper.write_json(args.output / "summary.json", result)
    except Exception as error:
        helper.write_json(args.output / "reader-failure.json", {"passed": False, "error": repr(error),
                           "scope": "raw artifacts retained; no execution-performance credit"})
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
