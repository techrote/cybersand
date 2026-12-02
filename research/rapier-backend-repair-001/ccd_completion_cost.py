#!/usr/bin/env python3
"""Fresh-process ABBA backend step costs; raw timings and adverse profiles retained."""
import argparse
from datetime import datetime, timezone
import json
import hashlib
import math
import os
from pathlib import Path
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

from ccd_completion import HERE, ROOT, DISALLOWED, admit_pair, committed, engine_process, git, require, sha


def profiles():
    yield "empty", 0, False
    for n in (16, 64, 128, 256):
        yield "sleeping", n, True
        yield "active", n, False
        yield "active", n, True
    yield "mixed", 256, True
    for n in (128, 256):
        yield "active_targets", n, True
        yield "pulse_box", n, True
        yield "pulse_ball", n, True
    yield "terrain", 16, True


def measurements(values):
    ordered = sorted(values)
    require(ordered and min(ordered) >= 0 and all(math.isfinite(x) for x in ordered) and sum(ordered) > 0, "Invalid samples")
    def percentile(q):
        return ordered[round((len(ordered) - 1) * q)]
    return {"ticks_s": len(values) * 1e6 / sum(values), "p50_us": statistics.median(values),
            "p95_us": percentile(.95), "p99_us": percentile(.99), "worst_us": max(values)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("godot", "baseline", "candidate", "output"):
        p.add_argument("--" + name, type=Path, required=True)
    p.add_argument("--baseline-source", required=True)
    p.add_argument("--candidate-source", required=True)
    p.add_argument("--steps", type=int, default=1800)
    p.add_argument("--warmup", type=int, default=240)
    p.add_argument("--cycles", type=int, default=3)
    a = p.parse_args(); out = a.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "rapier-ccd-completion-cost/v1", "complete": False, "apparatus_passed": False,
              "started_utc": datetime.now(timezone.utc).isoformat(), "rows": [], "profiles": [],
              "scope": "Isolated space_step cost excluding flush, native World, rendering and GDScript fixture work. Semantic ticks/s are not graphical FPS. Contact trajectories may legitimately differ after a physical correction.",
              "pool_policy": "Selected addon chooses its Rapier pool automatically. No environment label is asserted to change effective worker count.",
              "engineering_target_ratio": .95, "historical_threshold_changed": False}
    try:
        require(a.steps >= 600 and a.warmup >= 120 and 1 <= a.cycles <= 10, "Insufficient or unbounded campaign")
        engine = a.godot.resolve(); process = engine_process(engine)
        admitted = admit_pair(engine, a.baseline.resolve(), a.candidate.resolve(), a.baseline_source, a.candidate_source)
        source = git("rev-parse", "HEAD")
        inputs = [HERE / name for name in ("ccd_completion_cost.py", "ccd_completion_cost_probe.gd", "ccd_completion.py",
                                          "probe.gd", "project.godot", "backend.gdextension")]
        inputs += [ROOT / "third_party/workbench-godot.lock.json", ROOT / "tools/rapier_production/run_candidate_adversarial.py"]
        report.update(apparatus_source=source, apparatus_tree=git("rev-parse", "HEAD^{tree}"),
            apparatus_sha256={str(x.relative_to(ROOT)): committed(x, source) for x in inputs},
            engine_sha256=sha(engine), executed_engine_sha256=sha(process), host=platform.platform(),
            engine_filename=engine.name, executed_engine_filename=process.name,
            steps=a.steps, warmup=a.warmup, cycles=a.cycles,
            runtimes={k:{n:v for n,v in r.items() if n != "library"} for k,r in admitted.items()})
        for path in inputs:
            shutil.copy2(path, out / path.name)
        for label, folder in (("baseline", a.baseline), ("candidate", a.candidate)):
            shutil.copy2(folder / "rapier-build.json", out / (label + "-rapier-build.json"))
        with tempfile.TemporaryDirectory(prefix="rapier cost ABBA ") as temp:
            stage = Path(temp) / "isolated project"; stage.mkdir()
            for name in ("project.godot", "backend.gdextension", "ccd_completion_cost_probe.gd"):
                shutil.copy2(HERE / name, stage / name)
            shutil.copy2(HERE / "probe.gd", stage / "backend_probe_base.gd")
            (stage / ".godot").mkdir(); (stage / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
            for profile, count, bullet in profiles():
                profile_id = f"{profile}-{count}-{bullet}"
                config = {"profile": profile, "count": count, "bullet": bullet, "steps": a.steps, "warmup": a.warmup,
                          "friction": 0., "restitution": 0., "can_sleep": False}
                params = stage / "parameters.json"; params.write_text(json.dumps(config))
                for cycle in range(a.cycles):
                    for order, label in enumerate(("baseline", "candidate", "candidate", "baseline")):
                        key = f"{profile_id}-c{cycle}-o{order}-{label}"
                        library = stage / ("godot_rapier.dll" if sys.platform == "win32" else "libgodot_rapier.so")
                        shutil.copy2(admitted[label]["library"], library)
                        start = time.monotonic()
                        with (out / (key + ".log")).open("wb") as stream:
                            run = subprocess.run([str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(stage),
                                "--script", "res://ccd_completion_cost_probe.gd", "--", str(params), str(out / (key + ".json"))],
                                cwd=temp, stdout=stream, stderr=subprocess.STDOUT, timeout=180)
                        elapsed = time.monotonic() - start
                        log = (out / (key + ".log")).read_text(errors="replace")
                        require(run.returncode == 0 and not any(x in log for x in DISALLOWED), "Runtime failed: " + key)
                        require(sha(library) == admitted[label]["runtime_sha256"], "Staged runtime changed")
                        raw = json.loads((out / (key + ".json")).read_text())
                        require(raw["schema"] == "rapier-ccd-completion-phase-cost/v1" and raw["config"] == config
                                and not raw["failures"] and len(raw["step_us"]) == a.steps, "Incomplete workload: " + key)
                        require(raw["semantic_steps"] == a.warmup + a.steps and raw["measured_steps"] == a.steps, "Step accounting differs")
                        require(json.loads(raw["trace_digest_json"]) == raw["trace_rows"]
                                and hashlib.sha256(raw["trace_digest_json"].encode()).hexdigest() == raw["trace_sha256"], "Unreproducible trace digest")
                        require([r["measured_tick"] for r in raw["trace_rows"]] ==
                                [n-a.warmup for n in range(a.warmup,a.warmup+a.steps) if n % 20 == 0], "Sample timeline differs")
                        for states in [r["states"] for r in raw["trace_rows"]] + [raw["final_states"]]:
                            require(len(states) == count and all(len(s) == 7 and all(math.isfinite(v) for v in s[:6])
                                    and type(s[6]) is bool for s in states), "Invalid sampled state population")
                        require(raw["engine_sha256"] == sha(process) and raw["fixture_sha256"] == sha(HERE / "ccd_completion_cost_probe.gd"), "Executed identity differs")
                        require(raw["retired_resources"] == 0 and raw["retired_space"] is True, "Unretired workload")
                        expected_sleep = count if profile == "sleeping" else count // 2 if profile == "mixed" else 0
                        require(raw["states"] == {"active": count - expected_sleep, "sleeping": expected_sleep}, "Population state changed")
                        row = {"id": key, "profile": profile_id, "variant": label, "cycle": cycle, "order": order,
                               "steps": a.steps, "wall_seconds": elapsed, "trace_sha256": raw["trace_sha256"],
                               "states": raw["states"], "thread_name_counts": raw["thread_name_counts"],
                               "raw_sha256": sha(out / (key + ".json")), "log_sha256": sha(out / (key + ".log")), **measurements(raw["step_us"])}
                        report["rows"].append(row)
                        (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
                        print(key, row["ticks_s"], flush=True)
        for profile, count, bullet in profiles():
            key = f"{profile}-{count}-{bullet}"
            rows = [r for r in report["rows"] if r["profile"] == key]
            require(len(rows) == a.cycles * 4, "Incomplete ABBA profile")
            cycle_ratios = []
            summaries = {}
            for label in ("baseline", "candidate"):
                subset = [r for r in rows if r["variant"] == label]
                timings = [v for r in subset for v in json.loads((out / (r["id"] + ".json")).read_text())["step_us"]]
                summaries[label] = {**measurements(timings), "median_process_ticks_s": statistics.median(r["ticks_s"] for r in subset)}
            for cycle in range(a.cycles):
                pair = [r for r in rows if r["cycle"] == cycle]
                cycle_ratios.append(statistics.mean(r["ticks_s"] for r in pair if r["variant"] == "candidate") /
                                    statistics.mean(r["ticks_s"] for r in pair if r["variant"] == "baseline"))
            ratio = summaries["candidate"]["median_process_ticks_s"] / summaries["baseline"]["median_process_ticks_s"]
            trace_equal = len({r["trace_sha256"] for r in rows}) == 1
            require(trace_equal or profile.startswith("pulse"), "Ordinary sampled semantics changed: " + key)
            report["profiles"].append({"id": key, "trace_identical": trace_equal, "contact_profile": profile.startswith("pulse"),
                "candidate_baseline_ratio": ratio, "cycle_ratios": cycle_ratios,
                "engineering_95_target_met": ratio >= .95, **summaries})
        report.update(complete=True, apparatus_passed=True, measured_ticks=sum(r["steps"] for r in report["rows"]),
                      processes=len(report["rows"]), engineering_95_all_profiles_met=all(r["engineering_95_target_met"] for r in report["profiles"]))
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
    report["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (out / "evidence.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k:v for k,v in report.items() if k not in ("rows", "apparatus_sha256")}, indent=2))
    return 0 if report["apparatus_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
