#!/usr/bin/env python3
"""Source-bound additive CCD differential, retaining selected failures unchanged.

The isolated experiment uses mass/velocity, actual contact publication, exact
near-miss displacement, the unchanged .25 px thin-wall bound, and excluded-domain
trace preservation. Aggregate contact impulse getters remain diagnostic only.
"""
import argparse
from datetime import datetime, timezone
import hashlib
import importlib.util
import itertools
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
DT = 1 / 60
DISALLOWED = ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "FATAL:", "panicked at")


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def committed(path, source):
    rel = path.relative_to(ROOT).as_posix()
    wanted = subprocess.check_output(["git", "show", source + ":" + rel], cwd=ROOT)
    require(path.read_bytes() == wanted, "Uncommitted or mismatched source: " + rel)
    return sha(path)


def engine_process(engine):
    if sys.platform != "win32":
        return engine
    official = json.loads((ROOT / "third_party/workbench-godot.lock.json").read_text())["official_reference"]
    require(engine.name == official["console"] and sha(engine) == official["console_sha256"],
            "Wrong official Windows console launcher")
    process = engine.parent / official["gui"]
    require(sha(process) == official["gui_sha256"], "Wrong official Windows process executable")
    return process


def admit_pair(engine, baseline_path, candidate_path, baseline_source, candidate_source):
    path = ROOT / "tools/rapier_production/run_candidate_adversarial.py"
    spec = importlib.util.spec_from_file_location("ccd_build_admission", path)
    admission = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(admission)
    base = admission.verify_build(ROOT, baseline_path / "rapier-build.json", baseline_source, engine)
    require(base["variant"] == "production-repair", "Control must be the selected repaired backend")
    manifest = candidate_path / "rapier-build.json"
    cand = json.loads(manifest.read_text())
    require(re.fullmatch(r"[0-9a-f]{40}", candidate_source), "Candidate commit identity required")
    require(cand["source_sha"] == candidate_source and cand["source_tree"] == git("rev-parse", candidate_source + "^{tree}"), "Candidate source/tree mismatch")
    require(cand["variant"] == "experimental-relative-ccd" and cand["platform"] == base["platform"], "Isolated candidate/platform mismatch")
    require(cand["join_regression_exit"] == 0 and cand["core_probe_exit"] == 0, "Candidate source gates failed")
    for key in ("build_inputs", "build_lock_sha256", "join_source_sha256", "upstream_cargo_lock_sha256",
                "resolved_cargo_lock_sha256", "addon_patch_sha256", "retirement_patch_sha256",
                "production_patch_sha256", "production_applicability_sha256", "production_addon_result_sha256",
                "core_probe_sha256", "core_probe_variant", "godot_version", "godot_sha256"):
        require(cand[key] == base["manifest"][key], "Non-CCD build input differs: " + key)
    require(cand["godot_sha256"] == sha(engine), "Candidate engine mismatch")
    declaration = json.loads((HERE / "relative-ccd-applicability.json").read_text())
    experiment = cand["experimental_relative_ccd"]
    require(experiment["status"] == declaration["status"] == "EXPERIMENTAL_NOT_ADOPTED", "Unexpected adoption status")
    require(experiment["baseline_manifest_sha256"] == sha(baseline_path / "rapier-build.json")
            and experiment["baseline_source_sha"] == baseline_source
            and experiment["baseline_source_tree"] == base["backend_build_tree"], "Control provenance differs")
    require(experiment["baseline_runtime_sha256"] == {Path(base["library"]).name: base["runtime_sha256"]}, "Control runtime differs")
    require(experiment["patch_sha256"] == declaration["patch_sha256"]
            and experiment["core_result_sha256"] == declaration["core_result_sha256"], "Compiled CCD source differs from declaration")
    inputs = [HERE / "build_relative_ccd_experimental.py", HERE / "relative-ccd-applicability.json"]
    inputs += [HERE / "patches" / name for name in declaration["patches"]]
    for path in inputs:
        committed(path, candidate_source)
    require(experiment["builder_sha256"] == sha(inputs[0])
            and experiment["applicability_sha256"] == sha(inputs[1]), "Experimental build apparatus mismatch")
    for name, digest in cand["artifacts"].items():
        require(Path(name).name == name and sha(candidate_path / name) == digest, "Candidate artifact mismatch: " + name)
    library = candidate_path / Path(base["library"]).name
    require(library.stat().st_size > 1024, "Candidate library is a pointer/incomplete")
    return {
        "baseline": {"source": baseline_source, "tree": base["backend_build_tree"], "library": Path(base["library"]),
                     "runtime_sha256": base["runtime_sha256"], "manifest_sha256": sha(baseline_path / "rapier-build.json")},
        "candidate": {"source": candidate_source, "tree": cand["source_tree"], "library": library,
                      "runtime_sha256": sha(library), "manifest_sha256": sha(manifest)},
    }


