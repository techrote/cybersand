#!/usr/bin/env python3
"""Focused Windows A/B diagnostic, never a substitute for full source qualification.

Both arms use the exact failing mainline source and its authenticated attempt-one
native/Rapier artifacts. The candidate arm overlays only the reviewed fixture
blob. The baseline runner, watchdog, assertions and natural exit contract remain
unchanged. Every process gets a distinct evidence directory.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time


BASE = "7b991938a2b66e3d82e062873eac654eada02282"
FIXTURE = "godot/tests/test_liquid_desktop_default_host.gd"
CASE = "test_liquid_desktop_default_host"
REPETITIONS = 12
AV = 0xC0000005


def digest(data):
    return hashlib.sha256(data).hexdigest()


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--baseline", type=Path, required=True)
    p.add_argument("--candidate", type=Path, required=True)
    p.add_argument("--native-candidate", type=Path, required=True)
    p.add_argument("--godot-archive", type=Path, required=True)
    p.add_argument("--arm", choices=("baseline", "candidate"), required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    root, candidate, output = args.baseline.resolve(), args.candidate.resolve(), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "liquid-desktop-exit-control-v1", "scope": "diagnostic_overlay_only",
              "arm": args.arm, "status": "failed", "completed": False,
              "required_repetitions": REPETITIONS, "rows": [], "errors": []}
    path = root / FIXTURE
    original = None
    started = time.monotonic()

    def save():
        (output / "receipt.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n",
                                              encoding="utf-8")

    def git(directory, *command):
        return subprocess.check_output(["git", "-C", str(directory), *command],
                                       timeout=60, text=True).strip()

    try:
        require(sys.platform == "win32", "Actual Windows is required")
        require(git(root, "rev-parse", "HEAD") == BASE, "Baseline source mismatch")
        report["base_commit"] = BASE
        report["base_tree"] = git(root, "rev-parse", "HEAD^{tree}")
        report["overlay_commit"] = git(candidate, "rev-parse", "HEAD")
        report["overlay_tree"] = git(candidate, "rev-parse", "HEAD^{tree}")
        sys.path.insert(0, str(root / "tools/ci"))
        import run_godot_regressions as runner
        import run_windows_godot_regressions as windows
        import execution_policy

        with windows.metadata_budget():
            report["runtime"] = windows.verify_retained_runtime(
                root, native_candidate=args.native_candidate.resolve())
            godot, report["godot"] = windows.prepare_godot(args.godot_archive.resolve())
            stock_inputs = windows.tested_inputs(root)
        original = path.read_bytes()
        proposed = (candidate / FIXTURE).read_bytes()
        require(original != proposed, "Control and treatment fixture are identical")
        report["baseline_fixture_sha256"] = digest(original)
        report["candidate_fixture_sha256"] = digest(proposed)
        if args.arm == "candidate":
            path.write_bytes(proposed)
        report["executed_fixture_sha256"] = digest(path.read_bytes())
        with windows.metadata_budget():
            selected_inputs = windows.tested_inputs(root)
        expected = {FIXTURE} if args.arm == "candidate" else set()
        require(set(stock_inputs) == set(selected_inputs) and
                {name for name in stock_inputs if stock_inputs[name] != selected_inputs[name]} == expected,
                "Unexpected A/B input difference")
        report["tested_inputs"] = selected_inputs
        env = {**os.environ, "CYBERSAND_SOURCE_REVISION": BASE}
        case = next(case for case in runner.discover_cases() if case.name == CASE)
        preflight = output / "import"
        preflight.mkdir()
        import_case = runner.Case("import", ("--editor", "--quit"),
                                 execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        row, failed = runner.run_case(str(godot), import_case, preflight, "preflight", env=env)
        report["import"] = row
        save()
        require(not failed, "Original import preflight failed")
        # The existing per-case watchdog is never reduced to fit the campaign.
        # Leave 5 minutes to collect and preserve results before the job deadline.
        deadline = started + 160 * 60
        for number in range(1, REPETITIONS + 1):
            if time.monotonic() + case.timeout + 300 >= deadline:
                report["errors"].append("Campaign budget cannot admit another full original case")
                break
            directory = output / f"process-{number:02d}"
            directory.mkdir()
            row, failed = runner.run_case(str(godot), case, directory, "case", env=env)
            raw = (directory / row["log"]).read_bytes()
            footers = re.findall(rb"LIQUID_DESKTOP_DEFAULT_HOST: (\d+) assertions; (\d+) failures", raw)
            footer = [int(value) for value in footers[0]] if len(footers) == 1 else None
            code = row.get("returncode")
            passed = (not failed and row.get("status") == "passed" and
                      row.get("natural_completion") is True and type(code) is int and
                      code == 0 and footer == [86, 0])
            report["rows"].append({"number": number, "process": row, "footer": footer,
                                   "process_exit_hex": f"0x{code & 0xffffffff:08X}" if type(code) is int else None,
                                   "passed": passed, "log_sha256": digest(raw)})
            save()
            print(f"LIQUID_EXIT_CONTROL {args.arm} {number}/{REPETITIONS} "
                  f"footer={footer} exit={code} passed={passed}", flush=True)
        with windows.metadata_budget():
            after = windows.tested_inputs(root)
        require(after == selected_inputs, "Tested source/runtime bytes drifted")
        report["completed"] = len(report["rows"]) == REPETITIONS
        report["natural_passes"] = sum(row["passed"] for row in report["rows"])
        report["post_footer_access_violations"] = sum(
            row["footer"] == [86, 0] and row["process_exit_hex"] == "0xC0000005"
            for row in report["rows"])
        # A debugger run is separate, explicitly diagnostic, never a pass.
        # Only attempt this if the actual uninstrumented campaign reproduces AV.
        if report["post_footer_access_violations"]:
            cdb = shutil.which("cdb.exe")
            if not cdb:
                candidate_cdb = Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)")) / "Windows Kits/10/Debuggers/x64/cdb.exe"
                cdb = str(candidate_cdb) if candidate_cdb.is_file() else None
            report["debugger"] = {"status": "unavailable", "reason": "Windows Debugging Tools not present"}
            if cdb and time.monotonic() + 330 < deadline:
                import godot_timeout_diagnostics
                debug_log = output / "debugger-second-chance.log"
                command = [cdb, "-o", "-g", "-G", "-c",
                           'sxd -c2 ".ecxr; kv; lm; q" av; g', *runner.case_command(str(godot), case)]
                with debug_log.open("wb") as log:
                    child = subprocess.Popen(command, cwd=root, env=env, stdout=log,
                                             stderr=subprocess.STDOUT,
                                             creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
                    try:
                        child.wait(timeout=300)
                        report["debugger"] = {"status": "diagnostic_only", "exit": child.returncode,
                                              "log": debug_log.name, "command": command}
                    except subprocess.TimeoutExpired:
                        godot_timeout_diagnostics.stop_process_tree(child)
                        report["debugger"] = {"status": "diagnostic_timeout", "log": debug_log.name}
                report["debugger"]["log_sha256"] = digest(debug_log.read_bytes())
            elif cdb:
                report["debugger"] = {"status": "unavailable", "reason": "Insufficient diagnostic budget"}
        report["status"] = ("passed" if report["completed"] and report["natural_passes"] == REPETITIONS
                            else "failed")
    except (OSError, RuntimeError, ValueError, KeyError, StopIteration, subprocess.SubprocessError) as error:
        report["errors"].append(f"{type(error).__name__}: {error}")
    finally:
        if original is not None:
            path.write_bytes(original)
        report["seconds"] = round(time.monotonic() - started, 3)
        save()
        print(f"LIQUID_EXIT_CONTROL_SUMMARY {args.arm} status={report['status']} "
              f"completed={report['completed']} passes={report.get('natural_passes')} "
              f"post_footer_av={report.get('post_footer_access_violations')}", flush=True)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
