#!/usr/bin/env python3
"""Exact retained runtime replay and observational comparison; not a fresh backend build."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
from qualify import prepare_engine, execute, terminal_report
from engine_identity import inspect_engine

BASE = "d52688eb2e49079019db66ac81abf7cedc80ed3e"
AUDIT = ROOT / "docs/audits/rapier-ccd-forensics-002"
ORIGINAL = "godot/tests/test_mechanical_segment_collision.gd"
TRACE = "godot/tests/test_ccd_forensics_segment_trace.gd"
BACKEND_BUILD = "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
RUNTIMES = {
    "linux": ("runtime-provenance.linux.json", "runtime-provenance.linux.json",
              "e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e",
              "55b4387e1f62c46f68a0ef0b27fa9509e9c92ca2cb9e4bdaa1d4c824f43f594d",
              "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
              "godot/tools/gentek_reciprocal"),
    "windows": ("runtime-provenance.windows.json", "runtime-provenance.json",
                "8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22",
                "fe88c44f8dbaa8c5870789c9d69d6c766565b1dbfefb16f33949f18a4706b6f3",
                "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
                "godot/tools/gentek_reciprocal.exe"),
}
ALLOWED = {
    "docs/audits/rapier-ccd-forensics-002/README.md",
    "docs/audits/rapier-ccd-forensics-002/original-register.json",
    "tools/rapier_ccd_forensics/reference.mjs",
    "tools/rapier_ccd_forensics/replay.py",
    "godot/tests/test_ccd_forensics_segment_trace.gd",
    ".github/workflows/rapier-ccd-forensics-002.yml",
    ".github/workflows/rapier-ccd-causal-correction-003.yml",
    "docs/audits/rapier-ccd-causal-correction-003/README.md",
    "tools/rapier_ccd_forensics/engine_identity.py",
    "tools/rapier_ccd_forensics/test_engine_identity.py",
    "research/rapier-ccd-causal-correction-003/rapier-0.35.1-ccd-causal-trace.patch",
    "research/rapier-ccd-causal-correction-003/marked_segment_trace.gd",
    "research/rapier-ccd-causal-correction-003/README.md",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode().strip()


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write(path, data):
    path.write_text(json.dumps(data, indent=2, allow_nan=False) + "\n", encoding="utf-8")


def key(row):
    return tuple(row[k] for k in ("mode", "segments", "native_workers"))


def index(rows):
    expected = {(m, s, w) for m in range(5) for s in (1, 2, 4, 8, 16) for w in (1, 6)}
    result = {key(row): row for row in rows}
    require(len(rows) == len(result) == 50 and set(result) == expected, "original case census")
    return result


def compare(original, diagnostic, register):
    require(original["checks"] == diagnostic["checks"] == 56384, "historical check census")
    require(original["selected_backend_changed"] is False and diagnostic["selected_backend_changed"] is False, "backend flag")
    require(original["failures"] == diagnostic["failures"] == [], "apparatus failures")
    rows, traces = index(original["rows"]), index(diagnostic["rows"])
    refs = index([dict(entry["original"], reference=entry["reference"], fixture=entry["fixture"])
                  for entry in register["rows"]])
    outcomes = []
    for k, original_row in rows.items():
        observed = traces[k]
        trace = observed["completed_segment_trace"]
        projection = {name: value for name, value in observed.items() if name != "completed_segment_trace"}
        require(projection == original_row, f"diagnostic changes original projection: {k}")
        mode, segments, _ = k
        require(observed["actual_native_ticks"] == 8 and observed["mechanical_steps"] == 8 * segments, f"elapsed time {k}")
        require(len(trace) == 8 * segments + 1, f"trace census {k}")
        for step, sample in enumerate(trace):
            require(sample["step"] == step and len(sample["states"]) >= 20, f"step/state layout {k}")
            require(all(type(x) in (int, float) and math.isfinite(x) for x in sample["states"]), f"nonfinite trace {k}")
        f = refs[k]["fixture"]
        first = trace[segments]["states"]
        free = []
        for body in ("mover", "target"):
            spec = f[body]
            free += [p + v / 60 for p, v in zip(spec["position"], spec["velocity"])]
        velocity_response = (math.dist(first[3:5], f["mover"]["velocity"]) > .01
                             or math.dist(first[13:15], f["target"]["velocity"]) > .01
                             or abs(first[5]) > .01 or abs(first[15]) > .01)
        displacement_response = math.dist(first[:2], free[:2]) > .01 or math.dist(first[10:12], free[2:]) > .01
        require(velocity_response == observed["velocity_response_first_turn"], f"velocity oracle {k}")
        require(displacement_response == observed["displacement_response_first_turn"], f"displacement oracle {k}")
        changed = velocity_response or displacement_response
        predicate = changed if mode < 3 else not changed
        peak, interval_peak = None, None
        if mode < 2:
            half = 1 if mode == 0 else 5
            peak = max(0, max(sample["states"][0] for sample in trace) + half - 127.5)
            interval_peak = max(0, max(sample["states"][0] for sample in trace[::segments]) + half - 127.5)
            require(observed["allowed_penetration_px"] == .25, f"tolerance drift {k}")
            require(math.isclose(peak, observed["segment_peak_penetration_px"], abs_tol=1e-8), f"segment peak {k}")
            require(math.isclose(interval_peak, observed["penetration_px"], abs_tol=1e-8), f"interval peak {k}")
            predicate = changed and interval_peak <= .25
        require(predicate == observed["physical_predicate_met"], f"physical oracle {k}")
        outcomes.append({"mode": mode, "segments": segments, "native_workers": k[2],
                         "historical_pass": refs[k]["physical_predicate_met"], "actual_pass": predicate,
                         "interval_peak_px": interval_peak, "segment_peak_px": peak,
                         "first_geometric_contact_s": refs[k]["reference"]["first_geometric_contact_s"]})
    return {"apparatus_ok": True, "physical_passes": sum(row["actual_pass"] for row in outcomes),
            "physical_failures": sum(not row["actual_pass"] for row in outcomes),
            "historical_changes": [row for row in outcomes if row["historical_pass"] != row["actual_pass"]],
            "original_diagnostic_projections_equal": True, "rows": outcomes}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    source = git("rev-parse", "HEAD")
    require(not git("status", "--porcelain", "--untracked-files=no"), "tracked source must initially be clean")
    paths = set(git("diff", "--name-only", BASE, source).splitlines())
    require(paths <= ALLOWED and TRACE in paths, "frozen application boundary changed")
    platform = "windows" if os.name == "nt" else "linux"
    backend_name, native_name, expected_backend, expected_native, expected_engine, helper = RUNTIMES[platform]
    backend = json.loads((ROOT / "godot/addons/godot-rapier2d" / backend_name).read_text())
    native = json.loads((ROOT / "godot/addons/cybersand_native" / native_name).read_text())
    require(backend["build_commit"] == BACKEND_BUILD, "backend build identity")
    require(backend["sha256"] == expected_backend and native["sha256"] == expected_native, "manifest runtime identity")
    require(backend["godot_sha256"] == expected_engine, "manifest engine identity")
    command = [sys.executable, str(ROOT / "tools/ci/materialize_lfs.py"),
               "--expected-source", source, "--output", str(out / "lfs")]
    for path in (backend["artifact"], native["artifact"], helper):
        command += ["--include", path]
    subprocess.run(command, cwd=ROOT, check=True, timeout=600)
    if os.name != "nt":
        (ROOT / helper).chmod(0o755)
    require(digest(ROOT / backend["artifact"]) == expected_backend, "materialized backend identity")
    require(digest(ROOT / native["artifact"]) == expected_native, "materialized native identity")
    for path, sha in backend["source_inputs"].items():
        require(digest(ROOT / path) == sha, f"backend input changed {path}")
    engine, identity = prepare_engine(args.godot_archive.resolve())
    custody = inspect_engine(engine, identity, platform, expected_engine)
    write(out / "engine-custody.json", custody)
    require(custody["accepted"], "engine identity: " + "; ".join(custody["errors"]))
    report = {"schema": "cybersand.ccd-forensics-002.replay.v1", "source": source,
              "tree": git("rev-parse", "HEAD^{tree}"), "base": BASE, "platform": platform,
              "engine": identity, "engine_custody": custody, "backend_sha256": expected_backend, "native_sha256": expected_native,
              "backend_build": BACKEND_BUILD, "fresh_backend_build": False, "owner_physical_acceptance": False,
              "original_fixture_sha256": digest(ROOT / ORIGINAL),
              "diagnostic_fixture_sha256": digest(ROOT / TRACE), "processes": [], "complete": False}
    write(out / "replay.json", report)
    common = [str(engine), "--headless", "--audio-driver", "Dummy", "--path", str(ROOT / "godot")]
    imported = execute("import", common + ["--editor", "--quit"], out, 600)
    report["processes"].append(imported)
    write(out / "replay.json", report)
    require(imported["status"] == "pass", "project import failed")
    terminals = []
    for name, path, marker in (("original", ORIGINAL, "MECHANICAL_SEGMENT_COLLISION"),
                                ("trace", TRACE, "CCD_FORENSICS_SEGMENT_TRACE")):
        run = execute(name, common + ["--script", "res://" + path.removeprefix("godot/")], out, 600, marker)
        report["processes"].append(run)
        write(out / "replay.json", report)
        require(run["status"] == "pass", name + " process failed")
        terminals.append(terminal_report((out / (name + ".log")).read_text(errors="replace"), marker))
    register = json.loads((AUDIT / "original-register.json").read_text())
    report["comparison"] = compare(*terminals, register)
    require(digest(ROOT / backend["artifact"]) == expected_backend and digest(ROOT / native["artifact"]) == expected_native,
            "runtime identity changed during execution")
    require(digest(ROOT / ORIGINAL) == report["original_fixture_sha256"] and digest(ROOT / TRACE) == report["diagnostic_fixture_sha256"],
            "fixture changed during execution")
    require(inspect_engine(engine, identity, platform, expected_engine) == custody,
            "engine identity changed during execution")
    report["complete"] = True
    write(out / "replay.json", report)
    print(json.dumps(report["comparison"], allow_nan=False))


if __name__ == "__main__":
    main()
