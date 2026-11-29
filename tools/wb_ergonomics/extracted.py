#!/usr/bin/env python3
"""Fresh Windows extraction, shipped CMD execution and independent UX replay.

The source-job receipts included in the archive are retained provenance only.
Success requires new owner-command and graphical-suite processes on this copy.
"""
from __future__ import annotations

import argparse
import json
import ntpath
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

import common as c
import evaluator
import qualification

sys.path.insert(0, str(c.ROOT / "tools/ci"))
import strata3_cold_launcher as cold
import strata_process_metrics as metrics

SCHEMA = "wb-ergonomics-independent-extraction-v1"
PROCESS_SCHEMA = "wb-ergonomics-shipped-command-v1"
GUI = "Godot_v4.7-stable_win64.exe"
CONSOLE = "Godot_v4.7-stable_win64_console.exe"
OWNER_FLAGS = " --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3_angle"
COMMANDS = (("verify", "Verify Evaluator.cmd", None),
            ("ordinary", "Open Workbench.cmd", "ordinary"),
            ("water512", "Open Water 512.cmd", "water512"),
            ("workshop", "Open Actor Workshop.cmd", "workshop"),
            ("persistent", "Open Persistent Areas.cmd", "persistent"),
            ("diagnostics", "Open Diagnostics.cmd", "diagnostics"),
            ("blueprint", "Open Blueprint Inspection.cmd", "blueprint"))
ERRORS = re.compile(r"SCRIPT ERROR:|Parse Error:|Failed to load script|Traceback \(most recent call last\)")
TOOL_SELECTORS = ("CYBERSAND_LAB_", "CYBERSAND_MATERIALS_LAB_", "CYBERSAND_PORTABLE_")


def normalized(path):
    return str(path).replace("\\", "/").casefold()


def command_line(comspec, folder, filename, scene):
    c.need(filename in {row[1] for row in COMMANDS}, "Unknown shipped command")
    c.need(not re.search(r'["%\r\n&|<>]', str(comspec) + str(folder)), "Unsafe CMD execution path")
    arguments = " --hosted-smoke" if scene != "persistent" else ""
    if scene is not None:
        arguments += OWNER_FLAGS
    return '"' + str(comspec) + '" /d /s /c ""' + ntpath.join(str(folder), filename) + '"' + arguments + '"'


def complete_lines(text, prefix):
    lines = text.splitlines() if text.endswith("\n") else text.splitlines()[:-1]
    return [line[len(prefix):] for line in lines if line.startswith(prefix)]


def command_environment(folder, profile, identity):
    # Reuse the accepted compiler/Git/Python environment cleanup, then remove
    # even its bundled-tool discovery. The unchanged CMD must bootstrap its
    # own prerequisites; installed CI Git/Python must not hide an owner defect.
    environment = evaluator.lab.dependency_environment(folder)
    for name in list(environment):
        if name.startswith(TOOL_SELECTORS):
            environment.pop(name)
    system = environment.get("SystemRoot", r"C:\Windows")
    environment["PATH"] = ntpath.join(system, "System32") + ";" + system
    return c.environment(folder / "source", profile, source_identity=identity, base_environment=environment)


def fresh_runtime_state(folder, manifest):
    # The source deliberately commits three portable Godot bootstrap files.
    # They are source inputs, not evidence of an earlier editor/application run.
    source = folder / "source"
    cache = source / "godot/.godot"
    expected = evaluator.engine_package.BOOTSTRAP
    present = {path.relative_to(source).as_posix(): path for path in cache.rglob("*")}
    c.need(cache.is_dir() and not cache.is_symlink() and set(present) == expected,
           "Fresh extraction must contain only the three committed Godot bootstrap files")
    for name, path in present.items():
        c.need(path.is_file() and not path.is_symlink()
               and c.digest(path) == manifest["files_sha256"].get("source/" + name),
               "Fresh committed bootstrap differs from the authenticated source")
    c.need(not (folder / "userdata").exists(), "Fresh extraction contains prior user state")


