#!/usr/bin/env python3
"""Execute actual owner-observer lifecycles from a verified installation.

The shipped CMD is executed separately. This additive gate exercises the same
immutable observer's menu/F2 replacement and close contracts with its installed
runtime. It supplies no fabricated Git identity or physical acceptance.
"""
from __future__ import annotations
import argparse
import contextlib
import json
import os
from pathlib import Path
import sys
import package_identity

ROOT = Path(__file__).resolve().parents[2]
NAMES = ("test_art_owner_evaluator_sessions", "test_art_owner_evaluator_transition_close",
         "test_art_owner_evaluator_early_close")
PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def validate_results(rows):
    require([row.get("name") for row in rows] == list(NAMES),
            "Installed owner lifecycle population is incomplete or reordered")
    for row in rows:
        require(row.get("status") == "passed" and row.get("natural_completion") is True
                and type(row.get("returncode")) is int and row["returncode"] == 0
                and row.get("timeout_kind") is None and row.get("launch_error") is None
                and row.get("diagnostic_error") is False and row.get("skip_messages") == []
                and row.get("runner_refused") is False,
                "Installed owner lifecycle did not complete naturally: " + row["name"])
        require(row.get("requires_display") is (row["name"] != NAMES[2]),
                "Installed owner lifecycle display contract changed: " + row["name"])


def readback_originals(runner, rows, output):
    for row in rows:
        require(row.get("log") == row["name"] + ".log", "Original owner log identity changed")
        path = package_identity.declared_path(output, row["log"])
        require(package_identity.digest(path) == row.get("log_sha256"),
                "Original owner process log changed: " + row["name"])
        require(not runner.case_diagnostic_error(row["name"], path.read_text(encoding="utf-8-sig"),
                                                row["returncode"]),
                "Original owner completion receipt was refused: " + row["name"])


def launcher_receipts(folder, source):
    result = json.loads((folder / "installed-result.json").read_bytes())
    execution = json.loads((folder / "installed-execution.json").read_bytes())
    timing = json.loads((folder / "art-responsiveness.json").read_bytes())
    require(result.get("status") == "passed" and result.get("actual_launcher") is True
            and result.get("source_commit") == source and result.get("display") not in (None, "", "headless")
            and result.get("automatic_model_requests") is False,
            "Actual shipped CMD qualification is missing or belongs to another source")
    require(type(execution.get("exit_code")) is int and execution["exit_code"] == 0
            and execution.get("timed_out") is False
            and execution.get("launcher_working_directory_outside_package") is True,
            "Actual shipped CMD did not complete naturally from an external caller")
    require(timing.get("source_commit") == source and timing.get("teardown_completed") is True
            and timing.get("automatic_requests") is False
            and any(row.get("event") == "workbench_ready" for row in timing.get("events", [])),
            "Actual shipped CMD lacks native-ready and completed-retirement witnesses")
    return {name: package_identity.digest(folder / name) for name in
            ("installed-result.json", "installed-execution.json", "art-responsiveness.json", "workbench.log")}


def execute(args):
    root, output = args.package_root.resolve(), args.output.resolve()
    require(root == ROOT and not (root / ".git").exists(),
            "Execute this reader from the extracted Git-free installation")
    require(not output.is_relative_to(root), "Keep original execution evidence outside the installation")
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "workbench-installed-owner-entry-v1", "status": "failed",
              "physical_owner_acceptance": False, "rows": [], "errors": []}
    identity = None
    try:
        identity = package_identity.verify(root)
        require(identity["source_commit"] == args.expected_source
                and identity["source_tree"] == args.expected_tree,
                "Installed owner lifecycle source differs from the admitted campaign")
        report.update(source_commit=identity["source_commit"], source_tree=identity["source_tree"],
                      manifest_sha256=package_identity.digest(root / package_identity.MANIFEST),
                      runtime=package_identity.runtime(root),
                      shipped_cmd_receipts=launcher_receipts(args.launcher_evidence.resolve(), args.expected_source))
        engine = root / "Godot_v4.7-stable_win64_console.exe"
        package_identity.engine_identity(root, engine)
        require(os.name == "nt", "This actual portable execution gate requires Windows")
        sys.path.insert(0, str(root / "tools/ci"))
        import run_godot_regressions as runner
        require(runner.ROOT == root, "Installed runner escaped the verified package")
        discovered = {case.name: case for case in runner.discover_cases(root)}
        cases = [discovered[name] for name in NAMES]
        for case in cases:
            require(runner.case_diagnostic_error(case.name, "", 0),
                    "Canonical owner completion receipt contract is unavailable")
            require(case.timeout == runner.execution_policy.case_seconds(
                case.name, case.requires_display, complex_fixture=True),
                "Installed owner fixture lost its full original watchdog")
        contexts = runner.architecture_context.prepare_contexts(cases, output)
        report["execution_policy"] = runner.execution_policy.identity()
        report["owner_source_inputs"] = {relative: identity["files_sha256"][relative]
            for relative in ("godot/tests/run_art_owner_evaluator.gd",
                             *("godot/tests/" + name + ".gd" for name in NAMES))}
        for case in cases:
            context = contexts.get(case.name, {})
            require(all(key in context and Path(context[key]).is_relative_to(output)
                        for key in PROFILE_KEYS), "Fresh installed fixture profile is missing")
            env = dict(os.environ, **context, CYBERSAND_SOURCE_REVISION=args.expected_source,
                       WB_WORKBENCH_EVALUATOR="1", WB_ART_EVALUATOR_SMOKE_SECONDS="")
            with (output / (case.name + "-runner.log")).open("w", encoding="utf-8") as stream, \
                    contextlib.redirect_stdout(stream), contextlib.redirect_stderr(stream):
                record, failed = runner.run_case(str(engine), case, output, "installed-owner-entry", env=env)
            record["isolated_profile"] = context
            record["runner_refused"] = failed
            report["rows"].append(record)
            (output / "owner-entry.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        validate_results(report["rows"])
        readback_originals(runner, report["rows"], output)
        report["original_log_readback"] = "passed"
        report["status"] = "passed"
    except (OSError, ValueError, KeyError, RuntimeError) as error:
        report["errors"].append(str(error))
    finally:
        if identity is not None:
            try:
                require(package_identity.verify(root) == identity, "Immutable installed inputs changed during execution")
                report["immutable_inputs_unchanged"] = True
            except (OSError, ValueError, KeyError) as error:
                report["immutable_inputs_unchanged"] = False
                report["status"] = "failed"
                report["errors"].append(str(error))
        (output / "owner-entry.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: report.get(key) for key in
        ("schema", "status", "source_commit", "source_tree", "immutable_inputs_unchanged", "errors")}, sort_keys=True))
    return 0 if report["status"] == "passed" else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--launcher-evidence", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    return execute(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
