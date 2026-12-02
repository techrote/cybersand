#!/usr/bin/env python3
"""Supplemental real-engine mass publication, query reuse and CCD applicability.

The old #856 apparatus and observations remain unchanged. CCD crossing rows are
explicit applicability evidence, not silently admitted as a production PASS.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import time

HERE = Path(__file__).resolve().parent
MARKER = "RAPIER_PRODUCTION_BACKEND_RESULT "
DIAGNOSTICS = ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def cases():
    for phase in ("pre_attach", "post_attach", "awake_mutation", "sleeping_mutation", "replace_geometry", "reattach"):
        for kind in ("central", "offset", "force", "torque"):
            yield f"mass-{phase}-{kind}", {"case": "authored_mass", "phase": phase, "input": kind, "angle": 0.37}, True
    for count in (32, 256, 1024):
        yield f"query-reuse-{count}", {"case": "query_reuse", "count": count}, True
    for name, data in (("fixed", {"dynamic": False}), ("dynamic-stationary", {}),
                       ("dynamic-approaching", {"target_vx": -12000}),
                       ("dynamic-departing", {"target_vx": 12000}),
                       ("dynamic-crossing", {"target_y": 250, "target_vy": -30000})):
        yield "ccd-" + name, {"case": "ccd_dynamic"} | data, False


def close(a, b, tolerance=0.002):
    return len(a) == len(b) and all(math.isfinite(x) and math.isclose(x, y, rel_tol=tolerance, abs_tol=0.0001) for x, y in zip(a, b))


def oracle(config, result):
    if config["case"] == "authored_mass":
        mass, inertia = result["mass"], result["inertia"]
        cx, cy = result["com"]
        angle = result["angle"]
        wx = math.cos(angle) * cx - math.sin(angle) * cy
        wy = math.sin(angle) * cx + math.cos(angle) * cy
        jx, jy = result["impulse"]
        px, py = result["application_point"]
        kind = config["input"]
        velocity = [0.0, 0.0] if kind == "torque" else [jx / mass, jy / mass]
        omega = result["torque"] / inertia if kind == "torque" else 0.0
        if kind in ("offset", "force"):
            omega = ((px - wx) * jy - (py - wy) * jx) / inertia
        expected = velocity + [omega]
        reporting = [1.0 / mass, 1.0 / inertia, cx, cy]
        if not close(result["before"][3:6], [0.0, 0.0, 0.0]):
            raise ValueError("Nonstationary first-input control")
        expected_steps = 1 if config["phase"] in ("awake_mutation", "sleeping_mutation", "replace_geometry") else 0
        if result["steps_before_input"] != expected_steps:
            raise ValueError("Unexpected integration before input")
        unchanged_pose = close(result["before"][:3], result["immediate"][:3])
        physical = unchanged_pose and close(result["immediate"][3:6], expected) and close(result["completed"][3:6], expected)
        reporting_ok = all(close(result[k], reporting) for k in ("mass_before", "mass_immediate", "completed_mass"))
        return {"physical_ok": physical, "reporting_ok": reporting_ok, "expected_velocity_omega": expected,
                "expected_mass": reporting, "ok": physical and reporting_ok}
    if config["case"] == "query_reuse":
        rows = result["rows"]
        if result["count"] != config["count"] or [r["iteration"] for r in rows] != list(range(24)):
            raise ValueError("Incomplete query population")
        if any(len(r["repeat_us"]) != 8 or min([r["first_us"]] + r["repeat_us"]) < 0 for r in rows):
            raise ValueError("Invalid query timing census")
        ok = all(all(r[k] for k in ("first", "repeats_ok", "current_hit", "old_absent", "snapshot_unchanged")) for r in rows)
        ok = ok and result["refreshed_after_retire"] and result["retired_absent"]
        return {"ok": ok, "scope": "Freshness, snapshot immutability and retirement; timing has no hard speed threshold"}
    if config["case"] == "ccd_dynamic":
        before, after = result["before"], result["after"]
        if len(before) != 2 or len(after) != 2 or not close(before[0][:2], [-500.0, 0.0]):
            raise ValueError("Invalid CCD trajectory census")
        if not close(result["free_control"][:2], [0.0, 100000.0], tolerance=0.0001) or not close(result["free_control"][3:6], [30000.0, 0.0, 0.0]):
            raise ValueError("Free-flight control invalid: speed clamp or unexpected integration")
        return {"ok": after[0][0] - 5.0 <= after[1][0] + 2.0, "projectile_final_x": after[0][0], "target_final_x": after[1][0],
                "scope": "Exploratory one-step trajectory; stopping does not prove correct relative impact time or contacts"}
    raise ValueError("Unknown production fixture")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--library", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--variant", choices=("boundary-repair", "production-repair", "experimental-translated-ccd", "experimental-completed-contact-impulses"), required=True)
    p.add_argument("--repeat", type=int, default=2)
    p.add_argument("--workers", default="1,4",
                   help="Retained request labels; the selected addon chooses its pool automatically and ignores this environment request")
    p.add_argument("--only")
    args = p.parse_args()
    args.godot, args.library, args.output = [x.resolve() for x in (args.godot, args.library, args.output)]
    workers = [int(n) for n in args.workers.split(",")]
    if args.repeat < 1 or not workers or min(workers) < 1 or len(workers) != len(set(workers)):
        p.error("Positive unique worker settings and repeat required")
    version = subprocess.check_output([str(args.godot), "--version"], text=True, timeout=30).strip()
    if version != "4.7.stable.official.5b4e0cb0f":
        p.error("Pinned Godot 4.7 is required")
    args.output.mkdir(parents=True, exist_ok=False)
    selected = [x for x in cases() if args.only is None or x[0] == args.only]
    if not selected:
        p.error("No selected cases")
    report = {"schema": "rapier-production-backend/v1", "variant": args.variant, "started_utc": datetime.now(timezone.utc).isoformat(),
              "host": platform.platform(), "engine_sha256": sha(args.godot), "library_sha256": sha(args.library),
              "requested_worker_labels": workers,
              "rapier_worker_policy": "Selected addon 0.35.2 computes its pool from performance-core count; GODOT_RAPIER_NUM_THREADS is not consumed. Labels identify repeated processes, not controlled solver pool sizes.",
              "source_sha256": {n: sha(HERE / n) for n in ("probe.gd", "production_probe.gd", "production_run.py", "project.godot", "backend.gdextension")},
              "rows": [], "scope": "Real isolated Godot; worker request labels are repetitions, not worker-count or solver-participation qualification"}
    with tempfile.TemporaryDirectory(prefix="rapier-production-boundaries-") as td:
        project = Path(td)
        for name in ("project.godot", "production_probe.gd", "backend.gdextension"):
            shutil.copyfile(HERE / name, project / name)
        shutil.copyfile(HERE / "probe.gd", project / "backend_probe_base.gd")
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
        shutil.copyfile(args.library, project / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so"))
        for worker in workers:
            for name, config, required in selected:
                parameters = project / "parameters.json"
                parameters.write_text(json.dumps(config) + "\n")
                for repeat in range(args.repeat):
                    key = f"{name}-t{worker}-r{repeat}"
                    command = [str(args.godot), "--headless", "--audio-driver", "Dummy", "--path", str(project), "--script", "res://production_probe.gd", "--", str(parameters)]
                    env = os.environ.copy()
                    env["GODOT_RAPIER_NUM_THREADS"] = str(worker)
                    started = time.monotonic()
                    try:
                        done = subprocess.run(command, env=env, capture_output=True, text=True, timeout=45)
                        out, err, code = done.stdout, done.stderr, done.returncode
                    except subprocess.TimeoutExpired as exc:
                        out, err, code = exc.stdout or "", exc.stderr or "", 124
                        out = out.decode(errors="replace") if isinstance(out, bytes) else out
                        err = err.decode(errors="replace") if isinstance(err, bytes) else err
                    (args.output / (key + ".stdout")).write_text(out)
                    (args.output / (key + ".stderr")).write_text(err)
                    markers = [s[len(MARKER):] for s in out.splitlines() if s.startswith(MARKER)]
                    row = {"id": key, "parameters": config, "required": required, "returncode": code, "wall_seconds": time.monotonic() - started,
                           "stdout_sha256": sha(args.output / (key + ".stdout")), "stderr_sha256": sha(args.output / (key + ".stderr")),
                           "execution_ok": code == 0 and len(markers) == 1 and not any(d in out + err for d in DIAGNOSTICS)}
                    if row["execution_ok"]:
                        try:
                            row["result"] = json.loads(markers[0])
                            row["execution_ok"] = not row["result"]["failures"]
                            row["oracle"] = oracle(config, row["result"])
                        except (ValueError, KeyError, TypeError, IndexError) as exc:
                            row.update(execution_ok=False, receipt_error=str(exc))
                    report["rows"].append(row)
                    (args.output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
                    print(json.dumps({"id": key, "execution_ok": row["execution_ok"], "oracle": row.get("oracle")}), flush=True)
    report["complete_census"] = len(report["rows"]) == len(selected) * len(workers) * args.repeat
    report["apparatus_ok"] = report["complete_census"] and all(r["execution_ok"] for r in report["rows"])
    report["required_boundaries_ok"] = all(r.get("oracle", {}).get("ok", False) for r in report["rows"] if r["required"])
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (args.output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
    return 0 if report["apparatus_ok"] and (args.variant == "boundary-repair" or report["required_boundaries_ok"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
