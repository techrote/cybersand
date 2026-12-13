"""Supplemental #840 host-turn oracle, not a replacement for donor receipts.

Rows are emitted by a future host adapter from actual before/after owner and
native observations. No engine is invoked here; --self-test uses synthetic rows.
A caller must retain raw server/worker evidence, source/runtime identities,
physical oracles, and the original #835/#797 verdicts independently.
"""
import argparse
import json
import sys
import unittest

COUNTERS = ("manual_step", "actor_tick", "command_applied", "native_response_applied",
            "sample_published")
IDENTITY = ("generation", "world_generation", "session", "epoch")


def integer(value):
    return type(value) is int and value >= 0


def audit(rows):
    """Return all observed violations. One row per attempted owner turn.

    `native_response_applied` counts consumed nonempty response identities,
    not impulses; `command_applied` counts admitted batches, not commands.
    The initial slice is one ordinary active Workbench actor cohort; no empty
    worlds, async fallback, implicit retries, or ObjectShard substeps here.
    """
    errors = []
    seen_samples = set()
    previous = None
    for index, row in enumerate(rows):
        def fail(code):
            errors.append(f"{index}:{code}")
        if not isinstance(row, dict):
            fail("row_schema")
            continue
        before, after = row.get("before"), row.get("after")
        if (not all(integer(row.get(k)) and row[k] > 0 for k in IDENTITY)
                or not integer(row.get("turn"))
                or not all(isinstance(v, dict) and all(integer(v.get(k)) for k in COUNTERS)
                           for v in (before, after))
                or not all(integer(row.get(k)) for k in ("pending_chunks", "required_revision", "installed_revision", "native_sample"))
                or not all(type(row.get(k)) is bool for k in ("command_due", "response_due", "response_valid", "flush_completed", "retired"))
                or row.get("outcome") not in ("stepped", "refused", "retired_after_step", "retired_without_step")):
            fail("row_schema")
            continue
        ident = tuple(row[k] for k in IDENTITY)
        if previous is not None:
            prev_ident, prev_turn, prev_after, prev_retired = previous
            if row["turn"] != prev_turn + 1:
                fail("turn_gap")
            if ident == prev_ident:
                if before != prev_after or prev_retired:
                    fail("counter_or_retirement_discontinuity")
            elif not prev_retired or ident[0] <= prev_ident[0]:
                fail("replacement_without_retirement_or_fresh_generation")
        delta = {k: after[k] - before[k] for k in COUNTERS}
        outcome = row["outcome"]
        if outcome in ("refused", "retired_without_step"):
            if any(delta.values()) or row["flush_completed"] or row["retired"] != (outcome == "retired_without_step"):
                fail("refusal_or_retirement_spent_authority")
        else:
            if (row["pending_chunks"] or row["required_revision"] != row["installed_revision"]
                    or (row["response_due"] and not row["response_valid"])):
                fail("terrain_or_response_fence")
            if not row["flush_completed"] or delta["manual_step"] != 1:
                fail("missing_or_duplicate_integration_flush")
            if delta["command_applied"] != int(row["command_due"]) or delta["native_response_applied"] != int(row["response_due"]):
                fail("command_or_response_consumption")
            if outcome == "stepped":
                if row["retired"] or delta["actor_tick"] != 1 or delta["sample_published"] != 1:
                    fail("completion_or_publication")
            else:
                if not row["retired"] or delta["actor_tick"] != 0 or delta["sample_published"] != 0:
                    fail("retired_completion_or_publication")
            if row["response_due"]:
                key = ident + (row["native_sample"],)
                if key in seen_samples:
                    fail("replayed_native_response")
                seen_samples.add(key)
        previous = (ident, row["turn"], after, row["retired"])
    if not rows:
        errors.append("empty_trace")
    if rows and not any(isinstance(r, dict) and r.get("outcome") == "stepped" for r in rows):
        errors.append("no_completed_active_turn")
    return errors


