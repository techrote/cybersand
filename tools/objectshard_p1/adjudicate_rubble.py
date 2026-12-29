#!/usr/bin/env python3
"""P1 full-body rubble coupling adjudicator (frozen 2026-12-18, before scoring).

usage: adjudicate_rubble.py DIR [ARM ...]   (default: every *.json arm in DIR)

Window: post intervals W0..W1 (start sample = post[W0-2], end = post[W1-1]).
Godot y is down; the receiver drive is upward. Per arm:
  rho   = (dp_R + [loaded] dp_C) / (F_net T),  F_net = F_y + (m_R + [loaded] m_C) g
  kappa = (dp_R(arm) - dp_R(background)) / (m_C g T - dp_C)
          background: rubble-only (same offset) for rubble arms, bare for direct
  comove: |vC_y - vR_y| <= COMOVE at the window end
Load path (rubble arms), at every witness row whose solver step lies in the
window: native rubble cells between cargo and receiver >= 1 in the latest
native row, Rapier shape gap >= GAP_MIN, and zero cargo->receiver contact
impulse (direct Rapier bypass). A rubble arm with any violation is
INVALID_LOAD_PATH and cannot pass. Direct reference must show non-zero
cargo->receiver impulse and gap < GAP_MIN.
Mirrored drive: angular impulse I*domega about the declared receiver COM,
background-subtracted with the matching rubble-only/bare offset arm, must
reverse sign with magnitudes within MIRROR_TOL.
"""
import json
import sys
from pathlib import Path

W0, W1 = 4, 12
BARE_RHO = (0.9, 1.1)           # unchanged calibration band
RHO = (0.85, 1.15)
KAPPA = (0.85, 1.15)
COMOVE = 0.75
GAP_MIN = 0.5
MIRROR_TOL = 0.25


def load(d, a):
    p = Path(d) / f"{a}.json"
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else None


def ends(r):
    post = r["post"]
    return post[W0 - 2], post[W1 - 1]


def dp(r, who):
    a, b = ends(r)
    return float(b[who]["mass"]) * (float(b[who]["vy"]) - float(a[who]["vy"]))


def ang(r):
    a, b = ends(r)
    return float(b["receiver"]["inertia"]) * (float(b["receiver"]["omega"]) - float(a["receiver"]["omega"]))


def metrics(r):
    a, b = ends(r)
    g = float(r["gravity"][1]); T = (W1 - W0 + 1) / 60.0
    loaded = bool(r["config"].get("loaded", True))
    mR, mC = float(b["receiver"]["mass"]), float(b["cargo"]["mass"])
    fnet = float(r["config"]["drive"][1]) + (mR + (mC if loaded else 0.0)) * g
    dR, dC = dp(r, "receiver"), dp(r, "cargo")
    return {"rho": (dR + (dC if loaded else 0.0)) / (fnet * T), "dpR": dR, "dpC": dC,
            "cargo_side": mC * g * T - dC, "dv_end": float(b["cargo"]["vy"]) - float(b["receiver"]["vy"]),
            "T": T, "g": g}


def load_path(r):
    a, b = ends(r)
    s0, s1 = int(a["solver"]), int(b["solver"])
    rows = [w for w in r.get("witness", []) if s0 < int(w.get("solver", -1)) <= s1]
    native = [w for w in rows if w["phase"] == "native"]
    bad = []
    for w in rows:
        if w.get("missing"):
            bad.append(("missing", w["solver"])); continue
        if int(w.get("direct_contacts", 0)) > 0:
            bad.append(("direct_impulse", w["solver"]))
        if float(w["gap"]) < GAP_MIN:
            bad.append(("gap", w["solver"]))
        if w["phase"] == "native" and int(w.get("rubble_cells", 0)) < 1:
            bad.append(("no_rubble", w["solver"]))
    return {"rows": len(rows), "native_rows": len(native), "violations": len(bad), "first": bad[:4],
            "valid": bool(native) and not bad}


