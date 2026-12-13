#!/usr/bin/env python3
"""Recover original seeds from frozen ZIPs and add scoped current dispositions.

Original verdicts stay immutable. Narrower current passes never close them.
"""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import audit_candidate_campaigns as audit
from runtime_publication import OriginalArchive

FROZEN = audit.frozen
IO_KEYS = {"receipt", "sample_path", "events_path", "request", "ordinal", "label", "repetition"}
DESCRIPTIVE_KEYS = {"description", "tags", "oracle_contract_sha256"}


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def canonical_sha(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()).hexdigest()


def normalized_files(mapping):
    return {k.replace("\\", "/"): v for k, v in mapping.items()}


def configuration_projection(value):
    result = {k: v for k, v in value.items() if k not in IO_KEYS | DESCRIPTIVE_KEYS}
    result.setdefault("graphical", False)
    return result


def archive_json(archive, member):
    require(member in archive.names, "Missing original member: " + member)
    return json.loads(archive.zip.read(member))


def read_original_archive(path, metadata, expected_sha, lab_source, target_source, run_id):
    require(FROZEN.sha(path) == expected_sha, "Original archive hash changed")
    require(metadata["size_in_bytes"] == path.stat().st_size
            and metadata["digest"] == "sha256:" + expected_sha
            and metadata["workflow_run"]["id"] == run_id
            and metadata["workflow_run"]["head_sha"] == lab_source, "Original API identity")
    archive = OriginalArchive(path)
    records, counts = [], Counter()
    for suite in FROZEN.FULL:
        if suite + "/campaign.json" not in archive.names:
            continue
        campaign = archive_json(archive, suite + "/campaign.json")
        identity = archive_json(archive, suite + "/identity.json")
        plan = archive_json(archive, suite + "/plan.json")
        require(identity["lab_source"] == lab_source and identity["target_source"] == target_source, "Original source identity")
        require(campaign["completed"] and len(plan) == len(campaign["results"]), "Incomplete original campaign")
        for member, field in (("identity.json", "identity_sha256"), ("plan.json", "plan_sha256")):
            require(hashlib.sha256(archive.zip.read(suite + "/" + member)).hexdigest() == campaign[field], "Original plan/identity hash")
        require(dict(Counter(r["disposition"] for r in campaign["results"])) == campaign["counts"], "Original result counts")
        for config, result in zip(plan, campaign["results"]):
            prefix = suite + "/cases/" + result["label"] + "/"
            require(result["configuration"] == config, "Original result/configuration mismatch")
            require(archive_json(archive, prefix + "evaluation.json") == result, "Original evaluation mismatch")
            request = archive_json(archive, prefix + "request.json")
            require({k: request[k] for k in config} == config and type(request.get("seed")) is int, "Original request/configuration/seed")
            for member in ("request.json", "receipt.json"):
                require(hashlib.sha256(archive.zip.read(prefix + member)).hexdigest() == result["artifact_hashes"][member], "Original member changed")
            records.append({"suite": suite, "artifact_id": metadata["id"],
                            "evaluation_member": prefix + "evaluation.json", "request": request,
                            "result": result, "identity": identity,
                            "request_sha256": result["artifact_hashes"]["request.json"],
                            "receipt_sha256": result["artifact_hashes"]["receipt.json"],
                            "identity_sha256": campaign["identity_sha256"]})
            counts[result["disposition"]] += 1
    inventory = {"artifact_id": metadata["id"], "sha256": expected_sha,
                 "bytes": path.stat().st_size, "members": len(archive.names),
                 "all_crc_valid": True, "counts": dict(counts), "original_verdicts_changed": False}
    archive.zip.close()
    return records, inventory


def equivalent(a, b):
    if isinstance(a, bool) or isinstance(b, bool):
        return type(a) is type(b) and a == b
    if isinstance(a, dict) and isinstance(b, dict):
        return a.keys() == b.keys() and all(equivalent(a[k], b[k]) for k in a)
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(equivalent(x, y) for x, y in zip(a, b))
    return a == b


