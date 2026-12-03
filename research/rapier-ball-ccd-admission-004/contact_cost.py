#!/usr/bin/env python3
"""Matched ABBA actual-engine pulse cost, with complete timings and unchanged-box controls."""
import argparse
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import tempfile

from admission import HERE, ROOT, production, require, sha, verify

BASE = ROOT / "research/rapier-backend-repair-001"


def quantiles(values):
    values = sorted(values)
    def percentile(q):
        at = (len(values) - 1) * q
        low = int(at)
        return values[low] + (values[min(low + 1, len(values) - 1)] - values[low]) * (at - low)
    return {"n": len(values), "sum": sum(values), "p50": percentile(.5), "p95": percentile(.95),
            "p99": percentile(.99), "worst": max(values)}


def witness(raw):
    samples = raw["samples"]
    require(len(samples) == 720 and [r["tick"] for r in samples] == list(range(720))
            and len(raw["trace"]) == 720 and not raw["failures"], "Incomplete contact-cost execution")
    for row in samples:
        require(all(type(row[k]) is int and row[k] >= 0
                    for k in ("command_us", "physics_us", "flush_us", "observation_us", "total_us")), "Invalid timing")
        require(row["total_us"] == sum(row[k] for k in ("command_us", "physics_us", "flush_us", "observation_us")),
                "Inclusive timing components differ")
    return raw["completed_steps"] == 744 and raw["first_motion"] and raw["max_penetration"] <= .25 \
        and raw["response_misses"] == 0 and raw["positive_contact_impulses"] > 0


def execute(godot, library, config, path):
    path.mkdir()
    (path / "request.json").write_text(json.dumps(config) + "\n")
    with tempfile.TemporaryDirectory(prefix="ball-ccd-contact-cost-") as td:
        project = Path(td)
        for name in ("project.godot", "backend.gdextension"):
            shutil.copy2(BASE / name, project / name)
        shutil.copy2(BASE / "probe.gd", project / "backend_probe_base.gd")
        shutil.copy2(HERE / "contact_cost.gd", project / "contact_cost.gd")
        shutil.copy2(library, project / ("godot_rapier.dll" if os.name == "nt" else "libgodot_rapier.so"))
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("res://backend.gdextension\n")
        command = [str(godot), "--headless", "--audio-driver", "Dummy", "--path", str(project),
                   "--script", "res://contact_cost.gd", "--", str(path / "request.json"), str(path / "result.json")]
        with (path / "process.log").open("wb") as log:
            done = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=120)
    text = (path / "process.log").read_text(errors="replace")
    require(done.returncode == 0 and text.count("BALL_CCD_CONTACT_COST_COMPLETE") == 1
            and not any(s in text for s in ("ERROR", "WARNING", "panicked at", "RID allocations", "ObjectDB instances leaked")),
            "Contact-cost process failed: " + path.name)
    raw = production.strict_json(path / "result.json")
    require(raw["parameters"]["shape"] == config["shape"]
            and raw["parameters"]["population"] == config["population"]
            and raw["parameters"].get("treatment", "normal") == config.get("treatment", "normal"), "Wrong cost specimen")
    physical = witness(raw)
    result = {"id": path.name, "parameters": config, "physical_ok": physical,
              "result_sha256": sha(path / "result.json"), "process_log_sha256": sha(path / "process.log"),
              "trace_sha256": __import__("hashlib").sha256(json.dumps(raw["trace"]).encode()).hexdigest(),
              "max_penetration": raw["max_penetration"], "completed_steps": raw["completed_steps"],
              "positive_contact_impulses": raw["positive_contact_impulses"], "response_misses": raw["response_misses"],
              "timings": {phase: {key: quantiles([r[key] for r in raw["samples"] if predicate(r)])
                                   for key in ("command_us", "physics_us", "flush_us", "observation_us", "total_us")}
                          for phase, predicate in (("all", lambda r: True), ("pulse", lambda r: r["phase"] == 0),
                                                   ("response", lambda r: r["phase"] in (1, 2)),
                                                   ("settled", lambda r: r["phase"] > 2))}}
    (path / "receipt.json").write_text(json.dumps(result, indent=2) + "\n")
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("baseline-workspace", "baseline-manifest", "workspace", "manifest", "godot", "output"):
        p.add_argument("--" + name, type=Path, required=True)
    a = p.parse_args()
    for name in vars(a):
        setattr(a, name, getattr(a, name).resolve())
    candidate = verify(a.manifest, a.baseline_manifest, a.baseline_workspace, a.workspace, a.godot)
    baseline = production.verify_build(ROOT, a.baseline_manifest, candidate["backend_build_source"], a.godot)
    a.output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.ball-ccd.contact-cost.v1", "execution_ok": False,
              "rows": [], "profiles": [], "controls": [], "source": candidate["backend_build_source"],
              "baseline_runtime_sha256": baseline["runtime_sha256"], "candidate_runtime_sha256": candidate["runtime_sha256"],
              "engine_sha256": sha(a.godot), "production_admission": False,
              "scope": "Two ABBA blocks for each of four isolated contact profiles. New explicit 24-step pulses; not an exact replay of historical contact-cost apparatus. Every measured command/step/flush/observation cost and full per-step body/contact hash is retained. No native World or graphical FPS claim."}
    def save():
        (a.output / "campaign.json").write_text(json.dumps(report, indent=2) + "\n")
    try:
        for shape in ("box", "ball"):
            for count in (32, 128):
                rows, ratios = [], []
                for block in range(2):
                    block_rows = []
                    for index, variant in enumerate(("baseline", "candidate", "candidate", "baseline")):
                        library = Path((baseline if variant == "baseline" else candidate)["library"])
                        key = f"{shape}-{count}-b{block}-{index}-{variant}"
                        row = execute(a.godot, library, {"shape": shape, "population": count}, a.output / key)
                        row.update(variant=variant, block=block)
                        rows.append(row); block_rows.append(row); report["rows"].append(row); save()
                    a_time = sum(r["timings"]["all"]["total_us"]["sum"] for r in block_rows if r["variant"] == "baseline")
                    b_time = sum(r["timings"]["all"]["total_us"]["sum"] for r in block_rows if r["variant"] == "candidate")
                    ratios.append(a_time / b_time)
                traces = {row["trace_sha256"] for row in rows}
                report["profiles"].append({"shape": shape, "population": count, "full_trace_equal": len(traces) == 1,
                    "baseline_physical_pass": sum(r["physical_ok"] for r in rows if r["variant"] == "baseline"),
                    "candidate_physical_pass": sum(r["physical_ok"] for r in rows if r["variant"] == "candidate"),
                    "paired_throughput_ratios": ratios, "median_paired_throughput_ratio": statistics.median(ratios),
                    "timing_scope": "Isolated overhead only if full traces match; otherwise changed physical behavior"})
                save()
        for treatment in ("missing_barrier", "omit_step"):
            row = execute(a.godot, Path(candidate["library"]),
                          {"shape": "ball", "population": 32, "treatment": treatment}, a.output / treatment)
            report["controls"].append(row)
            require(not row["physical_ok"], "Contact-cost negative control missed")
        report["execution_ok"] = len(report["rows"]) == 32 and len(report["controls"]) == 2
        report["box_trajectories_unchanged"] = all(p["full_trace_equal"] for p in report["profiles"] if p["shape"] == "box")
    finally:
        save()
    return 0 if report["execution_ok"] and report["box_trajectories_unchanged"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