def readiness(text, manifest, scene):
    lines = complete_lines(text, "WB_ERGONOMICS_READY ")
    c.need(len(lines) <= 1, "Duplicate Workbench startup marker")
    if not lines:
        return None
    value = json.loads(lines[0])
    c.need(value.get("schema") == "wb-ergonomics-owner-ready-v1" and value.get("ready") is True
           and value.get("scene") == scene and value.get("source_commit") == manifest["source_commit"],
           "Startup is not this source and owner scene")
    # Godot's structured API string is deliberately not its --version string.
    # The authenticated executable digest fixes the complete official commit.
    c.need(value.get("engine") == "4.7-stable (official)" and value.get("engine_sha256") == manifest["files_sha256"][GUI]
           and value.get("native_sha256") == manifest["files_sha256"]["source/" + c.NATIVE["windows"]],
           "Startup used a different engine/native payload")
    c.need(value.get("platform") == "Windows" and value.get("display") not in (None, "", "headless")
           and value.get("native_owner_healthy") is True and value.get("netgraph_available") is True,
           "No healthy graphical integrated Workbench startup")
    extent = value.get("extent")
    c.need(isinstance(extent, list) and len(extent) == 2 and all(type(v) is int and v > 0 for v in extent),
           "Invalid admitted World extent")
    c.need(type(value.get("actors")) is int and value["actors"] >= 0
           and type(value.get("world_generation")) is int and value["world_generation"] >= 0,
           "Missing admitted native World identity")
    if scene == "water512":
        c.need(extent == [512, 512], "Water launcher did not admit the 512-square workload")
    if scene == "workshop":
        c.need(value["actors"] > 0, "Actor workshop has no admitted actors")
    if scene == "diagnostics":
        c.need(value.get("workspace_preset") == "Diagnostics" and value.get("netgraph_mode") == "laboratory"
               and value.get("blueprint_enabled") is False, "Diagnostic launcher did not activate its declared presentation")
    if scene == "blueprint":
        c.need(value.get("workspace_preset") == "Architecture" and value.get("netgraph_mode") == "off"
               and value.get("blueprint_enabled") is True, "Blueprint launcher did not activate its declared presentation")
    return value


