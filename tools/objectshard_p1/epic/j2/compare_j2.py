#!/usr/bin/env python3
"""J2 stock restore: compare shared-probe receipts of the stock chips build and the
joint build row for row (exact equality). Read-only.

usage: compare_j2.py STOCK_DIR JOINT_DIR [ARMS_JSON]

Per arm both receipts must be RECORDED_NOT_ADJUDICATED with shared_probe true, the
stock build must lack the P1 APIs and the joint build must have them (proves each
receipt came from the build it claims). Then every setup row, post row and kick row
is compared on the fields both builds produce:
  tick, solver, interval observation, receiver/cargo/third body state (all fields
  except the RID handle), contact arrests, command status, stop, M5 moving grain
  cells (position, serial, velocity), plus withdrawal, gap and census evidence.
Excluded (exist only in the P1 build, recorded as such): rest, certs, reaction_*,
coupling. PASS iff every compared value is exactly equal and row counts match.
"""
import json, sys
from pathlib import Path

ROW_FIELDS = ["tick", "solver", "interval", "receiver", "cargo", "third", "arrests", "command", "stop", "m5_motion", "commands"]
TOP_FIELDS = ["ids", "gravity", "withdraw", "withdraw_gap", "withdraw_solver", "census_fork", "census_end",
              "chip_release", "promotion", "applied_offset", "receiver_com_offset", "kick_accepted"]


def norm(v):
    if isinstance(v, dict):
        return {k: norm(x) for k, x in v.items() if k != "rid"}
    if isinstance(v, list):
        return [norm(x) for x in v]
    return v


def first_diff(a, b, path=""):
    if type(a) != type(b):
        return path, a, b
    if isinstance(a, dict):
        for k in sorted(set(a) | set(b)):
            if k not in a or k not in b:
                return f"{path}.{k}", a.get(k, "<missing>"), b.get(k, "<missing>")
            r = first_diff(a[k], b[k], f"{path}.{k}")
            if r: return r
        return None
    if isinstance(a, list):
        if len(a) != len(b):
            return f"{path}[len]", len(a), len(b)
        for i, (x, y) in enumerate(zip(a, b)):
            r = first_diff(x, y, f"{path}[{i}]")
            if r: return r
        return None
    return None if a == b else (path, a, b)


def compare(s, j):
    out = {"stock_class": s.get("classification"), "joint_class": j.get("classification"),
           "shared": [s.get("shared_probe"), j.get("shared_probe")],
           "api": {"stock": [s.get("p1_session_api"), s.get("p1_native_api")], "joint": [j.get("p1_session_api"), j.get("p1_native_api")]},
           "native": [s.get("native_sha"), j.get("native_sha")]}
    ok = (out["stock_class"] == out["joint_class"] == "RECORDED_NOT_ADJUDICATED" and out["shared"] == [True, True]
          and out["api"]["stock"] == [False, False] and out["api"]["joint"] == [True, True])
    out["provenance_ok"] = ok
    compared = 0; diff = None
    for key in ("rows", "post", "kick_after"):
        ra, rb = s.get(key, []), j.get(key, [])
        if len(ra) != len(rb):
            diff = diff or (f"{key}[len]", len(ra), len(rb))
            continue
        for i, (x, y) in enumerate(zip(ra, rb)):
            for f in ROW_FIELDS:
                if f in x or f in y:
                    compared += 1
                    r = first_diff(norm(x.get(f, "<missing>")), norm(y.get(f, "<missing>")), f"{key}[{i}].{f}")
                    if r and diff is None: diff = r
    for f in TOP_FIELDS:
        if f in s or f in j:
            compared += 1
            r = first_diff(norm(s.get(f, "<missing>")), norm(j.get(f, "<missing>")), f)
            if r and diff is None: diff = r
    out["rows"] = {k: [len(s.get(k, [])), len(j.get(k, []))] for k in ("rows", "post", "kick_after")}
    out["values_compared"] = compared
    out["first_difference"] = diff and {"path": diff[0], "stock": diff[1], "joint": diff[2]}
    out["pass"] = bool(ok and diff is None and compared > 0)
    return out


def main(sd, jd, arms_json=None):
    names = list(json.loads(Path(arms_json).read_text())) if arms_json else sorted(p.stem for p in Path(sd).glob("*.json") if not p.name.endswith(".args.json") and p.stem != "run-summary")
    res = {}
    for n in names:
        s = json.loads((Path(sd) / f"{n}.json").read_text(encoding="utf-8"))
        j = json.loads((Path(jd) / f"{n}.json").read_text(encoding="utf-8"))
        res[n] = compare(s, j)
    rep = {"version": "j2-shared-probe-compare-v1", "stock": str(sd), "joint": str(jd), "arms": res,
           "J2_pass": all(r["pass"] for r in res.values())}
    print(json.dumps(rep, indent=1, default=str))


if __name__ == "__main__":
    main(*sys.argv[1:4])
