#!/usr/bin/env python3
"""Require complete source-derived native cases and the production hash oracle."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
ROOT = Path(__file__).resolve().parents[2]
MINIMUM_PRODUCTION_HASHES = 40019

def require(value, detail):
    if not value:
        raise ValueError(detail)

def registered_cases(source):
    arrays = re.findall(r"const Test tests\[\] = \{(.*?)^\s*\};", source, re.M | re.S)
    require(len(arrays) == 1, "Expected one explicit native test registry")
    cases = []
    for line in arrays[0].splitlines():
        if not line.strip():
            continue
        match = re.fullmatch(r'\s*\{("(?:[^"\\]|\\.)*"),\s*([A-Za-z_]\w*)\},\s*', line)
        require(match is not None, "Unrecognized native registry entry")
        cases.append(json.loads(match[1]))
    require(bool(cases) and len(set(cases)) == len(cases), "Empty or duplicate native registry")
    return cases

def validate_output(source, output, exit_code):
    require(type(exit_code) is int and exit_code == 0, "Native process exited nonzero: " + str(exit_code))
    expected = registered_cases(source)
    lines = [line for line in output.splitlines() if line.strip()]
    observed = [line[len("[pass] "):] for line in lines if line.startswith("[pass] ")]
    require(not any(line.startswith("[fail]") for line in lines), "Native failure marker is present")
    require(observed == expected, "Native passed cases differ from the complete registered order")
    trailers = [line for line in lines if re.fullmatch(r"\d+ tests passed", line)]
    require(trailers == [str(len(expected)) + " tests passed"], "Missing, duplicate or incomplete native completion")
    oracle_lines = [line for line in lines if line.startswith("physical hash oracle:")]
    require(len(oracle_lines) == 2, "Expected the direct witness and final production oracle trailer")
    interim = re.fullmatch(r"physical hash oracle: (\d+) direct World comparisons, (\d+) oracle-checked production hashes so far", oracle_lines[0])
    final = re.fullmatch(r"physical hash oracle: (\d+) production hashes compared with the per-byte oracle in this run, (\d+) differences", oracle_lines[1])
    require(interim is not None and final is not None, "Malformed or reordered oracle witnesses")
    direct, partial = map(int, interim.groups())
    production, differences = map(int, final.groups())
    require(direct > 0 and partial > 0 and production >= max(partial, MINIMUM_PRODUCTION_HASHES) and differences == 0,
            "Production fingerprint oracle population or equality failed")
    require(lines[-2:] == [trailers[0], oracle_lines[1]], "Native process did not finish with both completion trailers")
    return {"status": "passed", "cases": len(expected), "case_names": expected,
        "direct_world_comparisons": direct, "interim_production_hashes": partial,
        "production_hashes_compared": production, "differences": differences,
        "minimum_production_hashes": MINIMUM_PRODUCTION_HASHES, "exit_code": exit_code,
        "scope": "Full registered native case completion and final oracle witness; no graphical or performance claim"}

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--log", type=Path, required=True)
    parser.add_argument("--exit-code-file", type=Path, required=True)
    parser.add_argument("--binary", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(re.fullmatch(r"[0-9a-f]{40}", args.source_sha), "Exact source commit required")
    actual = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip()
    require(actual == args.source_sha, "Completion checkout differs from source identity")
    source = subprocess.check_output(["git", "-C", str(ROOT), "show",
        args.source_sha + ":native/tests/test_world.cpp"], text=True)
    paths = {"log": args.log, "exit_code": args.exit_code_file, "executable": args.binary}
    identities = {name: sha(path) for name, path in paths.items()}
    result = {"source_sha": args.source_sha, "sha256": identities}
    try:
        result.update(validate_output(source, args.log.read_text(encoding="utf-8-sig"),
                                      int(args.exit_code_file.read_text().strip())))
        require({name: sha(path) for name, path in paths.items()} == identities,
                "Native evidence changed during validation")
    except (ValueError, UnicodeError) as error:
        result.update(status="failed", error=str(error))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key:value for key,value in result.items() if key != "case_names"}, sort_keys=True))
    return 0 if result["status"] == "passed" else 1

if __name__ == "__main__":
    raise SystemExit(main())