def execute_command(folder, location, filename, scene, manifest, environment):
    """Run unchanged CMD bytes; retain query-only child handles and clean exit."""
    c.need(os.name == "nt", "Shipped command execution requires actual Windows")
    location.mkdir(parents=True, exist_ok=False)
    comspec = os.environ.get("ComSpec", r"C:\Windows\System32\cmd.exe")
    c.need(Path(comspec).is_file(), "Windows CMD is unavailable")
    command = command_line(comspec, folder, filename, scene)
    began, started = time.monotonic(), time.time()
    process = reader = tree = None
    failed = None
    timed_out = False
    close_record = ready_observed = None
    cleanup_errors = []
    timeout = 600
    try:
        reader = cold.lifetime_reader(metrics)
        with (location / "process.log").open("wb") as log:
            process = subprocess.Popen(command, executable=comspec, cwd=folder, env=environment,
                                       stdout=log, stderr=subprocess.STDOUT, shell=False)
            tree = metrics.ProcessTree(process.pid, began)
            tree.reader = reader
            while True:
                tree.sample()
                if process.poll() is not None:
                    break
                if time.monotonic() - began >= timeout:
                    timed_out = True
                    cold.kill_owned_tree(process, reader)
                    break
                if scene == "persistent" and close_record is None:
                    text = (location / "process.log").read_text(encoding="utf-8", errors="replace")
                    ready = cold.persistent_readiness(text)
                    if ready is not None:
                        if ready_observed is None:
                            ready_observed = time.time()
                        # The accepted helper validates the held bundled GUI
                        # process and the exact visible HWND owner again before
                        # posting WM_CLOSE. No elapsed-frame close or success kill.
                        close_record = cold.close_persistent_window(folder, reader, ready, ready_observed)
                time.sleep(min(metrics.SAMPLE_SECONDS, max(0.001, timeout - (time.monotonic() - began))))
            process.wait(timeout=20)
            tree.sample()
    except BaseException as error:
        failed = type(error).__name__ + ": " + str(error)
        if process is not None:
            try:
                cold.kill_owned_tree(process, reader)
            except BaseException as cleanup:
                cleanup_errors.append(str(cleanup))
    finally:
        resources, lifetimes = {}, []
        try:
            if tree is not None:
                resources = tree.receipt()
            if reader is not None:
                lifetimes = reader.final_rows()
        except BaseException as error:
            cleanup_errors.append(str(error))
        finally:
            if reader is not None:
                reader.close()
        c.write_json(location / "resources.json", resources)
        c.write_json(location / "lifetimes.json", {"schema": "wb-ergonomics-command-lifetimes-v1", "rows": lifetimes})
        result = {"schema": PROCESS_SCHEMA, "filename": filename, "scene": scene, "command": command,
                  "executable": comspec, "cwd": str(folder), "pid": process.pid if process else None,
                  "exit_code": process.returncode if process else None, "timed_out": timed_out,
                  "error": failed, "cleanup_errors": cleanup_errors, "timeout_seconds": timeout,
                  "started_unix_seconds": started, "seconds": time.monotonic() - began,
                  "log_sha256": c.digest(location / "process.log") if (location / "process.log").is_file() else None,
                  "resources_sha256": c.digest(location / "resources.json"),
                  "lifetimes_sha256": c.digest(location / "lifetimes.json"), "persistent_close": close_record,
                  "bootstrap_system_root": environment.get("SystemRoot", r"C:\Windows"),
                  "bootstrap_path": environment["PATH"],
                  "bootstrap_tool_selectors": {key: value for key, value in environment.items()
                                               if key.startswith(TOOL_SELECTORS)},
                  "memory_scope": "Sampled process tree; CMD/Python/engine are separately identified. No CMD-root RSS is reported as engine memory."}
        c.write_json(location / "process.json", result)
    c.need(failed is None and not cleanup_errors and not timed_out and result["exit_code"] == 0,
           "Shipped command failed: " + filename)
    return result


