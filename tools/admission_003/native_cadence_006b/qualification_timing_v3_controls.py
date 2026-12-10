#!/usr/bin/env python3
"""Independent deadline/cap/debt reconstruction controls for timing schema3.

All manufactured rows are labelled synthetic controls. Actual specimen files
are supplied independently; this reader test grants no application acceptance.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile

from qualification_timing_reader_controls import fixture, encoded, sha


def debt_fixture(excess_usec):
    rows = fixture(platform="posix", cadence=True)
    h, worker, wait, first, last = rows
    h.update(schema=3, mode="bounded", wait_policy="min_remaining_cap", wait_usec=1000, end=1_200_000)
    worker["end"] = 1_150_000
    target = worker["begin"] + 16667
    post = target + excess_usec
    reset = excess_usec > 50001
    wait.update(requested_usec=1000, decision_time=1_000_060, deadline_ns=target * 1000,
                tick_index=0, end=post - 1)
    first.update(post_wait_time=post, backlog_reset=reset)
    next_deadline = post if reset else target
    last.update(start=post + 10, post_wait_time=post + 15,
                deadline_error_ns=(post + 10 - next_deadline) * 1000,
                backlog_reset=(post + 15 - next_deadline - 16667) > 50001)
    return rows


def main(args):
    spec = importlib.util.spec_from_file_location("independent_v3_reader", args.reader)
    reader = importlib.util.module_from_spec(spec); spec.loader.exec_module(reader)
    report = dict(schema="cybersand.006b.independent-timing-v3-controls.v1", status="running",
                  reader_sha256=sha(args.reader), controls_sha256=sha(__file__),
                  scope="Synthetic schema/cap/debt adversaries; no timer, kernel, or application acceptance.",
                  positive_controls=[], adverse_controls=[])
    with tempfile.TemporaryDirectory(prefix="006b-debt-controls-") as temporary:
        path = Path(temporary) / "control.jsonl"
        def check(name, rows, adverse):
            raw = encoded(rows); path.write_bytes(raw); error = None
            try:
                value = reader.read(path)
                assert value["application_qualification"] is False and value["physical_work_qualification"] is False
            except (ValueError, KeyError, TypeError, IndexError, AssertionError) as exc:
                error = str(exc)
            report["adverse_controls" if adverse else "positive_controls"].append(
                dict(name=name, sha256=hashlib.sha256(raw).hexdigest(), accepted=error is None, error=error))
        def mutate(name, rows, action):
            changed = copy.deepcopy(rows); action(changed); check(name, changed, True)
        fixtures = {
            "exact-three-interval-debt-no-reset": debt_fixture(50001),
            "three-intervals-plus-one-reset": debt_fixture(50002),
            "large-late-wake-after-wait-reset": debt_fixture(83323),
        }
        for name, rows in fixtures.items():
            check(name, rows, False)
            mutate(name + "-forged-reset", rows, lambda x: x[-2].__setitem__("backlog_reset", not x[-2]["backlog_reset"]))
            mutate(name + "-forged-next-deadline-error", rows, lambda x: x[-1].__setitem__("deadline_error_ns", x[-1]["deadline_error_ns"] + 1))
        actuals = {}
        for actual in args.actual:
            rows = [json.loads(line) for line in actual.read_bytes().splitlines()]
            assert rows[0]["schema"] == 3
            check("actual-" + actual.name, rows, False)
            if rows[0]["mode"] == "bounded":
                actuals.setdefault(rows[0]["wait_usec"], (actual.name, rows))
        assert actuals, "At least one actual bounded specimen is required"
        for cap, (name, rows) in sorted(actuals.items()):
            first_wait = next(i for i, r in enumerate(rows) if r["kind"] == "wait")
            first_tick = next(i for i, r in enumerate(rows) if r["kind"] == "tick")
            wait, tick = rows[first_wait], rows[first_tick]
            prefix = f"cap{cap}-"
            mutate(prefix + "wrong-cap", rows, lambda x: x[0].__setitem__("wait_usec", cap + 1))
            mutate(prefix + "policy-as-poll", rows, lambda x: x[0].__setitem__("wait_policy", "fixed_request"))
            mutate(prefix + "policy-as-deadline", rows, lambda x: x[0].__setitem__("wait_policy", "remaining"))
            mutate(prefix + "request-over-cap", rows, lambda x: x[first_wait].__setitem__("requested_usec", cap + 1))
            mutate(prefix + "shortened-request", rows, lambda x: x[first_wait].__setitem__("requested_usec", wait["requested_usec"] - 1))
            mutate(prefix + "forged-deadline", rows, lambda x: x[first_wait].__setitem__("deadline_ns", wait["deadline_ns"] + 1))
            mutate(prefix + "decision-before-tick", rows, lambda x: x[first_wait].__setitem__("decision_time", tick["start"] - 1))
            mutate(prefix + "decision-after-call-start", rows, lambda x: x[first_wait].__setitem__("decision_time", wait["begin"] + 1))
            mutate(prefix + "wait-joins-future-tick", rows, lambda x: x[first_wait].__setitem__("tick_index", 1))
            mutate(prefix + "wait-joins-missing-tick", rows, lambda x: x[first_wait].__setitem__("tick_index", rows[0]["count"]))
            mutate(prefix + "post-before-last-wait", rows, lambda x: x[first_tick].__setitem__("post_wait_time", tick["start"]))
            mutate(prefix + "forged-deadline-error", rows, lambda x: x[first_tick].__setitem__("deadline_error_ns", tick["deadline_error_ns"] + 1))
            mutate(prefix + "forged-backlog-reset", rows, lambda x: x[first_tick].__setitem__("backlog_reset", not tick["backlog_reset"]))
            mutate(prefix + "forged-final-digest", rows, lambda x: x[-1].__setitem__("digest", 17))
            # New temporal fields retain exact integer/schema constraints.
            for index, fields in [(first_wait, ["tick_index", "decision_time", "deadline_ns"]),
                                  (first_tick, ["post_wait_time"])]:
                for field in fields:
                    mutate(prefix + "missing-" + field, rows, lambda x, i=index, k=field: x[i].pop(k))
                    for label, replacement in [("bool", True), ("float", float(rows[index][field])),
                                               ("negative", -1), ("too-large", 1 << 65)]:
                        mutate(prefix + label + "-" + field, rows,
                               lambda x, i=index, k=field, v=replacement: x[i].__setitem__(k, v))
        # A fixed-work last tick must never include an additional pacing wait.
        last_wait = debt_fixture(50002)
        last_wait[2]["tick_index"] = 1
        check("last-fixed-work-tick-wait", last_wait, True)
    report["unexpectedly_accepted"] = [r["name"] for r in report["adverse_controls"] if r["accepted"]]
    report["unexpectedly_rejected"] = [r["name"] for r in report["positive_controls"] if not r["accepted"]]
    report["status"] = "FAIL" if report["unexpectedly_accepted"] or report["unexpectedly_rejected"] else "PASS"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps(dict(status=report["status"], adverse_count=len(report["adverse_controls"]),
                          positive_count=len(report["positive_controls"]),
                          unexpectedly_accepted=report["unexpectedly_accepted"], unexpectedly_rejected=report["unexpectedly_rejected"])))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, required=True)
    parser.add_argument("--actual", type=Path, action="append", default=[])
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
