#!/usr/bin/env python3
"""P1 slide + lift gate (frozen 2026-12-18, before any slide-arrest candidate run).

usage: adjudicate_slide.py KDIR SDIR REFDIR
  KDIR   arms of docs/audits/objectshard-p1-kickfix-2026-12-18/arms.json
  SDIR   arms of docs/audits/objectshard-p1-slide-2026-12-18/slide-arms.json
  REFDIR the 785398b6 off arms (K5), e.g. docs/audits/objectshard-p1-kickfix-2026-12-18/trace-785398b6
Both directories must come from ONE exact build (same native SHA and probe).

PASS needs K1-K7 of adjudicate_kickfix2.py (unchanged) AND S0-S5:
  S0 same build: every arm in KDIR and SDIR has one native SHA and probe SHA.
  S1 mirrored kick: on_kick_neg cargo-relative dx < 0, |dx| >= 0.75 |off_kick_neg dx|,
     and min(|dx_neg|, dx_pos) >= 0.75 max(|dx_neg|, dx_pos) (dx_pos = on_kick).
  S2 zero-impulse sham through the same command path (on_sham0): |dx| <= 0.05
     and every witness row after the fork keeps the load path (rubble >= 1,
     shape gap >= 0.5, zero cargo->receiver solved impulse).
  S3 wall-blocked slide (on_wall, Wall face at x = 261): the cargo moves
     toward it (dx >= 0.5), its right extent never exceeds 261.05 in any
     witness row, and the load path holds in every row after the kick.
  S4 all eight rubble cells: the lift arm has exactly 8 native path cells at
     every native witness row through post interval 40.
  S5 path intact during the slide: on_kick and on_kick_neg witness rows after
     the kick keep the load path and >= 4 path cells.
Displacements are actual poses (kick_before vs last kick_after row); reported
velocity alone never counts.
"""
import io, contextlib, json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import adjudicate_kickfix as v1  # noqa: E402
import adjudicate_kickfix2 as v2  # noqa: E402


def after_kick(r):
    s = int(r["kick_before"]["solver"])
    return [w for w in r["witness"] if w.get("phase") == "native" and int(w["solver"]) > s]


def main(kdir, sdir, ref):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        v2.main(kdir, ref)
    out = json.loads(buf.getvalue())
    ck, notes = out["checks"], out["notes"]
    K = {a: v1.load(kdir, a) for a in ("off_kick", "on_kick", "off_sham", "on_sham", "lift")}
    S = {a: v1.load(sdir, a) for a in ("on_kick_neg", "off_kick_neg", "on_sham0", "on_wall")}
    allr = list(K.values()) + list(S.values())
    ck["S0_one_build"] = len({r.get("native_sha") for r in allr}) == 1 and len({r.get("probe_sha") for r in allr}) == 1
    dx = {a: v1.rel_dx(r) for a, r in list(K.items()) + list(S.items()) if a not in ("lift", "off_sham", "on_sham")}
    notes["slide_dx"] = dx
    pos, neg = dx["on_kick"], dx["on_kick_neg"]
    ck["S1_mirrored_kick"] = (neg < 0 and abs(neg) >= 0.75 * abs(dx["off_kick_neg"]) and pos > 0
                              and min(abs(neg), pos) >= 0.75 * max(abs(neg), pos))
    sham_rows = [w for w in S["on_sham0"]["witness"] if w["phase"] != "fork"]
    notes["sham0_violations"] = v1.rows_ok(sham_rows)[:5]
    ck["S2_zero_impulse_sham"] = abs(dx["on_sham0"]) <= 0.05 and bool(sham_rows) and not v1.rows_ok(sham_rows)
    wall = S["on_wall"]
    right = max(float(w["c_x"][1]) for w in wall["witness"] if "c_x" in w)
    wrows = after_kick(wall)
    notes["wall"] = {"dx": dx["on_wall"], "max_right": right, "violations": v1.rows_ok(wrows)[:5]}
    ck["S3_wall_blocked_slide"] = dx["on_wall"] >= 0.5 and right <= 261.05 and bool(wrows) and not v1.rows_ok(wrows)
    lift = K["lift"]
    end = lift["post"][39]["solver"]
    lrows = [w for w in lift["witness"] if w["phase"] == "native" and int(w["solver"]) <= int(end)]
    not8 = [(w["solver"], w.get("rubble_cells")) for w in lrows if int(w.get("rubble_cells", 0)) != 8]
    notes["lift_not_eight"] = not8[:5]
    ck["S4_all_eight_through_lift"] = bool(lrows) and not not8
    bad = {}
    for a, r in (("on_kick", K["on_kick"]), ("on_kick_neg", S["on_kick_neg"])):
        rows = after_kick(r)
        bad[a] = v1.rows_ok(rows)[:5] + [w["solver"] for w in rows if int(w.get("rubble_cells", 0)) < 4][:5]
        bad[a + "_rows"] = len(rows)
    notes["slide_path"] = bad
    ck["S5_path_intact_during_slide"] = all(bad[a + "_rows"] > 0 and not bad[a] for a in ("on_kick", "on_kick_neg"))
    out["failed"] = [k for k, v in ck.items() if not v]
    out["result"] = "PASS" if not out["failed"] else "FAIL"
    print(json.dumps(out, indent=1))


if __name__ == "__main__":
    main(*sys.argv[1:4])
