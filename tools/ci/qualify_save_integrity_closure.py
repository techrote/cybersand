#!/usr/bin/env python3
"""Focused, non-publishing save-integrity qualification using accepted native bytes."""
from __future__ import annotations

import argparse
from dataclasses import replace
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import zipfile

import check_repository
import run_godot_regressions as regression
import run_windows_godot_regressions as windows
from run_workbench_save_qualification import Runner, require, sha

ROOT = Path(__file__).resolve().parents[2]
BASE = "7b991938a2b66e3d82e062873eac654eada02282"


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=120)


def write(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def profile_env(profile):
    profile.mkdir(parents=True, exist_ok=True)
    return dict(os.environ, **{k: str(profile) for k in
        ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")})


def runtime(root, *, installed=False):
    host = "windows" if sys.platform == "win32" else "linux"
    manifest_path = root / "godot/addons/cybersand_native" / (
        "runtime-provenance.json" if host == "windows" else "runtime-provenance.linux.json")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if installed:
        sys.path.insert(0, str(root / "tools"))
        from wb_production import package_identity
        records = package_identity.runtime(root, host)
        rapier_record = records["godot/addons/godot-rapier2d/runtime-provenance.windows.json"]
        return {"native_sha256": manifest["sha256"], "native_source_commit": manifest["source_commit"],
                "native_source_inputs": manifest["source_inputs"], "rapier_sha256": rapier_record["sha256"]}
    require(set(manifest["source_inputs"]) == windows.native_input_paths(root),
            "Retained native provenance does not cover the exact native source perimeter")
    require(not check_repository.verify_runtime(root, manifest),
            "Retained native runtime does not match these source inputs")
    rapier = json.loads((root / "godot/third_party/rapier2d.lock.json").read_text(encoding="utf-8"))
    require(not check_repository.verify_rapier_overrides(root, rapier), "Rapier provenance mismatch")
    native = root / manifest["artifact"]
    require(sha(native) == manifest["sha256"] and native.stat().st_size == manifest["size"],
            "Native object is not materialized or differs from manifest")
    rapier_name = windows.RAPIER if host == "windows" else (
        "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    rapier_path = root / rapier_name
    pointer = git(root, "show", "HEAD:" + rapier_name).decode().splitlines()
    require(pointer[0] == "version https://git-lfs.github.com/spec/v1" and
            pointer[1] == "oid sha256:" + sha(rapier_path) and
            pointer[2] == "size " + str(rapier_path.stat().st_size), "Rapier object differs from committed LFS bytes")
    return {"native_sha256": sha(native), "native_source_commit": manifest["source_commit"],
            "native_source_inputs": manifest["source_inputs"], "rapier_sha256": sha(rapier_path)}


def engine_for(archive):
    if sys.platform == "win32":
        return windows.prepare_godot(archive)
    lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text(encoding="utf-8"))
    require(archive.stat().st_size == lock["editor"]["size"] and sha(archive) == lock["editor"]["sha256"],
            "Official Linux archive differs from lock")
    dest = Path(tempfile.mkdtemp(prefix="save-godot-", dir=archive.parent))
    with zipfile.ZipFile(archive) as z:
        require(z.testzip() is None, "Godot ZIP CRC failure")
        z.extractall(dest)
    engine = dest / "Godot_v4.7-stable_linux.x86_64"
    engine.chmod(0o755)
    version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
    require(version == lock["godot_version"], "Wrong engine version")
    return engine, {"version": version, "archive_sha256": sha(archive), "runtime_sha256": sha(engine)}


def run_import(engine, project, evidence, env):
    process = subprocess.run([str(engine), "--headless", "--path", str(project), "--editor", "--quit"],
                             env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf-8", errors="replace", timeout=600)
    log = evidence / "import.log"
    log.write_text(process.stdout, encoding="utf-8")
    require(process.returncode == 0 and not any(s in process.stdout for s in
            ("SCRIPT ERROR:", "Parse Error:", "Failed to load script")),
            "Project import failed: " + str(log))
    return {"exit_code": process.returncode, "sha256": sha(log)}


def reproduce(engine, baseline, evidence, native_identity):
    require(sys.platform == "linux", "Baseline buffered-fault witness requires Linux")
    import resource
    import signal
    require(git(baseline, "rev-parse", "HEAD").decode().strip() == BASE,
            "Baseline checkout differs from accepted main")
    git(baseline, "diff", "--exit-code", "HEAD", "--", ".", ":!godot/.godot")
    evidence.mkdir(parents=True)
    actual = runtime(baseline)
    require(actual == native_identity, "Baseline and candidate native identities differ")
    fixture = ROOT / "godot/tests/workbench_save_fault_child.gd"
    dest = baseline / "godot/tests/workbench_save_fault_child.gd"
    require(not dest.exists(), "Baseline fixture would overwrite an existing file")
    shutil.copyfile(fixture, dest)
    require(sha(dest) == sha(fixture), "Baseline witness fixture differs")
    imported = run_import(engine, baseline / "godot", evidence, profile_env(evidence / "import-profile"))
    runner = Runner(SimpleNamespace(godot=engine, project=baseline / "godot",
                                    evidence=evidence / "witness"))
    before = runner.run("ordinary", "prepare")
    require(not before["error"] and before["readable"] and before["material"] == 2,
            "Baseline normal save did not create expected valid content")
    target = Path(before["path"])
    require(target.resolve().is_relative_to(runner.userdata.resolve()), "Not an isolated fixture")
    shutil.copyfile(target, evidence / "before.json")

    def limit():
        resource.setrlimit(resource.RLIMIT_FSIZE, (128, 128))
        resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
        signal.signal(signal.SIGXFSZ, signal.SIG_IGN)

    after = runner.run("ordinary", "attempt", label="limited-write", preexec=limit)
    shutil.copyfile(target, evidence / "after-invalid.json")
    reread = runner.run("ordinary", "verify")
    report = {"source_commit": BASE, "source_tree": git(baseline, "rev-parse", "HEAD^{tree}").decode().strip(),
              "production_writer_sha256": sha(baseline / "godot/scripts/workbench_setup.gd"),
              "fixture_sha256": sha(dest), "import": imported, "runtime": actual,
              "fault": "RLIMIT_FSIZE=128; SIGXFSZ ignored; disposable profile",
              "before": before, "after": after, "fresh_process_reopen": reread,
              "status": "not-reproduced"}
    reproduced = (not after["error"] and before["after_sha256"] != after["after_sha256"]
                  and after["file_bytes"] == 128 and not after["readable"]
                  and not reread["readable"] and reread["after_sha256"] == after["after_sha256"])
    report["status"] = "reproduced" if reproduced else "not-reproduced"
    write(evidence / "baseline-reproduction.json", report)
    print("BASELINE_REPRODUCTION " + json.dumps({"status": report["status"], "source": BASE,
          "old_sha256": before["after_sha256"], "old_bytes": before["file_bytes"],
          "after_sha256": after["after_sha256"], "after_bytes": after["file_bytes"],
          "error": after["error"], "fresh_reopen": reread["readable"]}), flush=True)
    require(reproduced, "Original false-success corruption was not reproduced")
    return report


def main():
    parser = argparse.ArgumentParser()
    engine_inputs = parser.add_mutually_exclusive_group(required=True)
    engine_inputs.add_argument("--archive", type=Path)
    engine_inputs.add_argument("--engine", type=Path, help="Only for the explicit installed evaluator")
    parser.add_argument("--package-root", type=Path, help="Execute the shipped Windows qualification without Git")
    parser.add_argument("--source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--baseline", type=Path)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {"source_commit": args.source, "host": sys.platform, "status": "failed",
              "scope": "independent-extracted" if args.package_root else "source",
              "completed": False, "cases": [], "errors": []}
    try:
        installed = args.package_root is not None
        if installed:
            require(args.package_root.resolve() == ROOT and args.engine is not None and args.baseline is None,
                    "Installed qualification requires its shipped runner/engine and no source baseline")
            sys.path.insert(0, str(ROOT / "tools"))
            from wb_production import package_identity
            identity = package_identity.engine_identity(ROOT, args.engine)
            require(identity["source_commit"] == args.source, "Installed application source differs")
            report["source_tree"] = identity["source_tree"]
            engine = args.engine.resolve()
            version = subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()
            require(version == windows.GODOT_VERSION, "Wrong shipped engine version")
            report["engine"] = {"version": version, "runtime_sha256": sha(engine), "custody": "immutable-package"}
        else:
            require(args.archive is not None, "Source qualification requires the authenticated engine archive")
            require(git(ROOT, "rev-parse", "HEAD").decode().strip() == args.source,
                    "Candidate checkout differs from requested revision")
            git(ROOT, "diff", "--exit-code", "HEAD", "--", ".", ":!godot/.godot")
            report["source_tree"] = git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
            engine, report["engine"] = engine_for(args.archive.resolve())
        report["runtime"] = runtime(ROOT, installed=installed)
        profile = Path(tempfile.mkdtemp(prefix="save-qualification-", dir=out))
        env = profile_env(profile / "import") | {"CYBERSAND_SOURCE_REVISION": args.source}
        report["import"] = run_import(engine, ROOT / "godot", out, env)
        if args.baseline is not None:
            report["baseline"] = reproduce(engine, args.baseline.resolve(), out / "baseline", report["runtime"])
        for script, directory in (("run_workbench_save_qualification.py", "authored"),
                                  ("run_profile_save_qualification.py", "profiles")):
            command = [sys.executable, str(ROOT / "tools/ci" / script), "--godot", str(engine),
                       "--project", str(ROOT / "godot"), "--evidence", str(out / directory)]
            if installed:
                command += ["--package-root", str(ROOT)]
            proc = subprocess.run(command, env=env, timeout=900)
            receipt = json.loads((out / directory / "report.json").read_text(encoding="utf-8"))
            require(receipt["source_head"] == args.source and proc.returncode == 0
                    and receipt["status"] == "passed" and receipt["completed"], directory + " matrix failed")
            report[directory] = receipt
        available = {case.name: case for case in regression.discover_cases()}
        plan = [
            ("test_workbench_material_baseline", {}),
            ("test_architectural_generator_ui", {}),
            ("test_workbench_generator_discovery", {}),
            ("test_paint_editor_history", {}),
            ("test_paint_editor_history", {"CYBERSAND_PAINT_HISTORY_REOPEN": "1"}),
            ("test_workbench_canvas", {}),
            ("test_workbench_canvas", {"CYBERSAND_WORKBENCH_REOPEN": "1"}),
            ("test_explore001_generated_workbench", {}),
            ("test_explore001_generated_workbench", {"CYBERSAND_EXPLORE_REOPEN": "1"}),
        ]
        for name, extra in plan:
            require(name in available, "Missing accepted regression: " + name)
            case = available[name]
            if extra:
                case = replace(case, name=name + "-reopen")
            case_env = profile_env(profile / name) | extra | {"CYBERSAND_SOURCE_REVISION": args.source}
            record, failed = regression.run_case(str(engine), case, out, "authored-workflow", env=case_env)
            report["cases"].append(record)
            require(not failed, "Authored workflow failed: " + case.name)
        if installed:
            package_identity.verify(ROOT)
        report.update(status="passed", completed=True)
        print("SAVE_INTEGRITY_QUALIFICATION PASS " + args.source, flush=True)
        return 0
    except Exception as error:
        report["errors"].append(str(error))
        print("SAVE_INTEGRITY_QUALIFICATION FAIL: " + str(error), file=sys.stderr, flush=True)
        return 1
    finally:
        write(out / "qualification.json", report)


if __name__ == "__main__":
    raise SystemExit(main())
