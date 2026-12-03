#!/usr/bin/env python3
"""Paired source-only retirement control; original actor population is unchanged."""
from __future__ import annotations
import argparse
from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
APPS = {
    "predecessor": ("3268316c8e4b971b65d6526596b5a47d53647481", "f7b4c4934155b24003d18dd02fc16d9dd7d8e849"),
    "repair": ("1abcdaca57e379736309e2fcfe579dd7d8f58d2c", "c2376b2d43b4797994caecb882b221860afcbe81"),
}
TOOLS_SOURCE = "d22128df5ee785d6b08e5515467a26228d8b7da1"
FIXTURE_SOURCE = "4239af72e7cbd491e587bed1e407ac63727e4e91"
FIXTURE_BLOB = "80df5792fc82457ed9156bbbe3d1440015f15fbe"
FIXTURE = "godot/tests/test_workbench_response_retirement.gd"
REQUEST = ".github/workbench-response-retirement-run.json"
BRANCH = "qualification/workbench-response-retirement-002"
SCHEMA = "workbench-response-retirement-paired-v1"
FAILURES = ["retirement_preserves_native_prepared_identity",
            "retirement_publishes_explicit_fresh_observation_receipt"]
ACTOR = ("actor-interaction", "test_workbench_actor_interaction.gd", "WB_ACTOR_SANDBOX_INTERACTION", None)
PINS = ("tools/wb_ergonomics/common.py", "tools/wb_ergonomics/qualification_maintenance.py",
        "tools/wb_ergonomics/setup_engine.py", "tools/pubpres_mainline/common.py",
        "godot/tests/test_workbench_actor_interaction.gd", "godot/tests/test_workbench_actor_composition.gd",
        "godot/tests/support/ci_execution_policy.json")
APP_INPUTS = ("godot/scripts/main.gd", "godot/scripts/simulation_worker.gd",
              "godot/scripts/physical_actor_session.gd", "godot/scripts/shared_workbench.gd", FIXTURE)
MARKER = "WB_RESPONSE_RETIREMENT "
IMPORT_SECONDS, PROCESS_SECONDS, PHASE_SECONDS = 300, 900, 300
ENGINE_BINARIES = {
    "linux": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
    "windows": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
}
TOOL_INPUTS = ("tools/ci/reuse_verified_lfs.py", "tools/ci/test_reuse_verified_lfs.py",
               "tools/wb_production/retirement.py", "tools/wb_production/test_retirement.py",
               "tools/wb_production/qualification.py")

def file_inventory(output):
    return {p.relative_to(output).as_posix(): digest(p) for p in sorted(output.rglob("*"))
            if p.is_file() and p.name not in ("qualification.json", "replay.json") and "profiles" not in p.parts}

def selected_engine(engine_record, common, witness):
    engine, console = Path(engine_record["engine"]), Path(engine_record["wrapper"])
    target = common.platform()
    need(engine_record["platform"] == target and engine_record["version"] == common.VERSION
         and digest(engine) == engine_record["engine_sha256"] == ENGINE_BINARIES[target]
         and digest(console) == witness.ENGINES[target], "Pinned engine differs")
    return engine, console


def need(value, message):
    if not value:
        raise ValueError(message)

def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def read(path):
    return json.loads(path.read_bytes())

def git(source, *args):
    return subprocess.check_output(["git", "-C", str(source), *args], timeout=300)

def identity(source):
    return {"source_commit": git(source, "rev-parse", "HEAD").decode().strip(),
            "source_tree": git(source, "rev-parse", "HEAD^{tree}").decode().strip()}

def modules(before, tools):
    sys.path.insert(0, str(before / "tools/wb_ergonomics"))
    import common
    import qualification_maintenance
    sys.path.insert(0, str(tools / "tools/wb_production"))
    import retirement
    return common, qualification_maintenance, retirement

