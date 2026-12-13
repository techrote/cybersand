#!/usr/bin/env python3
"""Execute the unchanged 008 benchmark populations on independently extracted 010A.

The original reader and external contracts are retained. Known native and
controlled application failures remain failed campaigns; their explicit error
handling can qualify without relabelling them as successful gameplay.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import time

import common as c
import package as pack

sys.path.insert(0, str(c.ROOT / "tools/pubpres_playability_build"))
from process_owner import bounded_process


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--construction", type=Path, required=True)
    args = parser.parse_args()
    c.require(os.name == "nt", "Benchmark launcher qualification requires actual Windows")
    construction = args.construction.resolve()
    package = construction / "Independent Windows extraction"
    manifest = pack.verify(package)
    output = construction / "benchmark-qualification"
    c.require(not output.exists(), "Preserve earlier benchmark qualification")
    output.mkdir()
    reader_path = c.ROOT / "tools/admission_003/stability008/read_campaign.py"
    reader = c.module("baseline010_original_campaign_reader", reader_path)
    report = {"schema": "cybersand-development-baseline010-original-benchmarks-v1", "status": "RUNNING",
              "source_commit": manifest["source_commit"], "source_tree": manifest["source_tree"],
              "native_sha256": manifest["runtime"]["native"]["sha256"],
              "original_reader_sha256": c.sha(reader_path), "physical_acceptance": False,
              "campaigns": [], "errors": [], "original_campaign_population_and_deadlines": True}

    def save():
        c.write(output / "BENCHMARK-QUALIFICATION.json", report)

    campaigns = [
        ("ordinary", "ordinary", ["empty", "gameplay-water", "gameplay-mixed", "mechanical", "editing", "reopen"], 5, 0, 6, set(), set()),
        ("water-c2048", "water", ["water"], 15, 180, 6, set(), set()),
        ("capacity-control", "capacity", ["capacity-control", "empty"], 15, 120, 6, {"capacity-control"}, set()),
        ("runner-control", "controlled-failure,empty", ["controlled-failure", "empty"], 5, 0, 1, set(), {"controlled-failure"}),
    ]
    environment = dict(os.environ)
    for key in list(environment):
        if key.casefold() == "psmodulepath":
            del environment[key]
    save()
    for name, fixture, population, seconds, ticks, workers, native_failures, application_failures in campaigns:
        pack.verify(package)
        contract = {"fixtures": population, "duration_seconds": seconds, "minimum_ticks": ticks,
                    "requested_workers": workers, "profile": "candidate", "requested_gas_capacity": 2048, "repetitions": 1}
        c.write(output / (name + ".contract.json"), contract)
        before = set((package / "results").iterdir()) if (package / "results").exists() else set()
        command = ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                   str(package / "Launch.ps1"), "-Benchmark", "-Profile", "candidate", "-Fixture", fixture,
                   "-Seconds", str(seconds), "-MinimumTicks", str(ticks), "-Workers", str(workers), "-Repetitions", "1"]
        row = {"name": name, "command": command, "contract": contract,
               "expected_native_failures": sorted(native_failures), "expected_application_failures": sorted(application_failures),
               "evidence_qualified": False, "campaign_pass": False}
        report["campaigns"].append(row)
        try:
            started = time.monotonic()
            with (output / (name + ".log")).open("w", encoding="utf-8") as stream:
                code, timed_out = bounded_process(command, cwd=construction, env=environment, stdout=stream, timeout=1800)
            row.update(returncode=code, timed_out=timed_out, elapsed_seconds=time.monotonic() - started,
                       log_sha256=c.sha(output / (name + ".log")))
            expected = 1 if native_failures or application_failures else 0
            c.require(not timed_out and code == expected, "Original campaign command did not complete with its expected result")
            after = set((package / "results").iterdir()) if (package / "results").exists() else set()
            fresh = after - before
            c.require(len(fresh) == 1, "Independent campaign directory absent or ambiguous")
            campaign = fresh.pop()
            row["directory"] = campaign.relative_to(construction).as_posix()
            verified = reader.validate(campaign, manifest, native_failures, application_failures, expected_contract=contract)
            c.write(output / (name + ".reduction.json"), verified)
            row.update(evidence_qualified=verified["evidence_qualified"], campaign_pass=verified["campaign_pass"],
                       errors=verified.get("errors", []))
            c.require(verified["evidence_qualified"] is True, "Unchanged independent campaign reader rejected evidence")
        except Exception as error:
            row["error"] = type(error).__name__ + ": " + str(error)
            report["errors"].append(name + ": " + row["error"])
        save()
    try:
        pack.verify(package)
        report["immutable_package_unchanged"] = True
    except Exception as error:
        report["errors"].append("Immutable delivered files changed: " + str(error))
    report["status"] = "FAIL" if report["errors"] else "PASS"
    save()
    c.write(construction / "product/BENCHMARK-QUALIFICATION.json", report)
    print(json.dumps({"status": report["status"], "errors": report["errors"],
                      "campaign_results": {row["name"]: row["campaign_pass"] for row in report["campaigns"]}}))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
