#!/usr/bin/env python3
"""Source-bound Linux/Windows owner, lifecycle, reconstruction and workload gate."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time
import zipfile
import run_workloads as workloads

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))


def prepare_engine(archive):
    if os.name == "nt":
        from run_windows_godot_regressions import prepare_godot
        return prepare_godot(archive)
    lock = json.loads((ROOT / "third_party/godot-runtime.lock.json").read_text())
    if workloads.sha(archive) != lock["editor"]["sha256"]:
        raise ValueError("Linux Godot archive differs from the pinned release")
    folder = archive.with_suffix("")
    with zipfile.ZipFile(archive) as bundle:
        if bundle.testzip() is not None: raise ValueError("Godot ZIP integrity failure")
        bundle.extractall(folder)
    binary = folder / "Godot_v4.7-stable_linux.x86_64"
    binary.chmod(0o755)
    version = workloads.output([str(binary), "--version"], ROOT)
    if version != lock["godot_version"]: raise ValueError("Godot version differs from lock")
    return binary, {"version": version, "archive_sha256": workloads.sha(archive), "binary_sha256": workloads.sha(binary)}


def native_sources():
    name = "runtime-provenance.json" if os.name == "nt" else "runtime-provenance.linux.json"
    receipt = json.loads((ROOT / "godot/addons/cybersand_native" / name).read_text())
    suffixes = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
    actual = {path.relative_to(ROOT).as_posix() for directory in ["native/include", "native/src", "godot/native_extension"]
              for path in (ROOT / directory).rglob("*") if path.is_file() and path.suffix in suffixes}
    if actual != set(receipt["source_inputs"]): raise ValueError("Native provenance does not cover current inputs exactly")
    for path, expected in receipt["source_inputs"].items():
        digest = hashlib.sha256((ROOT / path).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
        if digest != expected: raise ValueError("Retained native runtime is stale for " + path)
    return {"source_commit": receipt["source_commit"], "input_count": len(actual), "inputs": receipt["source_inputs"]}


def source_custody(require_clean=False):
    """Bind application and apparatus bytes, independently of documentation edits."""
    roots = ["godot", "native", "tools/rapier_synthesis", "research/rapier-synthesis-001",
             "tools/ci", "third_party", ".github/workflows/rapier-synthesis-001.yml",
             ".github/workflows/rapier-bvh-build.yml"]
    def names(*args):
        data = subprocess.check_output(["git", *args, "--", *roots], cwd=ROOT)
        return {value.decode("utf-8") for value in data.split(b"\0") if value}
    def excluded(path):
        return path.startswith("godot/.godot/") or "/__pycache__/" in path or path.endswith(".pyc")
    tracked = {path for path in names("ls-files", "-z") if not excluded(path)}
    generated = (".uid", ".import")
    added = {path for path in names("ls-files", "-z", "--others", "--exclude-standard")
             if not excluded(path) and not path.endswith(generated)}
    paths = tracked | added
    # Runtime byte identity is checked separately against retained provenance;
    # a correctly materialized LFS file need not resemble its Git pointer bytes.
    runtime_paths = set()
    for package in ["cybersand_native", "godot-rapier2d"]:
        for receipt in (ROOT / "godot/addons" / package).glob("runtime-provenance*.json"):
            runtime_paths.add(json.loads(receipt.read_text())["artifact"])
    changed = sorted((names("diff", "--name-only", "-z", "HEAD") & tracked) - runtime_paths)
    clean = not changed and not added
    if require_clean and not clean:
        raise ValueError("Qualification source differs from HEAD: " + ", ".join(changed + sorted(added)))
    hashes = {path: workloads.sha(ROOT / path) if (ROOT / path).is_file() else None for path in sorted(paths)}
    return {"head": workloads.output(["git", "rev-parse", "HEAD"], ROOT), "file_count": len(hashes),
            "sha256": hashes, "changed_tracked_source": changed, "untracked_source": sorted(added),
            "clean_against_head": clean, "required_clean": require_clean,
            "excluded": ["godot/.godot cache", "Python bytecode", "untracked Godot .uid/.import products"],
            "materialized_runtime_clean_exemptions": sorted(runtime_paths)}


def selected_rapier():
    from check_repository import verify_rapier_overrides
    lock = json.loads((ROOT / "godot/third_party/rapier2d.lock.json").read_text(encoding="utf-8"))
    errors = verify_rapier_overrides(ROOT, lock)
    if errors: raise ValueError("Selected Rapier provenance: " + "; ".join(errors))
    return {"rapier_tag": lock["rapier_tag"], "lock_sha256": workloads.sha(ROOT / "godot/third_party/rapier2d.lock.json"),
            "desktop_override_inputs_verified": True}


def execute(label, command, out, timeout, marker=None):
    row = {"label": label, "command": command, "timeout_seconds": timeout, "status": "running"}
    receipt = out / (label + ".process.json")
    workloads.write(receipt, row)
    start = time.monotonic()
    log = out / (label + ".log")
    with log.open("wb") as stream:
        process = subprocess.Popen(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT,
            start_new_session=os.name != "nt", creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0)
        row["pid"] = process.pid
        try: row["returncode"] = process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            row["timed_out"] = True
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], stdout=stream, stderr=stream, timeout=20, check=False)
            else:
                os.killpg(process.pid, signal.SIGTERM)
                try: process.wait(timeout=5)
                except subprocess.TimeoutExpired: os.killpg(process.pid, signal.SIGKILL)
            row["returncode"] = process.wait(timeout=20)
    text = log.read_text(errors="replace")
    row["diagnostics"] = [line for line in text.splitlines() if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line)]
    row.update(seconds=time.monotonic() - start, log_sha256=workloads.sha(log), joined=process.poll() is not None,
               marker_present=marker is None or marker in text)
    row["status"] = "pass" if row["returncode"] == 0 and not row.get("timed_out") and not row["diagnostics"] and row["marker_present"] else "fail"
    workloads.write(receipt, row)
    print(label, row["status"], flush=True)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    engine = parser.add_mutually_exclusive_group(required=True)
    engine.add_argument("--godot", type=Path)
    engine.add_argument("--godot-archive", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source")
    parser.add_argument("--wall-budget", type=float, default=3600)
    args = parser.parse_args()
    if args.wall_budget <= 0: parser.error("wall budget must be positive")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand-rapier-synthesis-qualification/v1", "rows": [], "complete": False,
              "owner_physical_acceptance": False, "actual_browser_execution": False,
              "wall_budget_seconds": args.wall_budget,
              "scope": "committed-source" if args.expected_source else "development-source-bytes"}
    deadline = time.monotonic() + args.wall_budget
    def bounded(label, command, timeout, marker=None):
        remaining = deadline - time.monotonic()
        if remaining <= 1: raise TimeoutError("Qualification exhausted its shared wall budget")
        return execute(label, command, out, min(timeout, remaining), marker)
    path = out / "qualification.json"
    try:
        head = workloads.output(["git", "rev-parse", "HEAD"], ROOT)
        if args.expected_source and head != args.expected_source: raise ValueError("Unexpected qualification commit")
        binary, engine_id = prepare_engine(args.godot_archive.resolve()) if args.godot_archive else (args.godot.resolve(), {})
        report.update(source=workloads.identities(ROOT, binary, False), engine_acquisition=engine_id,
                      native=native_sources(), rapier=selected_rapier(), custody=source_custody(bool(args.expected_source)))
        workloads.write(path, report)
        base = [str(binary), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
        imported = bounded("import", base + ["--editor", "--quit"], 600)
        report["rows"].append(imported)
        workloads.write(path, report)
        if imported["status"] != "pass": raise RuntimeError("Godot import failed; retained original diagnostics")
        tests = [("preflight", "test_rapier_backend_preflight.gd", "Rapier2D dependency and project selection preflight passed"),
                 ("manual", "test_rapier_manual_step.gd", "Rapier2D manual-step coupling fixture passed"),
                 ("web-host", "test_web_rapier.gd", "WEB_RAPIER_TEST "),
                 ("owned-session", "test_rapier_owned_session.gd", "RAPIER_OWNED_SESSION_TEST ")]
        for label, script, marker in tests:
            report["rows"].append(bounded(label, base + ["--script", "res://tests/" + script], 600, marker))
            workloads.write(path, report)
        script = ROOT / "tools/rapier_synthesis/run_reconstruction.py"
        report["rows"].append(bounded("reconstruction", [sys.executable, str(script), "--godot", str(binary), "--out", str(out / "reconstruction")], 1800))
        workloads.write(path, report)
        for label, backend, workers, cases in [("owned-w1", "owned", 1, []), ("owned-w4", "owned", 4, []),
                                                ("legacy-w1", "legacy", 1, ["bodies_32", "bodies_256"])]:
            command = [sys.executable, str(ROOT / "tools/rapier_synthesis/run_workloads.py"), "--godot", str(binary),
                       "--output", str(out / label), "--backend", backend, "--workers", str(workers), "--repetitions", "2", "--timeout", "180"]
            if cases: command.extend(["--cases", *cases])
            report["rows"].append(bounded(label, command, 1800))
            workloads.write(path, report)
        report["source_after"] = workloads.identities(ROOT, binary, False)
        report["custody_after"] = source_custody(bool(args.expected_source))
        report["source_unchanged"] = report["custody"]["sha256"] == report["custody_after"]["sha256"]
        report["head_unchanged"] = report["custody"]["head"] == report["custody_after"]["head"]
        report["runtime_unchanged"] = all(report["source"][key] == report["source_after"][key] for key in ["engine", "artifacts"])
        report["native_after"] = native_sources()
        report["rapier_after"] = selected_rapier()
        report["complete"] = True
        report["ok"] = (report["source_unchanged"] and report["runtime_unchanged"]
                        and (report["head_unchanged"] or not args.expected_source)
                        and all(row["status"] == "pass" for row in report["rows"]))
    except (Exception, SystemExit) as error:
        report.update(ok=False, error=f"{type(error).__name__}: {error}")
    workloads.write(path, report)
    return 0 if report.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