def relation(original, fresh, fresh_identity):
    request, cfg = original["request"], fresh["configuration"]
    before, after = configuration_projection(request), configuration_projection(cfg)
    different = sorted(k for k in before.keys() | after.keys()
                       if k not in before or k not in after or not equivalent(before[k], after[k]))
    old_files = normalized_files(original["identity"]["lab_files"])
    new_files = normalized_files(fresh_identity["lab_files"])
    module = "godot/" + str(request["module"]).removeprefix("res://")
    same_fixture = old_files.get(module) == new_files.get(module) and module in old_files
    same_engine = all(original["identity"][k] == fresh_identity[k] for k in ("godot_sha256", "godot_version"))
    same_oracle = equivalent(request.get("oracle_contract"), cfg.get("oracle_contract"))
    return {"configuration_equal_except_output_and_labels": not different,
            "configuration_differences": different,
            "same_case_fixture_bytes": same_fixture, "same_case_oracle": same_oracle,
            "same_engine_bytes": same_engine,
            "original_fixture_sha256": old_files.get(module), "current_fixture_sha256": new_files.get(module),
            "matched_original_execution_scope": not different and same_fixture and same_engine and same_oracle,
            "scope": "Application/backend corrections intentionally differ; original case fixture, engine, oracle and execution settings must match for scope closure"}


