#!/usr/bin/env python3
"""P1 certified-sleeper signed sideways kick adjudicator (frozen 2026-12-18).

Usage: adjudicate_kick.py DIR   (DIR holds sham_a.json sham_b.json zero.json
plus.json minus.json stale.json wrong.json written by
godot/tests/probe_object_shard_p1_kick.gd). Thresholds below were committed
before any scoring arm ran; do not edit them after seeing results.
"""
import json
import math
import sys
from pathlib import Path

ARMS = ["sham_a", "sham_b", "zero", "plus", "minus", "stale", "wrong"]
SCORE_SAMPLES = (4, 8)          # 1-based post intervals that must both pass
MIN_SHIFT_CELLS = 0.25          # absolute floor on signed relative shift
ENVELOPE_FACTOR = 3.0           # times the duplicate-sham envelope
INPUT_RATIO = (0.5, 1.05)       # m*vx(first solver substep)/J
EXPECTED_REFUSALS = {"stale": ["target_step", "generation", "sequence", "roster_frontier"],
                     "wrong": ["body_identity", "impulse"]}


def load(d):
    out = {}
    for a in ARMS:
        p = Path(d) / f"{a}.json"
        out[a] = json.loads(p.read_text(encoding="utf-8")) if p.exists() else None
    return out


def dx_rows(r):
    x0 = float(r["pre"]["plate"]["x"])
    return [float(row["plate"]["x"]) - x0 for row in r["rows"]]


def main(d):
    R = load(d)
    checks, notes = {}, {}
    missing = [a for a in ARMS if R[a] is None]
    if missing:
        print(json.dumps({"result": "INCOMPLETE", "missing": missing}))
        return 2
    rec = {a: R[a].get("classification") for a in ARMS}
    checks["all_recorded"] = all(v == "RECORDED_NOT_ADJUDICATED" for v in rec.values())
    notes["classification"] = rec
    if not checks["all_recorded"]:
        print(json.dumps({"result": "FAIL_NOT_RECORDED", "checks": checks, "notes": notes}, indent=1))
        return 1
    ids = {a: (R[a]["native_sha"], R[a]["rapier_sha"], R[a]["probe_sha"], R[a]["source"]) for a in ARMS}
    checks["same_runtime_and_probe"] = len(set(ids.values())) == 1
    checks["common_fork_digest"] = len({R[a]["fork_digest"] for a in ARMS}) == 1
    checks["sealed_and_sleeping_at_fork"] = all(R[a]["pre"]["cert"].get("sealed") and R[a]["pre"]["plate"].get("sleeping") for a in ARMS)
    checks["support_intact_pre_and_every_row"] = all(R[a]["pre_support"]["intact"] and all(row["support"]["intact"] for row in R[a]["rows"]) for a in ARMS)
    ident = lambda p: (p.get("id"), p.get("generation"), p.get("body_generation"), p.get("rid"))
    checks["identity_stable"] = all(all(ident(row["plate"]) == ident(R[a]["pre"]["plate"]) for row in R[a]["rows"]) for a in ARMS)
    # Duplicate-sham envelope over every post row.
    sa, sb = dx_rows(R["sham_a"]), dx_rows(R["sham_b"])
    env = max([abs(v) for v in sa + sb] + [abs(a - b) for a, b in zip(sa, sb)])
    threshold = max(ENVELOPE_FACTOR * env, MIN_SHIFT_CELLS)
    notes["sham_envelope_cells"] = env
    notes["threshold_cells"] = threshold
    checks["shams_bitwise_equal"] = sa == sb
    # Inputs.
    for a in ["zero", "plus", "minus"]:
        r = R[a]
        before = int(r["command_before"]["accepted_sequence"])
        seqs = [int(row["command"]["accepted_sequence"]) for row in r["rows"]]
        disp = [int(row["command"]["dispatched_sequence"]) for row in r["rows"]]
        checks[f"{a}_exactly_one_accepted_and_dispatched"] = all(s == before + 1 for s in seqs) and all(s == before + 1 for s in disp) \
            and all(int(row["command"]["retained_count"]) == 0 for row in r["rows"])
        stamp = int(r["intervention_solver"]) + 1
        trace = [t for t in r.get("motion_trace", []) if t["phase"] == "solver" and int(t["id"]) == int(r["pre"]["plate"]["id"])]
        first = [t for t in trace if int(t["solver_step"]) == stamp]
        notes[f"{a}_stamp"] = {"solver_step": stamp, "native_tick_before": r["intervention_tick"], "first_solver_row": first[:1]}
        j = float(r["impulse_x"])
        if a == "zero":
            checks["zero_command_is_zero"] = j == 0.0
            continue
        ok = len(first) == 1
        if ok:
            ratio = float(r["mass"]) * float(first[0]["vx"]) / j
            notes[f"{a}_input_ratio"] = ratio
            ok = INPUT_RATIO[0] <= ratio <= INPUT_RATIO[1]
        checks[f"{a}_solver_stamp_matches_accepted_impulse"] = ok
    # Refusals: expected reasons, no sequence advance, sham-identical trajectory, seal kept.
    for a, reasons in EXPECTED_REFUSALS.items():
        r = R[a]
        got = [x["receipt"].get("reason") for x in r["refusals"]]
        notes[f"{a}_refusal_reasons"] = got
        checks[f"{a}_refused_with_expected_reasons"] = got == reasons and all(not x["receipt"].get("accepted") for x in r["refusals"])
        before = int(r["command_before"]["accepted_sequence"])
        checks[f"{a}_no_sequence_advance"] = all(int(row["command"]["accepted_sequence"]) == before for row in r["rows"])
        checks[f"{a}_trajectory_equals_sham"] = dx_rows(r) == sa
    # Signed relative movement beyond the envelope on two post samples.
    shift = {}
    for a, sign in [("plus", 1.0), ("minus", -1.0), ("zero", 0.0)]:
        d = dx_rows(R[a])
        shift[a] = [d[k - 1] - sa[k - 1] for k in SCORE_SAMPLES]
        if sign:
            checks[f"{a}_signed_shift_beyond_envelope_both_samples"] = all(sign * s > threshold for s in shift[a])
    checks["zero_within_threshold"] = all(abs(s) <= threshold for s in shift["zero"])
    notes["shift_cells_at_samples"] = {"samples": SCORE_SAMPLES, **shift}
    notes["post_dx_cells"] = {a: dx_rows(R[a]) for a in ARMS}
    notes["post_sealed"] = {a: [bool(row["cert"].get("sealed", False)) for row in R[a]["rows"]] for a in ARMS}
    notes["post_sleeping"] = {a: [bool(row["plate"].get("sleeping", False)) for row in R[a]["rows"]] for a in ARMS}
    failed = [k for k, v in checks.items() if not v]
    result = "PASS_CERTIFIED_SLEEPER_SIGNED_KICK" if not failed else "FAIL"
    print(json.dumps({"result": result, "failed": failed, "checks": checks, "notes": notes}, indent=1))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
