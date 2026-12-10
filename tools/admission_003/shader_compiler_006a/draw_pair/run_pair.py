#!/usr/bin/env python3
"""Stage/run separate fresh B and complete draw-pair architecture diagnostics.

This is an additive prototype, never an original startup or numerical gate.
Original B fixture generators and the lossless HDR reader are staged byte for
byte. Each arm owns a new project and seven fresh profile roots. Driver-global
cache coldness is unverified. No runtime/native library is rebuilt or loaded.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import build_draw_partition_specimens as specimens
import build_guarded_draw_partition_specimens as guarded_specimens
import build_discard_value_specimens as discard_value_specimens
import single_program

BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"
BASELINE_TREE = "907bb921f42375afae6b2b909019b5682c7a3ecc"
BASELINE_SHADER = "884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673"
BOUNDED = b"#define CYBER_BOUNDED_CROSSFADE\n"
FULL = b"#define CYBER_FULL_HISTORY_TRANSPORT\n"
FILES = (
    "scripts/material_appearance_lut.gd", "scripts/palette_shader_selector.gd",
    "scripts/palette_material_domain_variant.gd", "scripts/palette_presentation_cache.gd",
    "shaders/material_palette.gdshader", "tests/hdr_framebuffer_readback.gd",
    "tests/probe_foundation_palette_prepass.gd", "tests/probe_foundation_palette_crossfade.gd",
    "tests/probe_foundation_palette_crossfade_reference.gd", "tests/full_crossfade_reference.gd",
)
PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def write_json(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8", newline="\n")


def git(repo: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(repo), *args], timeout=60)


def module_inputs(repo: Path, expected_source: str | None) -> dict:
    result = {}
    for module in tuple(sys.modules.values()):
        filename = getattr(module, "__file__", None)
        if not filename: continue
        path = Path(filename).resolve()
        if not path.is_relative_to(repo) or path.suffix != ".py": continue
        name = path.relative_to(repo).as_posix()
        data = path.read_bytes()
        if expected_source is not None and data != git(repo, "show", expected_source + ":" + name):
            raise ValueError("Imported observer helper differs from pinned source: " + name)
        result[name] = sha(data)
    return dict(sorted(result.items()))


def inventory(root: Path) -> list[dict]:
    result = []
    total = 0
    if not root.exists():
        return result
    for path in sorted(root.rglob("*")):
        if path.is_file():
            if len(result) >= 4096 or path.stat().st_size > 128 * 1024 * 1024:
                raise ValueError("Owned diagnostic inventory capacity exceeded")
            data = path.read_bytes()
            total += len(data)
            if total > 512 * 1024 * 1024:
                raise ValueError("Owned diagnostic inventory byte capacity exceeded")
            result.append({"path": path.relative_to(root).as_posix(), "bytes": len(data), "sha256": sha(data)})
    return result


def cache_inventory(project: Path, profile: Path) -> dict:
    # Capture actual engine cache bytes and their identities. Empty project and
    # profile roots are real controls; external driver caches remain unknown.
    roots = [project / ".godot" / "shader_cache", project / ".godot" / "shader_cache_gles3"]
    for path in profile.rglob("*"):
        if path.is_dir() and path.name in {"shader_cache", "shader_cache_gles3", "GLCache", "D3DSCache", "EGL"}:
            roots.append(path)
    return {"roots": [{"path": str(path), "files": inventory(path)} for path in roots],
            "global_driver_cache_coldness": "unverified"}


def fresh_environment(directory: Path) -> dict[str, str]:
    directory.mkdir(parents=True, exist_ok=False)
    environment = {key: value for key, value in os.environ.items()
                   if not key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_"))}
    for key in PROFILE_KEYS:
        path = directory / key
        path.mkdir()
        environment[key] = str(path)
    return environment


def extracted_domain_plane(raw: bytes) -> tuple[bytes, dict]:
    source = raw.decode("utf-8")
    begin = source.index("func domain_plane(kind: String, phase: int) -> Image:\n")
    end = source.index("\n\nfunc retained_publication_controls", begin)
    body = source[begin:end]
    result = ("extends RefCounted\nconst WORLD := Vector2i(176, 96)\n"
              "const DomainSource = preload(\"res://scripts/palette_material_domain_variant.gd\")\n\n" + body + "\n")
    return result.encode(), {"original_file_sha256": sha(raw), "literal_function_sha256": sha(body.encode()),
                             "operation": "Original B domain_plane function bytes, unchanged body/signature"}


def stage(repo: Path, destination: Path, arm: str, mode: str, domain: str,
          driver: str, smoke: bool, expected_source: str | None,
          pair_representation: str = "discard", single_candidate: str | None = None) -> dict:
    if pair_representation not in {"discard", "guarded", "guarded_zero"}:
        raise ValueError("Unregistered pair source representation")
    if pair_representation != "discard" and (arm != "pair" or domain != "complete-bounded"):
        raise ValueError("Guarded ownership belongs only to an explicit bounded pair arm")
    if arm == "single":
        if (mode, domain, driver) != ("direct", "complete-bounded", "opengl3_angle") or single_candidate not in single_program.PROGRAMS:
            raise ValueError("Registered single candidate requires the direct complete bounded ANGLE domain")
    elif single_candidate is not None:
        raise ValueError("Single candidate source supplied to a different arm")
    destination.mkdir(parents=True, exist_ok=False)
    project = destination / "project"
    project.mkdir()
    if git(repo, "rev-parse", BASELINE + "^{tree}").decode().strip() != BASELINE_TREE:
        raise ValueError("B tree authentication failed")
    if domain == "native" and driver != "opengl3":
        raise ValueError("The original native domain is a native OpenGL single-draw control")
    head = git(repo, "rev-parse", "HEAD").decode().strip()
    if expected_source is not None and head != expected_source:
        raise ValueError("Observer source differs from explicit source pin")
    explicit_inputs = {}
    for path in (HERE / "run_pair.py", HERE / "read_pair.py", HERE / "probe_pair.gd", HERE / "pair_adapter.gd",
                 HERE / "single_program.py", HERE.parent / "parent/result_array.py",
                 HERE.parent / "build_case_result_specimens.py",
                 HERE.parent / "build_draw_partition_specimens.py", HERE.parent / "build_guarded_draw_partition_specimens.py",
                 HERE.parent / "build_discard_value_specimens.py",
                 HERE.parent / "build_bucket_specimens.py",
                 repo / "tools/pubpres_playability_build/process_owner.py",
                 repo / "tools/admission_003/material_domain/angle_program_probe.py"):
        data = path.read_bytes()
        if expected_source is not None:
            relative = path.relative_to(repo).as_posix()
            if data != git(repo, "show", expected_source + ":" + relative):
                raise ValueError("Observer source drift: " + relative)
            explicit_inputs[relative] = sha(data)
    source_files = {}
    baseline = b""
    for name in FILES:
        data = git(repo, "show", BASELINE + ":godot/" + name)
        path = project / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        source_files[name] = {"sha256": sha(data), "source_commit": BASELINE, "bytes": len(data)}
        if name == "shaders/material_palette.gdshader":
            baseline = data
    if sha(baseline) != BASELINE_SHADER:
        raise ValueError("Exact B palette source differs")
    for name in ("pair_adapter.gd", "probe_pair.gd"):
        data = (HERE / name).read_bytes()
        path = project / "diagnostic" / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        source_files["diagnostic/" + name] = {"sha256": sha(data), "source_commit": head, "kind": "006A additive fixture"}
    data, plane_proof = extracted_domain_plane(git(repo, "show", BASELINE + ":godot/tests/test_palette_material_domain_render.gd"))
    (project / "diagnostic/original_domain_plane.gd").write_bytes(data)
    source_files["diagnostic/original_domain_plane.gd"] = {"sha256": sha(data), "source_commit": BASELINE, "extraction": plane_proof}
    prefix = b"" if domain == "native" else BOUNDED + (FULL if mode.startswith("history-") else b"")
    control = prefix + baseline
    control_sha = sha(control)
    programs = {}
    if arm == "pair" and domain == "complete-bounded":
        constructor = {"discard": specimens, "guarded": guarded_specimens,
                       "guarded_zero": discard_value_specimens}[pair_representation]
        for name in specimens.ARMS:
            data, proof = constructor.generate_runtime_shader(baseline, name)
            data = prefix + data
            path = project / "diagnostic" / (name + ".gdshader")
            path.write_bytes(data)
            programs[name] = {"path": "res://diagnostic/" + path.name, "sha256": sha(data), "proof": proof}
            source_files["diagnostic/" + path.name] = {"sha256": sha(data), "source_commit": BASELINE, "kind": "source-proven complementary component"}
    if arm == "single":
        private = b""
        if single_candidate == single_program.PROGRAM:
            git(repo, "merge-base", "--is-ancestor", single_program.PRIVATE_COMMIT, head)
            private = git(repo, "show", single_program.PRIVATE_COMMIT + ":godot/shaders/material_palette.gdshader")
        data, proof = single_program.generate_runtime_shader(baseline, private, single_candidate)
        data = prefix + data
        name = single_candidate
        path = project / "diagnostic" / (name + ".gdshader")
        path.write_bytes(data)
        programs[name] = {"path": "res://diagnostic/" + path.name, "sha256": sha(data), "proof": proof}
        source_files["diagnostic/" + path.name] = {"sha256": sha(data), "source_commit": head,
                                                   "kind": "fixed source single-program diagnostic"}
    project_code = ('config_version=5\n[application]\nconfig/name="006A standalone complete palette pair"\n'
                    '[display]\nwindow/size/viewport_width=960\nwindow/size/viewport_height=540\n'
                    '[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    (project / "project.godot").write_text(project_code, encoding="utf-8", newline="\n")
    frames = destination / "frames"
    frames.mkdir()
    request = {"schema": "cybersand.006a.draw-pair-request.v1", "arm": arm, "mode": mode,
               "domain": domain, "driver": driver, "smoke": smoke, "output": str(frames.resolve()),
               "baseline_sha256": BASELINE_SHADER, "control_sha256": control_sha, "programs": programs,
               "pair_representation": pair_representation, "single_candidate": single_candidate}
    write_json(destination / "request.json", request)
    manifest = {"schema": "cybersand.006a.draw-pair-stage.v1", "baseline": BASELINE,
                "baseline_tree": BASELINE_TREE, "observer": head, "observer_source_pin": expected_source,
                "files": source_files, "request": request, "request_sha256": sha((destination / "request.json").read_bytes()),
                "project_sha256": sha(project_code.encode()), "source_admission": False,
                "observer_inputs": module_inputs(repo, expected_source),
                "explicit_source_inputs": explicit_inputs,
                "scope": "standalone prototype; does not modify original fixture/assertions or qualify original startup"}
    write_json(destination / "stage.json", manifest)
    return manifest


def run_child(repo: Path, command: list[str], environment: dict[str, str], cwd: Path,
              log: Path, timeout: int, expected_source: str | None) -> dict:
    sys.path.insert(0, str(repo / "tools/pubpres_playability_build"))
    from process_owner import OwnedProcess
    inputs = module_inputs(repo, expected_source)
    began = time.monotonic()
    timed_out = False
    with log.open("wb") as stream:
        owner = OwnedProcess(command, env=environment, cwd=cwd, stdout=stream, stderr=subprocess.STDOUT)
        try:
            code = owner.process.wait(timeout=max(0.001, timeout - (time.monotonic() - began)))
            natural_elapsed = time.monotonic() - began
        except subprocess.TimeoutExpired:
            timed_out = True
            code, natural_elapsed = 124, None
        finally:
            survivors = owner.close()
    return {"command": command, "pid": owner.process.pid, "exit_code": code, "timeout_seconds": timeout,
            "timed_out": timed_out, "wall_seconds": time.monotonic() - began,
            "natural_process_seconds": natural_elapsed, "tree_closed": owner.closed, "had_survivors": survivors,
            "completed_before_watchdog": not timed_out and natural_elapsed is not None and natural_elapsed < timeout,
            "observer_inputs": inputs,
            "log": log.name, "log_sha256": sha(log.read_bytes())}


def extract_standalone_programs(repo: Path, destination: Path, process: dict, expected_source: str | None) -> dict:
    """Pure cache decoder with this prototype's own natural-exit producer seal.

    This intentionally does not call the Main producer/extract CLI or invent its
    requested-world markers. Cache populations cannot prove API-call counts.
    """
    sys.path.insert(0, str(repo / "tools/admission_003/material_domain"))
    import angle_program_probe as decoder
    sys.path.insert(0, str(repo / "tools/admission_003/shader_compiler_006a/compiler"))
    import pair_cache_diagnostic as pair_decoder
    inputs = module_inputs(repo, expected_source)
    if not (process.get("exit_code") == 0 and not process.get("timed_out")
            and process.get("completed_before_watchdog") and process.get("tree_closed")
            and not process.get("had_survivors")):
        return {"status": "unavailable", "reason": "prototype process did not naturally close its owned tree"}
    log = (destination / process["log"]).read_bytes()
    if sha(log) != process["log_sha256"]:
        raise ValueError("Prototype producer log changed")
    revisions = set(re.findall(rb"ANGLE[^\r\n]*git hash: ([0-9a-f]+)", log))
    if revisions != {decoder.ANGLE.encode()}:
        return {"status": "unavailable", "reason": "actual pinned ANGLE revision absent", "observed": [item.decode() for item in sorted(revisions)]}
    root = destination / "profile-application"
    before = decoder.cache_inventory(root)
    output = destination / "emitted-programs"
    output.mkdir(exist_ok=False)
    result = {"schema": "cybersand.006a.standalone-pair-emission.v1", "status": "running",
              "producer_process": process, "producer_kind": "standalone-pair-prototype",
              "parser_sha256": sha(Path(pair_decoder.__file__).read_bytes()),
              "original_layout_parser_sha256": sha(Path(decoder.__file__).read_bytes()),
              "angle_revision": decoder.ANGLE,
              "supported_fragment_workarounds_raw": [[0, 0, 0], [1, 0, 0]],
              "actual_compile_flags_observed": False,
              "application_admission": False, "rendering_qualification": False,
              "observer_inputs": inputs,
              "entries": [], "programs": [], "api_call_count": "not inferred from cache entries"}
    expanded_total = 0
    try:
        for owned in before:
            path = Path(owned["path"])
            identity = decoder.identity(path)
            with gzip.GzipFile(fileobj=io.BytesIO(path.read_bytes())) as stream:
                raw = stream.read(decoder.MAX_EXPANDED + 1)
            decoder.require(len(raw) <= decoder.MAX_EXPANDED, "Expanded standalone cache exceeded bound")
            expanded_total += len(raw)
            decoder.require(expanded_total <= decoder.MAX_TOTAL, "Total standalone cache expansion exceeded bound")
            programs = pair_decoder.extract_cache(raw)
            entry = {**owned, "expanded_bytes": len(raw), "expanded_sha256": sha(raw),
                     "palette_templates": len(programs), "classification": "palette" if programs else "retained-unparsed"}
            result["entries"].append(entry)
            for program in programs:
                directory = output / ("program-" + str(len(result["programs"])).zfill(3))
                directory.mkdir()
                template, reconstructed = directory / "template.hlsl", directory / "input.hlsl"
                template.write_bytes(program["template"])
                reconstructed.write_bytes(program["reconstructed"])
                row = {"cache": entry, "template": decoder.identity(template), "input": decoder.identity(reconstructed),
                       "fragment_flags": program["fragment_flags"],
                       "fragment_workarounds_raw": program["fragment_workarounds_raw"],
                       "fragment_workarounds": program["fragment_workarounds"],
                       "conditional_discard_marker": program["conditional_discard_marker"],
                       "actual_compile_flags_observed": False,
                       "vertices": [], "pixels": []}
                for kind in ("vertices", "pixels"):
                    for index, item in enumerate(program[kind]):
                        binary = directory / (kind + "-" + str(index) + ".dxbc")
                        binary.write_bytes(item["binary"])
                        row[kind].append({**item["identity"], "file": str(binary),
                                          "layout": item.get("inputs", item.get("outputs"))})
                result["programs"].append(row)
            decoder.require(decoder.identity(path) == identity, "Standalone producer cache changed during extraction")
        decoder.require(decoder.cache_inventory(root) == before, "Standalone cache population changed during extraction")
        decoder.require(result["programs"], "No actual palette program in owned standalone caches")
        result.update(status="extracted", palette_program_count=len(result["programs"]))
    except Exception as error:
        result.update(status="failed", error=repr(error))
    write_json(output / "extraction.json", result)
    return result


def execute(repo: Path, destination: Path, godot: Path, driver: str, timeout: int, engine_identity: dict,
            expected_source: str | None) -> dict:
    project = destination / "project"
    report = {"schema": "cybersand.006a.draw-pair-process.v1", "scope": "fresh isolated arm, no original startup gate credit",
              "engine_path": str(godot), "engine_sha256": sha(godot.read_bytes()), "engine_identity": engine_identity,
              "observer_inputs_before": module_inputs(repo, expected_source),
              "global_driver_cache_coldness": "unverified", "status": "running"}
    write_json(destination / "process.json", report)
    import_environment = fresh_environment(destination / "profile-import")
    report["cache_before_import"] = cache_inventory(project, destination / "profile-import")
    report["import"] = run_child(repo, [str(godot), "--headless", "--path", str(project), "--editor", "--quit"],
                                 import_environment, project, destination / "import.log", 180, expected_source)
    write_json(destination / "process.json", report)
    environment = fresh_environment(destination / "profile-application")
    environment["CYBERSAND_006A_PAIR_REQUEST"] = str(destination / "request.json")
    report["cache_before_application"] = cache_inventory(project, destination / "profile-application")
    if any(entry["files"] for entry in report["cache_before_application"]["roots"]):
        report.update(status="failed", error="Unexpected nonempty engine cache before first application draw")
        write_json(destination / "process.json", report)
        return report
    if (report["import"]["exit_code"] == 0 and not report["import"]["timed_out"]
            and report["import"]["tree_closed"] and not report["import"]["had_survivors"]):
        command = [str(godot), "--path", str(project), "--rendering-method", "gl_compatibility",
                   "--rendering-driver", driver, "--audio-driver", "Dummy", "--script", "res://diagnostic/probe_pair.gd"]
        report["application"] = run_child(repo, command, environment, project, destination / "application.log", timeout, expected_source)
    report["cache_after_application"] = cache_inventory(project, destination / "profile-application")
    report["project_after"] = inventory(project)
    report["engine_sha256_after"] = sha(godot.read_bytes())
    if "runtime_sha256" in engine_identity:
        report["runtime_sha256_after"] = sha((godot.parent / "Godot_v4.7-stable_win64.exe").read_bytes())
    report["status"] = "completed" if report.get("application", {}).get("exit_code") == 0 else "failed"
    write_json(destination / "process.json", report)
    if driver == "opengl3_angle" and "application" in report:
        report["emission"] = extract_standalone_programs(repo, destination, report["application"], expected_source)
        write_json(destination / "process.json", report)
    report["observer_inputs_after"] = module_inputs(repo, expected_source)
    write_json(destination / "process.json", report)
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=HERE.parents[3])
    parser.add_argument("--expected-source")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--arm", choices=("baseline", "pair", "single"), required=True)
    parser.add_argument("--single-candidate", choices=single_program.PROGRAMS)
    parser.add_argument("--pair-representation", choices=("discard", "guarded", "guarded_zero"), default="discard",
                        help="Separate source representations; the original discard-only experiment remains reproducible")
    parser.add_argument("--mode", choices=("direct", "cache", "history-grid", "history-raster"), default="direct")
    parser.add_argument("--domain", choices=("complete-bounded", "native"), default="complete-bounded")
    parser.add_argument("--driver", choices=("opengl3", "opengl3_angle"), default="opengl3_angle")
    parser.add_argument("--smoke", action="store_true")
    engines = parser.add_mutually_exclusive_group()
    engines.add_argument("--godot", type=Path, help="Supplementary executable; original engine admission is not implied")
    engines.add_argument("--godot-archive", type=Path, help="Original pinned Windows Godot4.7 archive, verified by the unchanged original helper")
    parser.add_argument("--timeout", type=int, default=1200)
    args = parser.parse_args()
    if args.timeout <= 0 or args.timeout > 1200:
        parser.error("Standalone process deadline must be positive and at most1200seconds")
    output = args.output.resolve()
    stage(args.repo.resolve(), output, args.arm, args.mode, args.domain, args.driver, args.smoke, args.expected_source,
          args.pair_representation, args.single_candidate)
    godot = args.godot.resolve(strict=True) if args.godot else None
    engine_identity = {"scope": "supplementary executable, not original engine admission"}
    if args.godot_archive:
        sys.path.insert(0, str(args.repo.resolve() / "tools/ci"))
        import run_windows_godot_regressions as windows
        module_inputs(args.repo.resolve(), args.expected_source)
        with windows.metadata_budget():
            godot, engine_identity = windows.prepare_godot(args.godot_archive.resolve(strict=True))
    if godot is not None:
        result = execute(args.repo.resolve(), output, godot, args.driver, args.timeout, engine_identity, args.expected_source)
        application = result.get("application", {})
        return 0 if application.get("exit_code") == 0 and not application.get("timed_out") else 1
    print(json.dumps({"staged": str(output), "arm": args.arm, "mode": args.mode, "domain": args.domain}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