def verify_process(folder, location, filename, scene, manifest):
    result = json.loads((location / "process.json").read_bytes())
    c.need(result.get("schema") == PROCESS_SCHEMA and result.get("filename") == filename
           and result.get("scene") == scene and normalized(result.get("cwd")) == normalized(folder),
           "Process identity differs from the shipped route")
    c.need(result["command"] == command_line(result["executable"], folder, filename, scene)
           and ntpath.basename(result["executable"]).lower() == "cmd.exe"
           and result.get("exit_code") == 0 and result.get("timed_out") is False
           and result.get("error") is None and result.get("cleanup_errors") == []
           and result.get("timeout_seconds") == 600 and 0 < result.get("seconds", 0) < 630,
           "Failed or substituted shipped CMD process")
    system = result["bootstrap_system_root"]
    c.need(normalized(result["bootstrap_path"]) == normalized(ntpath.join(system, "System32") + ";" + system)
           and result["bootstrap_tool_selectors"] == {}, "Ambient developer tools could mask a nonportable owner command")
    for name, key in (("process.log", "log_sha256"), ("resources.json", "resources_sha256"),
                      ("lifetimes.json", "lifetimes_sha256")):
        c.need(c.digest(location / name) == result[key], "Changed original command evidence: " + name)
    rows = json.loads((location / "lifetimes.json").read_bytes())["rows"]
    c.need(1 <= len(rows) <= metrics.MAX_PROCESSES, "Missing bounded process population")
    root = [row for row in rows if row["pid"] == result["pid"]]
    c.need(len(root) == 1 and normalized(root[0]["image_path"]) == normalized(result["executable"]),
           "CMD process handle identity was not observed")
    c.need(root[0]["exit_code"] == result["exit_code"], "Observed CMD exit differs from subprocess exit")
    for row in rows:
        c.need(row.get("exited") is True and row.get("start_id") == row.get("creation_filetime_100ns")
               and row.get("exit_filetime_100ns", 0) > row["start_id"], "An observed process remains live or lost identity")
    python = [row for row in rows if normalized(row["image_path"]) == normalized(folder / "dependencies/python/python.exe")]
    c.need(python and all(row["exit_code"] == 0 for row in python), "Bundled launcher Python was not observed cleanly")
    text = (location / "process.log").read_text(encoding="utf-8", errors="replace")
    c.need(not ERRORS.search(text), "Script/observer error in original shipped command log")
    if scene is None:
        c.need(complete_lines(text, "WB_ERGONOMICS_VERIFIED ") == [manifest["source_commit"]],
               "Shipped Verify command did not authenticate this exact source")
        return {"verified_source": manifest["source_commit"], "observed_processes": len(rows)}
    engines = [row for row in rows if normalized(row["image_path"]) == normalized(folder / GUI)]
    consoles = [row for row in rows if normalized(row["image_path"]) == normalized(folder / CONSOLE)]
    c.need(len(engines) >= 2 and len(consoles) >= 2
           and all(row["exit_code"] == 0 for row in engines + consoles),
           "Both bundled importer and application engine processes must be observed exiting cleanly")
    launch = json.loads((location / "diagnostics/launch.json").read_bytes())
    c.need(launch.get("schema") == "wb-ergonomics-owner-launch-v1" and launch.get("scene") == scene
           and all(launch.get(key) == manifest[key] for key in ("source_commit", "source_tree"))
           and launch.get("manifest_sha256") == c.digest(folder / evaluator.MANIFEST)
           and launch.get("status") == "clean-exit" and launch.get("render_thread") == "safe"
           and launch.get("physical_owner_evaluated") is False and launch.get("per_frame_recording") is False,
           "Owner launcher receipt differs from the source-matched clean route")
    for key, logfile in (("import", "import.log"), ("application", "workbench.log")):
        stage = launch[key]
        argv = stage["argv"]
        c.need(stage["exit_code"] == 0 and not stage["timed_out"] and not stage["truncated"]
               and stage["log_sha256"] == c.digest(location / "diagnostics" / logfile)
               and normalized(argv[0]) == normalized(folder / CONSOLE)
               and "--path" in argv and normalized(argv[argv.index("--path") + 1]) == normalized(folder / "source/godot")
               and any(row["pid"] == stage["pid"] for row in consoles), "Wrong or incomplete original engine stage")
    c.need("--headless" in launch["import"]["argv"] and "--headless" not in launch["application"]["argv"],
           "Importer/application graphical roles changed")
    app = launch["application"]["argv"]
    c.need("--rendering-driver" in app and app[app.index("--rendering-driver") + 1] == "opengl3_angle",
           "Extracted Windows route did not use registered graphical driver")
    if scene == "persistent":
        c.need("--persistent-areas" in app and "--quit-after" not in app and "--script" not in app,
               "Persistent launcher bypassed its normal product entry point")
        ready = cold.persistent_readiness(text)
        close = result.get("persistent_close")
        c.need(ready is not None and isinstance(close, dict) and close.get("message") == "WM_CLOSE"
               and close.get("posted") is True and close.get("visible") is True
               and close.get("readiness") == ready["value"] and close.get("readiness_line_sha256") == ready["line_sha256"]
               and close.get("window_owner_pid") == close.get("pid")
               and normalized(close.get("image_path")) == normalized(folder / GUI)
               and close.get("posted_unix_seconds", 0) >= close.get("ready_observed_unix_seconds", 1)
               and any(row["pid"] == close.get("pid") and row["start_id"] == close.get("start_id") for row in engines),
               "Persistent close lacks real readiness and owned-window WM_CLOSE evidence")
        return {"readiness": ready, "close": close, "observed_processes": len(rows)}
    c.need("--script" in app and normalized(app[app.index("--script") + 1])
           == normalized(folder / "source/tools/wb_ergonomics/owner_start.gd"), "Owner startup script was substituted")
    ready = readiness(text, manifest, scene)
    c.need(ready is not None and ready == json.loads((location / "diagnostics/owner-ready.json").read_bytes())
           and launch["owner_ready_sha256"] == c.digest(location / "diagnostics/owner-ready.json"),
           "Missing source/runtime-bound owner readiness receipt")
    return {"readiness": ready, "observed_processes": len(rows)}


