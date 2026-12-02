#!/usr/bin/env python3
"""Run isolated Godot addon controls and preserve negative product observations.

Exit zero gates apparatus completion, diagnostics and receipts, not product
topology. --require-removal-correct additionally gates the scoped removal cases;
adjacent update defects remain measured independently.
"""
import argparse
import hashlib
import json
import math
import os
import pathlib
import platform
import shutil
import subprocess
import tempfile
import time
from datetime import datetime, timezone

HERE = pathlib.Path(__file__).resolve().parent
MARKER = "BACKEND_FORENSICS_ADDON_RESULT "
DIAGNOSTICS = ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")


def sha(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()


def cases():
    base = {"case": "query_transition", "shape_count": 2,
            "remove_index": 0, "shared_resource": False, "refresh_queries": False}
    specs = [
        ("anchor-two", {}),
        ("nonanchor-two", {"remove_index": 1}),
        ("anchor-three", {"shape_count": 3}),
        ("middle-three", {"shape_count": 3, "remove_index": 1}),
        ("shared-anchor", {"shape_count": 3, "shared_resource": True}),
        ("disabled-anchor", {"shape_count": 3, "disabled_index": 0, "remove_index": 1}),
        ("single-zero", {"shape_count": 1}),
        ("clear-four", {"shape_count": 4, "operation": "clear"}),
        ("remove-all-first", {"shape_count": 4, "operation": "remove_all"}),
        ("anchor-with-excluded", {"shape_count": 3, "one_way_index": 2}),
    ]
    rows = [(name, base | updates, "removal") for name, updates in specs]
    for mutation in ["remove", "resize", "replace"]:
        rows.append(("excluded-" + mutation,
                     {"case": "query_one_way_child", "mutation": mutation,
                      "refresh_queries": False},
                     "removal" if mutation == "remove" else "adjacent-update"))
    rows.append(("contact-anchor", {"case": "ghost_collision", "remove_index": 0}, "removal"))
    rows.append(("contact-nonanchor", {"case": "ghost_collision", "remove_index": 1}, "removal"))
    rows.extend([("replacement-enabled", {"case": "replacement_resource", "disabled": False}, "replacement"),
                 ("replacement-disabled", {"case": "replacement_resource", "disabled": True}, "replacement")])
    rows.append(("retired-owner-map", {"case": "owner_retirement"}, "owner-retirement"))
    rows.extend([("query-fixed", {"case": "immediate_query", "dynamic": False}, "query-boundary"),
                 ("query-dynamic", {"case": "immediate_query", "dynamic": True}, "query-boundary"),
                 ("pending-capture", {"case": "pending_capture"}, "pending-boundary"),
                 ("sleeping-mass", {"case": "sleeping_mass"}, "mass-boundary"),
                 ("sleeping-mass-immediate-impulse", {"case": "sleeping_mass", "impulse_before_step": True}, "mass-boundary"),
                 ("ccd-constant-setting", {"case": "ccd_addon"}, "ccd-applicability")])
    rows.extend((f"query-scale-{n}", {"case":"query_scale","count":n}, "query-boundary") for n in (32,256,1024))
    return rows


def product_oracle(config, result):
    kind = config["case"]
    if kind == "immediate_query":
        rows = result["rows"]
        expected = [[0, 1, -1, -1, -1, -1], [-1, -1, 0, 1, -1, -1],
                    [-1, -1, 0, 1, 1, -1], [-1, -1, -1, 1, 1, -1],
                    [-1, -1, 0, -1, -1, 1], [-1, -1, -1, -1, -1, 0],
                    [-1, -1, -1, -1, -1, -1], [-1, -1, 0, -1, -1, -1]]
        phases = ["initial", "move", "replace", "disable", "reenable_move", "remove", "clear", "add"]
        def hits(row):
            return [[[i] if i >= 0 else [] for _ in range(3)] for i in row]
        if [row["phase"] for row in rows] != phases:
            raise ValueError("Incomplete query phases")
        if not all(row["snapshot_unchanged"] and row["after_step_hits"] == hits(e)
                   for row,e in zip(rows,expected)):
            raise ValueError("Query control or authoritative snapshot/step mismatch")
        return result["available"] and all(row["refreshed"] and row["hits"] == hits(e)
                                           for row,e in zip(rows,expected))
    if kind == "query_scale":
        rows = result["rows"]
        if result["count"] != config["count"] or [r["iteration"] for r in rows] != list(range(12)):
            raise ValueError("Incomplete scaled query census")
        if not all(r["samples"] == 32 and r["integrated_hits"] == 32 for r in rows):
            raise ValueError("Scaled integrated query control failed")
        return result["available"] and all(r["refreshed"] and r["immediate_hits"] == r["samples"] for r in rows)
    if kind == "pending_capture":
        if min(result["before_size"], result["completed_insert_size"], result["completed_remove_size"]) <= 0:
            raise ValueError("Completed-state capture failed")
        if not result["cached_complete_insert_matches"] or not result["cached_complete_remove_matches"]:
            raise ValueError("Completed cached and direct snapshots differ")
        return all(result[k] for k in ("insert_refused","remove_refused","cached_insert_refused",
                   "cached_insert_still_refused","cached_remove_refused","cached_remove_still_refused"))
    if kind == "sleeping_mass":
        def close(a,b):
            return len(a) == len(b) and all(math.isfinite(x) and math.isclose(x,y,rel_tol=0.002,abs_tol=0.00001) for x,y in zip(a,b))
        rows = result["rows"]
        if [r["phase"] for r in rows] != ["resize", "move", "disable", "enable", "replace", "remove"]:
            raise ValueError("Incomplete sleeping mass observations")
        # Equal-density rectangles; total requested mass is 4. The parallel-axis
        # theorem gives the independent inertia, not a reference-engine assumption.
        def analytic(width, offset):
            shapes = [(10.0,10.0,0.0)] + ([(width,10.0,offset)] if width else [])
            area = sum(w*h for w,h,x in shapes)
            com = sum(w*h*x for w,h,x in shapes)/area
            inertia = sum(4*w*h/area*((w*w+h*h)/12+(x-com)**2) for w,h,x in shapes)
            return [0.25,1/inertia,com,0.0]
        if not close(result["initial"],analytic(10,40)):
            raise ValueError("Initial analytical mass/COM/inertia precondition failed")
        geometries = [(20,40),(20,60),(0,0),(20,60),(30,60),(0,0)]
        for r,(width,offset) in zip(rows,geometries):
            expected = analytic(width,offset)
            if not r["was_asleep"]:
                raise ValueError("Sleeping-body precondition failed")
            if not (close(r["actual"],expected) and close(r["fresh"],expected)
                    and close([r["omega"]],[10*expected[1]]) and close([r["fresh_omega"]],[10*expected[1]])):
                return False
            if config.get("impulse_before_step") and not (close(r["immediate_mass"],expected)
                    and close([r["immediate_omega"]],[10*expected[1]])):
                return False
        return True
    if kind == "ccd_addon":
        # Applicability is an observation, not a pre-registered selected-addon failure.
        if abs(result["warm"][0]+500)>5 or abs(result["gap"][0]-result["warm"][0]-0.5)>2:
            raise ValueError("CCD warmup or inactive gap precondition failed")
        return result["blocked"]
    if kind == "owner_retirement":
        anchor = result["anchor_id"]
        records = result["records"]
        if result["initial"] != {anchor: 1} or len(records) != 32:
            raise ValueError("Invalid initial owner map or incomplete retirement census")
        ids = {r["id"] for r in records}
        if anchor in ids or len(ids) != 32:
            raise ValueError("Owner ID census invalid")
        previous = {anchor: 1}
        correct = True
        for i, record in enumerate(records):
            live = previous | {record["id"]: 2}
            if record["area"] != bool(i % 2) or any(record[p] != live for p in ("live", "detached", "reattached")):
                raise ValueError("Live/detached/reattached owner reference mismatch")
            if record["retired"] not in ({anchor: 1}, live):
                raise ValueError("Unexpected retirement failure signature")
            correct &= record["retired"] == {anchor: 1}
            previous = record["retired"]
        return correct
    if kind == "replacement_resource":
        phases = result["snapshots"]
        def identities(queries):
            return [[h["shape_index"] if h["subject_rid_matches"] else -99 for h in q["hits"]] for q in queries]
        observed = [identities(phase["queries"]) for phase in phases]
        expected = [[[0], [], [] if config["disabled"] else [1], []],
                    [[0], [], [1], []], [[0], [], [1], [1]], [[0], [0], [1], [1]]]
        retired = [[h["shape_index"] if h["subject_rid_matches"] else -99 for h in hits]
                   for hits in result["retirement_hits"]]
        return (observed == expected and result["replacement_attached"]
                and result["remaining_count"] == 1 and result["remaining_old"]
                and retired == [[0], [0], [], []])
    if kind == "ghost_collision":
        return (not result["removed_footprint_supports_body"]
                and result["retained_footprint_supports_body"])
    if kind == "query_one_way_child":
        first = [len(q["hits"]) for q in result["snapshots"][0]["queries"]]
        last = [len(q["hits"]) for q in result["snapshots"][-1]["queries"]]
        expected = [1, 1, 0, 0] if config["mutation"] == "remove" else [1, 1, 1, 1]
        return first == [1, 1, 1, 0] and last == expected
    n, removed = config["shape_count"], config["remove_index"]
    disabled = config.get("disabled_index", -1)
    before = [0 if i == disabled else 1 for i in range(n)]
    after = [0 if i in (disabled, removed) else 1 for i in range(n)]
    if config.get("operation") in ("clear", "remove_all"):
        after = [0] * n
    return ([len(x) for x in result["before_remove"]] == before
            and [len(x) for x in result["after_five_more_steps"]] == after
            and all(not x for x in result["after_body_free_and_step"]))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=pathlib.Path, required=True)
    p.add_argument("--library", type=pathlib.Path, required=True)
    p.add_argument("--output", type=pathlib.Path, required=True)
    p.add_argument("--label", required=True)
    p.add_argument("--library-origin", choices=["official-release", "source-build", "selected-runtime", "unspecified"], default="unspecified")
    p.add_argument("--workers", default="1,4")
    p.add_argument("--repeat", type=int, default=3)
    p.add_argument("--timeout", type=float, default=45)
    p.add_argument("--only", help="One fixture name, for a smoke check")
    p.add_argument("--require-removal-correct", action="store_true")
    p.add_argument("--require-all-correct", action="store_true")
    p.add_argument("--expect", choices=["selected-control", "shape-repair", "ownership-repair", "boundary-repair"], help="Gate the complete paired campaign; expected negatives must be valid observations")
    a = p.parse_args()
    if a.repeat < 1 or any(int(n) < 1 for n in a.workers.split(",")):
        p.error("Use positive repeat and worker counts")
    if a.expect and a.only:
        p.error("--expect requires the complete case matrix")
    if len(set(a.workers.split(","))) != len(a.workers.split(",")):
        p.error("Worker request labels must be unique")
    a.godot, a.library, a.output = [x.resolve() for x in (a.godot, a.library, a.output)]
    a.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": 1, "mission": "RAPIER-BACKEND-REPAIR-001",
              "started_utc": datetime.now(timezone.utc).isoformat(),
              "label": a.label, "host": platform.platform(),
              "library_origin": a.library_origin,
              "godot_sha256": sha(a.godot), "library_sha256": sha(a.library),
              "source_sha256": {x: sha(HERE / x) for x in
                                ["probe.gd", "run.py", "project.godot", "backend.gdextension"]},
              "watchdog_seconds": a.timeout, "rows": [],
              "scope": "Selected addon control/candidate; request labels are repeats, not solver-worker participation; no production selection"}
    with tempfile.TemporaryDirectory(prefix="rapier-forensics-addon-") as td:
        project = pathlib.Path(td)
        for name in ("project.godot", "probe.gd", "backend.gdextension"):
            shutil.copyfile(HERE / name, project / name)
        # Private fixture cache; never writes the application's Godot cache.
        (project / ".godot").mkdir()
        (project / ".godot" / "extension_list.cfg").write_text("res://backend.gdextension\n")
        shutil.copyfile(a.library, project / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so"))
        for workers in map(int, a.workers.split(",")):
            for name, config, scope in cases():
                if a.only and name != a.only:
                    continue
                params = project / "parameters.json"
                params.write_text(json.dumps(config, sort_keys=True) + "\n")
                for attempt in range(a.repeat):
                    key = f"{name}-t{workers}-r{attempt}"
                    command = [str(a.godot), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                               "--script", "res://probe.gd", "--", str(params)]
                    env = os.environ.copy()
                    env["GODOT_RAPIER_NUM_THREADS"] = str(workers)
                    start = time.monotonic()
                    row = {"id": key, "case": name, "scope": scope, "workers": workers,
                           "attempt": attempt, "parameters": config, "timed_out": False}
                    try:
                        done = subprocess.run(command, capture_output=True, text=True,
                                              env=env, timeout=a.timeout, check=False)
                        out, err, code = done.stdout, done.stderr, done.returncode
                    except subprocess.TimeoutExpired as error:
                        out, err, code = error.stdout or "", error.stderr or "", None
                        out = out.decode(errors="replace") if isinstance(out, bytes) else out
                        err = err.decode(errors="replace") if isinstance(err, bytes) else err
                        row["timed_out"] = True
                    (a.output / (key + ".stdout")).write_text(out)
                    (a.output / (key + ".stderr")).write_text(err)
                    row.update(returncode=code, wall_seconds=time.monotonic() - start,
                               stdout_sha256=sha(a.output / (key + ".stdout")),
                               stderr_sha256=sha(a.output / (key + ".stderr")))
                    markers = [x[len(MARKER):] for x in out.splitlines() if x.startswith(MARKER)]
                    row["diagnostics"] = [x for x in DIAGNOSTICS if x in out + err]
                    row["execution_ok"] = code == 0 and len(markers) == 1 and not row["diagnostics"]
                    if row["execution_ok"]:
                        try:
                            row["result"] = json.loads(markers[0])
                            row["execution_ok"] = not row["result"].get("failures")
                            row["topology_correct"] = product_oracle(config, row["result"])
                        except (ValueError, KeyError, TypeError) as error:
                            row["execution_ok"] = False
                            row["receipt_error"] = str(error)
                    report["rows"].append(row)
                    (a.output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
                    print(json.dumps({k: row.get(k) for k in
                                      ["id", "execution_ok", "topology_correct", "diagnostics"]}), flush=True)
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    report["apparatus_ok"] = all(r["execution_ok"] for r in report["rows"])
    report["removal_cases_correct"] = all(r.get("topology_correct", False)
                                        for r in report["rows"] if r["scope"] == "removal")
    report["row_count"] = len(report["rows"])
    report["all_cases_correct"] = all(r.get("topology_correct", False) for r in report["rows"])
    if a.expect:
        expected_ids = {f"{name}-t{workers}-r{attempt}" for workers in map(int, a.workers.split(","))
                        for name, _, _ in cases() for attempt in range(a.repeat)}
        actual_ids = {r["id"] for r in report["rows"]}
        report["expected_variant"] = a.expect
        report["case_census_ok"] = actual_ids == expected_ids and len(report["rows"]) == len(expected_ids)
        def gate(row):
            if not row["execution_ok"]:
                return False
            scope = row["scope"]
            if scope == "ccd-applicability":
                # The old addon may or may not expose the raw-core defect.
                # Candidate must stop the projectile; control is measured without presumption.
                return row.get("topology_correct") is True if a.expect == "boundary-repair" else isinstance(row.get("topology_correct"), bool)
            if scope in ("query-boundary", "pending-boundary"):
                expected = a.expect == "boundary-repair"
            elif scope == "owner-retirement":
                expected = a.expect in ("ownership-repair", "boundary-repair")
            elif scope == "replacement":
                expected = a.expect != "selected-control"
            else:
                expected = True
            return row.get("topology_correct") is expected
        report["expected_signature_ok"] = report["case_census_ok"] and all(gate(r) for r in report["rows"])
    (a.output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if (report["apparatus_ok"] and report["rows"] and
                 (not a.require_removal_correct or report["removal_cases_correct"]) and
                 (not a.require_all_correct or report["all_cases_correct"]) and
                 (not a.expect or report["expected_signature_ok"])) else 1


if __name__ == "__main__":
    raise SystemExit(main())
