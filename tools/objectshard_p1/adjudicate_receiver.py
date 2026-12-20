#!/usr/bin/env python3
"""P1 moving full-body receiver load-transfer adjudicator (frozen 2026-12-18).

usage: adjudicate_receiver.py DIR. Arms are written by
godot/tests/probe_object_shard_p1_receiver.gd; see the committed arms.json.
Thresholds below were committed before the scoring run.

Sign convention: Godot y is down; drive is upward (negative y). For each arm
the window is post intervals [W0, W1] (1-based, inclusive end sample W1, start
sample W0-1). Momenta use solver-reported mass and velocity at the interval
boundary samples. Net external vertical force on receiver+cargo is
F_net = F_drive + (m_R + m_C) g (floor contact can only push up; the receiver
is driven up off it). Transfer ratio rho = (dp_R + dp_C) / (F_net * T).
A real transfer to the moving receiver requires rho in RHO and the cargo to
co-move with the receiver (|vC - vR| <= COMOVE at W1) - i.e. the receiver's
drive accelerates the cargo through the contact instead of vanishing.
"""
import json
import sys
from pathlib import Path

W0, W1 = 4, 12
RHO = (0.85, 1.15)
COMOVE = 0.75
UNLOADED_RHO = (0.9, 1.1)
OMISSION_TOL = 1e-3
NATIVE = ["awake_rubble", "plain_sealed", "shadow_sealed", "deliver", "deliver_awake",
          "plain_seg1", "plain_seg4", "deliver_seg4", "deliver_off_pos", "deliver_off_neg"]


def load(d, a):
    p = Path(d) / f"{a}.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def window(r):
    post = r["post"]
    a, b = post[W0 - 2] if W0 > 1 else r["fork_post_switch"], post[W1 - 1]
    return a, b


def rho(r):
    a, b = window(r)
    g = float(r["gravity"][1])
    T = (W1 - W0 + 1) / 60.0
    mR, mC = float(b["receiver"]["mass"]), float(b["cargo"]["mass"])
    dpR = mR * (float(b["receiver"]["vy"]) - float(a["receiver"]["vy"]))
    dpC = mC * (float(b["cargo"]["vy"]) - float(a["cargo"]["vy"]))
    fy = float(r["config"]["drive"][1])
    loaded = bool(r["config"].get("loaded", True))
    fnet = fy + (mR + (mC if loaded else 0.0)) * g
    total = dpR + (dpC if loaded else 0.0)
    return {"rho": total / (fnet * T), "dpR": dpR, "dpC": dpC, "fnet_T": fnet * T,
            "dv_end": float(b["cargo"]["vy"]) - float(b["receiver"]["vy"])}


def angular(r):
    a, b = window(r)
    return float(b["receiver"]["inertia"]) * (float(b["receiver"]["omega"]) - float(a["receiver"]["omega"]))