def distance(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def row_key(row):
    if row["kind"] == "thin":
        return ("thin", row["variant"], row["half_width"], row["translation"], row["warmup"])
    return (row["variant"], row["mode"], round(row["fraction"], 6), row["target_vx"],
            round(row["offset"], 6), row["translation"], row["warmup"], row["target_bullet"], row["target_vy"])


def expected_keys():
    rows = []
    for mode, fraction, vx, offset, translation, warm in itertools.product(
            ("dynamic_equal", "dynamic_heavy"), (.1, .3, .5, .7, .9), (-15000., 0., 15000.),
            (0., 100.), (0., 10000.), (False, True)):
        rows.append(("ordinary", mode, fraction, vx, offset, translation, warm, False, 30000.))
    rows += [("ordinary", "dynamic_equal", .5, 0., offset, 0., False, True, 30000.) for offset in (0., 100.)]
    for mode, fraction, vy, y in itertools.product(("dynamic_equal", "dynamic_heavy"), (.05, .1, .2),
                                                  (-60., -360., -600.), (85.1, 85.5, 86., 86.5, 87., 88., 90.)):
        if y + vy * (500 * fraction + 7) / 30000 > 85.001:
            rows.append(("endpoint_miss", mode, fraction, 0., round(y + vy * DT * fraction, 6), 0., False, False, vy))
    for variant, offset, warm in itertools.product(("gravity", "force_a", "force_b", "damping_a", "damping_b",
            "rotation_a", "rotation_b", "exception", "joint", "one_way", "collision_layer", "collision_mask",
            "disabled_target", "disabled_mover", "multi_colliders"), (0., 100.), (False, True)):
        rows.append((variant, "dynamic_equal", .5, 0., offset, 0., warm, False, 30000.))
    rows += [("coupled_force", "dynamic_equal", .5, 0., 0., 0., warm, False, 30000.) for warm in (False, True)]
    rows += [("multi_colliders", "dynamic_equal", .5, 0., 120., 0., warm, False, 30000.) for warm in (False, True)]
    rows.append(("both_bullet_positive", "dynamic_equal", .5, 0., 0., 0., False, True, 0.))
    rows += [("thin", shape, width, translation, warm) for shape, width, translation, warm in itertools.product(
        ("circle", "box", "mutated_circle"), (.5, 2.), (0., 10000.), (False, True))]
    require(len(rows) == len(set(rows)) == 421, "Internal case census differs")
    return set(rows)


# Independent authored-state predicate from qualification commit80bbb91a0.
def check_authored_initial_conditions(row):
    def state(actual, expected):
        require(isinstance(actual,list) and len(actual)==7
            and all(type(x) in (int,float) and math.isfinite(x) for x in actual[:6])
            and type(actual[6]) is bool, 'Malformed initial state')
        # Float32 coordinates around10000 have roughly0.001px resolution.
        # This is an authored-coordinate check, not a collision tolerance.
        for index,(a,b) in enumerate(zip(actual[:6],expected)):
            require(abs(a-b) <= (0.002 if index<2 else 0.00001),
                'Authored initial pose/velocity differs at component%d'%index)
    before=row['before']
    translation=row['translation']
    if row['kind']=='thin':
        require(len(before)==2 and row['extent']==(5.0 if row['variant']=='box' else 1.0),
            'Thin geometry start differs')
        state(before[0],[16+translation,32,0,12000,0,0])
        state(before[1],[128+translation,32,0,0,0,0])
        return
    require(len(before)==3,'Missing independent free mover')
    variant=row['variant'];av=60.0 if variant=='both_bullet_positive' else 30000.0
    vx=0.0 if variant=='both_bullet_positive' else row['target_vx']
    vy=0.0 if variant=='both_bullet_positive' else row['target_vy']
    x=-500+translation
    bx=x+8 if variant=='both_bullet_positive' else x+(av-vx)/60*row['fraction']
    by=0 if variant=='both_bullet_positive' else -vy/60*row['fraction']+row['offset']
    state(before[0],[x,0,0,av,0,0.2 if variant=='rotation_a' else 0])
    state(before[1],[bx,by,0,vx,vy,0.2 if variant=='rotation_b' else 0])
    state(before[2],[x,100000,0,av,0,0])
    if variant=='coupled_force':
        state(row['auxiliary_before'],[0,10000,0,0,0,0])
    else:
        require(row['auxiliary_before']==[],'Unexpected auxiliary body')


def analyze(raw, worker, engine_hash, fixture_hash):
    require(raw["schema"] == "rapier-ccd-completion-addon/v1" and not raw["failures"], "Invalid runtime receipt")
    require(raw["engine_sha256"] == engine_hash and raw["fixture_sha256"] == fixture_hash, "Executed source/engine differs")
    require(raw["thread_environment"] == str(worker), "Requested worker setting not observed")
    rows = raw["rows"]
    require(len(rows) == raw["world_lifetimes"] == 421 and len({r["id"] for r in rows}) == 421,
            "Incomplete or duplicate World census")
    require({row_key(r) for r in rows} == expected_keys(), "Authored workload census differs")
    require(raw["semantic_steps"] == sum(r["manual_steps"] for r in rows), "Step accounting differs")
    result = []
    for row in rows:
        check_authored_initial_conditions(row)
        thin = row["kind"] == "thin"
        steps = 12 if thin else 8
        require(row["manual_steps"] == steps + int(row["warmup"])
                and [t["step"] for t in row["trajectory"]] == list(range(steps)), "Incomplete semantic timeline")
        require(row["retired_resources"] == 0 and row["retired_space"] is True, "World resources not retired")
        before = row["before"]
        for frame in row["trajectory"]:
            for name in ("a", "b") if thin else ("a", "b", "free"):
                require(len(frame[name]) == 7 and all(math.isfinite(x) for x in frame[name][:6]), "Non-finite state")
            require(math.isfinite(frame["energy"]) and frame["energy"] >= 0, "Invalid kinetic energy")
        max_dv = max(distance(t["a"][3:5], before[0][3:5]) for t in row["trajectory"])
        contacts = max(t["a_contact"]["reported_count"] for t in row["trajectory"])
        if thin:
            require(row["required"] is True and row["preserve_selected"] is False, "Thin case scope changed")
            bound = before[1][0] - row["half_width"] - row["extent"]
            penetration = max(t["a"][0] - bound for t in row["trajectory"])
            energy_ratio = max(t["energy"] for t in row["trajectory"]) / (0.5 * 12000**2)
            passed = penetration <= .25 and max_dv > 1 and contacts > 0 and energy_ratio <= 1.0001
            measurements = {"max_penetration_px": penetration, "max_energy_ratio": energy_ratio,
                            "max_center_x": max(t["a"][0] for t in row["trajectory"])}
        else:
            supported = row["variant"] in ("ordinary", "endpoint_miss", "both_bullet_positive", "multi_colliders", "coupled_force")
            required = supported and (not row["target_bullet"] or row["variant"] == "both_bullet_positive")
            preserve = row["variant"] not in ("ordinary", "endpoint_miss", "multi_colliders", "coupled_force") or row["target_bullet"]
            require(row["required"] is required and row["preserve_selected"] is preserve, "Relative case scope changed")
            mass = 1. if row["mode"] == "dynamic_equal" else 1_000_000.
            require(math.isclose(row["mass_before"][0][0], 1., rel_tol=1e-6)
                    and math.isclose(row["mass_before"][1][0], 1 / mass, rel_tol=1e-6), "Authored mass mismatch")
            initial_energy = .5 * (sum(x*x for x in before[0][3:5]) + mass * sum(x*x for x in before[1][3:5]))
            energy_ratio = max(t["energy"] for t in row["trajectory"]) / initial_energy
            momentum_error = max(math.hypot(*[(t["a"][3+i] - before[0][3+i])
                + mass * (t["b"][3+i] - before[1][3+i]) for i in range(2)]) for t in row["trajectory"])
            free_error = max(distance(t["a"][:2], [t["free"][0], t["free"][1] - 100000.]) for t in row["trajectory"])
            if row["variant"] == "endpoint_miss":
                latest = (500 * row["fraction"] + 7) / 30000
                require(before[1][1] + row["target_vy"] * latest > 85.001,
                        "Endpoint negative-control separation certificate failed")
            impact = row["offset"] == 0 or (row["variant"] == "multi_colliders" and row["offset"] == 100)
            if row["variant"] == "multi_colliders" and row["offset"] == 100:
                # The upper child at y=12 has a real grazing collision. A
                # witness at x separation6 has distance sqrt(4²+2²) < radius5.
                witness_t = (before[1][0] - before[0][0] - 6) / before[0][3]
                dx = max(abs(before[0][0] + before[0][3]*witness_t - before[1][0]) - 2, 0)
                dy = max(abs(12 - (before[1][1] + before[1][4]*witness_t)) - 80, 0)
                require(dx*dx + dy*dy < 25, "Compound grazing witness is invalid")
            passed = (max_dv > 1 and contacts > 0 and energy_ratio <= 1.0001) if impact else (
                max_dv <= .02 and contacts == 0 and free_error <= .03)
            if row["mode"] == "dynamic_equal":
                passed = passed and momentum_error <= .1
            if row["variant"] == "coupled_force":
                auxiliary_ok = True
                for frame in row["trajectory"]:
                    n = frame["step"] + 1
                    state = frame["auxiliary"]
                    require(len(state) == 7 and all(math.isfinite(x) for x in state[:6]), "Invalid accelerated bystander")
                    expected_velocity = 500 * n * DT
                    # CCD and the constraints solver both partition integration.
                    # For constant positive acceleration, any positive partition
                    # lies between continuous motion and whole-step Euler drift.
                    minimum_y = 10000 + 0.5 * 500 * (n * DT)**2
                    maximum_y = 10000 + 500 * DT**2 * n*(n+1)/2
                    expected_energy = expected_velocity**2
                    auxiliary_ok &= abs(state[3]) <= .002 and abs(state[4] - expected_velocity) <= .002
                    auxiliary_ok &= minimum_y - .02 <= state[1] <= maximum_y + .02
                    auxiliary_ok &= abs(frame["auxiliary_energy"] - expected_energy) <= max(.02, expected_energy * .0001)
                passed = passed and auxiliary_ok
            measurements = {"max_energy_ratio": energy_ratio, "max_momentum_error": momentum_error,
                            "max_free_trajectory_error_px": free_error, "expected_impact": impact}
            if row["variant"] == "coupled_force":
                measurements["accelerated_bystander_physical"] = bool(auxiliary_ok)
        result.append({"id": row["id"], "kind": row["kind"], "variant": row["variant"],
                       "required": row["required"], "preserve_selected": row["preserve_selected"],
                       "passed": bool(passed), "max_velocity_change": max_dv, "max_contacts": contacts, **measurements})
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "baseline", "candidate", "output"):
        parser.add_argument("--" + name, type=Path, required=True)
    parser.add_argument("--baseline-source", required=True)
    parser.add_argument("--candidate-source", required=True)
    parser.add_argument("--workers", default="1,4")
    parser.add_argument("--repeat", type=int, default=2)
    args = parser.parse_args()
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "rapier-ccd-completion-differential/v1", "fixture_valid": False, "passed": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "runs": [], "pairs": [],
              "scope": "Isolated backend experiment. No native matter, graphical FPS, runtime publication, or owner acceptance claim."}
    try:
        workers = [int(x) for x in args.workers.split(",")]
        require(workers and len(set(workers)) == len(workers) and all(1 <= w <= 16 for w in workers)
                and 1 <= args.repeat <= 10, "Invalid worker/repeat census")
        engine = args.godot.resolve(); process = engine_process(engine)
        source = git("rev-parse", "HEAD")
        apparatus = [HERE / n for n in ("ccd_completion.py", "ccd_completion_probe.gd", "probe.gd", "project.godot", "backend.gdextension")]
        apparatus += [ROOT / "third_party/workbench-godot.lock.json", ROOT / "tools/rapier_production/run_candidate_adversarial.py"]
        report.update(apparatus_source=source, apparatus_tree=git("rev-parse", "HEAD^{tree}"),
            apparatus_sha256={str(p.relative_to(ROOT)): committed(p, source) for p in apparatus},
            engine_sha256=sha(engine), executed_engine_sha256=sha(process), engine_filename=engine.name,
            executed_engine_filename=process.name, workers=workers, repeats=args.repeat)
        admitted = admit_pair(engine, args.baseline.resolve(), args.candidate.resolve(), args.baseline_source, args.candidate_source)
        report["runtimes"] = {label: {k:v for k,v in item.items() if k != "library"} for label,item in admitted.items()}
        for name, folder in (("baseline", args.baseline), ("candidate", args.candidate)):
            shutil.copy2(folder / "rapier-build.json", out / (name + "-rapier-build.json"))
        for path in apparatus:
            shutil.copy2(path, out / path.name)
        with tempfile.TemporaryDirectory(prefix="rapier CCD completion ") as temp:
            stage = Path(temp) / "stage with spaces"; stage.mkdir()
            for name in ("project.godot", "backend.gdextension", "ccd_completion_probe.gd"):
                shutil.copy2(HERE / name, stage / name)
            shutil.copy2(HERE / "probe.gd", stage / "backend_probe_base.gd")
            (stage / ".godot").mkdir(); (stage / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
            for worker in workers:
                for repeat in range(args.repeat):
                    captured = {}
                    for label in (("baseline", "candidate") if repeat % 2 == 0 else ("candidate", "baseline")):
                        key = f"{label}-w{worker}-r{repeat}"
                        library = stage / ("godot_rapier.dll" if sys.platform == "win32" else "libgodot_rapier.so")
                        shutil.copy2(admitted[label]["library"], library)
                        env = os.environ.copy(); env["GODOT_RAPIER_NUM_THREADS"] = str(worker)
                        with (out / (key + ".log")).open("wb") as stream:
                            run = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(stage),
                                "--script", "res://ccd_completion_probe.gd", "--", str(out / (key + ".json"))],
                                stdout=stream, stderr=subprocess.STDOUT, cwd=temp, env=env, timeout=180)
                        log = (out / (key + ".log")).read_text(errors="replace")
                        require(run.returncode == 0 and not any(x in log for x in DISALLOWED), "Runtime failed: " + key)
                        require(sha(library) == admitted[label]["runtime_sha256"], "Staged runtime changed")
                        raw = json.loads((out / (key + ".json")).read_text())
                        rows = analyze(raw, worker, sha(process), sha(HERE / "ccd_completion_probe.gd"))
                        captured[label] = (raw, rows)
                        report["runs"].append({"id": key, "variant": label, "worker": worker, "repeat": repeat,
                            "raw_sha256": sha(out / (key + ".json")), "log_sha256": sha(out / (key + ".log")),
                            "world_lifetimes": raw["world_lifetimes"], "semantic_steps": raw["semantic_steps"],
                            "required": sum(r["required"] for r in rows),
                            "required_failed": [r["id"] for r in rows if r["required"] and not r["passed"]], "rows": rows})
                        print(key, "required failed", sum(r["required"] and not r["passed"] for r in rows), flush=True)
                    baseline_raw, baseline_rows = captured["baseline"]; candidate_raw, candidate_rows = captured["candidate"]
                    require([r["id"] for r in baseline_rows] == [r["id"] for r in candidate_rows], "Paired case order differs")
                    regressions = [a["id"] for a,b in zip(baseline_rows, candidate_rows) if a["required"] and a["passed"] and not b["passed"]]
                    changed = [a["id"] for a,b in zip(baseline_raw["rows"], candidate_raw["rows"])
                               if a["preserve_selected"] and (a["before"] != b["before"] or a["trajectory"] != b["trajectory"])]
                    failed = [r["id"] for r in candidate_rows if r["required"] and not r["passed"]]
                    report["pairs"].append({"worker": worker, "repeat": repeat, "baseline_pass_regressions": regressions,
                        "excluded_domain_changes": changed, "candidate_required_failures": failed,
                        "corrected": [a["id"] for a,b in zip(baseline_rows, candidate_rows) if a["required"] and not a["passed"] and b["passed"]],
                        "passed": not regressions and not changed and not failed})
                    (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
        require(len(report["pairs"]) == len(workers) * args.repeat and len(report["runs"]) == 2 * len(report["pairs"]), "Incomplete process census")
        report.update(fixture_valid=True, passed=all(r["passed"] for r in report["pairs"]))
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k:v for k,v in report.items() if k not in ("runs", "pairs", "apparatus_sha256")}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