def row(turn=1, before=None, outcome="stepped", sample=1, generation=1):
    """Synthetic control only."""
    before = dict.fromkeys(COUNTERS, 0) if before is None else before.copy()
    after = before.copy()
    retired = outcome.startswith("retired_")
    if outcome in ("stepped", "retired_after_step"):
        for k in COUNTERS:
            after[k] += int(not retired or k not in ("actor_tick", "sample_published"))
    return dict(turn=turn, generation=generation, world_generation=1, session=1, epoch=1,
                before=before, after=after, outcome=outcome, native_sample=sample,
                pending_chunks=0, required_revision=4, installed_revision=4,
                command_due=True, response_due=True, response_valid=True,
                flush_completed=outcome in ("stepped", "retired_after_step"), retired=retired)


class Controls(unittest.TestCase):
    def test_completed(self):
        a = row()
        self.assertEqual(audit([a, row(2, a["after"], sample=2)]), [])

    def test_refusal_retry(self):
        a = row(outcome="refused")
        a["pending_chunks"] = 1
        self.assertEqual(audit([a, row(2, a["after"])]), [])

    def test_retirement_replacement(self):
        a = row()
        b = row(2, a["after"], "retired_after_step", 2)
        self.assertEqual(audit([a, b, row(3, generation=2)]), [])

    def test_explicit_retirement(self):
        a = row()
        b = row(2, a["after"], "retired_without_step", 2)
        self.assertEqual(audit([a, b, row(3, generation=2)]), [])

    def test_negative_mutations(self):
        for field, value, code in (
            ("pending_chunks", 1, "terrain_or_response_fence"),
            ("installed_revision", 3, "terrain_or_response_fence"),
            ("response_valid", False, "terrain_or_response_fence"),
            ("flush_completed", False, "missing_or_duplicate_integration_flush"),
            ("generation", True, "row_schema"),
            ("native_sample", None, "row_schema"),
        ):
            with self.subTest(field=field):
                a = row()
                a[field] = value
                self.assertIn("0:" + code, audit([a]))
        for counter, code in (("manual_step", "missing_or_duplicate_integration_flush"),
                              ("actor_tick", "completion_or_publication"),
                              ("sample_published", "completion_or_publication"),
                              ("command_applied", "command_or_response_consumption"),
                              ("native_response_applied", "command_or_response_consumption")):
            with self.subTest(counter=counter):
                a = row()
                a["after"][counter] = 0
                self.assertIn("0:" + code, audit([a]))

    def test_refusal_spent(self):
        a = row(outcome="refused")
        a["after"]["native_response_applied"] = 1
        self.assertIn("0:refusal_or_retirement_spent_authority", audit([a]))

    def test_replay(self):
        a = row()
        self.assertIn("1:replayed_native_response", audit([a, row(2, a["after"])]))

    def test_replacement_without_retirement(self):
        self.assertIn("1:replacement_without_retirement_or_fresh_generation", audit([row(), row(2, generation=2)]))

    def test_retired_publish(self):
        a = row(outcome="retired_after_step")
        a["after"]["sample_published"] = 1
        self.assertIn("0:retired_completion_or_publication", audit([a]))

    def test_discontinuity(self):
        self.assertIn("1:counter_or_retirement_discontinuity", audit([row(), row(2, sample=2)]))
        a = row()
        self.assertIn("1:turn_gap", audit([a, row(3, a["after"], sample=2)]))

    def test_empty_and_no_progress(self):
        self.assertIn("empty_trace", audit([]))
        self.assertIn("no_completed_active_turn", audit([row(outcome="refused")]))


def strict_object(pairs):
    result = {}
    for k, v in pairs:
        if k in result:
            raise ValueError(f"duplicate key: {k}")
        result[k] = v
    return result


def reject_constant(value):
    raise ValueError(f"nonfinite constant: {value}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", nargs="?", help="normalized JSONL owner-turn trace")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test and not args.trace:
        return int(not unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(Controls)).wasSuccessful())
    if not args.trace or args.self_test:
        parser.error("provide a trace or --self-test")
    try:
        with open(args.trace, encoding="utf-8") as stream:
            rows = [json.loads(line, object_pairs_hook=strict_object, parse_constant=reject_constant) for line in stream]
        errors = audit(rows)
    except (OSError, ValueError) as exc:
        errors = [f"trace_read:{exc}"]
    print(json.dumps(dict(schema="cybersand.rapier-production-turn-audit.v1", errors=errors,
                          host_turn_contract_ok=not errors, production_acceptance=False)))
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
