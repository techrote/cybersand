#!/usr/bin/env python3
"""Source-bound qualification of ordinary Workbench, never a private fluid lab."""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tarfile
import time
import traceback

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
from qualify import prepare_engine
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import native_runtime

PLATFORM = "windows" if os.name == "nt" else "linux"
MARKER = "WORKBENCH_SALVA_UI "
CASES = [
    ("salva-session", "test_workbench_salva_session.gd", "WORKBENCH_SALVA_SESSION ", []),
    ("salva-ui", "test_workbench_salva_ui.gd", MARKER, []),
    ("salva-open-basin", "test_workbench_salva_ui.gd", MARKER, ["--salva-open-basin"]),
    ("salva-physics", "test_workbench_salva_physics.gd", "WORKBENCH_SALVA_PHYSICS ", []),
    ("salva-force-segments", "test_workbench_salva_force_segments.gd", "WORKBENCH_SALVA_FORCE_SEGMENTS ", []),
    ("salva-peers", "test_workbench_salva_peers.gd", "WORKBENCH_SALVA_PEERS ", []),
    ("hybrid-water", "test_workbench_hybrid_water.gd", "WORKBENCH_HYBRID_WATER ", []),
    ("hybrid-ui", "test_workbench_hybrid_ui.gd", "WORKBENCH_HYBRID_UI ", []),
    ("ordinary-owned", "test_rapier_production_workbench.gd", "RAPIER_PRODUCTION_WORKBENCH_TEST ", ["--rapier-production-owned"]),
    ("ordinary-input", "test_workbench_input.gd", "WORKBENCH_INPUT ", []),
    ("ordinary-file-transaction", "test_workbench_file_transaction.gd", "FILE_TRANSACTION_RESULT ", []),
]

def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def head():
    return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()

def source():
    # Include resources, addon scripts/descriptors and the imported custody
    # helpers. The source-built native candidate has its own complete manifest;
    # comparing that binary to the retained Git LFS pointer would be incorrect.
    roots = ["godot", "examples/worldgen", "tools/salva_workbench", "tools/rapier_synthesis",
             "tools/rapier_production", "tools/ci", "tools/package_explore001_candidate.py",
             "tools/package_wave_flow_candidate.py", "tools/pubpres_final/prepare_windows_dependencies.ps1",
             "third_party/godot-runtime.lock.json", "third_party/native-toolchain.lock.json",
             "third_party/rapier-bvh-build.lock.json"]
    candidate_binary = "godot/addons/cybersand_native/bin/" + native_runtime.NAMES[PLATFORM]
    payload = subprocess.check_output(["git", "-c", "core.autocrlf=false", "-c", "core.eol=lf", "archive", "HEAD", "--", *roots],
                                      cwd=ROOT, env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="1"))
    result = {}
    with tarfile.open(fileobj=io.BytesIO(payload)) as archive:
        for member in archive:
            if (not member.isfile() or member.name.startswith("godot/.godot/")
                    or "/__pycache__/" in member.name or member.name.endswith((".uid", ".import", ".pyc"))
                    or member.name == candidate_binary): continue
            committed = archive.extractfile(member).read()
            content = (ROOT / member.name).read_bytes()
            pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n", committed)
            if pointer:
                digest = pointer[1].decode()
                if content != committed and (hashlib.sha256(content).hexdigest() != digest or len(content) != int(pointer[2])):
                    raise ValueError("Changed materialized LFS input: " + member.name)
                # Canonical LFS identity is independent of which other-platform
                # objects this checkout materializes. identity() separately
                # requires the selected native and mechanical executable bytes.
                result[member.name] = digest
                continue
            if content != committed:
                raise ValueError("Uncommitted qualification input: " + member.name)
            result[member.name] = hashlib.sha256(content).hexdigest()
    return result

