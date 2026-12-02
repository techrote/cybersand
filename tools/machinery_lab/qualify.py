#!/usr/bin/env python3
"""Source-bound MACHINERY-LAB-001 cloud evidence; never owner physical acceptance.

The default path requires the repository's exact-checkout native candidate.
--development-runtime is a separately labelled, non-promotable comparison of
borrowed runtime inputs. It cannot satisfy exact-source qualification.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))
import run_godot_regressions as runner
import run_workbench_actor_qualification as custody

DEFAULT_SUITES = ("contracts", "runtime", "excavation", "crane_tools",
                  "test_recovery", "test_recovery_scenarios", "coupled_custody",
                  "ballast_stability_soak", "bucket_collision", "inherited_support",
                  "inherited_native_terrain", "inherited_excavation")
# Minimum corpus sizes supplement each fixture's own completeness assertions.
SUITES = {
    "joint_machinery": ("JOINT_MACHINERY_RESULT ", 15000),
    "joint_machinery_advanced": ("JOINT_MACHINERY_ADVANCED_RESULT ", 10800),
    "joint_machinery_population": ("JOINT_MACHINERY_POPULATION_RESULT ", 147),
    "joint_machinery_native": ("JOINT_MACHINERY_NATIVE_RESULT ", 24),
    "contracts": ("MACHINERY_CONTRACTS ", 21),
    "runtime": ("MACHINERY_RUNTIME ", 700),
    "excavation": ("MACHINERY_EXCAVATION_RESULT ", 9000),
    "crane_tools": ("MACHINERY_CRANE_TOOLS_RESULT ", 150),
    "test_recovery": ("MACHINERY_RECOVERY_RESULT ", 250),
    "test_recovery_scenarios": ("MACHINERY_RECOVERY_SCENARIOS_RESULT ", 50),
    "coupled_custody": ("MACHINERY_COUPLED_CUSTODY ", 12),
    "ballast_stability_soak": ("MACHINERY_BALLAST_STABILITY_SOAK_RESULT ", 50),
    "bucket_collision": ("MACHINERY_BUCKET_COLLISION ", 39),
    "inherited_support": ("PIXELTANKS_EQUIPMENT_OUTRIGGERS_RESULT ", 47),
    "inherited_native_terrain": ("PIXELTANKS_EQUIPMENT_NATIVE_RESULT ", 53),
    "inherited_excavation": ("PIXELTANKS_EQUIPMENT_RUNTIME_EXCAVATION_RESULT ", 14),
    "soak": ("MACHINERY_SOAK ", 1),
    "graphical": ("MACHINERY_GRAPHICAL ", 1),
    "native_o2": ("MACHINERY_EXCAVATION_NATIVE_RESULT ", 10000),
    "native_sanitize": ("MACHINERY_EXCAVATION_NATIVE_RESULT ", 10000),
}
EMITTED_REPORTS = {"joint_machinery", "joint_machinery_advanced", "joint_machinery_population", "joint_machinery_native", "excavation", "crane_tools", "test_recovery", "test_recovery_scenarios",
                   "ballast_stability_soak", "bucket_collision", "inherited_support",
                   "inherited_native_terrain", "inherited_excavation"}
SOURCE_PATHS = (".github/workflows/machinery-lab.yml", ".github/workflows/joint-machinery.yml", "Makefile", "godot", "native",
                "tools", "materials/catalogue", "examples/worldgen", "third_party")
SOURCE_SUFFIXES = {".gd", ".gdshader", ".tscn", ".tres", ".godot", ".gdextension",
                   ".json", ".py", ".ps1", ".sh", ".cpp", ".hpp", ".h", ".c", ".cc",
                   ".cxx", ".hh", ".hxx", ".inc", ".inl", ".tpp", ".yml", ".yaml",
                   ".txt", ".toml", ".cmake", ".rs", ".zig"}
# This is Makefile's simulation + bridge CORE_SOURCES, not a mocked implementation.
CORE_SOURCES = ("native/src/world.cpp", "native/src/material_rules.cpp",
                "native/src/scheduler_geometry.cpp", "native/src/settled_world_discovery.cpp",
                "native/src/render_snapshot.cpp", "native/src/c_api.cpp")
BAD_DIAGNOSTIC = re.compile(
    r"SCRIPT ERROR:|(?:^|\s)ERROR:|Parse Error:|ObjectDB instances leaked|"
    r"resources still in use|Leaked instance|AddressSanitizer|"
    r"UndefinedBehaviorSanitizer|LeakSanitizer|runtime error:|"
    r"(?:^|\n)\s*(?:SKIP|FAIL)(?:\s|:)|\bskipped\b", re.IGNORECASE)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n",
                    encoding="utf-8")


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True, timeout=60).strip()


def strict_json(text: str):
    def pairs(items):
        result = {}
        for key, value in items:
            if key in result:
                raise ValueError("Duplicate JSON key: " + key)
            result[key] = value
        return result

    def constant(value):
        raise ValueError("Nonfinite JSON constant: " + value)

    value = json.loads(text, object_pairs_hook=pairs, parse_constant=constant)

    def finite(item):
        if isinstance(item, float) and not math.isfinite(item):
            raise ValueError("Nonfinite JSON number")
        if isinstance(item, dict):
            for child in item.values():
                finite(child)
        elif isinstance(item, list):
            for child in item:
                finite(child)
    finite(value)
    return value


def source_snapshot(*, exact: bool) -> dict:
    raw = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", *SOURCE_PATHS],
        cwd=ROOT, timeout=60).decode()
    names = sorted({name for name in raw.split("\0") if name and
                    (Path(name).suffix in SOURCE_SUFFIXES or Path(name).name == "Makefile")})
    if not names:
        raise ValueError("No source inputs discovered")
    if exact:
        # Git normalizes Windows checkout line endings before testing identity.
        status = git("status", "--porcelain", "--untracked-files=all", "--", *SOURCE_PATHS)
        changed = [line for line in status.splitlines() if
                   Path(line[3:].strip('"')).suffix in SOURCE_SUFFIXES
                   or Path(line[3:].strip('"')).name == "Makefile"]
        if changed:
            raise ValueError("Exact-source run has uncommitted source: " + "; ".join(changed[:8]))
    inputs = {name: hashlib.sha256((ROOT / name).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
              for name in names}
    return {"source_commit": git("rev-parse", "HEAD"),
            "source_tree": git("rev-parse", "HEAD^{tree}"), "source_inputs": inputs}


def completion(name: str, output: str) -> dict:
    if BAD_DIAGNOSTIC.search(output):
        raise ValueError("Runtime error, leak, sanitizer finding or skipped case in original log")
    if name == "import":
        return {}
    prefix, minimum = SUITES[name]
    lines = [line for line in output.splitlines() if line.strip()]
    records = [line for line in lines if line.startswith(prefix)]
    if len(records) != 1 or not lines or records[0] != lines[-1]:
        raise ValueError("Missing, duplicate or nonterminal completion marker: " + name)
    result = strict_json(records[0][len(prefix):])
    if (not isinstance(result, dict) or type(result.get("checks")) is not int
            or result["checks"] < minimum or type(result.get("failures")) is not list
            or result["failures"]):
        raise ValueError("Incomplete or failed assertions: " + name)
    if result.get("owner_physically_qualified", False) is not False:
        raise ValueError("Cloud suite cannot assert owner physical qualification")
    if name == "joint_machinery":
        expected = {"loaded_hinge", "loaded_hinge_limited", "reaction_wheel", "four_bar", "oscillator", "tether", "guided_suspension"}
        rows = result.get("rows")
        if (not isinstance(rows, list) or len(rows) != len(expected)
                or not all(isinstance(row, dict) for row in rows)
                or {row.get("case") for row in rows} != expected
                or any(type(row.get("semantic_ticks")) is not int or row["semantic_ticks"] != 720
                       or row.get("final", {}).get("actual_steps") != 720 for row in rows)):
            raise ValueError("Incomplete seven-case real-engine joint machinery corpus")
    if name == "joint_machinery_advanced":
        mechanisms = {"crank_slider", "scissor_lift", "gear_clutch", "impact_suspension"}
        continuations = {kind + "_continuation" for kind in
                         ("four_bar", "crank_slider", "guided_suspension", "reaction_wheel", "impact_suspension")}
        rows = result.get("rows")
        if (not isinstance(rows, list) or len(rows) != 9
                or not all(isinstance(row, dict) for row in rows)
                or {row.get("case") for row in rows} != mechanisms | continuations):
            raise ValueError("Incomplete advanced mechanisms and semantic continuation corpus")
        for row in rows:
            if row["case"] in mechanisms:
                if row.get("semantic_ticks") != 720 or row.get("final", {}).get("actual_steps") != 720:
                    raise ValueError("Incomplete advanced mechanism trajectory")
            elif row.get("semantic_ticks") != 360 or row.get("reconstructions") != 2 or row.get("invalid_refusals", 0) < 4:
                raise ValueError("Incomplete repeated fresh-owner reconstruction")
    if name == "joint_machinery_population":
        modes = {"independent", "pairs", "chain", "tree", "loop", "sleeping_loop", "powered_pairs"}
        expected = {(mode, count) for mode in modes for count in (8, 32, 128)}
        rows = result.get("rows")
        if (not isinstance(rows, list) or len(rows) != len(expected)
                or not all(isinstance(row, dict) for row in rows)
                or {(row.get("mode"), row.get("body_count")) for row in rows} != expected
                or any(row.get("actual_steps") != 360 or row.get("measured_ticks") != 300
                       or row.get("retirement", {}).get("empty_owner") is not True
                       or row.get("retirement", {}).get("retired_nodes") != row.get("retirement", {}).get("expected_nodes")
                       for row in rows)):
            raise ValueError("Incomplete matched topology scaling corpus")
    if name == "joint_machinery_native":
        rows = result.get("rows")
        if (not isinstance(rows, list) or len(rows) != 2
                or not all(isinstance(row, dict) for row in rows)
                or {row.get("case") for row in rows} != {"powered_tool", "disabled_tool"}
                or any(row.get("semantic_ticks") != 1020 or row.get("native_ticks") != 1020
                       or row.get("actual_steps") != 1020 for row in rows)):
            raise ValueError("Incomplete real native/Rapier motion-work control comparison")
    if name == "runtime" and (type(result.get("semantic_ticks")) is not int
                              or result["semantic_ticks"] < 960
                              or len(result.get("rows", [])) != 4):
        raise ValueError("Incomplete coupled native/rigid machinery corpus")
    expected_rows = {"crane_tools": 12, "test_recovery": 12, "test_recovery_scenarios": 5}
    if name in expected_rows and (not isinstance(result.get("rows"), list)
                                  or len(result["rows"]) < expected_rows[name]):
        raise ValueError("Incomplete scenario corpus: " + name)
    if name == "bucket_collision":
        rows = result.get("rows", [])
        if (not isinstance(rows, list) or len(rows) != 2
                or not all(isinstance(row, dict) for row in rows)
                or {row.get("case") for row in rows} != {"free", "blocked_then_released"}
                or any(type(row.get("semantic_ticks")) is not int
                       or row["semantic_ticks"] < 960 for row in rows)):
            raise ValueError("Incomplete free, blocked and obstacle-removal collision controls")
    if name == "inherited_support":
        rows = result.get("rows", [])
        if (not isinstance(rows, list) or len(rows) != 3
                or not all(isinstance(row, dict) for row in rows)
                or {(row.get("deployed"), row.get("support_removed")) for row in rows}
                != {(False, False), (True, False), (True, True)}
                or any(type(row.get("ticks")) is not int or row["ticks"] < 720 for row in rows)):
            raise ValueError("Incomplete inherited loaded-support and support-removal comparison")
    if name == "inherited_native_terrain":
        records = result.get("records", [])
        if (not isinstance(records, list) or len(records) != 2
                or not all(isinstance(row, dict) for row in records)
                or {row.get("kind") for row in records} != {"blade", "excavator"}
                or any(type(row.get("physical_steps")) is not int
                       or row["physical_steps"] < {"blade": 20, "excavator": 350}[row["kind"]]
                       for row in records)):
            raise ValueError("Incomplete inherited blade and bucket native-custody witness")
    if name == "inherited_excavation":
        data = result.get("data", {})
        if (not isinstance(data, dict) or type(data.get("unload_ticks")) is not int
                or not 1 <= data["unload_ticks"] <= 360
                or type(result.get("actual_native_rapier_ticks")) is not int
                or result["actual_native_rapier_ticks"] != 540 + data["unload_ticks"]):
            raise ValueError("Incomplete inherited live native/Rapier excavation witness")
    if name == "soak":
        if (type(result.get("semantic_ticks")) is not int or result["semantic_ticks"] < 120000
                or type(result.get("lifetimes")) is not int or result["lifetimes"] < 20
                or type(result.get("reconstructions")) is not int or result["reconstructions"] < 60
                or not isinstance(result.get("rows"), list) or len(result["rows"]) < 21):
            raise ValueError("Incomplete long-soak ticks, lifetimes or reconstruction corpus")
        fleet = [row for row in result["rows"] if isinstance(row, dict)
                 and row.get("case") == "four_cranes_sixteen_payloads"]
        if len(fleet) != 1 or type(fleet[0].get("steps")) is not int or fleet[0]["steps"] < 2400:
            raise ValueError("Missing multi-machine solver stress in full soak")
    if name == "ballast_stability_soak":
        rows = result.get("rows", [])
        if not isinstance(rows, list) or len(rows) != 6 or not all(isinstance(row, dict) for row in rows):
            raise ValueError("Incomplete physical ballast and loaded-actuator corpus")
        cold = [row for row in rows if row.get("case") == "cold_loaded_stability"]
        prepared = [row for row in rows if row.get("case") == "ballast_stability"]
        if (len(cold) != 1 or cold[0].get("protocol") != "load_present_before_counterweight_motion"
                or cold[0].get("peak_tilt_bound_rad") != 0.15
                or cold[0].get("peak_tilt_acceptance") is not False
                or not isinstance(cold[0].get("peak_tilt"), (int, float))
                or cold[0]["peak_tilt"] <= 0.15
                or len(prepared) != 2 or any(row.get("protocol") != "counterweight_prepared_before_load"
                                           for row in prepared)):
            raise ValueError("Cold-load failure and prepared-load comparison must both remain explicit")
        loaded = [row for row in rows if row.get("case") == "loaded_long_soak"]
        if len(loaded) != 2 or {row.get("kind") for row in loaded} != {"telescope", "turret_elevation"}:
            raise ValueError("Missing loaded telescope or turret soak")
        for row in loaded:
            if (type(row.get("semantic_ticks")) is not int or row["semantic_ticks"] < 30000
                    or not isinstance(row.get("fixed_delta"), (int, float))
                    or abs(row["fixed_delta"] - 1.0 / 60.0) > 1e-8
                    or row.get("final", {}).get("solver_ms", {}).get("samples") != 3600):
                raise ValueError("Incomplete loaded-actuator soak or solver samples")
    if name == "graphical" and (result.get("headless") is not False
                                or not isinstance(result.get("rows"), list)
                                or len(result["rows"]) < 9):
        raise ValueError("Graphical fixture must attest nine specimens and an actual display")
    return result


def png_evidence(directory: Path) -> list[dict]:
    records = []
    for path in sorted(directory.rglob("*.png")):
        data = path.read_bytes()
        if (len(data) < 33 or data[:8] != b"\x89PNG\r\n\x1a\n"
                or data[12:16] != b"IHDR"):
            raise ValueError("Invalid graphical PNG: " + str(path))
        width, height = struct.unpack(">II", data[16:24])
        if not (64 <= width <= 8192 and 64 <= height <= 8192):
            raise ValueError("Implausible graphical capture dimensions")
        records.append({"path": path.relative_to(directory).as_posix(),
                        "sha256": sha(path), "size": len(data),
                        "width": width, "height": height})
    if not records:
        raise ValueError("Graphical fixture completed without PNG evidence")
    return records


def runtime_identity(args, platform: str) -> dict:
    directory = args.candidate.resolve(strict=True)
    if args.development_runtime:
        manifest = strict_json((directory / "actor-candidate.json").read_text(encoding="utf-8"))
        hint = strict_json(args.development_runtime.read_text(encoding="utf-8"))
        current = custody.source()
        if (manifest.get("schema") != 1
                or manifest.get("kind") != "workbench-actor-native-candidate"
                or manifest.get("platform") != platform
                or manifest.get("artifact") != custody.NATIVE[platform]
                or manifest.get("source_inputs") != current["source_inputs"]
                or hint.get("kind") != "machinery-local-development-runtime-reuse"
                or hint.get("not_final_source_campaign") is not True
                or hint.get("producer_source") != manifest.get("source_commit")
                or hint.get("binary_sha256") != manifest.get("sha256")
                or hint.get("compiled_inputs_equal") != len(current["source_inputs"])):
            raise ValueError("Borrowed development runtime input comparison failed")
        binary = directory / Path(custody.NATIVE[platform]).name
        if sha(binary) != manifest["sha256"] or binary.stat().st_size != manifest["size"]:
            raise ValueError("Borrowed runtime candidate bytes changed")
        identity = {"mode": "development-source-equivalent-runtime",
                    "eligible_for_exact_source_qualification": False,
                    "producer_manifest": manifest, "reuse_receipt": hint,
                    "reuse_receipt_sha256": sha(args.development_runtime),
                    "consumer_native_source": current}
    else:
        manifest = custody.candidate(directory, platform)
        identity = {"mode": "exact-source-native-candidate",
                    "eligible_for_exact_source_qualification": True,
                    "producer_manifest": manifest}
    if sha(ROOT / custody.NATIVE[platform]) != manifest["sha256"]:
        raise ValueError("Installed native bytes differ from authenticated candidate")
    return identity


def run_command(command: list[str], log: Path, timeout: int, env: dict | None = None) -> dict:
    started = time.perf_counter()
    process = None
    timed_out = False
    returncode = None
    with log.open("w", encoding="utf-8") as output:
        try:
            options = ({"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP}
                       if os.name == "nt" else {"start_new_session": True})
            process = subprocess.Popen(command, cwd=ROOT, stdout=output,
                                       stderr=subprocess.STDOUT, env=env, **options)
            try:
                returncode = process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                timed_out = True
                output.write("\nTIMEOUT: command exceeded bounded execution limit\n")
        finally:
            if process is not None and process.poll() is None:
                runner._kill_process_tree(process)
    return {"command": command, "log": log.name, "log_sha256": sha(log),
            "seconds": round(time.perf_counter() - started, 3), "returncode": returncode,
            "natural_completion": not timed_out and returncode is not None,
            "status": "passed" if returncode == 0 and not timed_out else "failed",
            "timeout_seconds": timeout, "timed_out": timed_out}


def native_run(args, report: dict) -> bool:
    if sys.platform != "linux":
        raise ValueError("Standalone native source/sanitizer lane requires Linux")
    # Confirm the actual Makefile expansion before compiling the explicit sources.
    actual = subprocess.check_output(
        ["make", "--no-print-directory", "-s", "--eval",
         'machinery-core-inputs:;@printf "%s\\n" "$(CORE_SOURCES)"',
         "machinery-core-inputs"], cwd=ROOT, text=True, timeout=60).split()
    if tuple(actual) != CORE_SOURCES:
        raise ValueError("Machinery native compile list differs from Makefile CORE_SOURCES")
    variant = args.native_variant
    binary = (args.output / ("excavation-" + variant)).resolve()
    flags = ["-std=c++20", "-g", "-Wall", "-Wextra", "-Wpedantic", "-Wconversion",
             "-Wshadow", "-pthread", "-I", "native/include"]
    flags += (["-O2"] if variant == "o2" else
              ["-O1", "-fno-omit-frame-pointer", "-fsanitize=address,undefined"])
    compiler_version = subprocess.check_output([args.compiler, "--version"], text=True, timeout=30)
    report["campaign_scope"] = "native-excavation-only"
    report["native_build"] = {"variant": variant, "compiler": args.compiler,
                              "compiler_version": compiler_version, "core_sources": list(actual)}
    command = [args.compiler, *flags, *actual, "native/tests/test_machinery_excavation.cpp",
               "-o", str(binary)]
    build = run_command(command, args.output / "build.log", args.build_timeout)
    report["native_build"]["process"] = build
    write(args.output / "qualification.json", report)
    if build["status"] != "passed":
        return True
    report["native_build"]["binary_sha256"] = sha(binary)
    env = dict(os.environ)
    if variant == "sanitize":
        env.update(ASAN_OPTIONS="detect_leaks=1:halt_on_error=1:abort_on_error=1",
                   UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1")
    row = run_command([str(binary)], args.output / "native.log", args.timeout, env)
    row["name"] = "native_" + variant
    try:
        row["completion"] = completion(row["name"], (args.output / row["log"]).read_text(
            encoding="utf-8", errors="replace"))
    except (ValueError, TypeError) as error:
        row.update(status="failed", completion_error=str(error))
    report["results"].append(row)
    return row["status"] != "passed"


def godot_run(args, report: dict, platform: str) -> bool:
    identity = runtime_identity(args, platform)
    engine = args.godot.resolve(strict=True)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    if version != custody.VERSION:
        raise ValueError("Engine differs from the repository's pinned Godot")
    rapier_path = ROOT / f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json"
    rapier = strict_json(rapier_path.read_text(encoding="utf-8"))
    bindings = {"godot": (engine, sha(engine)),
                "native": (ROOT / custody.NATIVE[platform], identity["producer_manifest"]["sha256"]),
                "rapier": (ROOT / custody.RAPIER[platform], rapier["sha256"])}
    for name, (path, digest) in bindings.items():
        if sha(path) != digest:
            raise ValueError("Installed " + name + " dependency differs from its identity")
    report.update(runtime_identity=identity, godot_version=version,
                  runtime_hashes={key: value[1] for key, value in bindings.items()},
                  rapier_provenance=rapier)
    suites = list(args.suite or DEFAULT_SUITES)
    if args.soak:
        suites.append("soak")
    if args.graphical:
        suites.append("graphical")
    if len(suites) != len(set(suites)):
        raise ValueError("Duplicate suite request")
    report["requested_suites"] = suites
    report["campaign_scope"] = ("full-machinery" if set(suites) == {*DEFAULT_SUITES, "soak", "graphical"}
                                else "core-machinery" if set(DEFAULT_SUITES).issubset(suites)
                                else "selected-components")
    cases = [runner.Case("import", ("--editor", "--quit"), 240, 3)]
    for name in suites:
        script = ROOT / "godot/tests/machinery_lab" / (name + ".gd")
        if not script.is_file():
            raise ValueError("Requested suite is missing: " + str(script))
        artifacts = (args.output / (name + "-artifacts")).resolve()
        artifacts.mkdir()
        flags = ("--script", "res://tests/machinery_lab/" + script.name)
        if name == "graphical":
            flags += ("--rendering-driver", "opengl3", "--resolution", "1280x800")
        report_flag = "--pixeltanks-output=" if name.startswith("inherited_") else "--machinery-output="
        flags += ("--", report_flag + str(artifacts / "result.json"),
                  "--machinery-output-dir=" + str(artifacts))
        cases.append(runner.Case(name, flags, max(args.timeout, 1800) if name == "soak"
                                 else args.timeout, 1, name == "graphical"))
    failed = False
    previous_observer = runner.execution_telemetry.observe_process
    if os.name == "nt":
        sys.path.insert(0, str(ROOT / "tools/pixeltanks"))
        import windows_observation
        runner.execution_telemetry.observe_process = windows_observation.observe_process
    try:
        for case in cases:
            profile = (args.output / (case.name + "-profile")).resolve()
            profile.mkdir()
            env = dict(os.environ, CYBERSAND_SOURCE_REVISION=report["source"]["source_commit"],
                       GODOT_SILENCE_ROOT_WARNING="1")
            env.update({key: str(profile) for key in
                        ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")})
            row, bad = runner.run_case(str(engine), case, args.output, "machinery-lab", env=env)
            try:
                output = (args.output / row["log"]).read_text(encoding="utf-8", errors="replace")
                if row.get("capture_error") or row.get("launch_error"):
                    raise ValueError("Incomplete engine process observation")
                row["completion"] = completion(case.name, output)
                artifacts = args.output / (case.name + "-artifacts")
                if case.name in EMITTED_REPORTS:
                    emitted = strict_json((artifacts / "result.json").read_text(encoding="utf-8"))
                    if emitted != row["completion"]:
                        raise ValueError("Emitted report differs from terminal receipt")
                    row["emitted_report_sha256"] = sha(artifacts / "result.json")
                if case.name == "graphical":
                    if "--headless" in row["command"] or not row["requires_display"]:
                        raise ValueError("Graphical process was launched headless")
                    row["captures"] = png_evidence(artifacts)
                    if len(row["captures"]) < 18:
                        raise ValueError("Missing paired captures for the nine graphical specimens")
                write(args.output / (case.name + "-completion.json"), row["completion"])
            except (ValueError, TypeError, KeyError, OSError) as error:
                row.update(status="failed", completion_error=str(error))
                bad = True
            failed |= bad
            report["results"].append(row)
            write(args.output / "qualification.json", report)
            print("MACHINERY_CASE_MEASUREMENT " + json.dumps(
                {key: row.get(key) for key in
                 ("name", "status", "seconds", "resources", "completion_error")}, allow_nan=False),
                  flush=True)
            # A failed import cannot establish the runtime needed by later suites.
            if case.name == "import" and bad:
                break
        for name, (path, digest) in bindings.items():
            if sha(path) != digest:
                raise ValueError(name + " runtime bytes changed during qualification")
    finally:
        runner.execution_telemetry.observe_process = previous_observer
    return failed


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--candidate", type=Path)
    parser.add_argument("--development-runtime", type=Path,
                        help="Explicit non-promotable runtime-reuse receipt; requires producer --candidate")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--suite", action="append", choices=(*DEFAULT_SUITES, "joint_machinery", "joint_machinery_advanced", "joint_machinery_population", "joint_machinery_native"))
    parser.add_argument("--graphical", action="store_true")
    parser.add_argument("--soak", action="store_true")
    parser.add_argument("--timeout", type=int, default=900)
    parser.add_argument("--native-variant", choices=("o2", "sanitize"))
    parser.add_argument("--compiler", default="g++-13")
    parser.add_argument("--build-timeout", type=int, default=1800)
    args = parser.parse_args()
    if not 1 <= args.timeout <= 7200 or not 1 <= args.build_timeout <= 7200:
        parser.error("Timeout must be in [1,7200] seconds")
    if args.native_variant:
        if any((args.godot, args.candidate, args.development_runtime, args.suite, args.graphical, args.soak)):
            parser.error("Standalone native qualification cannot mix Godot/runtime options")
    elif not args.godot or not args.candidate:
        parser.error("Godot qualification requires --godot and --candidate")
    args.output = args.output.resolve()
    if args.output.exists():
        parser.error("Evidence directory must be new; previous failures are retained")
    args.output.mkdir(parents=True)
    exact = not args.development_runtime
    report = {"schema": "cybersand-machinery-qualification-v1", "status": "running",
              "completed": False, "results": [], "owner_physically_qualified": False,
              "qualification_scope": "exact-checkout-cloud" if exact else "development-only",
              "host": runner.execution_telemetry.host_identity(),
              "platform": "windows" if sys.platform == "win32" else "linux",
              "workflow": {name: os.environ.get(name) for name in
                           ("GITHUB_SHA", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB")}}
    path = args.output / "qualification.json"
    started = time.perf_counter()
    write(path, report)
    try:
        before = source_snapshot(exact=exact)
        report["source"] = before
        write(path, report)
        failed = (native_run(args, report) if args.native_variant else
                  godot_run(args, report, report["platform"]))
        if source_snapshot(exact=exact) != before:
            raise ValueError("Qualification source changed while processes ran")
        report.update(status="failed" if failed else "passed", completed=True)
    except (Exception, KeyboardInterrupt) as error:
        report.update(status="failed", error=f"{type(error).__name__}: {error}")
    finally:
        report["wall_seconds"] = round(time.perf_counter() - started, 3)
        write(path, report)
    print("MACHINERY_QUALIFICATION " + json.dumps(
        {key: report[key] for key in
         ("status", "completed", "qualification_scope", "platform", "wall_seconds")}),
          flush=True)
    return 0 if report["status"] == "passed" and report["completed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