def evidence_files(output):
    return {path.relative_to(output).as_posix(): c.digest(path) for path in sorted(output.rglob("*"))
            if path.is_file() and path != output / "extracted.json" and "profiles" not in path.relative_to(output).parts}


def replay(folder, output, archive, archive_sha256, manifest_sha256):
    record = json.loads((output / "extracted.json").read_bytes())
    c.need(record.get("schema") == SCHEMA and record.get("completed") is True and record.get("failures") == [],
           "Independent extracted execution did not complete")
    c.need(c.digest(archive) == archive_sha256 == record["archive_sha256"]
           and c.digest(folder / evaluator.MANIFEST) == manifest_sha256 == record["manifest_sha256"],
           "Independent producer archive/manifest identity differs")
    manifest = evaluator.verify(folder, pristine=False, execute_tools=False)
    who = c.identity()
    c.need(all(manifest[key] == who[key] == record[key] for key in ("source_commit", "source_tree")),
           "Observer, extracted source and execution identity differ")
    c.need(record["population"] == [row[0] for row in COMMANDS] and len(record["commands"]) == len(COMMANDS),
           "Missing or reduced shipped-command population")
    for row, (label, filename, scene) in zip(record["commands"], COMMANDS):
        c.need(row["name"] == label and row.get("passed") is True
               and row["observation"] == verify_process(folder, output / label, filename, scene, manifest),
               "Command receipt replay differs: " + label)
    report = qualification.verify(folder / "source", folder / GUI, output / "qualification")
    c.need(report["scope"] == "independent-extracted" and report["platform"] == "windows"
           and report["population"] == [row[0] for row in qualification.CASES], "Wrong fresh graphical population")
    for row in report["cases"]:
        argv = row["process"]["argv"]
        c.need(normalized(argv[0]) == normalized(folder / GUI) and "--path" in argv
               and normalized(argv[argv.index("--path") + 1]) == normalized(folder / "source/godot")
               and row["script_sha256"] == manifest["files_sha256"]["source/" + row["script"]],
               "A fresh graphical case did not execute the bundled engine and packaged script")
    process = record["qualification_process"]
    c.need(process["exit_code"] == 0 and not process["timed_out"]
           and process["log_sha256"] == c.digest(output / "qualification-process.log")
           and normalized(process["argv"][0]) == normalized(folder / "dependencies/python/python.exe")
           and normalized(process["argv"][1]) == normalized(folder / "source/tools/wb_ergonomics/qualification.py"),
           "Graphical qualification was not freshly executed by bundled Python/source")
    c.need(record["files_sha256"] == evidence_files(output), "Independent evidence payload differs")
    return record