def identity(engine, info, manifest):
    candidate = native_runtime.verify(ROOT, manifest, PLATFORM)
    expected_engine = info["console_sha256" if PLATFORM == "windows" else "binary_sha256"]
    if sha(engine) != expected_engine:
        raise ValueError("Launched engine differs from authenticated archive")
    actual_engine = engine.with_name(engine.name.replace("_console.exe", ".exe")) if PLATFORM == "windows" else engine
    actual_engine_hash = info["runtime_sha256" if PLATFORM == "windows" else "binary_sha256"]
    if sha(actual_engine) != actual_engine_hash:
        raise ValueError("Actual engine runtime differs from authenticated archive")
    backend_manifest = ROOT / "godot/addons/godot-rapier2d" / ("runtime-provenance." + PLATFORM + ".json")
    backend = json.loads(backend_manifest.read_text())
    path = ROOT / backend["artifact"]
    if sha(path) != backend["sha256"] or path.stat().st_size != backend["size"] or backend["godot_sha256"] != expected_engine:
        raise ValueError("Selected mechanical runtime or engine identity mismatch")
    if sha(ROOT / "godot/addons/cybersand_native/workbench-candidate.json") != sha(manifest):
        raise ValueError("Application candidate provenance differs from verified build")
    native_path = ROOT / "godot" / candidate["runtime_path"]
    if sha(native_path) != candidate["runtime_sha256"]:
        raise ValueError("Loaded native candidate differs from source-verified build")
    return {"engine": {"launcher_sha256":expected_engine,"runtime_sha256":actual_engine_hash},
            "rapier": {"path": backend["artifact"], "sha256": backend["sha256"], "bytes": backend["size"],
                       "build_source": backend["source_commit"], "manifest_sha256": sha(backend_manifest)},
            "native": {"path": str(native_path.relative_to(ROOT)), "sha256": candidate["runtime_sha256"],
                       "bytes": candidate["runtime_size"], "manifest_sha256": candidate["manifest_sha256"],
                       "build_source": candidate["manifest"]["source_commit"], "source_inputs_match": True,
                       "accepted_runtime_publication": False}}

def run(command, log, timeout=600, env=None):
    started = time.monotonic()
    child = subprocess.Popen([str(x) for x in command], cwd=ROOT, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, env=env,
                             start_new_session=(os.name != "nt"))
    timed_out = False
    try:
        data = child.communicate(timeout=timeout)[0]
    except subprocess.TimeoutExpired:
        timed_out = True
        if os.name == "nt":
            subprocess.run(["taskkill", "/PID", str(child.pid), "/T", "/F"], capture_output=True, check=False)
        else:
            os.killpg(child.pid, signal.SIGKILL)
        data = child.communicate()[0]
    log.write_bytes(data)
    return {"exit": child.returncode, "timed_out": timed_out, "seconds": time.monotonic()-started,
            "natural_completion": not timed_out, "log_sha256": sha(log)}, data.decode("utf-8", errors="replace")

def terminal(text, marker):
    records = [json.loads(line[len(marker):]) for line in text.splitlines() if line.startswith(marker)]
    if len(records) != 1: raise ValueError("Exactly one terminal receipt required: " + marker)
    record = records[0]
    if record.get("failures") not in (0, []) or record.get("ok", True) is not True:
        raise ValueError("Failed terminal predicates: " + marker)
    if marker in {MARKER, "WORKBENCH_HYBRID_UI "} and record.get("captures") != 3:
        raise ValueError("Incomplete actual Workbench action sequence")
    return record

def validate_captures(record, folder, graphical):
    captures = record.get("captures")
    if not isinstance(captures, list) or len(captures) != 3:
        raise ValueError("Exactly three retained application captures required")
    if graphical:
        for capture in captures:
            image = (folder / capture["screenshot"]).resolve()
            if not image.is_relative_to(folder.resolve()) or not image.is_file() or image.stat().st_size < 1000:
                raise ValueError("Missing submitted Workbench screenshot")

