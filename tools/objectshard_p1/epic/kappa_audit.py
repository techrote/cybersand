#!/usr/bin/env python3
"""κ audit on the held-out fixture (P1 epic, 2026-12-19). Read-only.

usage: kappa_audit.py FROZEN_HO_DIR TRACE_HO_DIR

FROZEN_HO_DIR: committed compact receipts fin-ho-982d888f (bare/bg/c/dir x s8/s4/s1).
TRACE_HO_DIR:  the same 12 arms re-run on the same DLL with trace_relocations on the
               coupled arms only (owner responses per segment; read-only trace).

Checks, per substep count (8/4/1):
  R0 replay: every native witness row of the trace run equals the frozen receipt
     on all fields the frozen receipt has (the trace adds fields only), and the
     post rows' receiver/cargo states are exactly equal. So the trace is read-only.
  E1 ledger in window contiguous, one per call, cargo/receiver only, fork
     generations (readout_load.exactly_once, unchanged).
  E2r every exchange seen in owner responses has exactly one ledger record and
     vice versa (same function).
  E3 sum of signed upward impulse on the cargo over the window vs its support
     S = mC g T - dpC from ACTUAL cargo momentum (post rows): E3_5pct within 5 %
     (band set by this audit before its first run), and E3q: |S - sumJ| no larger
     than the largest single exchange in the window (exchanges are discrete and
     land one interval after their tick, so one may straddle a window edge).
     Both are reported; neither replaces the other.
  L1 grain lineage: in every window row of the coupled arm the same set of grain
     serials as at the fork, each in exactly one cell, count = brick_w; no serial
     appears or disappears (no mass duplication or loss).
  P1 no direct-contact credit: every window row of the coupled arm has rubble
     path cells > 0, direct_contacts == 0 and direct impulse == 0.
  K  kappa_matched and the frozen formula on this fixture, recomputed by the
     unchanged readout_kappa_heldout.py on the trace run, must equal the values
     recorded for fin-ho-982d888f.
The frozen centred kappa gate (0.828 / 0.844 / 0.843 vs 0.85, sa1-fix) is not
changed or re-scored here: it stays FAIL.
"""
import importlib.util, json, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent


def mod(name):
    spec = importlib.util.spec_from_file_location(name, TOOLS / f"{name}.py")
    m = importlib.util.module_from_spec(spec)
    sys.argv, saved = [name], sys.argv
    try:
        spec.loader.exec_module(m)
    finally:
        sys.argv = saved
    return m


RL = mod("readout_load")


def load(d, a):
    return json.loads((Path(d) / f"{a}.json").read_text(encoding="utf-8"))


def replay_equal(fz, tr):
    def nat(r): return [w for w in r["witness"] if w.get("phase") in ("native", "solver", "fork")]
    a, b = nat(fz), nat(tr)
    if len(a) != len(b):
        return False, f"witness rows {len(a)} vs {len(b)}"
    for i, (x, y) in enumerate(zip(a, b)):
        for k, v in x.items():
            if y.get(k) != v:
                return False, f"witness[{i}].{k}"
    for i, (x, y) in enumerate(zip(fz["post"], tr["post"])):
        for who in ("receiver", "cargo"):
            xs = {k: v for k, v in x[who].items() if k != "rid"}
            ys = {k: v for k, v in y[who].items() if k != "rid"}
            if xs != ys:
                return False, f"post[{i}].{who}"
    return True, None


def lineage(r):
    rows, _ = RL.window(r)
    fork_rows = [w for w in r["witness"] if w.get("phase") == "native" and int(w["solver"]) <= int(RL.ends(r)[0]["solver"])]
    base = sorted(str(x[3]) for x in fork_rows[-1].get("rubble_motion", []))
    bw = int(r["config"].get("brick_w", 0))
    bad = []
    for w in rows:
        serials = [str(x[3]) for x in w.get("rubble_motion", [])]
        cells = [(int(x[0]), int(x[1])) for x in w.get("rubble_motion", [])]
        if sorted(serials) != base or len(set(cells)) != len(cells):
            bad.append(int(w["solver"]))
    return {"fork_serials": len(base), "brick_w": bw, "rows": len(rows), "rows_bad": len(bad),
            "first_bad": bad[:3], "pass": len(base) == bw and not bad and bool(rows)}


def path(r):
    rows, _ = RL.window(r)
    direct = sum(int(w.get("direct_contacts", 0)) > 0 or any(abs(float(v)) > 0 for v in w.get("direct_impulse", [0, 0])) for w in rows)
    empty = sum(int(w.get("rubble_cells", 0)) == 0 for w in rows)
    return {"rows": len(rows), "direct_rows": direct, "rows_without_rubble_path": empty,
            "pass": bool(rows) and direct == 0 and empty == 0}


def max_rec(r):
    rows, ticks = RL.window(r)
    return max(float(x["impulse"]) * abs(float(x["normal"][1])) for x in RL.records(r) if int(x["tick"]) in ticks)


def heldout(d):
    out = subprocess.run([sys.executable, str(TOOLS / "readout_kappa_heldout.py"), str(d), "8,4,1"],
                         capture_output=True, text=True, check=True).stdout
    return json.loads(out)


def main(fz_dir, tr_dir):
    rep = {"version": "kappa-audit-v1", "frozen_gate": "FAIL 0.828 / 0.844 / 0.843 vs 0.85 (sa1-fix-982d888f), unchanged",
           "substeps": {}}
    for s in (8, 4, 1):
        fz, tr = load(fz_dir, f"c_s{s}"), load(tr_dir, f"c_s{s}")
        ok, where = replay_equal(fz, tr)
        g = float(tr["gravity"][1]); T = (RL.W1 - RL.W0 + 1) / 60.0
        mC = float(RL.ends(tr)[0]["cargo"]["mass"])
        S = mC * g * T - RL.dp(tr, "cargo")
        eo = RL.exactly_once(tr)
        rep["substeps"][s] = {
            "R0_replay_equal": ok, "R0_first_difference": where,
            "E1": eo["E1"], "E2r": eo["E2r"], "records": eo["records"],
            "exchanges_seen": eo["exchanges_seen"], "exchanges_recorded": eo["exchanges_recorded"],
            "S_cargo_support": S, "sumJ_upward_on_cargo": eo["impulse_sum_upward_on_cargo"],
            "E3_sumJ_over_S": eo["impulse_sum_upward_on_cargo"] / S, "E3_5pct": abs(eo["impulse_sum_upward_on_cargo"] / S - 1.0) <= 0.05,
            "E3q_max_single_exchange": max_rec(tr), "E3q": abs(S - eo["impulse_sum_upward_on_cargo"]) <= max_rec(tr),
            "L1_lineage": lineage(tr), "P1_no_direct_credit": path(tr)}
    a, b = heldout(fz_dir), heldout(tr_dir)
    rep["K_heldout_frozen_receipts"] = a
    rep["K_equal_on_trace_run"] = a == b
    core = lambda v: v["R0_replay_equal"] and v["E1"] and v["E2r"] and v["L1_lineage"]["pass"] and v["P1_no_direct_credit"]["pass"]
    rep["all_pass_E3_5pct"] = all(core(v) and v["E3_5pct"] for v in rep["substeps"].values()) and rep["K_equal_on_trace_run"]
    rep["all_pass_E3q"] = all(core(v) and v["E3q"] for v in rep["substeps"].values()) and rep["K_equal_on_trace_run"]
    print(json.dumps(rep, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:3])
