#!/usr/bin/env python3
"""Run the additive native response-retirement witness on the selected source.

The original persistence, 21-case ergonomics and creative populations remain
unchanged. This constructed owner ordering is separate from threaded execution.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path

import qualification as owner

ROOT = owner.ROOT
c = owner.custody
SCHEMA = "workbench-response-retirement-qualification-v1"
SCRIPT = "godot/tests/test_workbench_response_retirement.gd"
MARKER = "WB_RESPONSE_RETIREMENT "
CHECKS = 117
ENGINES = {
    "linux": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
    "windows": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
}
INPUTS = (SCRIPT, "godot/scripts/main.gd", "godot/scripts/simulation_worker.gd",
          "godot/scripts/physical_actor_session.gd", "godot/scripts/shared_workbench.gd")


def read_original(text: str, process: dict) -> dict:
    c.need(process.get("exit_code") == 0 and process.get("timed_out") is False
           and process.get("cleanup_confirmed") is True,
           "Witness did not complete naturally with confirmed process ownership")
    c.need(not any(term in text for term in ("ERROR:", "Parse Error:", "Failed to load script",
                                             "ObjectDB instances leaked", "were leaked",
                                             "resources still in use at exit",
                                             "RID allocations of type", "WB_RESPONSE_RETIREMENT_CHECK ")),
           "Original witness log contains a script or assertion error")
    lines = [line[len(MARKER):] for line in text.splitlines() if line.startswith(MARKER)]
    c.need(len(lines) == 1, "Exactly one original witness footer is required")
    result = json.loads(lines[0])
    c.need(result.get("schema") == "workbench-response-retirement-v1"
           and type(result.get("checks")) is int and result["checks"] == CHECKS
           and result.get("failures") == [] and result.get("normal_cleanup") is True
           and result.get("headless") is True, "Incomplete or foreign witness receipt")
    observations = result.get("observations", {})
    c.need(observations.get("constructed_ordering") is True
           and observations.get("threaded_reproduction") is False
           and observations.get("same_native_sample_refused") is True,
           "The original native duplicate-refusal control is missing")
    c.need(all(isinstance(observations.get(name), dict) and bool(observations[name])
               for name in ("retired", "receipt", "fresh_observation", "actions",
                            "resumed", "cancellation_consumption", "single_step")),
           "Required owner, action and lifecycle observations are missing")
    return result



def source_is_clean(who: dict) -> None:
    import run_creative_workflow_003 as creative
    original = creative.source_identity(False, False)
    c.need(original.get("clean") is True
           and original.get("commit") == who["source_commit"]
           and original.get("tree") == who["source_tree"],
           "Additive witness source is not the selected clean checkout")

def run(args) -> int:
    output = args.output.resolve()
    c.need(not output.exists(), "Use a fresh additive-witness evidence directory")
    installed = args.installed
    c.need(not installed or not output.is_relative_to(ROOT),
           "Keep installed witness evidence outside the package")
    who = c.identity(ROOT, installed=installed)
    c.need(who["source_commit"] == args.expected_source
           and who["source_tree"] == args.expected_tree,
           "Additive witness source differs from the selected application")
    engine = args.engine.resolve()
    c.need(c.digest(engine) == ENGINES[c.platform()], "Witness requires the pinned console engine")
    if installed:
        owner.package_identity.engine_identity(ROOT, engine)
        owner.package_identity.verify(ROOT)
    else:
        source_is_clean(who)
    runtime = c.runtime(ROOT, installed=installed)
    output.mkdir(parents=True)
    record = {"schema": SCHEMA, **who,
              "scope": "independent-extracted" if installed else "source",
              "platform": c.platform(), "passed": False, "runtime": runtime,
              "engine": {"path": str(engine), "sha256": c.digest(engine), "version": c.VERSION},
              "input_sha256": {path: c.digest(ROOT / path) for path in INPUTS},
              "physical_owner_acceptance": False,
              "original_four_population_contract": "unchanged"}
    log = output / "process.log"
    command = c.engine_flags(engine, ROOT, graphical=False) + ["--script", "res://tests/" + Path(SCRIPT).name]
    previous = dict(os.environ)
    isolated = c.environment(ROOT, output / "profile", source_identity=who)
    try:
        # The reused process owner inherits this single child's disposable profile.
        # No user's saved profile is opened and no worker thread is started by the fixture.
        os.environ.clear()
        os.environ.update(isolated)
        process = owner.execute(command, log, timeout=180)
    finally:
        os.environ.clear()
        os.environ.update(previous)
    record["process"] = process
    try:
        record["original"] = read_original(log.read_text(encoding="utf-8", errors="replace"), process)
        c.need(record["input_sha256"] == {path: c.digest(ROOT / path) for path in INPUTS},
               "Witness source changed during execution")
        if installed:
            owner.package_identity.verify(ROOT)
        else:
            source_is_clean(who)
        record["passed"] = True
    except (ValueError, OSError, KeyError, TypeError, RuntimeError) as error:
        record["error"] = str(error)
    c.write_json(output / "qualification.json", record)
    print("WB_RESPONSE_RETIREMENT_QUALIFIED " + json.dumps(record, sort_keys=True), flush=True)
    return int(not record["passed"])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--expected-tree", required=True)
    parser.add_argument("--engine", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--installed", action="store_true")
    return run(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
