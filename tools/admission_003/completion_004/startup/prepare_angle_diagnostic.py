#!/usr/bin/env python3
"""Original bounded import before a separately labelled post-cold ANGLE probe."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[4]
SELF = "tools/admission_003/completion_004/startup/prepare_angle_diagnostic.py"
sys.path[:0] = [str(ROOT / "tools/admission_003/material_domain"),
               str(ROOT / "tools/admission_003/completion_002/qualification"),
               str(ROOT / "tools/ci"), str(ROOT / "tools/rapier_production")]
import angle_program_probe as probe
import run_godot_regressions as runner
import run_windows_godot_regressions as windows
from isolated_cli import fresh_environment


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / "prepare.json"
    report = {"schema": "cybersand.completion004.angle-prepare.v1", "status": "running",
              "scope": "Original import for a separate post-cold diagnostic; no startup, numerical or application admission",
              "cold_acceptance": False, "physical_acceptance": False,
              "historical_application_qualification_inherited": False}
    try:
        probe.require(os.name == "nt", "Actual Windows diagnostic preparation required")
        with windows.metadata_budget():
            probe.require(probe.ROOT == ROOT == runner.ROOT == windows.ROOT, "Mixed source roots")
            probe.require(windows.git(ROOT, "show", "HEAD:" + SELF) == Path(__file__).read_bytes(),
                          "Diagnostic preparation helper differs from exact source")
            report["source"] = probe.source_identity(args.expected_source)
            report["observer_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
            report["runtime"], report["publication_custody"] = probe.diagnostic_runtime(
                windows, published_runtime=True)
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
        environment = {key: value for key, value in os.environ.items()
                       if not key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_", "ANGLE_"))}
        environment = fresh_environment(output / "profiles", "import", environment)
        environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source,
                           CYBERSAND_CI_WATCHDOG_SCALE="1", GODOT_SILENCE_ROOT_WARNING="1",
                           **runner.native_qualification_environment(
                               report["runtime"]["cybersand_runtime"]["sha256"], args.expected_source))
        case = runner.Case("import", ("--editor", "--quit"),
                           runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0)
        report["case"] = runner.case_dict(case)
        process, failed = runner.run_case(str(godot), case, output, "preflight", env=environment)
        report.update(process=process, failed=failed,
                      log_sha256=runner.sha256(output / process["log"]))
        probe.require(not failed, "Original diagnostic import did not naturally pass")
        with windows.metadata_budget():
            runtime, custody = probe.diagnostic_runtime(windows, published_runtime=True)
            probe.require(runtime == report["runtime"] and custody == report["publication_custody"],
                          "Runtime changed during import")
            probe.require(windows.git(ROOT, "show", "HEAD:" + SELF) == Path(__file__).read_bytes()
                          and hashlib.sha256(Path(__file__).read_bytes()).hexdigest() == report["observer_sha256"],
                          "Diagnostic preparation helper changed during import")
            probe.require(probe.source_identity(args.expected_source) == report["source"],
                          "Source changed during import")
        report["status"] = "prepared"
    except Exception as error:
        report.update(status="failed", error=repr(error))
    receipt.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"status": report["status"], "receipt": str(receipt)}))
    return int(report["status"] != "prepared")


if __name__ == "__main__":
    raise SystemExit(main())
