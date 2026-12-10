#!/usr/bin/env python3
"""Run the exact affected original population against a genuine 006B runtime.

This is a targeted qualification component, never a replacement full campaign.
Case bodies, flags, watchdogs, process cleanup and original readbacks are reused.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/ci"))
sys.path.insert(0, str(ROOT / "tools/admission_003/completion_002/qualification"))
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from isolated_cli import fresh_environment

PROFILE = Path(__file__).with_name("qualification_windows_profile.json")
BRIDGE = Path(__file__).with_name("scheduler_bridge_contract.gd")
OWNER_CONTRACT = Path(__file__).with_name("scheduler_owner_policy_contract.gd")
MODES = ("published_poll", "native_inner_poll", "interruptible_sliced_deadline", "interruptible_remaining_deadline")
OWNER_POLICIES = ("normal", "owner_plus_one")
GROUPS = ("owner-step", "wave-liquid", "mechanical-coupling", "publication-lockstep")
LINUX_GODOT_SHA256 = "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75"
LINUX_RAPIER_SHA256 = "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e"
BASELINE = "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f"


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON field: "+key)
        result[key] = value
    return result


def load_population(group):
    profile = json.loads(PROFILE.read_bytes(), object_pairs_hook=unique)
    require(profile["schema"] == "cybersand.006b.original-targeted-windows-profile.v1"
            and profile["application_baseline"] == BASELINE and profile["case_count"] == 18
            and profile["full_campaign"] is False, "wrong original targeted profile")
    groups = profile["groups"]
    require(len(groups) == 4 and {g["name"] for g in groups} == set(GROUPS), "targeted group inventory")
    names = [row["name"] for g in groups for row in g["cases"]]
    require(len(names) == 18 and len(set(names)) == 18, "original population duplicated or incomplete")
    policy = runner.execution_policy.identity()
    require(policy["scale"] == 1 and policy["watchdogs"] == profile["execution_policy"]["watchdogs"],
            "original literal watchdog policy changed")
    discovered = runner.discover_cases()
    inventory = {c.name:c for c in discovered}
    require(len(inventory) == len(discovered), "duplicate registered case")
    rows = next(g["cases"] for g in groups if g["name"] == group)
    selected = []
    identities = {}
    for row in (r for g in groups for r in g["cases"]):
        case = inventory[row["name"]]
        require(list(case.flags) == row["flags"] and case.timeout == row["timeout_seconds"]
                and case.requires_display == row["requires_display"], "original case descriptor changed: "+case.name)
        fixture = ROOT / row["original_fixture_path"]
        raw = fixture.read_bytes()
        require(hashlib.sha256(raw.replace(b"\r\n", b"\n")).hexdigest() == row["original_fixture_sha256"],
                "original case body changed: "+case.name)
        identities[case.name] = {"checkout_sha256":hashlib.sha256(raw).hexdigest(),
                                "original_lf_sha256":row["original_fixture_sha256"]}
    for row in rows:
        case = inventory[row["name"]]
        require(windows.runner.architecture_context.windows_applicable(case), "targeted case is not portable")
        selected.append(case)
    return profile, selected, identities, len(discovered)


def read_bridge(log, mode, target_platform):
    prefix = "ADMISSION_006B_BRIDGE_CONTRACT_RESULT "
    rows = [json.loads(line[len(prefix):], object_pairs_hook=unique) for line in log.read_text(errors="replace").splitlines()
            if line.startswith(prefix)]
    require(len(rows) == 1, "one genuine bridge result required")
    result = rows[0]
    require(result["schema"] == "cybersand.006b.native-cadence-bridge-contract.v1"
            and type(result["checks"]) is int and result["checks"] > 0 and result["failures"] == [],
            "actual bridge preflight failed")
    require(result["platform"] == ("Windows" if target_platform == "windows" else "Linux")
            and result["engine"] == "4.7-stable (official)", "actual bridge engine/platform differs")
    require(type(result["observations"]) is list and len(result["observations"]) == 14
            and len({r["label"] for r in result["observations"]}) == 14,
            "both complete actual bridge path populations are required")
    policy = result["worker_policy"]
    remaining = mode == "interruptible_remaining_deadline"
    require(policy["mode"] == policy["requested_mode"] == mode and policy["binding_available"] is True
            and policy["instance_available"] is (mode != "published_poll")
            and policy["slice_usec"] == (16667 if remaining else 250)
            and policy.get("clip_final_slice", False) is remaining,
            "actual worker did not select requested candidate policy")
    require(mode not in ("interruptible_sliced_deadline", "interruptible_remaining_deadline")
            or policy["deadline_wait_available"] is True,
            "event wait capability unavailable")
    return result


def read_owner_contract(log, owner_policy, target_platform):
    prefix = "ADMISSION_006B_OWNER_POLICY_CONTRACT_RESULT "
    rows = [json.loads(line[len(prefix):], object_pairs_hook=unique)
            for line in log.read_text(errors="replace").splitlines() if line.startswith(prefix)]
    require(len(rows) == 1, "one actual owner-policy contract result required")
    result = rows[0]
    require(result["schema"] == "cybersand.006b.owner-policy-contract.v1"
            and type(result["checks"]) is int and result["checks"] > 0 and result["failures"] == [],
            "actual owner-policy contract failed")
    require(result["expected_owner_policy"] == owner_policy
            and result["platform"] == ("Windows" if target_platform == "windows" else "Linux")
            and result["engine"] == "4.7-stable (official)", "owner-policy selector/platform/engine differs")
    labels = [row["label"] for row in result["records"]]
    require(len(labels) == len(set(labels)) == 9 and set(labels) == {
        "main_refusal", "direct_owner", "first_original_exit", "first_original_exit_restart",
        "second_original_exit", "inline_main_body", "mechanical_refusal_restart",
        "mechanical_success_join", "remaining_clipped_wait"}, "owner-policy lifecycle population incomplete")
    values = {row["label"]:row["value"] for row in result["records"]}
    require(values["main_refusal"]["main_thread_refused"] is True
            and values["main_refusal"]["apply_called"] is False, "Main policy refusal absent")
    for label in ("first_original_exit", "first_original_exit_restart", "second_original_exit",
                  "mechanical_refusal_restart", "mechanical_success_join"):
        value = values[label]
        require(value["requested"] == owner_policy and value["phase"] == "finished"
                and value["effective"] == "normal", "joined original owner scope unresolved")
        if owner_policy == "owner_plus_one" and target_platform == "windows":
            native = value["native"]
            require(native["entered"] is True and native["restore_verified"] is True
                    and native["handle_closed"] is True and native["restore_required"] is False,
                    "actual Windows owner-policy restoration missing")
    return result


def main(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "qualification.json"
    started = time.monotonic()
    report = {"schema":"cybersand.006b.original-targeted-application.v1", "status":"running", "completed":False,
        "full_regression_qualification":False, "original_mature_qualification":False,
        "scope":"One disjoint group of18 original affected cases under an explicit candidate mode; bridge preflight is additional.",
        "requested_platform":args.platform, "requested_mode":args.mode,
        "requested_owner_policy":args.owner_policy, "group":args.group,
        "platform":platform.platform(), "python_version":platform.python_version(),
        "run_id":os.environ.get("GITHUB_RUN_ID"), "run_attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
        "runner_sha256":sha(__file__), "profile_sha256":sha(PROFILE), "results":[], "errors":[],
        "log_sha256":{}, "executed_case_count":0}
    def save():
        runner.write_json(receipt, report)
    save()
    try:
        require((args.platform == "windows" and sys.platform == "win32") or
                (args.platform == "linux" and sys.platform.startswith("linux")), "actual execution platform differs")
        require(re.fullmatch(r"[0-9a-f]{40}", args.expected_source) is not None, "exact application source required")
        profile, selected, fixtures, registry_count = load_population(args.group)
        report.update(assigned_cases=[c.name for c in selected], original_population_count=18,
                      original_registry_population=registry_count, original_fixture_identities=fixtures,
                      case_plan=[runner.case_dict(c) for c in selected])
        budget = runner.scheduling.ExecutionBudget(args.execution_seconds, started=started)
        report["execution_budget"] = budget.metadata()
        with windows.metadata_budget():
            source = windows.git(ROOT, "rev-parse", "HEAD").decode().strip()
            require(source == args.expected_source, "application checkout differs from expected source")
            report.update(source_commit=source, source_tree=windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip())
            if args.platform == "windows":
                require(args.godot_archive is not None and args.native_candidate is not None, "Windows genuine artifact and engine archive required")
                report.update(windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve()))
                shutil.copyfile(args.native_candidate / "candidate-provenance.json", output / "candidate-provenance.json")
                godot, report["godot_identity"] = windows.prepare_godot(args.godot_archive.resolve())
                native_sha = report["cybersand_runtime"]["sha256"]
                runtime_paths = (windows.NATIVE, windows.RAPIER)
            else:
                require(args.godot is not None and args.runtime_artifact is not None, "Linux genuine runtime artifact and pinned engine required")
                godot = args.godot.resolve(strict=True)
                require(sha(godot) == LINUX_GODOT_SHA256, "exact official Linux Godot binary differs")
                version = subprocess.check_output([str(godot), "--version"], text=True, timeout=windows.metadata_remaining()).strip()
                require(version == windows.GODOT_VERSION, "original Godot version differs")
                report["godot_identity"] = {"version":version, "runtime_sha256":sha(godot)}
                native, rapier = runner.runtime_paths()
                runtime = runner.verify_source_built_runtime(args.runtime_artifact, source, native, rapier)
                require(runtime["rapier_sha256"] == LINUX_RAPIER_SHA256, "original retained Linux Rapier differs")
                report["runtime_qualification"] = runtime
                for name in ("source-sha.txt", "runtime.sha256"):
                    shutil.copyfile(args.runtime_artifact / name, output / name)
                native_sha = runtime["native_sha256"]
                runtime_paths = (native.relative_to(ROOT).as_posix(), rapier.relative_to(ROOT).as_posix())
            require(BRIDGE.is_file(), "actual binding preflight source is missing")
            report["bridge_sha256"] = sha(BRIDGE)
            require(OWNER_CONTRACT.is_file(), "actual owner-policy contract source is missing")
            report["owner_contract_sha256"] = sha(OWNER_CONTRACT)
            report["original_supervisor_sha256"] = sha(ROOT / "tools/ci/run_godot_regressions.py")
            windows.git(ROOT, "diff", "--exit-code", "HEAD", "--", *windows.INPUT_SCOPES,
                        ":!godot/.godot", *[":!"+p for p in runtime_paths])
            report["tested_inputs"] = windows.tested_inputs(ROOT)
            report["native_input_sha256"] = {p:hashlib.sha256((ROOT/p).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
                                             for p in sorted(windows.native_input_paths(ROOT))}
        clean = {k:v for k,v in os.environ.items() if not k.startswith(("CYBERSAND_", "MEGAFLORA_"))}
        clean.update(CYBERSAND_SOURCE_REVISION=source, CYBERSAND_CI_WATCHDOG_SCALE="1",
                     CYBERSAND_NATIVE_CADENCE_MODE=args.mode,
                     CYBERSAND_NATIVE_OWNER_POLICY=args.owner_policy, GODOT_SILENCE_ROOT_WARNING="1")
        clean.update(runner.native_qualification_environment(native_sha, source))
        import_case = runner.Case("import", ("--editor", "--quit"), 1200.0, 3.0)
        bridge_case = runner.Case("native_cadence_bridge_contract", ("--script", str(BRIDGE), "--",
            "--006b-expected-mode="+args.mode), runner.execution_policy.watchdog_seconds("operation_seconds"), 1.0)
        owner_case = runner.Case("native_owner_policy_contract", ("--script", str(OWNER_CONTRACT), "--",
            "--006b-expected-owner-policy="+args.owner_policy), runner.execution_policy.watchdog_seconds("operation_seconds"), 1.0)
        cases = [(import_case,"preflight"), (bridge_case,"preflight"), (owner_case,"preflight")] + [(c,"case") for c in selected]
        for index, (case, role) in enumerate(cases):
            pending = [c for c,r in cases[index:] if r == "case"]
            if not runner.admit_case(budget, case, report, pending, receipt, readback=role == "case"):
                break
            case_dir = output / f"{index:02d}-{case.name}"
            case_dir.mkdir()
            environment = fresh_environment(output / "profiles", f"{index:02d}-{case.name}", clean)
            record, failed = runner.run_case(str(godot), case, case_dir, role, env=environment)
            record["evidence_directory"] = case_dir.relative_to(output).as_posix()
            record["requested_cadence_mode"] = args.mode
            record["requested_owner_policy"] = args.owner_policy
            report["results"].append(record)
            report["executed_case_count"] = sum(r["role"] == "case" for r in report["results"])
            report["log_sha256"][(case_dir / record["log"]).relative_to(output).as_posix()] = sha(case_dir / record["log"])
            save()
            if case.name == bridge_case.name and not failed:
                report["actual_bridge_preflight"] = read_bridge(case_dir / record["log"], args.mode, args.platform)
            if case.name == owner_case.name and not failed:
                report["actual_owner_policy_preflight"] = read_owner_contract(case_dir / record["log"], args.owner_policy, args.platform)
            if failed and role == "preflight":
                runner.mark_incomplete(report, selected, reason="preflight_failed")
                break
        with windows.metadata_budget():
            after = windows.tested_inputs(ROOT)
            report["source_drift"] = sorted(p for p in report["tested_inputs"].keys() | after.keys()
                                           if report["tested_inputs"].get(p) != after.get(p))
            require(not report["source_drift"], "tested source/runtime changed during execution")
            require(sha(BRIDGE) == report["bridge_sha256"] and sha(PROFILE) == report["profile_sha256"]
                    and sha(OWNER_CONTRACT) == report["owner_contract_sha256"]
                    and sha(__file__) == report["runner_sha256"], "qualification apparatus changed during execution")
        actual = Counter(r["name"] for r in report["results"] if r["role"] == "case")
        report["completed"] = actual == Counter(c.name for c in selected) and len(report["results"]) == len(cases)
        require(budget.remaining() >= budget.terminal_reserve, "terminal evidence allowance exhausted")
        report["status"] = "passed" if report["completed"] and all(r["status"] == "passed" for r in report["results"]) else "failed"
    except (OSError, RuntimeError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__+": "+str(error))
    observed = {r["name"] for r in report["results"] if r["role"] == "case"}
    report["incomplete_cases"] = [name for name in report.get("assigned_cases", []) if name not in observed]
    report["seconds"] = round(time.monotonic()-started, 3)
    save()
    print(json.dumps({"status":report["status"], "group":args.group, "mode":args.mode,
                      "executed_case_count":report["executed_case_count"], "errors":report["errors"]}), flush=True)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--platform", choices=("windows", "linux"), required=True)
    parser.add_argument("--group", choices=GROUPS, required=True)
    parser.add_argument("--mode", choices=MODES, required=True)
    parser.add_argument("--owner-policy", choices=OWNER_POLICIES, default="normal")
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--native-candidate", type=Path)
    parser.add_argument("--runtime-artifact", type=Path)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--execution-seconds", type=float)
    raise SystemExit(main(parser.parse_args()))
