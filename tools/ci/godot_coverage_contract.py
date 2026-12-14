#!/usr/bin/env python3
"""Compare complete Godot execution contracts independently of shard placement.

This is a preservation review, not a qualification result. It cannot authenticate
an execution, runtime, test predicate's source bytes, or an artifact. Those remain
the responsibility of the canonical source review and platform evidence reducers.
"""

import argparse
import hashlib
import json
import math
from pathlib import Path
import re

from performance_history import strict_json
import run_godot_regressions as runner


PLATFORMS = ("linux", "windows")
REFERENCE_CASE_COUNTS = {"linux": 2103, "windows": 2067}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def canonical_digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"),
                                     allow_nan=False).encode()).hexdigest()


def execution_contract(case):
    require(isinstance(case, dict), "Invalid case contract")
    name, flags = case.get("name"), case.get("flags")
    timeout = case.get("timeout_seconds")
    require(isinstance(name, str) and name and "\0" not in name, "Invalid case identity")
    require(isinstance(flags, list) and all(isinstance(flag, str) and "\0" not in flag for flag in flags),
            "Invalid execution flags: " + name)
    require(type(timeout) in (int, float) and math.isfinite(timeout) and timeout > 0,
            "Invalid case timeout: " + name)
    require(type(case.get("requires_display")) is bool, "Invalid display contract: " + name)
    return {"name": name, "flags": flags, "timeout_seconds": timeout,
            "requires_display": case["requires_display"]}


def inventory(document, *, expected_source=None):
    require(isinstance(document, dict) and set(document) == set(PLATFORMS),
            "Complete Linux and Windows platform plans required")
    result = {}
    for platform in PLATFORMS:
        plan = document[platform]
        require(isinstance(plan, dict) and plan.get("schema") == "godot-hosted-job-plan-v2"
                and plan.get("platform") == platform, "Invalid platform plan: " + platform)
        source = plan.get("source", {})
        require(isinstance(source, dict) and {"commit", "tree", "tracked_delta_sha256"}.issubset(source)
                and re.fullmatch(r"[0-9a-f]{40}", str(source.get("commit", "")))
                and re.fullmatch(r"[0-9a-f]{40}", str(source.get("tree", "")))
                and source.get("tracked_delta_sha256") is None, "Uncommitted plan source: " + platform)
        if expected_source is not None:
            require(source["commit"] == expected_source, "Incorrect plan source: " + platform)
        count = plan.get("shard_count")
        require(type(count) is int and 1 <= count <= 256, "Invalid shard count: " + platform)
        shards = plan.get("shards")
        require(isinstance(shards, list) and len(shards) == count
                and canonical_digest(plan.get("matrix")) == canonical_digest({"shard": list(range(count))}),
                "Incomplete shard plan: " + platform)
        cases, assignments = {}, {}
        for index, shard in enumerate(shards):
            require(isinstance(shard, dict) and type(shard.get("index")) is int and shard["index"] == index
                    and isinstance(shard.get("cases"), list) and shard["cases"], "Invalid shard: " + platform)
            for raw in shard["cases"]:
                case = execution_contract(raw)
                name = case["name"]
                require(name not in cases, "Duplicate case identity: " + platform + ":" + name)
                cases[name] = case
                assignments[name] = index
        require(type(plan.get("case_count")) is int and plan["case_count"] == len(cases),
                "Incomplete declared case population: " + platform)
        units = runner.architecture_context.scheduling_units([
            runner.Case(case["name"], tuple(case["flags"]), case["timeout_seconds"], 1,
                        case["requires_display"]) for case in cases.values()])
        for unit in units:
            indices = {assignments[case.name] for case in unit}
            require(len(indices) == 1, "Indivisible dependency unit split across shards: " + platform)
            shard = shards[next(iter(indices))]
            names = [case.name for case in unit]
            require([row["name"] for row in shard["cases"] if row["name"] in names] == names,
                    "Dependency producer/reopen order changed: " + platform)
        require(isinstance(plan.get("execution_policy"), dict) and plan["execution_policy"],
                "Missing execution policy: " + platform)
        result[platform] = {"plan": plan, "cases": cases, "assignments": assignments}
    require(document["linux"]["source"] == document["windows"]["source"],
            "Mixed platform plan source identities")
    return result


def compare(before, after, *, expected_before=None, expected_after=None, reference_counts=None):
    originals = inventory(before, expected_source=expected_before)
    candidates = inventory(after, expected_source=expected_after)
    platforms = {}
    for platform in PLATFORMS:
        old, new = originals[platform], candidates[platform]
        if reference_counts is not None:
            require(len(old["cases"]) == reference_counts[platform],
                    "Original reference population differs: " + platform)
        require(old["cases"] == new["cases"], "Case population or execution contract changed: " + platform)
        require(canonical_digest(old["plan"]["execution_policy"]) == canonical_digest(new["plan"]["execution_policy"]),
                "Execution policy changed: " + platform)
        mapping = [{"case": name, "contract": old["cases"][name],
                    "contract_sha256": canonical_digest(old["cases"][name]),
                    "original_shard": old["assignments"][name],
                    "candidate_shard": new["assignments"][name]}
                   for name in sorted(old["cases"])]
        platforms[platform] = {
            "case_count": len(mapping),
            "original_shard_count": old["plan"]["shard_count"],
            "candidate_shard_count": new["plan"]["shard_count"],
            "contracts_sha256": canonical_digest([row["contract"] for row in mapping]),
            "mapping": mapping,
        }
    return {"schema": "godot-execution-contract-preservation-v1", "status": "preserved",
            "qualification_status": "not_evaluated",
            "scope": "Complete case identities, flags, process deadlines, display predicates and execution policy; "
                     "source predicates and actual execution require independent review and canonical reducers",
            "original_source": before["linux"]["source"], "candidate_source": after["linux"]["source"],
            "original_plan_sha256": canonical_digest(before), "candidate_plan_sha256": canonical_digest(after),
            "total_case_count": sum(row["case_count"] for row in platforms.values()), "platforms": platforms}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path, required=True)
    parser.add_argument("--after", type=Path, required=True)
    parser.add_argument("--expected-before-source", required=True)
    parser.add_argument("--expected-after-source", required=True)
    parser.add_argument("--reference-976", action="store_true", help="Require the admitted 2103 Linux / 2067 Windows population")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    result = {"schema": "godot-execution-contract-preservation-v1", "status": "failed",
              "qualification_status": "not_evaluated"}
    try:
        before, after = (strict_json(path.read_bytes()) for path in (args.before, args.after))
        result = compare(before, after, expected_before=args.expected_before_source,
                         expected_after=args.expected_after_source,
                         reference_counts=REFERENCE_CASE_COUNTS if args.reference_976 else None)
    except (OSError, ValueError, RuntimeError, KeyError, TypeError) as error:
        result["error"] = f"{type(error).__name__}: {error}"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, sort_keys=True, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(json.dumps({key: value for key, value in result.items() if key != "platforms"}, sort_keys=True))
    return int(result["status"] != "preserved")


if __name__ == "__main__":
    raise SystemExit(main())
