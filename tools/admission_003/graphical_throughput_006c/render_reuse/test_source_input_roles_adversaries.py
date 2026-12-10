#!/usr/bin/env python3
"""Refuse coherently resealed changes to the authenticated source-input roles."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import tempfile

import verify_source_input_roles_independent as reader


def omit_declaration(inventory, plan):
    inventory["source_input_reference_declarations"].pop()
    plan["source_input_reference_declarations"] = copy.deepcopy(inventory["source_input_reference_declarations"])


def downgrade_provenance(inventory, plan):
    for row in inventory["authenticated_source_input_payloads"]:
        if row["git_path"] in reader.COMPILED:
            row["role"] = "authenticated_source_or_configuration_payload"
            break
    plan["authenticated_source_input_payloads"] = copy.deepcopy(inventory["authenticated_source_input_payloads"])


def escape_prefix(inventory, plan):
    next(row for row in inventory["receipts"] if not row["path"].startswith(reader.PREFIX))["role"] = "authenticated_source_or_configuration_payload"


def omit_reader(inventory, plan):
    identity = "352fcbc4664224d5684deea09322d8f3ff5045b17e055f76e0ac81c4b628523b"
    inventory["source_sha256"] = [row for row in inventory["source_sha256"] if row["sha256"] != identity]
    plan["source_records"] = [row for row in plan["source_records"] if row["sha256"] != identity]
    plan["source_count"] -= 1
    plan["resolved_count"] -= 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, required=True)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--plan", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    original_inventory, original_plan = reader.read(args.inventory), reader.read(args.plan)
    results = []
    with tempfile.TemporaryDirectory(prefix="006c-role-adversaries-", dir=args.workspace) as temporary:
        for label, mutation in (("omitted historical declaration", omit_declaration),
                                ("downgraded current provenance", downgrade_provenance),
                                ("role outside authenticated prefix", escape_prefix),
                                ("coherently omitted historical reader", omit_reader)):
            inventory, plan = copy.deepcopy(original_inventory), copy.deepcopy(original_plan)
            mutation(inventory, plan)
            inventory_path, plan_path = Path(temporary) / "inventory.json", Path(temporary) / "plan.json"
            inventory_path.write_text(json.dumps(inventory))
            plan_path.write_text(json.dumps(plan))
            try:
                reader.verify(args.workspace.resolve(), inventory_path, plan_path)
            except ValueError as error:
                results.append({"case": label, "status": "REFUSED", "reason": str(error)})
            else:
                raise AssertionError("Accepted invalid role change: " + label)
    report = {"schema": "cybersand.006c.source-input-role-adversaries.v1", "status": "PASS",
              "source_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "independent_reader_sha256": hashlib.sha256(Path(reader.__file__).read_bytes()).hexdigest(),
              "cases": results}
    args.output.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