def background(name, arms):
    suffix = "_pos" if name.endswith("_pos") else "_neg" if name.endswith("_neg") else ""
    base = "bare" if name.startswith("direct") else "rubble"
    return base + suffix if base + suffix in arms else None


def main(d, names):
    if not names:
        names = sorted(p.stem for p in Path(d).glob("*.json")
                       if not p.stem.startswith(("adjudication", "run-summary")) and not p.stem.endswith(".args"))
    R = {a: load(d, a) for a in names}
    out = {"checks": {}, "arms": {}, "notes": {}}
    ck = out["checks"]
    ck["all_recorded"] = all(v and v.get("classification") == "RECORDED_NOT_ADJUDICATED" for v in R.values())
    ids = {(v["native_sha"], v["rapier_sha"], v["probe_sha"], v["source"]) for v in R.values() if v}
    ck["same_runtime_and_probe"] = len(ids) == 1
    out["notes"]["classification"] = {a: (v or {}).get("classification") for a, v in R.items()}
    if not ck["all_recorded"]:
        print(json.dumps({"result": "FAIL_NOT_RECORDED", **out}, indent=1)); return 1
    for a, r in R.items():
        m = metrics(r)
        m["load_path"] = load_path(r)
        bg = background(a, R)
        if bool(r["config"].get("loaded", True)) and bg:
            m["background"] = bg
            m["kappa"] = (m["dpR"] - dp(R[bg], "receiver")) / m["cargo_side"] if m["cargo_side"] else None
        out["arms"][a] = m
    A = out["arms"]
    if "bare" in A:
        ck["bare_calibration_in_band"] = BARE_RHO[0] <= A["bare"]["rho"] <= BARE_RHO[1]
    if "rubble" in A and "bare" in A:
        out["notes"]["rubble_only_vs_bare_dpR"] = [A["rubble"]["dpR"], A["bare"]["dpR"]]
        ck["rubble_only_in_bare_band"] = BARE_RHO[0] <= A["rubble"]["rho"] <= BARE_RHO[1]
    if "direct" in A:
        lp = [w for w in R["direct"]["witness"] if w["phase"] == "native"]
        ck["direct_reference_transfers"] = RHO[0] <= A["direct"]["rho"] <= RHO[1] and abs(A["direct"]["dv_end"]) <= COMOVE \
            and A["direct"].get("kappa") is not None and KAPPA[0] <= A["direct"]["kappa"] <= KAPPA[1]
        ck["direct_reference_is_direct_contact"] = any(int(w["direct_contacts"]) > 0 and float(w["gap"]) < GAP_MIN for w in lp)
    transfer = {}
    for a, m in A.items():
        r = R[a]
        if not bool(r["config"].get("loaded", True)) or a.startswith("direct") or int(r["config"].get("brick_w", 8)) == 0:
            continue
        ok = m["load_path"]["valid"] and RHO[0] <= m["rho"] <= RHO[1] and m.get("kappa") is not None \
            and KAPPA[0] <= m["kappa"] <= KAPPA[1] and abs(m["dv_end"]) <= COMOVE
        transfer[a] = "PASS" if ok else ("INVALID_LOAD_PATH" if not m["load_path"]["valid"] else "FAIL")
    out["transfer"] = transfer
    mirror = {}
    for base in sorted({a[:-4] for a in A if a.endswith("_pos") and a[:-4] + "_neg" in A}):
        p, n = ang(R[base + "_pos"]), ang(R[base + "_neg"])
        bgp, bgn = background(base + "_pos", R), background(base + "_neg", R)
        if bgp and bgn and base not in ("bare", "rubble"):
            p, n = p - ang(R[bgp]), n - ang(R[bgn])
        rev = p * n < 0 and abs(abs(p) - abs(n)) <= MIRROR_TOL * max(abs(p), abs(n))
        mirror[base] = {"pos": p, "neg": n, "reverses": rev}
    out["mirror"] = mirror
    failed = [k for k, v in ck.items() if not v]
    out["result"] = "RECORDED" if not failed else "CALIBRATION_OR_REFERENCE_FAIL"
    out["failed_checks"] = failed
    print(json.dumps(out, indent=1, default=str))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
