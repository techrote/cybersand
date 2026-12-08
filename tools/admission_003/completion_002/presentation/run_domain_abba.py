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
import readback_mature_rest

runner, windows = candidate.runner, candidate.windows
MATURE_ONLY_PATHS = frozenset({
    ".github/workflows/admission-003-mature-rest-comparison.yml",
    "tools/admission_003/completion_002/presentation/mature_rest_abba.gd",
    "tools/admission_003/completion_002/presentation/readback_mature_rest.py",
    "tools/admission_003/completion_002/presentation/test_readback_mature_rest.py",
    "tools/admission_003/completion_002/presentation/run_domain_abba.py",
    "tools/admission_003/completion_003/presentation/MATURE-REST.md",
    "tools/admission_003/completion_003/presentation/mature-rest-request.json",
})


def mature_production_equivalence():
    request = readback_region.strict_json((HERE.parents[1] / "completion_003/presentation/mature-rest-request.json").read_bytes())
    source, tree = request.get("production_source"), request.get("production_tree")
    candidate.require(isinstance(source, str) and len(source) == 40 and all(c in "0123456789abcdef" for c in source),
                      "A specific published principal source must bind mature-rest observation")
    candidate.require(windows.git(ROOT, "rev-parse", source + "^{tree}").decode().strip() == tree,
                      "Requested principal source/tree differ")
    changed = windows.git(ROOT, "diff", "--name-only", source, "HEAD").decode().splitlines()
    candidate.require(changed and set(changed) <= MATURE_ONLY_PATHS,
                      "Diagnostic branch differs from its principal outside the exact observer frontier")
    return {"production_source": source, "production_tree": tree, "diagnostic_paths": changed,
            "production_bytes_equal": True, "qualification_transfer": False}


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
    parser.add_argument("--mode", choices=("domain", "region", "mature-region"), default="domain")
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.material-domain.abba-supervisor.v1", "status": "running", "cases": [],
              "errors": [], "admission": False, "physical_acceptance": False, "original_mature_qualified": False,
              "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "scope": "One same-process/profile warm diagnostic after independent cold qualification; no original gate replacement"}
    if args.mode == "region":
        report["schema"] = "cybersand.static-region.abba-supervisor.v1"
    elif args.mode == "mature-region":
        report["schema"] = "cybersand.mature-rest-region.abba-supervisor.v1"
    report["mode"] = args.mode
    receipt = output / "supervisor.json"
    runner.write_json(receipt, report)
    began = time.monotonic()
    try:
        candidate.require(sys.platform == "win32", "Actual Windows required")
        with windows.metadata_budget():
            report["source"] = source_identity(args.expected_source)
            if args.mode == "mature-region":
                report["production_equivalence"] = mature_production_equivalence()
            report["runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            native_sha = report["runtime"]["cybersand_runtime"]["sha256"]
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        observer_name = {"domain": "domain_abba.gd", "region": "region_abba.gd", "mature-region": "mature_rest_abba.gd"}[args.mode]
        result_name = {"domain": "domain-abba.json", "region": "region-abba.json", "mature-region": "mature-rest-abba.json"}[args.mode]
        cases = [runner.Case("import", ("--editor", "--quit"),
                            runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0),
                 runner.Case({"domain": "material_domain_abba", "region": "static_region_abba", "mature-region": "mature_rest_region_abba"}[args.mode],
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
            elif args.mode == "region":
                # The observer holds production startup policy in all four
                # lifetimes and toggles only the regional request before ready.
                # Domain0 would also remove the owned publication certificate.
                environment.update(CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
                    CYBERSAND_REGION_ABBA_OUTPUT=str(directory / "observations"))
            else:
                environment.update(CYBERSAND_PALETTE_STATIC_REGION_TRACE="0",
                    CYBERSAND_MATURE_REST_ABBA_OUTPUT=str(directory / "observations"))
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
                reader = {"domain": readback, "region": readback_region, "mature-region": readback_mature_rest}[args.mode]
                reader_args = ({"expected_shared_observer": runner.sha256(HERE / "region_abba.gd")}
                               if args.mode == "mature-region" else {})
                report["readback"] = reader.readback(observation, expected_source=args.expected_source,
                    expected_native=native_sha, expected_observer=runner.sha256(HERE / observer_name), **reader_args)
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
