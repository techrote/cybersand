#!/usr/bin/env python3
"""Authenticate and replay the preserved Completion005 cadence readers unchanged.

Input is an extracted CYBERSAND-COMPLETION005-Source-and-Decision.zip. This
reader grants trace-integrity credit only, never a new application execution.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import zipfile


FIXTURE_SHA256 = "329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40"
TRACE = ("mature-running-cadence/01-completion005_mature_running_cadence/"
         "completion005_mature_running_cadence-artifacts/running-cadence.jsonl")
REPORT = "mature-running-cadence/mature-running-cadence-run.json"
STRICT = ("source/deltas/strict-wait-reader-addendum/files/tools/admission_003/"
          "completion_005/performance/wait_boundary_readback.py")
CONTROLS = STRICT.replace("wait_boundary_readback.py", "test_wait_boundary_readback.py")
READERS = {
    "records/evidence/parent/running-cadence-observer/run_mature_running_cadence.py":
        "ee481ce01f20ffa69075de2583687254cdfeca7c88a465efd8c8675fff10bfa0",
    "records/evidence/parent/running-wait-boundaries/run_mature_wait_boundaries.py":
        "f3c20d6e6797c614a40bfe83d12e443821a951824b64ff91bd87169da79bd909",
    STRICT: "48710cecf1dfab10fd2b84d745b73329e657872ccf79373c77b2c418447bedb5",
    CONTROLS: "8f9e48f8c0e0e5b0447ceccfcf4f53ef3e92ca4adbc07c590603b7fef1fb25bb",
}
ORIGINALS = (
    {
        "run": 48442979670,
        "archive": "records/evidence/parent/running-cadence-48442979670/original-artifact.zip",
        "bytes": 867344,
        "sha256": "dc7aecea92799e23a6d6c4122399f0bc8e404b6681a791c659ab372b00d23f55",
        "trace_sha256": "600a44a818dd6fd8939485462e0065000449c44d9808e6c3fb7cbc734d27e9d2",
        "source": "cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f",
        "tree": "907bb921f42375afae6b2b909019b5682c7a3ecc",
        "members": 24,
        "natural_completion": False,
        "seconds": 1200.051,
        "reader": "records/evidence/parent/running-cadence-observer/run_mature_running_cadence.py",
    },
    {
        "run": 48450022309,
        "archive": "records/evidence/graphics/running-wait-48450022309/original-artifact.zip",
        "bytes": 1849617,
        "sha256": "078ea2622c97995d38c7962b4f65c4477b9f54da370282baa9df082884fdbd07",
        "trace_sha256": "14d6a1dc0e4e8c0744354fa01c5779b31e7e90dca105e004e59544f144cf1a22",
        "source": "fe27ca412cb9d3dc810e37c44001c60cc7bd88a5",
        "tree": "4690dc9d71e7ba267c3e803becb9a287ec662574",
        "members": 18,
        "natural_completion": True,
        "seconds": 877.653,
        "reader": "records/evidence/parent/running-wait-boundaries/run_mature_wait_boundaries.py",
    },
)


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def load_module(path: Path, name: str):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def replay(root: Path, output: Path) -> dict:
    output.mkdir(parents=True, exist_ok=True)
    for relative, expected in READERS.items():
        require(sha((root / relative).read_bytes()) == expected,
                "Preserved reader differs: " + relative)
    strict = load_module(root / STRICT, "completion005_strict_wait")
    artifacts = []
    for registered in ORIGINALS:
        archive = root / registered["archive"]
        raw = archive.read_bytes()
        require(len(raw) == registered["bytes"] and sha(raw) == registered["sha256"],
                "Original archive bytes differ")
        with zipfile.ZipFile(archive) as source:
            members = [info.filename for info in source.infolist() if not info.is_dir()]
            require(len(members) == registered["members"] and len(set(members)) == len(members),
                    "Original archive member population differs")
            trace = source.read(TRACE)
            report = json.loads(source.read(REPORT))
            probe = source.read("mature-running-cadence/observer-input.gd")
        require(sha(trace) == registered["trace_sha256"], "Original trace differs")
        require(str(report["run_id"]) == str(registered["run"]) and str(report["attempt"]) == "1",
                "Original provider identity differs")
        require(report["source"]["commit"] == registered["source"]
                and report["source"]["tree"] == registered["tree"], "Application identity differs")
        require(report["original_acceptance"] is False and report["physical_acceptance"] is False,
                "Diagnostic scope was promoted")
        process = report["cases"][1]["process"]
        require(process["natural_completion"] is registered["natural_completion"]
                and process["seconds"] == registered["seconds"]
                and process["timeout_seconds"] == 1200.0, "Original deadline/outcome differs")
        observations = [json.loads(line) for line in trace.splitlines()]
        reader = load_module(root / registered["reader"], "original_" + str(registered["run"]))
        original = reader.validate_observations(observations, sha(probe), FIXTURE_SHA256, True)
        extra = strict.validate(observations, reader) if registered["run"] == 48450022309 else None
        trace_path = output / (str(registered["run"]) + "-running-cadence.jsonl")
        trace_path.write_bytes(trace)
        windows = {str(key): {field: row[field] for field in (
            "finished", "actual_captured_native_ticks", "actual_first_captured_tick",
            "actual_last_captured_tick", "events", "frames")}
            for key, row in original["windows"].items()}
        artifacts.append({**registered, "original_process_status": process["status"],
                          "windows": windows,
                          "strict_native_event_count": extra["native_events"] if extra else None,
                          "new_application_execution": False})
        if extra:
            (output / "strict-original-wait-readback.json").write_text(json.dumps(extra, indent=2) + "\n")
    controls_path = output / "strict-wait-73-adverse-controls.json"
    controls = subprocess.run([sys.executable, str(root / CONTROLS), "--original-reader",
        str(root / ORIGINALS[1]["reader"]), "--output", str(controls_path)],
        capture_output=True, text=True, timeout=60, check=True)
    controls_report = json.loads(controls_path.read_bytes())
    require(controls_report["status"] == "PASS" and len(controls_report["controls"]) == 73
            and controls_report["actual_execution_credit"] is False, "Original control population differs")
    result = {"schema": "cybersand.native-cadence006b.original-replay.v1", "status": "PASS",
              "artifacts": artifacts, "immutable_readers": READERS,
              "adverse_controls": 73, "controls_stdout": controls.stdout.strip(),
              "new_application_execution": False, "performance_improvement_claimed": False,
              "scope": "Byte-authenticated original provider archives and unchanged strict readers only."}
    (output / "original-replay.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--recovery-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.recovery_root.resolve(), args.output.resolve())
    print(json.dumps({"status": result["status"], "original_archives": len(result["artifacts"]),
                      "adverse_controls": result["adverse_controls"],
                      "new_application_execution": False}))


if __name__ == "__main__":
    main()
