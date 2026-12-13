#!/usr/bin/env python3
"""Source-bound Linux/Windows owner, lifecycle, reconstruction and workload gate."""
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time
import tempfile
import zipfile
import run_workloads as workloads

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ci"))


@contextmanager
def isolated_engine_profile():
    """Every child, including a version/import probe, has private user roots."""
    from run_godot_regressions import isolated_engine_environment
    with tempfile.TemporaryDirectory(prefix="cybersand-qualified-profile-") as folder:
        yield isolated_engine_environment(Path(folder))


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
    with isolated_engine_profile() as env:
        version = subprocess.check_output([str(binary), "--version"], cwd=ROOT,
                                          env=env, text=True).strip()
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
             "tools/ci", "tools/package_explore001_candidate.py", "tools/package_wave_flow_candidate.py",
             "tools/pubpres_final/prepare_windows_dependencies.ps1", "third_party", ".github/workflows/rapier-synthesis-001.yml",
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


def terminal_report(text, marker):
    prefix = marker.strip() + " "
    rows = [line[len(prefix):] for line in text.splitlines() if line.startswith(prefix)]
    if len(rows) != 1: raise ValueError("Expected exactly one terminal JSON record for " + marker)
    report = json.loads(rows[0])
    if not isinstance(report, dict) or report.get("ok") is not True:
        raise ValueError("Terminal report did not affirm success: " + marker)
    return report


def compare_traces(summaries):
    def traces(summary):
        result = {}
        for row in sorted(summary["runs"], key=lambda row: row["attempt"]):
            result.setdefault(row["config"]["id"], []).append(row.get("trace_sha256"))
        return result
    selected = {name: traces(summary) for name, summary in summaries.items()}
    comparisons = {"scope": "Selected sampled body states on this platform; not complete native state"}
    comparisons["cross_worker_exact"] = selected["owned-w1"] == selected["owned-w4"]
    comparisons["legacy_owned_exact"] = (set(selected["legacy-w1"]) == {"bodies_32", "bodies_256"}
        and all(trace == selected["owned-w1"].get(name) for name, trace in selected["legacy-w1"].items()))
    comparisons["repeated_exact"] = all(row["attempts"] >= 2 and row["exact_sample_repeat"]
        for summary in summaries.values() for row in summary["repeats"].values())
    comparisons["ok"] = all(comparisons[key] for key in ["cross_worker_exact", "legacy_owned_exact", "repeated_exact"])
    return comparisons


def execute(label, command, out, timeout, marker=None, cwd=None, *, process_started=None):
    run_cwd = ROOT if cwd is None else Path(cwd)
    row = {"label": label, "command": command, "cwd": str(run_cwd), "timeout_seconds": timeout, "status": "running"}
    receipt = out / (label + ".process.json")
    workloads.write(receipt, row)
    start = time.monotonic()
    log = out / (label + ".log")
    with isolated_engine_profile() as env, log.open("wb") as stream:

        row["isolated_profile"] = {name: env[name] for name in
            ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA")}
        process = subprocess.Popen(command, cwd=run_cwd, stdout=stream, stderr=subprocess.STDOUT,
            env=env, start_new_session=os.name != "nt", creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0)
        row["pid"] = process.pid
        if process_started is not None:
            # Diagnostics receive only an identity and clock. The original
            # command, wait, timeout and process retirement remain unchanged.
            try:
                process_started(process.pid, start)
            except Exception as error:
                row["diagnostic_observer_error"] = type(error).__name__ + ": " + str(error)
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
    # Godot emits UTF-8 even when the Windows host locale is cp1252. Decode the
    # same immutable bytes that archive/publication readback authenticates.
    text = log.read_text(encoding='utf-8', errors="replace")
    row["diagnostics"] = [line for line in text.splitlines() if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line)]
    row.update(seconds=time.monotonic() - start, log_sha256=workloads.sha(log), joined=process.poll() is not None,
               marker_present=marker is None or marker in text)
    if marker and marker.strip() in {"WEB_RAPIER_TEST", "RAPIER_OWNED_SESSION_TEST", "RAPIER_SYNTHESIS_WORKSHOP_SMOKE", "RAPIER_SYNTHESIS_WORKSHOP_CAPTURE", "RAPIER_SYNTHESIS_EVALUATOR_TEST"}:
        try: row["terminal_report"] = terminal_report(text, marker)
        except ValueError as error: row.update(marker_present=False, terminal_error=str(error))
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
        guards = bounded("qualification-guards", [sys.executable, "-m", "unittest", "discover", "-s",
            str(ROOT / "tools/rapier_synthesis"), "-p", "test_qualification_guards.py"], 60, "OK")
        report["rows"].append(guards)
        workloads.write(path, report)
        if guards["status"] != "pass": raise RuntimeError("Qualification guard controls failed")
        base = [str(binary), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
        imported = bounded("import", base + ["--editor", "--quit"], 600)
        report["rows"].append(imported)
        workloads.write(path, report)
        if imported["status"] != "pass": raise RuntimeError("Godot import failed; retained original diagnostics")
        tests = [("preflight", "test_rapier_backend_preflight.gd", "Rapier2D dependency and project selection preflight passed"),
                 ("manual", "test_rapier_manual_step.gd", "Rapier2D manual-step coupling fixture passed"),
                 ("web-host", "test_web_rapier.gd", "WEB_RAPIER_TEST "),
                 ("owned-session", "test_rapier_owned_session.gd", "RAPIER_OWNED_SESSION_TEST "),
                 ("evaluator", "test_rapier_synthesis_evaluator.gd", "RAPIER_SYNTHESIS_EVALUATOR_TEST ")]
        for label, script, marker in tests:
            report["rows"].append(bounded(label, base + ["--script", "res://tests/" + script], 600, marker))
            workloads.write(path, report)
        report["rows"].append(bounded("workshop-scene", base + ["res://rapier_synthesis.tscn", "--", "--rapier-synthesis-smoke"], 180,
                                     "RAPIER_SYNTHESIS_WORKSHOP_SMOKE"))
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
        summaries = {name: json.loads((out / name / "summary.json").read_text())
                     for name in ["owned-w1", "owned-w4", "legacy-w1"]}
        comparisons = compare_traces(summaries)
        report["trace_comparisons"] = comparisons
        report["source_after"] = workloads.identities(ROOT, binary, False)
        report["custody_after"] = source_custody(bool(args.expected_source))
        report["source_unchanged"] = report["custody"]["sha256"] == report["custody_after"]["sha256"]
        report["head_unchanged"] = report["custody"]["head"] == report["custody_after"]["head"]
        report["runtime_unchanged"] = all(report["source"][key] == report["source_after"][key] for key in ["engine", "artifacts"])
        report["native_after"] = native_sources()
        report["rapier_after"] = selected_rapier()
        report["complete"] = True
        report["ok"] = (report["source_unchanged"] and report["runtime_unchanged"] and comparisons["ok"]
                        and (report["head_unchanged"] or not args.expected_source)
                        and all(row["status"] == "pass" for row in report["rows"]))
    except (Exception, SystemExit) as error:
        report.update(ok=False, error=f"{type(error).__name__}: {error}")
    workloads.write(path, report)
    return 0 if report.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
