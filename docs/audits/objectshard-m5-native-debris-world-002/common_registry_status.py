"""Map unchanged v1 fixtures to explicit NOT_RUN successor records.

Input is the exact donor generator output, not locally redefined fixtures.
No empty arrays in a NOT_RUN record are measured inventories.
The independent v1 reducer must refuse these non-executed records.
"""
import argparse
import json
import re


def records(registry, source, tree):
    if not re.fullmatch(r"[0-9a-f]{40}", source) or not re.fullmatch(r"[0-9a-f]{40}", tree):
        raise ValueError("invalid source/tree identity")
    if registry["schema"] != "cybersand.m5.fixture.v1":
        raise ValueError("fixture schema")
    cases = registry["cases"]
    if len(cases) != 405 or len({c["case_id"] for c in cases}) != 405:
        raise ValueError("frozen fixture registry cardinality")
    for fixture in cases:
        if fixture["fixture_revision"] != 1 or fixture["status"] != "NOT_RUN":
            raise ValueError("not an unchanged registry input")
        yield {
            "schema": "cybersand.m5.evidence.v1",
            "case_id": fixture["case_id"],
            "source_commit": source, "source_tree": tree,
            "implementation": "native-world-debris-v2",
            "version": "2", "representation": "lattice",
            "scope": "actual_world", "status": "NOT_RUN",
            "fixture_revision": 1,
            "registered_fixture": fixture,
            "initial_owners": [], "initial": [], "events": [],
            "final_owners": [], "final": [],
            "physical": {
                "mass_policy": None, "native_intervals": None,
                "segments": None, "duration_s": None,
                "initial_pose": None, "final_pose": None,
                "initial_momentum": None, "final_momentum": None,
                "angular_residual": None, "linear_residual": None,
                "energy_residual": None, "penetration": None,
                "collision": None, "deposition": None,
                "admitted_population": None, "active_population": None,
                "acknowledgement_scope": "not executed"
            },
            "cost": dict.fromkeys((
                "clock", "preparation", "reservation", "commitment",
                "physical_mutation", "acknowledgement", "queue_wait",
                "native_readback", "retirement", "publication", "memory_bytes"
            )),
            "platform": dict.fromkeys(("os", "architecture", "compiler", "runtime", "worker_count")),
            "refusals": [{
                "reason": "UNMATCHED_FIXTURE",
                "detail": "Local World specimens use provisional gravity, snapped cell geometry and fixture-authored release; no matched Registry debit or v1 physical run.",
                "inventory_observed": False
            }],
            "transformations": []
        }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("fixtures")
    p.add_argument("source")
    p.add_argument("tree")
    args = p.parse_args()
    with open(args.fixtures, encoding="utf-8") as f:
        registry = json.load(f)
    for record in records(registry, args.source, args.tree):
        print(json.dumps(record, sort_keys=True, separators=(",", ":")))


if __name__ == "__main__":
    main()