def run(args):
    c.need(os.name == "nt", "Independent extracted qualification requires actual Windows")
    archive, folder, output = args.archive.resolve(), args.package.resolve(), args.output.resolve()
    c.need(not output.exists() and not folder.exists() and not output.is_relative_to(folder)
           and not folder.is_relative_to(output), "Use separate, fresh extraction and evidence destinations")
    c.need(re.fullmatch(r"[0-9a-f]{64}", args.sha256) and re.fullmatch(r"[0-9a-f]{64}", args.manifest_sha256),
           "Producer archive and manifest SHA-256 are required")
    output.mkdir(parents=True)
    record = {"schema": SCHEMA, "mission": c.MISSION, **c.identity(), "completed": False, "failures": [],
              "archive_sha256": args.sha256, "manifest_sha256": args.manifest_sha256,
              "extraction": str(folder), "population": [row[0] for row in COMMANDS], "commands": [],
              "scope": "Independent new Windows extraction, unchanged shipped commands, new full graphical suite and fresh isolated profiles with explicit writer/reader pairs",
              "physical_owner_evaluated": False, "merge_authorized": False,
              "portable_materials_compile": "Tool payload and version execution authenticated; new native compilation is outside this ergonomics population"}
    c.write_json(output / "extracted.json", record)
    try:
        manifest = evaluator.extract(archive, folder, args.sha256)
        c.need(c.digest(folder / evaluator.MANIFEST) == args.manifest_sha256, "Producer manifest SHA-256 differs")
        c.need(all(manifest[key] == record[key] for key in ("source_commit", "source_tree")),
               "Archive does not contain this exact CI/observer source")
        if os.environ.get("GITHUB_SHA"):
            c.need(manifest["source_commit"] == os.environ["GITHUB_SHA"], "Package source differs from requested CI SHA")
        c.need(evaluator.verify(folder, pristine=True, execute_tools=False) == manifest, "Pristine payload differs")
        fresh_runtime_state(folder, manifest)
        shutil.copyfile(folder / evaluator.MANIFEST, output / evaluator.MANIFEST)
        environment = command_environment(folder, output / "profiles/commands", record)
        for label, filename, scene in COMMANDS:
            print("WB_EXTRACTED_START " + label, flush=True)
            before = set((folder / "diagnostics").glob("*/launch.json")) if (folder / "diagnostics").exists() else set()
            location = output / label
            execute_command(folder, location, filename, scene, manifest, environment)
            if scene is not None:
                after = set((folder / "diagnostics").glob("*/launch.json"))
                created = after - before
                c.need(len(created) == 1, "Each shipped owner command must write one fresh launch receipt")
                diagnostic = created.pop().parent
                shutil.copytree(diagnostic, location / "diagnostics")
            observation = verify_process(folder, location, filename, scene, manifest)
            record["commands"].append({"name": label, "passed": True, "observation": observation})
            c.write_json(output / "extracted.json", record)
            print("WB_EXTRACTED_END " + label + " PASS", flush=True)
        source, engine = folder / "source", folder / GUI
        portable = evaluator.lab.dependency_environment(folder)
        environment = c.environment(source, output / "profiles/qualification-driver", source_identity=record,
                                    base_environment=portable)
        argv = [str(folder / "dependencies/python/python.exe"), str(source / "tools/wb_ergonomics/qualification.py"),
                "run", "--source", str(source), "--engine", str(engine), "--output", str(output / "qualification"),
                "--scope", "independent-extracted"]
        record["qualification_process"] = c.execute(argv, output / "qualification-process.log", environment,
                                                     timeout=11400, cwd=source)
        c.need(record["qualification_process"]["exit_code"] == 0 and not record["qualification_process"]["timed_out"],
               "Independent full graphical suite failed")
        evaluator.verify(folder, pristine=False, execute_tools=False)
        record["completed"] = True
    except BaseException as error:
        record["failures"].append(type(error).__name__ + ": " + str(error))
    finally:
        record["files_sha256"] = evidence_files(output)
        c.write_json(output / "extracted.json", record)
    if not record["completed"]:
        print("WB_EXTRACTED_FAILED " + "; ".join(record["failures"]), flush=True)
        return 1
    try:
        replay(folder, output, archive, args.sha256, args.manifest_sha256)
    except BaseException as error:
        record["completed"] = False
        record["failures"].append("Independent reader: " + type(error).__name__ + ": " + str(error))
        c.write_json(output / "extracted.json", record)
        print("WB_EXTRACTED_FAILED " + record["failures"][-1], flush=True)
        return 1
    print("WB_EXTRACTED_VERIFIED " + str(len(COMMANDS)) + " shipped commands and " + str(len(qualification.CASES)) + " new graphical processes", flush=True)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", nargs="?", choices=("run", "verify"), default="run")
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--manifest-sha256", required=True)
    parser.add_argument("--package", "--destination", dest="package", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.action == "run":
        return run(args)
    replay(args.package.resolve(), args.output.resolve(), args.archive.resolve(), args.sha256, args.manifest_sha256)
    print("WB_EXTRACTED_VERIFIED original independently extracted Windows evidence", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