def disposition(old, counterparts):
    exact = [r for r in counterparts if r["scope_comparison"]["matched_original_execution_scope"]]
    outcomes = {r["disposition"] for r in exact}
    if not exact:
        return {"status": "ORIGINAL_SCOPE_NOT_REEXECUTED", "original_scope_closed": False,
                "reason": "Related fresh cases differ in configuration, fixture, engine or oracle; a narrower positive cannot close the original execution"}
    if old == "FAIL":
        if "FAIL" in outcomes:
            return {"status": "REPRODUCED_ON_PRODUCTION_CANDIDATE", "original_scope_closed": False,
                    "reason": "A current source-bound counterpart retains physical failure"}
        if outcomes == {"PASS"}:
            return {"status": "CORRECTED_AND_FRESHLY_QUALIFIED", "original_scope_closed": True,
                    "reason": "Current execution passes the same case fixture/oracle/settings; original FAIL remains immutable"}
    if old == "DEGRADED" and "DEGRADED" in outcomes:
        return {"status": "UNRESOLVED_DEGRADATION", "original_scope_closed": False,
                "reason": "Current matched execution retains degradation"}
    if old == "CONTROL_INVALID":
        if outcomes == {"CONTROL_DETECTED"}:
            return {"status": "CONTROL_CORRECTED_AND_FRESHLY_QUALIFIED", "original_scope_closed": True,
                    "reason": "Current control yields its registered negative signature; original CONTROL_INVALID remains immutable"}
        return {"status": "APPARATUS_LIMITATION_RETAINED", "original_scope_closed": False,
                "reason": "Negative control remains unsuitable for complete admission; retained reductions are separate evidence"}
    return {"status": "UNRESOLVED_OR_CHANGED_CURRENT_OUTCOME", "original_scope_closed": False,
            "reason": "Current dispositions do not establish closure of the original scope"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--originals", type=Path, required=True,
                        help="Parent containing original-835-RUN and original-854-RUN archive directories")
    parser.add_argument("--campaign", type=Path, action="append", required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), "Preserve prior disposition ledger")
    anchors_path = Path(__file__).with_name("historical_campaign_anchors.json")
    anchors = FROZEN.load(anchors_path)
    history = FROZEN.load(FROZEN.LEDGER)
    frozen_rows = FROZEN.historical_rows(history)
    indexed = {(r["original_archive"]["artifact_id"], r["original_archive"]["evaluation_member"]): r for r in frozen_rows}
    fresh, campaigns = [], []
    for path in args.campaign:
        info, current = audit.campaign(path.resolve(), "production")
        require(info["identity"]["lab_source"] == args.expected_source
                and info["identity"]["target_source"] == args.expected_source, "Unexpected current source")
        fresh.extend((row, info["identity"]) for row in current)
        campaigns.append({k: v for k, v in info.items() if k != "identity"})
    require(len({(c["platform"], c["adapter"]) for c in campaigns}) == len(campaigns), "Ambiguous fresh counterparts")
    datasets, rows = [], []
    for dataset in anchors["datasets"]:
        folder = args.originals / (("original-835-" if dataset["name"] == "original-835" else "original-854-") + str(dataset["run_id"]))
        records, inventories, counts = [], [], Counter()
        for artifact in dataset["artifacts"]:
            path = folder / (artifact["name"] + ".zip")
            metadata = FROZEN.load(path.with_suffix(".metadata.json"))
            require(metadata["id"] == artifact["id"] and path.stat().st_size == artifact["bytes"], "Pinned original artifact identity")
            original, inventory = read_original_archive(path, metadata, artifact["sha256"], dataset["lab_source"], dataset["target_source"], dataset["run_id"])
            records.extend(original)
            inventories.append(inventory)
            counts.update(inventory["counts"])
        require(dict(counts) == dataset["expected_counts"], "Declared historical totals changed: " + dataset["name"])
        nonpassing = [r for r in records if r["result"]["disposition"] in ("FAIL", "DEGRADED", "CONTROL_INVALID")]
        if dataset["name"] == "original-835":
            require(len(nonpassing) == 75 and len(records) == 620, "Original 620/75 accounting")
        for original in nonpassing:
            result, request, identity = original["result"], original["request"], original["identity"]
            platform = str(identity["platform"]).split("-", 1)[0].lower()
            adapter, case = request["adapter"], request["case"]
            old_index = indexed.get((original["artifact_id"], original["evaluation_member"]))
            if dataset["name"] == "original-835":
                require(old_index is not None and old_index["original"] == result["disposition"]
                        and old_index["case_id"] == case and old_index["bodies"] == request["bodies"]
                        and old_index["os"] == platform and old_index["adapter"] == adapter,
                        "Original frozen row no longer matches its archive")
            counterparts = []
            for current, current_identity in fresh:
                if (current["platform"], current["adapter"], current["case"]) != (platform, adapter, case):
                    continue
                counterparts.append({k: current[k] for k in ("campaign", "label", "disposition", "failed_check_codes", "identity_sha256")}
                                    | {"source": args.expected_source,
                                       "seed": current["configuration"]["seed"],
                                       "population": current["configuration"]["bodies"],
                                       "steps": current["configuration"]["steps"],
                                       "receipt_sha256": current["artifact_hashes"].get("receipt.json"),
                                       "scope_comparison": relation(original, current, current_identity)})
            key = {"run": dataset["run_id"], "source": dataset["lab_source"],
                   "target_source": dataset["target_source"], "platform": platform,
                   "adapter": adapter, "suite": original["suite"], "case": case,
                   "seed": request["seed"], "repetition": request["repetition"],
                   "population": request["bodies"], "steps": request["steps"],
                   "artifact_id": original["artifact_id"], "case_member": original["evaluation_member"]}
            configuration = configuration_projection(request)
            configuration["oracle_contract"] = {"sha256": canonical_sha(configuration.get("oracle_contract"))}
            rows.append({"key": key, "key_sha256": canonical_sha(key), "dataset": dataset["name"],
                         "original_verdict": result["disposition"], "original_verdict_preserved": True,
                         "original_failed_codes": result["failed_check_codes"],
                         "original_configuration": configuration,
                         "original_request_sha256": original["request_sha256"],
                         "original_receipt_sha256": original["receipt_sha256"],
                         "original_identity_sha256": original["identity_sha256"],
                         "frozen_835_index_entry": old_index,
                         "current_disposition": disposition(result["disposition"], counterparts),
                         "fresh_counterparts": counterparts})
        datasets.append({"name": dataset["name"], "run": dataset["run_id"],
                         "lab_source": dataset["lab_source"], "target_source": dataset["target_source"],
                         "counts": dict(counts), "executions": len(records),
                         "nonpassing_rows": len(nonpassing), "original_archives": inventories})
    require(len({r["key_sha256"] for r in rows}) == len(rows), "Duplicate original execution identity")
    report = {"schema": "cybersand.rapier-production.original-disposition-ledger.v1",
              "custody_valid": True, "owner_physical_acceptance": False, "disposition": "Draft/HOLD",
              "original_verdicts_changed": False, "source": args.expected_source,
              "historical_anchor_sha256": FROZEN.sha(anchors_path),
              "frozen_835_index_sha256": FROZEN.sha(FROZEN.LEDGER),
              "datasets": datasets, "fresh_campaigns": campaigns, "rows": rows,
              "current_scope_dispositions": dict(Counter(r["current_disposition"]["status"] for r in rows)),
              "scope": "Per-original-row, archive-recovered seed/configuration; current matched evidence never rewrites original verdict or qualifies an unexecuted broader duration/population"}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as stream:
        json.dump(report, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")
    print(json.dumps({"datasets": [{k: d[k] for k in ("name", "executions", "nonpassing_rows", "counts")} for d in datasets],
                      "current_scope_dispositions": report["current_scope_dispositions"]}, sort_keys=True))


if __name__ == "__main__":
    main()
