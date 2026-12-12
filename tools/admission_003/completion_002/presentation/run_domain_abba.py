#!/usr/bin/env python3
"""One actual Windows diagnostic; original supervisor and literal1200s watchdog."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "qualification"))
import run_candidate_controls as candidate
from isolated_cli import fresh_environment, PROFILE_KEYS
import readback
import readback_region

runner, windows = candidate.runner, candidate.windows


def source_identity(expected):
    value = candidate.source_identity(expected)
    paths = [path.relative_to(ROOT).as_posix() for path in sorted(HERE.glob("*")) if path.is_file()]
    candidate.require(paths and not windows.git(ROOT, "diff", "HEAD", "--", *paths).strip(), "Uncommitted diagnostic changes")
    candidate.require(all(windows.git(ROOT, "ls-files", "--", path).decode().strip() == path for path in paths),
                      "Diagnostic source must be committed")
    value["observer_inputs"] = {path: runner.sha256(ROOT / path) for path in paths}
    return value


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--mode", choices=("domain", "region"), default="domain")
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.material-domain.abba-supervisor.v1", "status": "running", "cases": [],
              "errors": [], "admission": False, "physical_acceptance": False, "original_mature_qualified": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "scope": "One same-process/profile warm diagnostic after independent cold qualification; no original gate replacement"}
    if args.mode == "region":
        report["schema"] = "cybersand.static-region.abba-supervisor.v1"
    report["mode"] = args.mode
    receipt = output / "supervisor.json"
    runner.write_json(receipt, report)
    began = time.monotonic()
    try:
        candidate.require(sys.platform == "win32", "Actual Windows required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = report["runtime"]["cybersand_runtime"]["sha256"]
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        observer_name = "domain_abba.gd" if args.mode == "domain" else "region_abba.gd"
        result_name = "domain-abba.json" if args.mode == "domain" else "region-abba.json"
        cases = [runner.Case("import", ("--editor", "--quit"),
                            runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0),
                 runner.Case("material_domain_abba" if args.mode == "domain" else "static_region_abba",
                            ("--rendering-driver", "opengl3_angle", "--script",
                            str(HERE / observer_name)), 1200.0, 240.0, requires_display=True)]
        for index, case in enumerate(cases):
            directory = output / f"{index:02d}-{case.name}"
            directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(("CYBERSAND_", "MEGAFLORA_", "ARCHITECTURE_"))}
            environment = fresh_environment(output / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source,
                CYBERSAND_CI_WATCHDOG_SCALE="1",
                **runner.native_qualification_environment(native_sha, args.expected_source))
            if args.mode == "domain":
                environment.update(CYBERSAND_PALETTE_MATERIAL_DOMAIN="1",
                    CYBERSAND_DOMAIN_ABBA_OUTPUT=str(directory / "observations"))
            else:
                # The observer holds production startup policy in all four
                # lifetimes and toggles only the regional request before ready.
                # Domain0 would also remove the owned publication certificate.
                environment.update(CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
                    CYBERSAND_REGION_ABBA_OUTPUT=str(directory / "observations"))
            record, failed = runner.run_case(str(godot), case, directory,
                                             "preflight" if index == 0 else "diagnostic", env=environment)
            entry = {"case": runner.case_dict(case), "process": record, "failed": failed,
                     "profile_roots": {key: environment[key] for key in PROFILE_KEYS}}
            report["cases"].append(entry)
            runner.write_json(receipt, report)
            candidate.require(not failed and record.get("natural_completion") is True,
                              "Original process supervisor rejected " + case.name)
            if index:
                observation = directory / "observations" / result_name
                reader = readback if args.mode == "domain" else readback_region
                report["readback"] = reader.readback(observation, expected_source=args.expected_source,
                    expected_native=native_sha, expected_observer=runner.sha256(HERE / observer_name))
                runner.write_json(output / "readback.json", report["readback"])
        with windows.metadata_budget():
            candidate.require(source_identity(args.expected_source) == report["source"], "Source/runtime changed during observation")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    report["seconds"] = time.monotonic() - began
    runner.write_json(receipt, report)
    print(json.dumps({"status": report["status"], "errors": report["errors"], "receipt": str(receipt)}))
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
