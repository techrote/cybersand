#!/usr/bin/env python3
"""Independently check the narrowly authenticated source-input/receipt boundary."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re


PREFIX = "qualification-evidence/atlas-recovery-cohort/executed-inputs/"
INDEX = "qualification-evidence/atlas-recovery-cohort/complete-executed-source-index.json"
INDEX_SHA = "82b682d84cdf21e62cac902cd73bbddbaf42ab001b7b74f4202aec0f19b7fd73"
COMPILED = {
    "godot/addons/cybersand_native/runtime-provenance.json",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
    "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
}
KEYS = {"source", "sources", "source_hashes", "source_files", "production", "source_inputs",
        "source_sha256", "observer_sha256", "probe_sha256", "shader_code_sha256", "shader_sha256",
        "helper_sha256", "expected_probe_sha256", "actual_probe_sha256", "independent_reader_sha256",
        "reader_sha256", "original_reader_sha256"}
SOURCE = "af87ef98bf09f21efb32b8c0a2ab1c46b77c2634"
REAL_PRIOR_REFUSALS = {
    "352fcbc4664224d5684deea09322d8f3ff5045b17e055f76e0ac81c4b628523b": "historical independent numerical reader",
    "702f47a087a854722b2f6c538ee3398409f0d2cce2a43e101172940c9acc21d4": "actual original build_windows_msvc.bat checkout",
    "fbc4afc8931ef95bc6810ebb68da5d729fc2e96ce5bdc6780baf1eb09b8a3aa4": "actual original .gitattributes checkout",
    "16e5976bc0c1051b1b2d4ab61f1aee660a6a40ab479822bc5362a1b57fb5b58a": "current Rapier production-applicability dependency",
    "f5fad74d996bc4031bc30965c541f5641bb4ab709b2947477c59224f79276986": "current Rapier patch-applicability dependency",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def pairs(items):
    result = {}
    for key, value in items:
        require(key not in result, "duplicate JSON key: " + key)
        result[key] = value
    return result


def read(path):
    return json.loads(path.read_bytes(), object_pairs_hook=pairs)


def values(value, parts=()):
    if isinstance(value, dict):
        for key, child in value.items():
            yield from values(child, parts + (key,))
    elif isinstance(value, list):
        for key, child in enumerate(value):
            yield from values(child, parts + (key,))
    elif isinstance(value, str):
        yield parts, value


def pointer(parts):
    return "/" + "/".join(str(part).replace("~", "~0").replace("/", "~1") for part in parts)


def occurrences(rows):
    result = set()
    for row in rows:
        for occurrence in row["occurrences"]:
            for receipt in occurrence["receipts"]:
                item = (row["sha256"], receipt, occurrence["pointer"], occurrence.get("key", ""))
                require(item not in result, "duplicate source occurrence")
                result.add(item)
    return result


def verify(workspace, inventory_path, plan_path):
    inventory, plan = read(inventory_path), read(plan_path)
    index_path = workspace / INDEX
    require(sha(index_path.read_bytes()) == INDEX_SHA, "authenticated source index differs")
    index = read(index_path)
    require(index["schema"] == "cybersand.006c.complete-executed-source-index.v1", "source index schema differs")
    members = {row["path"]: row for row in index["members"]}
    require(len(members) == len(index["members"]) == 16813, "complete original source index population differs")
    inputs = {name: row for name, row in members.items() if row["retained"] and name.endswith(".json")}
    require(len(inputs) == 262 and COMPILED <= inputs.keys(), "exact JSON source-input population differs")
    require(set(path.relative_to(workspace / PREFIX).as_posix()
                for path in (workspace / PREFIX).rglob("*.json")) == set(inputs), "missing or extra JSON input")
    payloads = {row["git_path"]: row for row in inventory["authenticated_source_input_payloads"]}
    require(len(payloads) == len(inventory["authenticated_source_input_payloads"]) == 262
            and payloads.keys() == inputs.keys(), "classified input population differs")
    receipt_map = {row["path"]: row for row in inventory["receipts"]}
    require(len(receipt_map) == len(inventory["receipts"]), "duplicate inventoried receipt")
    required = occurrences(inventory["source_sha256"])
    declarations = occurrences(inventory["source_input_reference_declarations"])
    expected_declarations = set()
    compiled_occurrences = set()
    compiled_dependencies = []
    addendum = workspace / "qualification-evidence/atlas-runtime-source-addendum"
    addendum_receipt = read(addendum / "RECOVERY.json")
    recovered = {row["path"]: row for row in addendum_receipt["files"]}
    require(addendum_receipt["source"] == SOURCE and len(recovered) == 15
            and sum(row["bytes"] for row in recovered.values()) == 52202, "separate compiled-source addendum differs")
    missing_dependencies = set()
    for name, expected in inputs.items():
        path = workspace / PREFIX / name
        data = path.read_bytes()
        require(expected["type"] == "0" and len(data) == expected["bytes"]
                and sha(data) == expected["sha256"], "source-input bytes differ: " + name)
        role = "consumed_compiled_runtime_provenance" if name in COMPILED else "authenticated_source_or_configuration_payload"
        expected_record = {"path": PREFIX + name, "git_path": name, "bytes": len(data), "sha256": sha(data),
                           "role": role, "authenticated_index_sha256": INDEX_SHA}
        require(payloads[name] == expected_record, "source-input classification differs: " + name)
        require(receipt_map[PREFIX + name] == {key: value for key, value in expected_record.items()
                                             if key in {"path", "bytes", "sha256", "role"}}, "input receipt identity differs")
        document = json.loads(data, object_pairs_hook=pairs)
        for parts, value in values(document):
            if re.fullmatch("[0-9a-f]{64}", value) and any(str(part) in KEYS for part in parts):
                item = (value, PREFIX + name, pointer(parts), str(parts[-1]) if parts else "")
                if name in COMPILED:
                    compiled_occurrences.add(item)
                else:
                    expected_declarations.add(item)
        if name in COMPILED:
            for dependency, expected_sha in document["source_inputs"].items():
                dependency_path = workspace / PREFIX / dependency
                if not dependency_path.is_file():
                    missing_dependencies.add(dependency)
                    require(dependency in recovered and dependency in members, "unrecoverable compiled dependency")
                    dependency_path = addendum / "files" / dependency
                    dependency_data = dependency_path.read_bytes()
                    require(len(dependency_data) == recovered[dependency]["bytes"] == members[dependency]["bytes"]
                            and sha(dependency_data) == recovered[dependency]["sha256"] == members[dependency]["sha256"],
                            "compiled-source addendum member differs")
                else:
                    dependency_data = dependency_path.read_bytes()
                require(sha(dependency_data.replace(b"\r\n", b"\n")) == expected_sha, "compiled source dependency differs")
                compiled_dependencies.append((name, dependency, expected_sha))
    require(missing_dependencies == set(recovered), "compiled-source addendum population differs")
    require(declarations == expected_declarations, "declaration role changed, omitted or broadened")
    require(compiled_occurrences <= required and not compiled_occurrences.intersection(declarations),
            "current compiled provenance was downgraded to historical data")
    require(not required.intersection(declarations), "an occurrence has conflicting roles")
    for name, row in receipt_map.items():
        if not name.startswith(PREFIX):
            require(row["role"] == "mission_evidence_or_review_receipt", "role boundary escaped exact authenticated input prefix")
    source_ids = {row["sha256"] for row in inventory["source_sha256"]}
    records = {row["sha256"]: row for row in plan["source_records"]}
    require(source_ids == records.keys() and len(records) == plan["source_count"] == plan["resolved_count"]
            and not plan["unresolved"] and all(row["resolution"] for row in records.values()), "required source closure incomplete")
    require(REAL_PRIOR_REFUSALS.keys() <= source_ids, "genuine prior source obligation was removed")
    for field in ("authenticated_source_input_payloads", "source_input_reference_declarations", "source_input_role_boundary",
                  "derived_native_state_sha256"):
        require(inventory[field] == plan[field], "plan role/state metadata differs: " + field)
    require(len(inventory["derived_native_state_sha256"]) == 39, "original separately classified architecture states changed")
    require(not inventory["skipped_receipts"], "inventory has skipped receipt obligations")
    return {"schema": "cybersand.006c.independent-source-input-role-review.v1", "status": "PASS",
            "independent_reader_sha256": sha(Path(__file__).read_bytes()),
            "inventory_path": str(inventory_path.relative_to(workspace)), "inventory_sha256": sha(inventory_path.read_bytes()),
            "plan_path": str(plan_path.relative_to(workspace)), "plan_sha256": sha(plan_path.read_bytes()),
            "authenticated_source_index": {"path": INDEX, "sha256": INDEX_SHA, "complete_members": len(members)},
            "json_input_payloads": len(inputs), "source_config_payloads": len(inputs) - len(COMPILED),
            "compiled_provenance_payloads": sorted(COMPILED), "compiled_dependency_observations": len(compiled_dependencies),
            "compiled_provenance_occurrences_still_required": len(compiled_occurrences),
            "compiled_source_addendum_files": len(recovered), "compiled_source_addendum_bytes": 52202,
            "retained_declaration_identities": len(inventory["source_input_reference_declarations"]),
            "retained_declaration_occurrences": len(declarations), "required_source_identities": len(source_ids),
            "genuine_prior_refusals_still_required": REAL_PRIOR_REFUSALS,
            "separate_original_native_state_identities": 39,
            "scope": "Exact copied input/configuration bytes remain recoverable source inputs. Historical declarations inside those authenticated payloads are retained as data, not asserted as new 006C executions. All current compiled-runtime provenance and actual original/mission/reader receipt obligations remain required. This role review complements, and does not replace, full isolated bundle/patch/source-byte closure verification."}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = verify(args.workspace.resolve(), args.inventory.resolve(), args.plan.resolve())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
