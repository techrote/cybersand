#!/usr/bin/env python3
"""Run the original A/B/C populations on source or the installed package.

Each lane retains its original receipts. Failures cannot erase another lane's
result; displayed creative execution still requires its headless catalogue.
No population, test watchdog or performance requirement is replaced.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/wb_ergonomics"))
sys.path.insert(0, str(ROOT / "tools/ci"))
import common as custody
import package_identity
UNRECORDED_LOG = object()

# The nine original authored-workflow processes in qualify_save_integrity_closure.
# Reopen processes are distinct population members, not interchangeable repeats.
PERSISTENCE_REGRESSIONS = (
    ("test_workbench_material_baseline", "WORKBENCH_MATERIAL_BASELINE"),
    ("test_architectural_generator_ui", "ARCHITECTURAL_UI"),
    ("test_workbench_generator_discovery", "WB_GENERATOR_DISCOVERY"),
    ("test_paint_editor_history", "PAINT_EDITOR_HISTORY"),
    ("test_paint_editor_history-reopen", "PAINT_EDITOR_HISTORY"),
    ("test_workbench_canvas", "WORKBENCH_CANVAS"),
    ("test_workbench_canvas-reopen", "WORKBENCH_CANVAS"),
    ("test_explore001_generated_workbench", "EXPLORE001_RESULTS"),
    ("test_explore001_generated_workbench-reopen", "EXPLORE001_RESULTS"),
)


def group_has_live_processes(group):
    """Linux process groups can retain dead orphan zombies until init reaps them."""
    try:
        os.killpg(group, 0)
    except ProcessLookupError:
        return False
    if not sys.platform.startswith("linux"):
        return True
    for entry in Path("/proc").iterdir():
        if not entry.name.isdecimal():
            continue
        try:
            fields = (entry / "stat").read_text().rpartition(")")[2].split()
        except FileNotFoundError:
            continue
        if len(fields) >= 3 and int(fields[2]) == group and fields[0] not in ("Z", "X"):
            return True
    return False


def terminate_component(process, stream):
    """Retire only the process tree/group created for this component."""
    result = {"method": "taskkill-tree" if os.name == "nt" else "owned-process-group",
              "confirmed": False}
    try:
        if os.name == "nt":
            killed = subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                    stdout=stream, stderr=subprocess.STDOUT, timeout=30, check=False)
            result["taskkill_exit_code"] = killed.returncode
            process.wait(timeout=10)
            result["confirmed"] = killed.returncode == 0 and process.returncode is not None
        else:
            try:
                os.killpg(process.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                pass
            if group_has_live_processes(process.pid):
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
            process.wait(timeout=5)
            deadline = time.monotonic() + 3
            while group_has_live_processes(process.pid) and time.monotonic() < deadline:
                time.sleep(0.05)
            result["confirmed"] = not group_has_live_processes(process.pid)
    except (OSError, subprocess.TimeoutExpired, ValueError) as error:
        result["error"] = str(error)
    return result


def execute(command, log, *, timeout=21600):
    began = time.monotonic()
    result = {"argv": [str(item) for item in command], "exit_code": None,
              "timed_out": False, "cleanup_confirmed": True}
    with log.open("wb") as stream:
        try:
            ownership = ({"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt"
                         else {"start_new_session": True})
            process = subprocess.Popen(result["argv"], cwd=ROOT, stdout=stream,
                                       stderr=subprocess.STDOUT, **ownership)
            result["pid"] = process.pid
            try:
                result["exit_code"] = process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                result["timed_out"] = True
                result["termination"] = terminate_component(process, stream)
                result["cleanup_confirmed"] = result["termination"]["confirmed"]
                result["exit_code"] = process.poll()
        except OSError as error:
            result["launch_error"] = str(error)
    result.update(seconds=round(time.monotonic() - began, 3), log_sha256=custody.digest(log))
    return result


def plan(args, output):
    python = sys.executable
    installed = args.action == "extracted"
    save = [python, ROOT / "tools/ci/qualify_save_integrity_closure.py", "--source", args.expected_source,
            "--output", output / "persistence"]
    if installed:
        save += ["--engine", args.console, "--package-root", ROOT]
    else:
        save += ["--archive", args.archive]
        if args.baseline:
            save += ["--baseline", args.baseline]
    ergonomics = [python, ROOT / "tools/wb_ergonomics/qualification_maintenance.py", "run",
                  "--engine", args.engine, "--output", output / "ergonomics"]
    if installed:
        ergonomics += ["--package-root", ROOT, "--scope", "independent-extracted"]
    creative = [python, ROOT / "tools/ci/run_creative_workflow_003.py", "--godot", args.console]
    if installed:
        creative += ["--package"]
    return (
        ("persistence", save, "persistence/qualification.json", None),
        ("ergonomics", ergonomics, "ergonomics/qualification.json", None),
        ("creative-headless", creative + ["--output", output / "creative-headless"],
         "creative-headless/summary.json", None),
        ("creative-displayed", creative + ["--output", output / "creative-displayed", "--graphical",
         "--headless-summary", output / "creative-headless/summary.json"],
         "creative-displayed/summary.json", "creative-headless"),
    )


def persistence_populations(platform):
    faults = (["locked-target"] if platform == "windows" else
              ["RLIMIT_FSIZE-128-SIGXFSZ-ignored", "directory-permission-denied"])
    authored = [("shared-helper", "", "injected-and-native-boundaries")]
    for kind in ("ordinary", "generated", "project"):
        authored.append((kind, "", "real-writer-fresh-process-reload"))
        authored.extend((kind, fault, "real-os-failure") for fault in faults)
    authored += [
        ("helper", "locked-source-with-unlocked-destination" if platform == "windows"
         else "replacement-directory-permission-denied", "real-os-failure"),
        ("helper", "process-termination-before-commit", "real-process-termination"),
        ("helper", "", "real-concurrent-processes"),
    ]
    profile_faults = (["locked-target"] if platform == "windows" else
                      ["RLIMIT_FSIZE-buffered-tail-SIGXFSZ-ignored", "directory-permission-denied"])
    profiles = []
    for kind in ("worldgen", "material-lab", "transport", "water"):
        profiles += [(kind, "none", "real-public-caller"),
                     (kind, "invalid-input", "public-admission-refusal")]
        profiles.extend((kind, fault, "real-os-failure") for fault in profile_faults)
    return {"authored": authored, "profiles": profiles}


def original_log(directory, relative, expected=UNRECORDED_LOG):
    path = package_identity.declared_path(directory, relative)
    custody.need(path.is_file(), "Missing original process log: " + relative)
    if expected is not UNRECORDED_LOG:
        custody.need(isinstance(expected, str) and re.fullmatch(r"[0-9a-f]{64}", expected)
                     and custody.digest(path) == expected, "Original process log changed: " + relative)
    return path.read_text(encoding="utf-8", errors="replace")


def verify_matrix_logs(directory, value, profile=False):
    """Replay child payloads from originals, retaining intentional refusal results."""
    import run_workbench_save_qualification as authored
    import run_profile_save_qualification as profiles
    if isinstance(value, dict):
        if "log" in value:
            custody.need("log_sha256" in value and type(value.get("exit_code")) is int
                         and value["exit_code"] == 0, "Save child did not complete naturally")
            output = original_log(directory, value["log"], value["log_sha256"])
            if profile:
                custody.need(value.get("natural_completion") is True
                             and value.get("engine_error_detected") is False
                             and not profiles.ENGINE_ERRORS.search(output), "Profile child did not complete cleanly")
                marker = "PROFILE_SAVE_RESULT "
                matches = [line[len(marker):] for line in output.splitlines() if line.startswith(marker)]
                custody.need(len(matches) == 1, "Missing original profile completion")
                payload = json.loads(matches[0])
            else:
                payload = authored.Runner.decode(None, output)
            custody.need(isinstance(payload, dict) and all(value.get(key) == item for key, item in payload.items()),
                         "Original save child disagrees with its receipt")
        for item in value.values():
            verify_matrix_logs(directory, item, profile)
    elif isinstance(value, list):
        for item in value:
            verify_matrix_logs(directory, item, profile)


def verify_authored_rows(directory, rows, platform):
    import run_workbench_save_qualification as authored
    helper = authored.Runner.decode(None, original_log(directory, "injected-and-native-boundaries.log"),
                                    "FILE_TRANSACTION_RESULT ")
    custody.need(helper == rows[0].get("result") and type(helper.get("checks")) is int
                 and helper["checks"] > 0 and helper.get("failures") == [], "Helper boundary assertions differ")
    expected_faults = ["capability", "create", "write", "silent-truncate", "same-length-corruption",
                       "flush", "close", "verify", "replace", "cleanup"]
    expected_attempts = ["windows-success-first", "windows-move-5", "windows-move-32", "windows-move-33",
                         "windows-persistent-denial", "windows-other-move-refusal", "windows-identity-refusal",
                         "non-windows-no-retry"]
    custody.need([(row.get("kind"), row.get("fault", row.get("case"))) for row in helper.get("cases", [])]
                 == [("injected", fault) for fault in expected_faults]
                 + [("injected-native-attempt", case) for case in expected_attempts],
                 "Helper boundary population changed")
    for row in rows[1:]:
        kind, evidence = row["kind"], row["evidence_class"]
        if evidence in ("real-writer-fresh-process-reload", "real-os-failure"):
            before = row["before"]
            custody.need(not before["error"] and before["readable"], "Original valid save is missing")
            authored.Runner.payload_value(kind, before, initial=True)
            after = row["replacement"] if evidence == "real-writer-fresh-process-reload" else row["retry"]
            custody.need(not after["error"] and after["readable"]
                         and before["after_sha256"] != after["after_sha256"], "Save/retry did not replace complete bytes")
            authored.Runner.payload_value(kind, after, initial=False)
            if evidence == "real-os-failure":
                refused = row["refusal"]
                custody.need(bool(refused["error"]) and refused["readable"]
                             and before["after_sha256"] == refused["after_sha256"], "Refusal lost the old save")
                if kind == "helper":
                    filename = "helper-locked-source.log" if platform == "windows" else "helper-replace-permission-denied.log"
                    custody.need(authored.Runner.decode(None, original_log(directory, filename)) == refused,
                                 "Original replacement-boundary refusal differs")
        elif evidence == "real-process-termination":
            custody.need(type(row.get("exit_code")) is int and row["exit_code"] != 0
                         and row["before"]["after_sha256"] == row["after"]["after_sha256"]
                         and row["after"]["readable"] and not row["retry"]["error"]
                         and row["retry"]["readable"] and row["retry"]["value"] == "new",
                         "Interrupted writer preservation/retry differs")
            text = original_log(directory, "helper-process-termination.log")
            custody.need("SAVE_COMMIT_READY " in text and "WORKBENCH_SAVE_RESULT " not in text,
                         "Original interrupted writer did not stop at its commit gate")
        else:
            for side in ("first", "second"):
                payload = authored.Runner.decode(None, original_log(directory, "concurrent-" + side + ".log"))
                custody.need(payload == row[side] and not payload["error"]
                             and payload["transaction"].get("committed") is True,
                             "Concurrent writer did not commit complete bytes")
            custody.need(row["final"]["readable"] and row["final"]["value"] in ("first", "second"),
                         "Concurrent fresh reopen is incomplete")


def verify_profile_rows(rows):
    import run_profile_save_qualification as profiles
    for row in rows:
        profiles.Runner.success(row["before"], 7)
        after = row["replacement"] if row["fault"] == "none" else row["retry"]
        profiles.Runner.success(after, 8)
        custody.need(after["sha256"] != row["before"]["sha256"], "Profile replacement retained old bytes")
        if row["fault"] != "none":
            refused, before = row["refusal"], row["before"]
            custody.need(not refused["acknowledged"] and refused["loaded_value"] == 7
                         and refused["sha256"] == before["sha256"] and refused["bytes"] == before["bytes"],
                         "Profile refusal did not preserve previous bytes")
            custody.need(row["fault"] == "invalid-input" or "did not replace the previous file" in refused["status"],
                         "Profile storage refusal omitted preservation outcome")


def verify_persistence(receipt, identity, directory, console, platform, installed, runtime):
    system = "win32" if platform == "windows" else "linux"
    scope = "independent-extracted" if installed else "source"
    custody.need(receipt.get("host") == system and receipt.get("scope") == scope,
                 "Persistence platform or source/extracted scope differs")
    verify_persistence_regressions(receipt, directory)
    engine_sha = custody.digest(console)
    engine = receipt.get("engine", {})
    custody.need(engine.get("version") == custody.VERSION
                 and engine.get("console_sha256", engine.get("runtime_sha256")) == engine_sha,
                 "Persistence executed another engine")
    native = runtime[custody.NATIVE_MANIFEST[platform]]["sha256"]
    rapier = runtime["godot/addons/godot-rapier2d/runtime-provenance." + platform + ".json"]["sha256"]
    custody.need(receipt.get("runtime", {}).get("native_sha256") == native
                 and receipt["runtime"].get("rapier_sha256") == rapier, "Persistence runtime differs")
    imported = receipt.get("import", {})
    custody.need(imported.get("exit_code") == 0, "Persistence import did not complete")
    import_text = original_log(directory, "import.log", imported.get("sha256"))
    custody.need(not any(term in import_text for term in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script")),
                 "Original persistence import contains a script error")
    for name, population in persistence_populations(platform).items():
        location = directory / name
        matrix = json.loads((location / "report.json").read_bytes())
        custody.need(matrix == receipt.get(name), "Embedded save matrix differs from original: " + name)
        schema = "workbench-save-qualification-v1" if name == "authored" else "profile-save-qualification-v1"
        custody.need(matrix.get("schema") == schema and matrix.get("status") == "passed"
                     and matrix.get("completed") is True and not matrix.get("error")
                     and matrix.get("source_head") == identity["source_commit"]
                     and matrix.get("platform") == system and matrix.get("scope") == scope
                     and matrix.get("engine_version") == custody.VERSION and matrix.get("engine_sha256") == engine_sha,
                     "Save matrix identity, scope or completion differs: " + name)
        rows = matrix.get("cases", [])
        custody.need([(row.get("kind"), row.get("fault", ""), row.get("evidence_class")) for row in rows] == population,
                     "Save matrix population changed: " + name)
        inputs = matrix.get("input_sha256", {})
        custody.need(isinstance(inputs, dict) and bool(inputs), "Save matrix lacks source input identities")
        for path, expected in inputs.items():
            custody.need(custody.digest(package_identity.declared_path(ROOT, path)) == expected,
                         "Save matrix input changed: " + path)
        verify_matrix_logs(location, rows, profile=name == "profiles")
        if name == "authored":
            custody.need(matrix.get("native_sha256") == native, "Authored matrix native runtime differs")
            verify_authored_rows(location, rows, platform)
        else:
            verify_profile_rows(rows)


def verify_persistence_regressions(receipt, directory):
    import run_godot_regressions as regressions
    cases = receipt.get("cases", [])
    custody.need([row.get("name") for row in cases] == [name for name, _ in PERSISTENCE_REGRESSIONS],
                 "Persistence regression population changed")
    for row, (name, marker) in zip(cases, PERSISTENCE_REGRESSIONS):
        custody.need(row.get("status") == "passed" and row.get("natural_completion") is True
                     and type(row.get("returncode")) is int and row["returncode"] == 0
                     and not any(row.get(key) for key in ("diagnostic_error", "skip_messages", "timeout_kind", "launch_error")),
                     "Persistence regression did not complete naturally: " + name)
        text = original_log(directory, row["log"], row["log_sha256"])
        custody.need(not regressions.case_diagnostic_error(name, text, row["returncode"])
                     and not re.search(r"\bskipped\b|^\s*SKIP\b", text, re.I | re.M),
                     "Original regression log contains an error or skip: " + name)
        pattern = (r"^" + marker + r" (\d+) checks, (\d+) failures$" if marker == "WORKBENCH_CANVAS"
                   else r"^" + marker + r" checks=(\d+) failures=(\d+)(?: .*)?$")
        matches = re.findall(pattern, text, re.M)
        custody.need(len(matches) == 1 and int(matches[0][0]) > 0 and int(matches[0][1]) == 0,
                     "Original regression lacks its complete assertion footer: " + name)
        if marker in ("PAINT_EDITOR_HISTORY", "EXPLORE001_RESULTS"):
            custody.need("reopened=" + ("true" if name.endswith("-reopen") else "false") in text,
                         "Original regression used another reopen phase: " + name)


def completed_receipt(name, receipt, identity, *, directory, engine, console, platform, installed, runtime):
    custody.need(isinstance(receipt, dict) and isinstance(receipt.get("cases"), list) and bool(receipt["cases"]),
                 "Component has no executed population: " + name)
    custody.need(all(isinstance(row, dict) for row in receipt["cases"]), "Component cases are malformed: " + name)
    if name.startswith("creative-"):
        custody.need(isinstance(receipt.get("source"), dict), "Creative source identity is malformed")
    if name == "persistence":
        custody.need(receipt.get("status") == "passed" and receipt.get("completed") is True
                     and not receipt.get("errors"), "Persistence did not complete")
    elif name == "ergonomics":
        custody.need(receipt.get("passed") is True, "Ergonomics did not complete")
    else:
        custody.need(receipt.get("status") == "passed" and receipt.get("source", {}).get("clean") is True,
                     "Creative qualification did not complete on clean source")
    observed = receipt.get("source", {}) if name.startswith("creative-") else receipt
    keys = ("commit", "tree") if name.startswith("creative-") else ("source_commit", "source_tree")
    custody.need([observed.get(key) for key in keys] == [identity["source_commit"], identity["source_tree"]],
                 "Component source identity differs: " + name)
    scope = "independent-extracted" if installed else "source"
    if name == "persistence":
        verify_persistence(receipt, identity, directory, console, platform, installed, runtime)
    elif name == "ergonomics":
        import qualification_maintenance as ergonomics
        custody.need(receipt.get("platform") == platform and receipt.get("scope") == scope
                     and receipt.get("installed_package", False) == installed, "Ergonomics platform or scope differs")
        custody.need(ergonomics.verify(ROOT, engine, directory, installed=installed) == receipt,
                     "Original ergonomics receipt changed during verification")
        custody.need(receipt.get("runtime") == runtime, "Ergonomics runtime differs from cumulative source")
    else:
        import run_creative_workflow_003 as creative
        import report_creative_workflow_003 as evidence
        graphical = name == "creative-displayed"
        custody.need(receipt.get("platform") == platform and receipt.get("graphical") is graphical
                     and observed.get("kind") == ("extracted-package" if installed else "source"),
                     "Creative platform, display or source/extracted scope differs")
        replay, _logs = evidence.read_summary(directory / "summary.json", identity["source_commit"], identity["source_tree"])
        custody.need(receipt["runtime"]["engine_sha256"] == custody.digest(console), "Creative executed another engine")
        expected_payloads = {row["artifact"]: row["sha256"] for row in runtime.values()}
        custody.need(receipt["runtime"]["payloads"] == expected_payloads, "Creative runtime differs from cumulative source")
        if graphical:
            headless_path = directory.parent / "creative-headless/summary.json"
            headless_replay, _headless_logs = evidence.read_summary(headless_path, identity["source_commit"], identity["source_tree"])
            headless = json.loads(headless_path.read_bytes())
            creative.validate_cross_proof(headless, receipt, headless_replay["summary_sha256"])
        custody.need(replay["case_count"] == len(receipt["cases"]), "Creative original population differs")


def run(args):
    installed = args.action == "extracted"
    output = args.output.resolve()
    custody.need(not output.exists(), "Use a fresh cumulative evidence directory")
    custody.need(not installed or not output.is_relative_to(ROOT), "Keep extracted evidence outside the installation")
    custody.need(installed or args.archive is not None, "Source qualification requires the pinned engine archive")
    custody.need(not installed or args.baseline is None, "The baseline belongs to source qualification")
    who = custody.identity(ROOT, installed=installed)
    custody.need(who["source_commit"] == args.expected_source, "Selected source identity differs")
    if not installed:
        import run_creative_workflow_003 as creative
        clean = creative.source_identity(False, False)
        custody.need(clean.get("clean") is True and [clean.get(key) for key in ("commit", "tree")]
                     == [who["source_commit"], who["source_tree"]], "Cumulative source is not the selected clean checkout")
    if installed:
        package_identity.engine_identity(ROOT, args.engine)
        package_identity.engine_identity(ROOT, args.console)
    runtime = custody.runtime(ROOT, installed=installed)
    output.mkdir(parents=True)
    record = {"schema": "workbench-production-completion-002-v1", "programme": package_identity.PROGRAMME,
              **who, "scope": "independent-extracted" if installed else "source",
              "platform": custody.platform(), "runtime": runtime, "components": [], "passed": False,
              "physical_owner_acceptance": "pending", "netgraph": "excluded; separate performance hold"}
    destination = output / "cumulative-qualification.json"
    custody.write_json(destination, record)
    uncertain_cleanup = False
    for name, command, relative, prerequisite in plan(args, output):
        row = {"name": name, "receipt": relative, "passed": False}
        if uncertain_cleanup:
            row.update(status="blocked", reason="Prior component process-tree cleanup could not be confirmed")
        elif prerequisite and not any(item["name"] == prerequisite and item["passed"] for item in record["components"]):
            row.update(status="blocked", reason="Required native catalogue campaign did not pass")
        else:
            print("WORKBENCH_COMPONENT_BEGIN " + name, flush=True)
            row["process"] = execute(command, output / (name + ".log"))
            uncertain_cleanup = row["process"].get("cleanup_confirmed") is not True
            try:
                custody.need(row["process"]["exit_code"] == 0 and not row["process"]["timed_out"],
                             "Component process did not complete successfully")
                custody.need(not uncertain_cleanup, "Component cleanup could not be confirmed")
                receipt = json.loads((output / relative).read_bytes())
                completed_receipt(name, receipt, who, directory=output / Path(relative).parent,
                                  engine=args.engine, console=args.console, platform=record["platform"],
                                  installed=installed, runtime=runtime)
                row.update(passed=True, status="passed", receipt_sha256=custody.digest(output / relative),
                           cases=len(receipt["cases"]), original_evidence_replayed=True)
            except (ValueError, OSError, KeyError, TypeError, AttributeError, RuntimeError) as error:
                row.update(status="failed", reason=str(error))
            print("WORKBENCH_COMPONENT_END " + name + " " + row["status"], flush=True)
        record["components"].append(row)
        custody.write_json(destination, record)
    if installed:
        package_identity.verify(ROOT)
    record["passed"] = len(record["components"]) == 4 and all(row["passed"] for row in record["components"])
    custody.write_json(destination, record)
    return int(not record["passed"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("source", "extracted"))
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--engine", type=Path, required=True, help="Actual engine for PID-bound ergonomics")
    parser.add_argument("--console", type=Path, required=True, help="Console engine for retained creative qualification")
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    return run(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
