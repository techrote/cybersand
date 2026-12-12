#!/usr/bin/env python3
"""Append exact original-request replay evidence without rewriting old verdicts.

The original ZIPs are reopened and authenticated. Repetition, population, seed,
duration, fixture, oracle and engine must match before an old scope is updated.
An executed campaign can remain physically failed; those meanings stay separate.
"""
from __future__ import annotations

import argparse
from collections import Counter
import copy
import json
from pathlib import Path

import audit_candidate_campaigns as audit
import build_disposition_ledger as ledger

FROZEN = audit.frozen


def replay_relation(original, current, identity):
    relation = ledger.relation(original, current, identity)
    repetition_matches = (type(original["request"].get("repetition")) is int
                          and type(current["configuration"].get("repetition")) is int
                          and original["request"]["repetition"] == current["configuration"]["repetition"])
    relation["same_repetition"] = repetition_matches
    relation["matched_original_execution_scope"] &= repetition_matches
    return relation


def checked_original(old, original):
    """Bind the additive ledger row back to its immutable original receipt."""
    key, request, identity, result = old["key"], original["request"], original["identity"], original["result"]
    ledger.require(old["key_sha256"] == ledger.canonical_sha(key), "Original key digest changed")
    ledger.require(key["artifact_id"] == original["artifact_id"]
                   and key["case_member"] == original["evaluation_member"], "Original member identity")
    ledger.require(old["original_verdict"] == result["disposition"]
                   and old["original_failed_codes"] == result["failed_check_codes"]
                   and old["original_verdict_preserved"] is True, "Original verdict was altered")
    ledger.require(all(key[k] == request[k] for k in ("case", "adapter", "seed", "steps", "repetition"))
                   and key["population"] == request["bodies"]
                   and key["platform"] == str(identity["platform"]).split("-", 1)[0].lower()
                   and key["source"] == identity["lab_source"]
                   and key["target_source"] == identity["target_source"], "Original scope identity")
    for field in ("request_sha256", "receipt_sha256", "identity_sha256"):
        ledger.require(old["original_" + field] == original[field], "Original evidence hash changed: " + field)
    configuration = ledger.configuration_projection(request)
    configuration["oracle_contract"] = {"sha256": ledger.canonical_sha(configuration.get("oracle_contract"))}
    ledger.require(ledger.equivalent(configuration, old["original_configuration"]), "Original configuration changed")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ledger", type=Path, default=Path(__file__).with_name("original_dispositions_42d.json"))
    parser.add_argument("--originals", type=Path, required=True)
    parser.add_argument("--campaign", type=Path, action="append", required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    ledger.require(not args.output.exists(), "Preserve existing replay evidence")
    before = FROZEN.load(args.ledger)
    ledger.require(before["schema"] == "cybersand.rapier-production.original-disposition-ledger.v1"
                   and before["custody_valid"] is True and before["original_verdicts_changed"] is False,
                   "Prior ledger is not an authenticated original disposition ledger")
    ledger.require(len(before["rows"]) == 200 and len({r["key_sha256"] for r in before["rows"]}) == 200,
                   "Original 200-row failure/degradation/control accounting changed")
    anchors_path = Path(__file__).with_name("historical_campaign_anchors.json")
    anchors = FROZEN.load(anchors_path)
    ledger.require(before["historical_anchor_sha256"] == FROZEN.sha(anchors_path), "Original anchor identity")
    fresh, campaigns, keys = [], [], set()
    for path in args.campaign:
        info, rows = audit.campaign(path.resolve(), "original-request-replay")
        identity = info["identity"]
        ledger.require(identity["lab_source"] == args.expected_source
                       and identity["target_source"] == args.expected_source, "Unexpected replay source")
        for row in rows:
            cfg = row["configuration"]
            key = (row["platform"], row["adapter"], row["case"], cfg["bodies"], cfg["seed"], cfg["steps"], cfg["repetition"])
            ledger.require(key not in keys, "Ambiguous duplicated fresh replay: " + str(key))
            keys.add(key)
            fresh.append((row, identity))
        campaigns.append({k: v for k, v in info.items() if k != "identity"})
    # Only the original archives relevant to these platform/adapter/cases are
    # needed, but each selected archive is checked in full before any linkage.
    relevant = [row for row in before["rows"] if any(
        (current["platform"], current["adapter"], current["case"]) ==
        (row["key"]["platform"], row["key"]["adapter"], row["key"]["case"])
        for current, _ in fresh)]
    artifact_ids = {row["key"]["artifact_id"] for row in relevant}
    originals, original_archives = {}, []
    for dataset in anchors["datasets"]:
        folder = args.originals / (("original-835-" if dataset["name"] == "original-835" else "original-854-") + str(dataset["run_id"]))
        for artifact in dataset["artifacts"]:
            if artifact["id"] not in artifact_ids:
                continue
            path = folder / (artifact["name"] + ".zip")
            metadata = FROZEN.load(path.with_suffix(".metadata.json"))
            ledger.require(metadata["id"] == artifact["id"] and path.stat().st_size == artifact["bytes"], "Pinned original archive identity")
            records, inventory = ledger.read_original_archive(path, metadata, artifact["sha256"], dataset["lab_source"], dataset["target_source"], dataset["run_id"])
            originals.update({(record["artifact_id"], record["evaluation_member"]): record for record in records})
            original_archives.append(inventory)
    updates, all_dispositions = [], Counter()
    for old in before["rows"]:
        original = originals.get((old["key"]["artifact_id"], old["key"]["case_member"]))
        counterparts = []
        if original is not None:
            checked_original(old, original)
            for current, identity in fresh:
                if (current["platform"], current["adapter"], current["case"]) != (old["key"]["platform"], old["key"]["adapter"], old["key"]["case"]):
                    continue
                comparison = replay_relation(original, current, identity)
                counterparts.append({k: current[k] for k in ("campaign", "label", "disposition", "failed_check_codes", "identity_sha256")}
                                    | {"source": args.expected_source, "configuration": current["configuration"],
                                       "request_sha256": current["artifact_hashes"].get("request.json"),
                                       "receipt_sha256": current["artifact_hashes"].get("receipt.json"),
                                       "scope_comparison": comparison})
        matched = [r for r in counterparts if r["scope_comparison"]["matched_original_execution_scope"]]
        current_disposition = ledger.disposition(old["original_verdict"], matched) if matched else copy.deepcopy(old["current_disposition"])
        all_dispositions[current_disposition["status"]] += 1
        if counterparts:
            updates.append({"key": old["key"], "key_sha256": old["key_sha256"], "dataset": old["dataset"],
                            "original_verdict": old["original_verdict"], "original_verdict_preserved": True,
                            "original_receipt_sha256": old["original_receipt_sha256"],
                            "previous_disposition": old["current_disposition"],
                            "current_disposition": current_disposition, "fresh_counterparts": counterparts,
                            "matched_original_request": bool(matched)})
    report = {"schema": "cybersand.rapier-production.original-request-replay.v1",
              "custody_valid": True, "execution_valid": True, "owner_physical_acceptance": False,
              "disposition": "Draft/HOLD", "original_verdicts_changed": False,
              "previous_ledger": str(args.ledger.resolve()), "previous_ledger_sha256": FROZEN.sha(args.ledger),
              "original_nonpassing_rows": len(before["rows"]), "source": args.expected_source,
              "campaigns": campaigns, "original_archives": original_archives, "rows": updates,
              "fresh_execution_counts": dict(Counter(current["disposition"] for current, _ in fresh)),
              "independently_recomputed_motion_checks": sum(c["recomputed_motion_checks"] for c in campaigns),
              "matched_original_rows": sum(r["matched_original_request"] for r in updates),
              "updated_scope_dispositions": dict(all_dispositions),
              "scope": "Additive exact original-request evidence; original per-row verdicts and the complete prior ledger are immutable. No platform or population extrapolation."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("x") as stream:
        json.dump(report, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")
    print(json.dumps({k: report[k] for k in ("custody_valid", "fresh_execution_counts", "matched_original_rows", "updated_scope_dispositions", "independently_recomputed_motion_checks")}, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