@contextmanager
def isolated(environment):
    previous = dict(os.environ)
    try:
        os.environ.clear()
        os.environ.update(environment)
        yield
    finally:
        os.environ.clear()
        os.environ.update(previous)

def execute_owned(common, owner, command, log, profile, source, who, timeout, record):
    need(not record.get("ownership_uncertain"), "No new owned process after unconfirmed cleanup")
    with isolated(common.environment(source, profile, source_identity=who)):
        result = owner.execute(command, log, timeout=timeout)
    if result.get("cleanup_confirmed") is not True:
        record["ownership_uncertain"] = True
        record["ownership_uncertain_process"] = str(log)
    return result

def expected_before(text, process):
    need(process.get("exit_code") == 1 and process.get("timed_out") is False
         and process.get("cleanup_confirmed") is True, "Predecessor must complete naturally as the registered failed fixture")
    clean = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", text)
    forbidden = ("SCRIPT ERROR:", "Parse Error:", "Failed to load script", "ObjectDB instances leaked",
                 "resources still in use at exit", "RID allocations of type", "were leaked")
    need(not any(term in clean for term in forbidden), "Preparation/runtime/leak failure is not the predecessor counterexample")
    errors = [line.strip() for line in clean.splitlines() if "ERROR:" in line]
    need(sorted(errors) == sorted("ERROR: WB_RESPONSE_RETIREMENT_CHECK " + label for label in FAILURES),
         "Only the two preregistered assertion diagnostics are admitted")
    footers = [line[len(MARKER):] for line in clean.splitlines() if line.startswith(MARKER)]
    need(len(footers) == 1, "Exactly one original predecessor footer is required")
    data = json.loads(footers[0])
    need(data.get("schema") == "workbench-response-retirement-v1"
         and type(data.get("checks")) is int and data["checks"] == 23
         and data.get("failures") == FAILURES and data.get("headless") is True
         and data.get("normal_cleanup") is True, "Wrong predecessor assertion population or cleanup")
    observed = data.get("observations", {})
    need(observed.get("constructed_ordering") is True and observed.get("threaded_reproduction") is False
         and observed.get("same_native_sample_refused") is True, "Missing actual native duplicate-refusal control")
    retired = observed.get("retired", {})
    need(isinstance(retired, dict) and all(key in retired for key in
         ("native_tick", "revision", "world_generation", "physical_tick", "manual_steps",
          "session", "epoch", "offered_sample", "bridge_sample", "waiting_sample",
          "prepared_sample", "completed_sample", "native_failed", "worker_thread_started",
          "previous_revision", "response_usec")), "Missing actual native/RID owner observations")
    need(retired["native_failed"] is False and retired["worker_thread_started"] is False,
         "Wrong native health or scheduling scope")
    return data

