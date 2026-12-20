#!/usr/bin/env python3
"""P1 kick + lift gate v2 (frozen 2026-12-18, before any onset correction).

usage: adjudicate_kickfix2.py NEWDIR REFDIR
Runs the unchanged K1-K6 of adjudicate_kickfix.py on the same arms
(docs/audits/objectshard-p1-kickfix-2026-12-18/arms.json) and adds:
  K7 rubble retention at lift onset and after: in the lift arm every native
     witness row from the fork through post interval 40 has >= 4 native
     rubble cells in the cargo-receiver path (fix-1 kept 8; kickfix-1 fell to
     1 at solver 161), so a single residual cell cannot satisfy the path.
PASS needs K1-K7 all true.
"""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import adjudicate_kickfix as v1  # noqa: E402


def main(new, ref):
    import io, contextlib
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        v1.main(new, ref)
    out = json.loads(buf.getvalue())
    lift = v1.load(new, "lift")
    end = lift["post"][39]["solver"]
    rows = [w for w in lift["witness"] if w["phase"] == "native" and int(w["solver"]) <= int(end)]
    low = [(w["solver"], w["rubble_cells"]) for w in rows if int(w.get("rubble_cells", 0)) < 4]
    out["checks"]["K7_rubble_retained_through_lift"] = bool(rows) and not low
    out["notes"]["K7_first_low_rows"] = low[:5]
    failed = [k for k, v in out["checks"].items() if not v]
    out["failed"] = failed
    out["result"] = "PASS_KICK_AND_LIFT" if not failed else "FAIL"
    print(json.dumps(out, indent=1))
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
