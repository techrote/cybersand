#!/usr/bin/env python3
"""Run the strict mature-biology continuation with authenticated native/Rapier bytes.

This supplemental experiment retains its original failed crown-retirement
assertion. It is not an expected-failure success gate or part of the portable
application's successful-case registry. Both pass and fail terminal records,
natural termination, source custody and exact runtime identities are retained.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import qualify_application as application

admission = application.admission
qualify = application.qualify
MARKER = "WORKBENCH_MECHANICAL_BIOLOGY_CAPACITY"
SCRIPT = "test_workbench_mechanical_biology_capacity.gd"


def terminal_record(text: str) -> dict:
    prefix = MARKER + " "
    rows = [line[len(prefix):] for line in text.splitlines() if line.startswith(prefix)]
    if len(rows) != 1:
        raise ValueError("Expected exactly one original biology terminal record")
    record = json.loads(rows[0])
    if not isinstance(record, dict) or type(record.get("ok")) is not bool:
        raise ValueError("Terminal outcome must be an explicit Boolean")
    if type(record.get("checks")) is not int or record["checks"] < 1:
        raise ValueError("Terminal check population is missing")
    failures = record.get("failures")
    if not isinstance(failures, list) or not all(isinstance(x, str) and x for x in failures):
        raise ValueError("Terminal failures must retain their original explanations")
    if record["ok"] != (len(failures) == 0):
        raise ValueError("Terminal success contradicts original failures")
    if not isinstance(record.get("observations"), list):
        raise ValueError("Original scientific and mechanical observations are missing")
    return record


def natural_completion(row: dict) -> bool:
    code = row.get("returncode")
    return (type(code) is int and 0 <= code < 0x80000000
            and row.get("joined") is True and not row.get("timed_out", False))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--rapier-build", type=Path, required=True)
    parser.add_argument("--native-build", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-build-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.cumulative-mechanical.biology-capacity.v1",
              "source": args.expected_source, "host": platform.platform(),
              "disposition": "Draft/HOLD", "physical_owner_acceptance": False,
              "complete": False, "experiment_completed": False,
              "ok": False, "status": "NOT-RUN", "rows": [],
              "scope": "Strict supplemental experiment; known failures remain failures",
              "original_growth_horizon_ticks": 8192,
              "later_rest_does_not_close_original_maturity_contract": True}
    def save():
        application.write(out / "biology-capacity.json", report)
    def execute(label, command, timeout, marker=None):
        row = qualify.execute(label, command, out, timeout, marker, cwd=ROOT)
        row["natural_completion"] = natural_completion(row)
        application.write(out / (label + ".process.json"), row)
        report["rows"].append(row)
        save()
        return row
    save()
    try:
        admission.require(admission.git(ROOT, "rev-parse", "HEAD") == args.expected_source,
                          "Unexpected supplemental source")
        report["custody"] = application.source_custody()
        native = application.native_runtime.verify(ROOT, args.native_build,
                                                    "windows" if os.name == "nt" else "linux")
        engine = args.godot.resolve(strict=True)
        backend = admission.verify_build(ROOT, args.rapier_build, args.expected_build_source, engine)
        report["native"] = native
        report["backend"] = backend
        report["engine"] = {"sha256": admission.digest(engine),
                            "version": subprocess.check_output([str(engine), "--version"], text=True, timeout=30).strip()}
        report["fixture_sha256"] = admission.digest(ROOT / "godot/tests" / SCRIPT)
        with tempfile.TemporaryDirectory(prefix="cybersand-biology-capacity-") as temporary:
            project, report["runtime"] = application.stage_project(Path(temporary), backend, native)
            before = application.inventory(project)
            report["project_sha256"] = before
            base = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(project)]
            imported = execute("import", base + ["--editor", "--quit"], 600)
            admission.require(imported["status"] == "pass" and imported["natural_completion"],
                              "Supplemental project import failed")
            row = execute("mature-biology-capacity", base + ["--script", "res://tests/" + SCRIPT], 1200, MARKER)
            # Parse and preserve failure records as data too. Neither exit one
            # nor the original known failure is converted into a passing result.
            report["terminal"] = terminal_record((out / "mature-biology-capacity.log").read_text(encoding='utf-8', errors="replace"))
            after = application.inventory(project)
            report["immutable_project_unchanged"] = all(after.get(p) == h for p, h in before.items())
            admission.require(report["immutable_project_unchanged"], "Staged source changed")
        report["custody_after"] = application.source_custody()
        admission.require(report["custody_after"]["sha256"] == report["custody"]["sha256"],
                          "Qualification source changed")
        report["experiment_completed"] = row["natural_completion"]
        report["complete"] = row["natural_completion"]
        report["ok"] = row["status"] == "pass" and row["natural_completion"] and report["terminal"]["ok"]
        report["status"] = "PASS" if report["ok"] else ("FAIL" if row["natural_completion"] else "INCONCLUSIVE")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report["error"] = type(error).__name__ + ": " + str(error)
        report["status"] = "INCONCLUSIVE" if report["rows"] else "NOT-RUN"
    finally:
        save()
    print(json.dumps({key: report[key] for key in ("ok", "status", "complete", "source")}))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