def original_actor(text, process, location, source, original):
    need(process.get("exit_code") in (0, 1) and process.get("timed_out") is False
         and process.get("cleanup_confirmed") is True, "Original actor process did not finish naturally")
    lines = [line[len(ACTOR[2]) + 1:] for line in text.splitlines() if line.startswith(ACTOR[2] + " ")]
    need(len(lines) == 1, "Original actor footer is absent or duplicated")
    data = json.loads(lines[0])
    phases = data.get("phases", [])
    need(data.get("checks") == 92 and data.get("headless") is False and len(phases) == 6,
         "The original graphical 92-check/six-phase population is incomplete")
    prefix = "WB_ACTOR_REFUSAL_DIAGNOSTIC "
    traces = [json.loads(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]
    need(len(traces) == 1 and traces[0].get("trace", {}).get("capacity") == 16384
         and traces[0]["trace"].get("dropped") == 0 and traces[0]["trace"].get("events"),
         "The original bounded trace is absent or incomplete")
    passed, error = False, None
    try:
        need(process["exit_code"] == 0, "Original actor fixture returned a natural failure")
        need(original.summary(location, ACTOR, source) == data, "Original actor reader differs")
        need(phases[-1].get("label") == "accepted live paint and independent NPC progression"
             and phases[-1].get("requested_rapier_ticks") == 12
             and phases[-1].get("native_ticks", -1) >= 11 and phases[-1].get("rapier_ticks", -1) >= 12
             and all(phase.get("passed") is True for phase in phases), "Original coupled progression is incomplete")
        passed = True
    except (ValueError, KeyError, TypeError) as failure:
        error = str(failure)
    return {"original": data, "diagnostic_receipts": traces, "original_case_passed": passed, "original_error": error}

def sources(args):
    return {"predecessor": args.before.resolve(), "repair": args.after.resolve()}

def inputs(source):
    return {path: digest(source / path) for path in (*PINS, *APP_INPUTS)}

def preflight(args):
    output = args.output.resolve()
    need(not output.exists(), "Use a fresh paired evidence directory")
    output.mkdir(parents=True)
    roots, tools = sources(args), args.tools.resolve()
    record = {"schema": SCHEMA, "scope": "paired-source-diagnostic-only", "whole_b_admission": False,
              "physical_owner_acceptance": False, "passed": False, "tests": [],
              "dispatcher": identity(ROOT), "packaging_tools": identity(tools),
              "producer": {key: os.environ.get(key, "") for key in ("GITHUB_SHA", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT", "GITHUB_JOB")}}
    try:
        request = read(ROOT / REQUEST)
        need(request == {"schema": SCHEMA, "run_epoch": 2, "disposition": "Draft/HOLD"}, "Unrecognized paired activation")
        if os.environ.get("GITHUB_ACTIONS") == "true":
            need(os.environ.get("GITHUB_SHA") == record["dispatcher"]["source_commit"]
                 and os.environ.get("GITHUB_REF") == "refs/heads/" + BRANCH
                 and os.environ.get("GITHUB_EVENT_NAME") == "push", "Foreign dispatcher event/source")
        need(record["packaging_tools"]["source_commit"] == TOOLS_SOURCE, "Packaging/reader test source differs")
        record["tools_input_sha256"] = {path: digest(tools / path) for path in TOOL_INPUTS}
        need(not git(tools, "diff", "--name-only", "HEAD").strip(), "Packaging/reader checkout changed")
        need(os.environ.get("CYBERSAND_CI_WATCHDOG_SCALE", "") in ("", "1", "1.0"), "Original phase scaling changed")
        for arm, source in roots.items():
            need(identity(source) == dict(zip(("source_commit", "source_tree"), APPS[arm])), "Pinned application differs: " + arm)
            need(not git(source, "diff", "--name-only", "HEAD").strip(), "Dirty application checkout")
        changed = git(roots["repair"], "diff", "--name-only", APPS["predecessor"][0], APPS["repair"][0]).decode().splitlines()
        need(set(changed) == {"godot/scripts/main.gd", "godot/scripts/simulation_worker.gd"}, "Repair imports unrelated source changes")
        fixture = git(roots["predecessor"], "show", FIXTURE_SOURCE + ":" + FIXTURE)
        need(git(roots["predecessor"], "rev-parse", FIXTURE_SOURCE + ":" + FIXTURE).decode().strip() == FIXTURE_BLOB,
             "Fixture overlay Git object differs")
        record["fixture_overlay"] = {"source_commit": FIXTURE_SOURCE, "git_blob": FIXTURE_BLOB,
                                      "path": FIXTURE, "sha256": hashlib.sha256(fixture).hexdigest()}
        record["sources"] = {}
        for arm, source in roots.items():
            for path in PINS:
                need((source / path).read_bytes() == git(source, "show", APPS["predecessor"][0] + ":" + path),
                     "Original actor/helper contract changed: " + path)
            target = source / FIXTURE
            need(not target.exists() or target.read_bytes() == fixture, "Existing witness differs from declared overlay")
            target.write_bytes(fixture)
            need(read(source / "godot/tests/support/ci_execution_policy.json")["watchdogs"]["operation_seconds"] == 300,
                 "Original 300-second actor phase changed")
            record["sources"][arm] = {**identity(source), "input_sha256": inputs(source)}
        common, original, witness = modules(roots["predecessor"], tools)
        need([case for case in original.CASES if case[0] == ACTOR[0]] == [ACTOR], "Original actor case contract changed")
        policy_log = output / "provider-policy.log"
        policy_command = [sys.executable, str(ROOT / "tools/ci/check_ci_provider_policy.py")]
        policy = witness.owner.execute(policy_command, policy_log, timeout=300)
        record["provider_policy"] = {"process": policy, "checker_sha256": digest(ROOT / "tools/ci/check_ci_provider_policy.py")}
        need(policy["exit_code"] == 0 and policy["timed_out"] is False and policy["cleanup_confirmed"] is True
             and read(policy_log)["status"] == "passed", "Required hosted CI provider-policy preflight failed")
        tests = (("git-lfs", [sys.executable, str(tools / "tools/ci/test_reuse_verified_lfs.py")], 3),
                 ("retirement-reader", [sys.executable, "-m", "unittest", "discover", "-s", str(tools / "tools/wb_production"), "-p", "test_retirement.py"], 3),
                 ("paired-reader", [sys.executable, "-m", "unittest", "discover", "-s", str(ROOT / "tools/wb_ergonomics"), "-p", "test_response_retirement_pair.py"], 5))
        for name, command, count in tests:
            log = output / (name + ".log")
            process = witness.owner.execute(command, log, timeout=300)
            text = log.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
            row = {"name": name, "expected_tests": count, "process": process, "log_sha256": digest(log)}
            record["tests"].append(row)
            need(process["exit_code"] == 0 and not process["timed_out"] and process["cleanup_confirmed"]
                 and re.search(r"(?m)^Ran " + str(count) + r" tests in ", text) and "\nOK\n" in text,
                 "Preflight test population failed: " + name)
        record["passed"] = True
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        record["error"] = str(error)
    write(output / "preflight.json", record)
    print("WB_RETIREMENT_PREFLIGHT " + json.dumps({"passed": record["passed"], "error": record.get("error")}), flush=True)
    return int(not record["passed"])

def run(args):
    output, tools, roots = args.output.resolve(), args.tools.resolve(), sources(args)
    pre = read(output / "preflight.json")
    need(pre.get("passed") is True, "Preflight did not qualify")
    common, original, witness = modules(roots["predecessor"], tools)
    engine_record = read(args.engine_record.resolve())
    engine, console = selected_engine(engine_record, common, witness)
    record = {"schema": SCHEMA, "scope": "paired-source-diagnostic-only", "whole_b_admission": False,
              "physical_owner_acceptance": False, "preflight_sha256": digest(output / "preflight.json"),
              "engine": engine_record, "engine_console_sha256": digest(console), "arms": [], "passed": False,
              "process_seconds": PROCESS_SECONDS, "import_seconds": IMPORT_SECONDS, "actor_phase_seconds": PHASE_SECONDS}
    for arm, source in roots.items():
        location = output / arm
        location.mkdir(exist_ok=False)
        row = {"arm": arm, "source": identity(source), "cases": [], "passed": False}
        record["arms"].append(row)
        if record.get("ownership_uncertain"):
            row["error"] = "Blocked: previous owned engine process was not confirmed retired"
            write(output / "qualification.json", record)
            continue
        try:
            need(row["source"] == {key: pre["sources"][arm][key] for key in ("source_commit", "source_tree")}
                 and inputs(source) == pre["sources"][arm]["input_sha256"], "Selected app/overlay changed")
            row["runtime"] = common.runtime(source, common.platform())
            need(not record["arms"][:-1] or row["runtime"] == record["arms"][0]["runtime"], "Before/after runtimes differ")
            def execute(command, log, profile, timeout):
                return execute_owned(common, witness.owner, command, log, profile, source,
                                     row["source"], timeout, record)
            row["import"] = execute(common.engine_flags(console, source, graphical=False) + ["--editor", "--quit"],
                                    location / "import.log", location / "profiles/import", IMPORT_SECONDS)
            import_text = (location / "import.log").read_text(encoding="utf-8", errors="replace")
            need(row["import"]["exit_code"] == 0 and not row["import"]["timed_out"]
                 and row["import"]["cleanup_confirmed"]
                 and not any(term in import_text for term in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script")),
                 "Source/overlay import failed; not a baseline counterexample")
            for kind in ("witness", "original-actor"):
                case = {"name": kind, "validated": False}
                row["cases"].append(case)
                folder = location / kind
                folder.mkdir()
                if record.get("ownership_uncertain"):
                    case["error"] = "Blocked: previous owned engine process was not confirmed retired"
                    write(output / "qualification.json", record)
                    continue
                try:
                    script = Path(FIXTURE).name if kind == "witness" else ACTOR[1]
                    command = common.engine_flags(console if kind == "witness" else engine, source, graphical=kind != "witness")
                    command += ["--script", "res://tests/" + script]
                    if kind == "original-actor": command += ["--", "--wb-evidence=" + str(folder)]
                    case["script_sha256"] = digest(source / "godot/tests" / script)
                    case["process"] = execute(command, folder / "process.log", location / "profiles" / kind, PROCESS_SECONDS)
                    text = (folder / "process.log").read_text(encoding="utf-8", errors="replace")
                    if kind == "witness":
                        case["original"] = expected_before(text, case["process"]) if arm == "predecessor" else witness.read_original(text, case["process"])
                        case["fixture_passed"] = arm == "repair"
                        case["expected_counterexample"] = arm == "predecessor"
                    else:
                        case.update(original_actor(text, case["process"], folder, source, original))
                        need(arm == "predecessor" or case["original_case_passed"], "Repaired original actor case failed")
                    case["validated"] = True
                except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
                    case["error"] = str(error)
                write(output / "qualification.json", record)
            need(all(case["validated"] for case in row["cases"]), "One required case was not adjudicated")
            need(identity(source) == row["source"] and inputs(source) == pre["sources"][arm]["input_sha256"]
                 and common.runtime(source, common.platform()) == row["runtime"], "Source/runtime drift after cases")
            row["passed"] = True
        except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
            row["error"] = str(error)
        write(output / "qualification.json", record)
    selected_engine(engine_record, common, witness)
    need(identity(tools) == pre["packaging_tools"]
         and {path: digest(tools / path) for path in TOOL_INPUTS} == pre["tools_input_sha256"],
         "Packaging/reader tools drifted during execution")
    record["passed"] = len(record["arms"]) == 2 and all(row["passed"] for row in record["arms"])
    record["files_sha256"] = file_inventory(output)
    write(output / "qualification.json", record)
    print("WB_RETIREMENT_PAIRED " + json.dumps({"passed": record["passed"], "arms": [{k: row.get(k) for k in ("arm", "passed", "error")} for row in record["arms"]]}), flush=True)
    return int(not record["passed"])

def replay(args):
    output, roots = args.output.resolve(), sources(args)
    pre, record = read(output / "preflight.json"), read(output / "qualification.json")
    tools = args.tools.resolve()
    common, original, witness = modules(roots["predecessor"], tools)
    need(identity(ROOT) == pre["dispatcher"] and identity(tools) == pre["packaging_tools"]
         and pre["packaging_tools"]["source_commit"] == TOOLS_SOURCE
         and {path: digest(tools / path) for path in TOOL_INPUTS} == pre["tools_input_sha256"],
         "Dispatcher or packaging/reader source differs")
    engine, console = selected_engine(record["engine"], common, witness)
    need(record["engine_console_sha256"] == digest(console), "Recorded engine console differs")
    need(record["schema"] == SCHEMA and record["preflight_sha256"] == digest(output / "preflight.json")
         and pre["passed"] is True and record["passed"] is True
         and not record.get("ownership_uncertain"), "Incomplete or unretired paired attempt")
    need([record[k] for k in ("process_seconds", "import_seconds", "actor_phase_seconds")] == [900, 300, 300],
         "Original process/phase bounds changed")
    need(file_inventory(output) == record["files_sha256"], "Original paired inventory or bytes changed")
    need([row["arm"] for row in record["arms"]] == ["predecessor", "repair"], "Wrong source population")
    for row in record["arms"]:
        source, arm = roots[row["arm"]], row["arm"]
        need(identity(source) == row["source"] == dict(zip(("source_commit", "source_tree"), APPS[arm]))
             and inputs(source) == pre["sources"][arm]["input_sha256"]
             and common.runtime(source, common.platform()) == row["runtime"]
             and row["runtime"] == record["arms"][0]["runtime"], "Replayed source/runtime differs")
        imported = row["import"]
        import_log = output / arm / "import.log"
        need(imported["argv"] == common.engine_flags(console, source, graphical=False) + ["--editor", "--quit"]
             and imported["exit_code"] == 0 and imported["timed_out"] is False
             and imported["cleanup_confirmed"] is True and imported["log_sha256"] == digest(import_log),
             "Original import process or command differs")
        need(not any(term in import_log.read_text(encoding="utf-8", errors="replace")
                     for term in ("SCRIPT ERROR:", "Parse Error:", "Failed to load script")),
             "Original import contains a startup error")
        need([case["name"] for case in row["cases"]] == ["witness", "original-actor"], "Wrong case population")
        for case in row["cases"]:
            folder = output / arm / case["name"]
            text = (folder / "process.log").read_text(encoding="utf-8", errors="replace")
            need(digest(folder / "process.log") == case["process"]["log_sha256"], "Original process log changed")
            script = Path(FIXTURE).name if case["name"] == "witness" else ACTOR[1]
            expected = common.engine_flags(console if case["name"] == "witness" else engine, source,
                                           graphical=case["name"] != "witness")
            expected += ["--script", "res://tests/" + script]
            if case["name"] == "original-actor": expected += ["--", "--wb-evidence=" + str(folder)]
            need(case["process"]["argv"] == expected
                 and case["script_sha256"] == digest(source / "godot/tests" / script),
                 "Executed fixture command or bytes differ")
            if case["name"] == "witness":
                value = expected_before(text, case["process"]) if arm == "predecessor" else witness.read_original(text, case["process"])
                need(value == case["original"], "Original witness footer changed")
            else:
                value = original_actor(text, case["process"], folder, source, original)
                need(all(case[key] == item for key, item in value.items()), "Original actor reader changed")
                need(arm == "predecessor" or value["original_case_passed"], "Repaired original actor failed")
    result = {"schema": SCHEMA, "passed": True, "qualification_sha256": digest(output / "qualification.json"),
              "scope": "strict-replay-of-paired-source-controls", "whole_b_admission": False}
    write(output / "replay.json", result)
    print("WB_RETIREMENT_PAIRED_REPLAY " + json.dumps(result), flush=True)
    return 0

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("preflight", "run", "replay"))
    parser.add_argument("--before", type=Path, required=True)
    parser.add_argument("--after", type=Path, required=True)
    parser.add_argument("--tools", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--engine-record", type=Path)
    args = parser.parse_args()
    try:
        return {"preflight": preflight, "run": run, "replay": replay}[args.action](args)
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print("WB_RETIREMENT_PAIRED_REFUSED " + str(error), flush=True)
        return 1

if __name__ == "__main__":
    raise SystemExit(main())