def main(d):
    checks, notes = {}, {}
    R = {a: load(d, a) for a in ["unloaded", "direct_ref", "direct_off_pos", "direct_off_neg", "gap", *NATIVE]}
    missing = [a for a, v in R.items() if v is None]
    notes["classification"] = {a: (v or {}).get("classification") for a, v in R.items()}
    if missing:
        print(json.dumps({"result": "INCOMPLETE", "missing": missing, "notes": notes}, indent=1))
        return 2
    checks["all_recorded"] = all(v["classification"] == "RECORDED_NOT_ADJUDICATED" for v in R.values())
    checks["same_runtime"] = len({(v["native_sha"], v["rapier_sha"], v["probe_sha"], v["source"]) for v in R.values()}) == 1
    # Calibration: unloaded receiver and direct-contact (no rubble) physical reference.
    u = rho(R["unloaded"]); notes["unloaded"] = u
    checks["unloaded_background_matches_drive"] = UNLOADED_RHO[0] <= u["rho"] <= UNLOADED_RHO[1]
    dr = rho(R["direct_ref"]); notes["direct_ref"] = dr
    checks["direct_reference_transfers"] = RHO[0] <= dr["rho"] <= RHO[1] and abs(dr["dv_end"]) <= COMOVE
    # Sealed fork precondition: cargo sealed on the full-body receiver at the fork.
    for a in ["plain_sealed", "shadow_sealed", "deliver", "plain_seg1", "plain_seg4", "deliver_seg4",
              "deliver_off_pos", "deliver_off_neg", "gap"]:
        f = R[a]["fork"]
        ids = R[a]["ids"]
        checks[f"{a}_sealed_full_body_at_fork"] = any(c.get("sealed") and int(c["owner_id"]) == ids["cargo"]
            and c.get("support_kind") == "full_body" and int(c["support_id"]) == ids["receiver"] for c in f["certs"])
    # Native transfer per arm (expected to be the decisive negative or positive).
    transfer = {}
    for a in NATIVE:
        x = rho(R[a]); transfer[a] = x
        checks[f"{a}_real_transfer"] = RHO[0] <= x["rho"] <= RHO[1] and abs(x["dv_end"]) <= COMOVE
    notes["transfer"] = transfer
    # Shadow delivers zero: identical trajectory to Plain sealed, records exist.
    ps, ss = R["plain_sealed"], R["shadow_sealed"]
    same = all(p["receiver"]["y"] == s["receiver"]["y"] and p["cargo"]["y"] == s["cargo"]["y"]
               and p["receiver"]["vy"] == s["receiver"]["vy"] for p, s in zip(ps["post"], ss["post"]))
    checks["shadow_trajectory_equals_plain"] = same
    checks["shadow_records_nonzero_plain_zero"] = ss["post"][-1]["reaction_total"] > 0 and ps["post"][-1]["reaction_total"] == 0
    checks["shadow_mode_readback"] = ss["mode_readback"] == 1
    # Deliver transition: refused at the movable seal, drain, retry accepted.
    dv = R["deliver"]
    checks["deliver_refused_while_sealed"] = (not dv["mode_set"].get("accepted")) and dv["mode_set"].get("reason") == "support_reaction_transition_pending"
    checks["deliver_drain_then_retry"] = bool(dv.get("drain_rest_off", {}).get("accepted")) and bool(dv.get("drain_step")) \
        and bool(dv.get("mode_retry", {}).get("accepted")) and dv["mode_readback"] == 2
    checks["deliver_no_movable_seal_after"] = all(not (c.get("sealed") and c.get("support_kind") == "full_body")
                                                 for row in dv["post"] for c in row["certs"])
    # Signed omission join: resets during the seal equal n * mC * g * dt_sub; none later.
    om = {}
    for a in ["plain_sealed", "shadow_sealed"]:
        r = R[a]
        f = r["fork"]["rest"]
        n, imp = int(f["gravity_resets"]), float(f["gravity_reset_impulse"])
        mC = float(r["fork"]["cargo"]["mass"]); g = float(r["gravity"][1])
        dt = 1.0 / (60.0 * int(r["config"]["segments"]))
        later = [(int(x["rest"]["gravity_resets"]), float(x["rest"]["gravity_reset_impulse"])) for x in r["post"]]
        om[a] = {"resets_at_fork": n, "omitted_impulse_y": imp, "expected": n * mC * g * dt, "later": later[-1]}
        checks[f"{a}_omission_equals_weight_per_reset"] = n > 0 and abs(imp - n * mC * g * dt) <= OMISSION_TOL * max(1.0, imp)
        checks[f"{a}_no_stale_omission_after_seal_end"] = all(x == (n, imp) for x in later)
    notes["omission"] = om
    # Partition anti-overdelivery: delivered impulse at 4 vs 8 segments must not exceed weight*T.
    deliv = {}
    for a in ["deliver", "deliver_seg4"]:
        tot = 0.0; ids = set()
        for row in R[a]["post"]:
            for x in row["reaction_recent"]:
                key = json.dumps(x, sort_keys=True)
                if x.get("outcome") == "delivered" and key not in ids:
                    ids.add(key); tot += float(x.get("impulse", 0.0))
        mC = float(R[a]["fork"]["cargo"]["mass"]); g = float(R[a]["gravity"][1])
        deliv[a] = {"delivered_impulse_seen": tot, "records": len(ids), "weight_T": mC * g * len(R[a]["post"]) / 60.0}
        checks[f"{a}_no_overdelivery"] = tot <= deliv[a]["weight_T"] * 1.05
    notes["delivered"] = deliv
    # Mirrored off-centre drive: angular impulse about the receiver COM reverses sign.
    for base in ["direct", "deliver"]:
        p, n = angular(R[f"{base}_off_pos"]), angular(R[f"{base}_off_neg"])
        notes[f"{base}_angular_pos_neg"] = [p, n]
        checks[f"{base}_mirrored_torque_reverses"] = p * n < 0 and abs(abs(p) - abs(n)) <= 0.25 * max(abs(p), abs(n))
    # Gap: lateral receiver withdrawal; seal must end and nothing stale afterwards.
    gp = R["gap"]
    gap_rows = gp["post"]
    sealed_after = [any(c.get("sealed") for c in row["certs"]) for row in gap_rows]
    resets = [int(row["rest"]["gravity_resets"]) for row in gap_rows]
    moved = [abs(float(row["receiver"]["x"]) - float(gp["fork"]["receiver"]["x"])) for row in gap_rows]
    notes["gap"] = {"sealed": sealed_after, "resets": resets, "receiver_dx": moved}
    checks["gap_seal_ends"] = not sealed_after[-1]
    first_unsealed = next((i for i, s in enumerate(sealed_after) if not s), None)
    checks["gap_no_resets_after_seal_end"] = first_unsealed is not None and len(set(resets[first_unsealed:])) == 1
    failed = [k for k, v in checks.items() if not v]
    native_pass = [a for a in NATIVE if checks[f"{a}_real_transfer"]]
    gate = "PASS_MOVING_RECEIVER_TRANSFER" if not failed else (
        "FAIL_NO_TRANSFER_THROUGH_RUBBLE" if checks["direct_reference_transfers"] and checks["unloaded_background_matches_drive"] and not native_pass
        else "FAIL")
    print(json.dumps({"result": gate, "failed": failed, "native_transfer_pass": native_pass,
                      "checks": checks, "notes": notes}, indent=1))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
