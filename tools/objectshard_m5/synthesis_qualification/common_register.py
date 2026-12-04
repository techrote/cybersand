#!/usr/bin/env python3
"""Preserve the 405 original identities without inferring matched execution."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FIXTURE = ROOT / "tools/objectshard_m5/representation_transitions/fixtures.py"
EXPECTED_BLOB = "1ccd35a3ed5a2ff2bee67b141a483d47c6504001"


def register():
    data = FIXTURE.read_bytes()
    actual = hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()
    if actual != EXPECTED_BLOB:
        raise ValueError("Original fixture generator changed")
    spec = importlib.util.spec_from_file_location("m5_original_fixtures", FIXTURE)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    cases = list(module.cases())
    if len(cases) != 405 or len({case["case_id"] for case in cases}) != 405:
        raise ValueError("Original 405-case registry mismatch")
    return {
        "schema": "cybersand.m5.synthesis-common-case-register.v1",
        "fixture_generator_blob": EXPECTED_BLOB,
        "matched_executions": 0,
        "case_count": 405,
        "scope": "Original matched integrated inputs; supplementary specimens are separate",
        "cases": [
            {"case_id": case["case_id"],
             "fixture_sha256": hashlib.sha256(json.dumps(case, sort_keys=True, separators=(",", ":")).encode()).hexdigest(),
             "matched_status": "NOT_RUN",
             "representations": {"rigid": "NOT_RUN", "micro": "NOT_RUN", "debris": "NOT_RUN"},
             "evidence": []}
            for case in cases
        ],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    value = register()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"cases": 405, "matched_executions": 0, "output": str(args.output)}))


if __name__ == "__main__":
    main()
