#!/usr/bin/env python3
"""Four fixed original-source Windows observations; never a replacement gate.

The two source checkouts supply their own registered command and watchdog.
Engine execution uses the existing suspended Windows Job owner. Source readers
retain a bounded directly joined metadata process, without claiming descendant
retirement from a numeric PID or a later empty process list.
No retry, fixture adaptation, native change, or acceptance-policy change occurs.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

SOURCES = {"control": "ef21476c230d19fe900cec103e13ecbc981e5f1a",
           "candidate": "3313b599ed5ffbf65bfc1549749ba91a8b20bba6"}
ORDER = ("control", "candidate", "control", "candidate")
CASE = "test_liquid_desktop_default_host"
FIXTURE = "godot/tests/" + CASE + ".gd"
MARKER = "LIQUID_DESKTOP_DEFAULT_HOST: 86 assertions; 0 failures"


def need(value, message):
    if not value:
        raise ValueError(message)


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write(path, value):
    with Path(path).open("x", encoding="utf-8") as stream:
        stream.write(json.dumps(value, indent=2, sort_keys=True) + "\n")


def inspect_source(args):
    # This interpreter has imported no apparatus modules before selecting the
    # frozen source. Its case/command/provenance functions belong to that source.
    root = args.root.resolve()
    sys.path.insert(0, str(root / "tools/ci"))
    import run_godot_regressions as original
    import run_windows_godot_regressions as windows
    with windows.metadata_budget():
        head = windows.git(root, "rev-parse", "HEAD").decode().strip()
        need(head == SOURCES[args.label], "Frozen diagnostic source changed")
        case = next(case for case in original.discover_cases() if case.name == CASE)
        need(case.timeout == 3940 and not case.requires_display
             and case.flags == ("--script", "res://tests/" + CASE + ".gd"),
             "Original liquid-host registration changed")
        imported = original.Case("import", ("--editor", "--quit"),
                                 original.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        result = {"source": head, "tree": windows.git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
                  "fixture_sha256": digest(root / FIXTURE), "tested_inputs": windows.tested_inputs(root),
                  "runtime": windows.verify_retained_runtime(root),
                  "engine": {"console_sha256": digest(args.godot),
                             "runtime_sha256": digest(args.godot.with_name(args.godot.name.replace("_console.exe", ".exe")))},
                  "case": {"name": CASE, "command": original.case_command(str(args.godot.resolve()), case),
                           "timeout_seconds": case.timeout, "requires_display": case.requires_display},
                  "import": {"command": original.case_command(str(args.godot.resolve()), imported),
                             "timeout_seconds": imported.timeout},
                  "original_error_classifier": None}
        if args.log:
            raw = args.log.read_bytes()
            result["original_error_classifier"] = original.case_diagnostic_error(CASE, raw.decode("utf-8", errors="replace"), args.exit_code)
            result["log_sha256"] = hashlib.sha256(raw).hexdigest()
    write(args.report, result)
    return 0


def owner_retired(owner):
    proof = owner.get("retirement_proof", {})
    if not isinstance(proof, dict):
        return False
    pids = proof.get("retained_job_pids")
    lifetime = proof.get("job_lifetime_processes")
    return (owner.get("process_created") is True and owner.get("retired") is True
            and owner.get("status") == "retired" and owner.get("method") == "suspended-windows-process-job"
            and proof.get("complete") is True and proof.get("scope") == "exact retained Windows process handles"
            and proof.get("stable_lifetime_count") is True and type(lifetime) is int and lifetime > 0
            and isinstance(pids, list) and all(type(pid) is int and pid > 0 for pid in pids)
            and len(pids) == len(set(pids)) == lifetime
            and type(owner.get("pid")) is int and owner.get("pid") in pids
            and proof.get("unassigned_direct_child") is None and not owner.get("retirement_error"))


def completed_original(raw, owner, error_classifier):
    lines = raw.decode("utf-8", errors="strict").splitlines()
    return (owner_retired(owner) and type(owner.get("returncode")) is int and owner["returncode"] == 0
            and not owner.get("timed_out") and not owner.get("parent_left_descendants")
            and not owner.get("original_error") and error_classifier is False
            and [line for line in lines if line.startswith("LIQUID_DESKTOP_DEFAULT_HOST:")] == [MARKER]
            and not re.search(r"\bskipped\b|^\s*SKIP\b", "\n".join(lines), re.I | re.M))


def execute(args):
    import bounded_campaign_process as bounded
    import execution_policy
    import workbench_session_budget as parent
    need(sys.platform == "win32", "Diagnostic requires actual Windows execution")
    output = args.output.resolve()
    need(not output.exists(), "Retain prior diagnostic output; no overwrite or retry")
    output.mkdir(parents=True)
    budget, identity = parent.load_budget(args.parent_budget)
    need(identity.get("scope") == "current-hosted-job", "Diagnostic requires authenticated hosted parent")
    report = {"schema": "backlog-liquid-matched-diagnostic-v1", "scope": "diagnostic-only",
              "qualification_claimed": False, "sources": SOURCES, "order": list(ORDER), "retries": 0,
              "launcher_envelope": "Original registered console command retained; authenticated sibling GUI engine executed directly for exact Windows handle custody. This does not reproduce or clear the original console-route failure.",
              "parent": {"identity": identity, "execution": budget.metadata(), "started_monotonic": budget.started},
              "inspections": [], "imports": [], "observations": [], "complete": False}
    roots = {name: getattr(args, name).resolve() for name in SOURCES}
    operation = execution_policy.watchdog_seconds("operation_seconds")

    def admitted(timeout, stage, readback=True):
        result = {**budget.admission(timeout, readback=readback), "stage": stage}
        need(result["admitted"], "Incomplete diagnostic: full original watchdog and reserve do not fit: " + stage)
        return result

    def owned(command, cwd, folder, timeout, env=None):
        folder.mkdir()
        log = folder / "original.log"
        owner_path = folder / "process-owner.json"
        error = ""
        try:
            with log.open("xb") as stream:
                bounded.run_campaign(command, cwd=cwd, timeout=timeout, record_path=owner_path,
                                     env=env, stdout=stream, stderr=subprocess.STDOUT)
        except (OSError, ValueError, subprocess.SubprocessError, bounded.CampaignRetirementError) as caught:
            error = repr(caught)
        need(owner_path.is_file(), "Original process owner is missing")
        owner = json.loads(owner_path.read_bytes())
        need(owner["command"] == command and owner["timeout_seconds"] == timeout,
             "Original command or watchdog differs from retained process owner")
        return owner, log, error

    def snapshot(label, stage, log=None, code=None):
        admitted(operation, stage, False)
        folder = output / stage
        destination = folder / "source.json"
        command = [sys.executable, str(Path(__file__).resolve()), "--inspect", "--root", str(roots[label]),
                   "--label", label, "--godot", str(args.godot.resolve()), "--report", str(destination)]
        if log is not None:
            command += ["--log", str(log), "--exit-code", str(code)]
        # These readers create no Godot instance. Their original Git reads are
        # synchronous check_output calls. Retain the direct Popen handle and
        # natural wait result; do not invent full Job lifetime custody for Git's
        # already-joined transient children.
        import godot_timeout_diagnostics as diagnostics
        folder.mkdir()
        raw = folder / "original.log"
        process = None
        timed_out = False
        with raw.open("xb") as stream:
            process = subprocess.Popen(command, cwd=roots[label], stdout=stream, stderr=subprocess.STDOUT)
            try:
                process.wait(timeout=operation)
            except subprocess.TimeoutExpired:
                timed_out = True
            finally:
                if process.poll() is None:
                    diagnostics.stop_process_tree(process, wait_seconds=2.0)
        metadata = {"scope": "bounded metadata reader; direct retained child handle joined; no Godot launch",
                    "command": command, "pid": process.pid, "timeout_seconds": operation,
                    "returncode": process.returncode, "timed_out": timed_out,
                    "direct_child_joined": process.returncode is not None,
                    "descendant_retirement_claimed": False, "log_sha256": digest(raw)}
        write(folder / "process-owner.json", metadata)
        need(not timed_out and process.returncode == 0,
             "Original source inspection failed or did not join: " + stage)
        value = json.loads(destination.read_bytes())
        report["inspections"].append({"label": label, "stage": stage, "receipt": str(destination.relative_to(output)),
                                      "sha256": digest(destination), "process_owner_sha256": digest(folder / "process-owner.json")})
        return value

    def direct_engine(plan):
        original = plan["command"]
        need(original[0].endswith("_console.exe"), "Original official console entry point is absent")
        command = [original[0].removesuffix("_console.exe") + ".exe", *original[1:]]
        need(digest(command[0]) == initial["control"]["engine"]["runtime_sha256"],
             "Direct diagnostic engine differs from the original pinned sibling runtime")
        return command

    try:
        initial = {label: snapshot(label, "inspect-initial-" + label) for label in SOURCES}
        need(initial["control"]["fixture_sha256"] == initial["candidate"]["fixture_sha256"], "Original fixtures differ")
        for key in ("runtime", "engine"):
            need(initial["control"][key] == initial["candidate"][key], "Matched diagnostic runtime differs: " + key)
        for label in SOURCES:
            plan = initial[label]["import"]
            admission = admitted(plan["timeout_seconds"], "import-" + label)
            owner, log, error = owned(direct_engine(plan), roots[label], output / ("import-" + label), plan["timeout_seconds"])
            report["imports"].append({"label": label, "admission": admission, "owner": owner,
                                      "original_registered_command": plan["command"], "error": error, "log_sha256": digest(log)})
            need(owner_retired(owner) and owner.get("returncode") == 0 and not error,
                 "Original import failed or did not retire: " + label)
        for index, label in enumerate(ORDER, 1):
            stage = "%02d-%s" % (index, label)
            current = snapshot(label, "inspect-before-" + stage)
            need(current == initial[label], "Source inputs changed before original execution: " + stage)
            plan = current["case"]
            admission = admitted(plan["timeout_seconds"], stage)
            profile = output / (stage + "-profile")
            profile.mkdir()
            env = dict(os.environ, CYBERSAND_SOURCE_REVISION=SOURCES[label])
            for variable in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
                target = profile / variable.lower(); target.mkdir(); env[variable] = str(target)
            owner, log, error = owned(direct_engine(plan), roots[label], output / stage, plan["timeout_seconds"], env)
            row = {"index": index, "label": label, "source": SOURCES[label], "admission": admission,
                   "owner": owner, "original_registered_command": plan["command"],
                   "profile_environment": {key: env[key] for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")},
                   "error": error, "log_sha256": digest(log), "status": "failed",
                   "natural_zero_exit": type(owner.get("returncode")) is int and owner["returncode"] == 0
                                        and not owner.get("timed_out") and not owner.get("parent_left_descendants")}
            report["observations"].append(row)
            need(owner_retired(owner), "Unsafe to continue: original Windows process retirement is unproven")
            after = snapshot(label, "inspect-after-" + stage, log, owner.get("returncode"))
            classifier = after.pop("original_error_classifier"); after.pop("log_sha256")
            after["original_error_classifier"] = None
            need(after == initial[label], "Source/runtime inputs changed during original execution: " + stage)
            row["status"] = "passed" if completed_original(log.read_bytes(), owner, classifier) else "failed"
            print(json.dumps({"stage": stage, "source": SOURCES[label], "status": row["status"],
                              "returncode": owner.get("returncode"), "seconds": owner.get("elapsed_seconds")}), flush=True)
        report["complete"] = len(report["observations"]) == 4
    except (OSError, ValueError, subprocess.SubprocessError, bounded.CampaignRetirementError) as error:
        report["error"] = repr(error)
    finally:
        report["finalization_budget"] = {"remaining_seconds": budget.remaining(), "required_seconds": budget.terminal_reserve}
        if budget.remaining() < budget.terminal_reserve:
            report["complete"] = False
            report["error"] = "Final evidence reserve exhausted"
        write(output / "diagnostic.json", report)
    return 0 if report["complete"] and all(row["status"] == "passed" for row in report["observations"]) else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inspect", action="store_true")
    parser.add_argument("--root", type=Path); parser.add_argument("--label", choices=SOURCES)
    parser.add_argument("--report", type=Path); parser.add_argument("--log", type=Path)
    parser.add_argument("--exit-code", type=int)
    parser.add_argument("--control", type=Path); parser.add_argument("--candidate", type=Path)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--output", type=Path); parser.add_argument("--parent-budget", type=Path)
    args = parser.parse_args()
    return inspect_source(args) if args.inspect else execute(args)


if __name__ == "__main__":
    raise SystemExit(main())