def validate_ui(record, source_commit, project, engine, native_hash, graphical):
    if (record.get("failures") != 0 or record.get("graphical") is not graphical
            or record.get("source_commit") != source_commit
            or record.get("native_sha256") != native_hash or record.get("native_sha256_after") != native_hash
            or Path(record.get("project_path", "")).resolve() != project.resolve()
            or Path(record.get("executable_path", "")).resolve() != engine.resolve()):
        raise ValueError("Actual Workbench source, project, engine or native start/end identity mismatch")

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--engine-archive", type=Path, required=True)
    parser.add_argument("--native-manifest", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--graphical", action="store_true")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"status":"FAIL", "head":head(), "platform":PLATFORM, "graphical":args.graphical,
              "scope":"ordinary integrated CyberSand Workbench", "owner_physical_acceptance":False, "cases":[]}
    report["execution_profile"] = {"rayon_num_threads":os.environ.get("RAYON_NUM_THREADS", "auto")}
    try:
        report["source"] = source()
        verified = native_runtime.verify(ROOT, args.native_manifest.resolve(), PLATFORM)
        destination = ROOT / "godot" / verified["runtime_path"]
        shutil.copyfile(verified["library"], destination)
        shutil.copyfile(args.native_manifest, ROOT / "godot/addons/cybersand_native/workbench-candidate.json")
        engine, info = prepare_engine(args.engine_archive.resolve())
        report["engine"] = info
        report["runtime"] = identity(engine, info, args.native_manifest.resolve())
        base = [engine, "--audio-driver", "Dummy", "--path", ROOT / "godot"]
        process, text = run(base + ["--headless", "--editor", "--import"], out / "import.log", 300)
        report["import"] = process
        if process["exit"] or re.search(r"SCRIPT ERROR:|Parse Error", text):
            raise ValueError("Cold import failed; retained original log")
        # Editor import can return success without compiling Main's actual
        # dependency graph. Exercise the pinned engine's script checker before
        # launching any scene, retaining the complete original compiler output.
        report["script_checks"] = []
        for script in ("scripts/main.gd", "tests/test_workbench_salva_ui.gd"):
            path = out / ("check-" + Path(script).stem + ".log")
            process, text = run(base + ["--headless", "--script", "res://" + script, "--check-only"], path, 300)
            row = {"script": script, "process": process, "status": "FAIL"}
            report["script_checks"].append(row)
            error = re.search(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:).*", text, re.M)
            if process["exit"] or process["timed_out"] or error:
                row["first_error"] = error.group(0).strip() if error else "Compiler did not complete successfully"
                raise ValueError("Script compile check failed: " + script + ": " + row["first_error"])
            row["status"] = "PASS"
        cases = [case for case in CASES if case[0] in {"salva-ui", "hybrid-ui", "salva-physics"}] if args.graphical else CASES
        for label, script, marker, user_args in cases:
            folder = out / label
            folder.mkdir()
            env = dict(os.environ, CYBERSAND_TEST_ARTIFACT_DIR=str(folder), GITHUB_SHA=head())
            flags = ["--rendering-method", "gl_compatibility", "--resolution", "1920x1080"] if args.graphical else ["--headless"]
            command = base + flags + ["--script", "res://tests/" + script, "--", *user_args]
            process, text = run(command, out / (label + ".log"), env=env)
            row = {"name":label, "process":process, "status":"FAIL"}
            report["cases"].append(row)
            error = re.search(r"^\s*(?:ERROR:|SCRIPT ERROR:|FATAL:).*", text, re.M)
            if process["exit"] or process["timed_out"] or error:
                row["first_error"] = error.group(0).strip() if error else "Process timeout or nonzero exit"
                print(label + ": " + row["first_error"], file=sys.stderr, flush=True)
                raise ValueError("Application case failed: " + label + ": " + row["first_error"])
            row["terminal"] = terminal(text, marker)
            if label in {"salva-ui", "salva-open-basin", "hybrid-ui"}:
                ui_file = folder / ("workbench-hybrid-ui.json" if label == "hybrid-ui" else "workbench-salva-ui.json")
                ui = json.loads(ui_file.read_text())
                actual_engine = engine.with_name(engine.name.replace("_console.exe", ".exe")) if PLATFORM == "windows" else engine
                validate_ui(ui, report["head"], ROOT / "godot", actual_engine, report["runtime"]["native"]["sha256"], args.graphical)
                validate_captures(ui, folder, args.graphical)
                row["ui_receipt_sha256"] = sha(ui_file)
            elif label == "salva-physics":
                physical_file = folder / "workbench-salva-physics.json"
                physical = json.loads(physical_file.read_text())
                if physical.get("ok") is not True or physical.get("failures") != 0 or (physical.get("display") != "headless") != args.graphical:
                    raise ValueError("Actual Workbench physical witness failed or used the wrong display")
                validate_captures(physical, folder, args.graphical)
                row["physical_receipt_sha256"] = sha(physical_file)
            row["status"] = "PASS"
        if source() != report["source"] or identity(engine, info, args.native_manifest.resolve()) != report["runtime"]:
            raise ValueError("Qualified source/runtime changed during execution")
        report["status"] = "PASS"
    except Exception as error:
        report["error"] = str(error)
        report["traceback"] = traceback.format_exc()
    (out / "receipt.json").write_text(json.dumps(report, indent=2, sort_keys=True)+"\n", encoding="utf-8")
    print(json.dumps({key:report[key] for key in ("status","head","platform","graphical")}))
    if report["status"] != "PASS":
        print(report.get("error"), file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
