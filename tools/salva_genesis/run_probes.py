#!/usr/bin/env python3
"""Actual-engine Genesis receipts. No synthetic particle or force model."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import traceback

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
from qualify import prepare_engine

SCENE = "res://experimental/salva_flow/workshop.tscn"
MARKER = "SALVA_GENESIS_RESULT "
PLATFORM = "windows" if os.name == "nt" else "linux"
PROFILES = [(n, False) for n in (0, 64, 128, 256, 512, 1024, 2048)] + [(0, True), (64, True), (128, True)]

def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def identity(engine, engine_info):
    result = {}
    for name in ("godot-rapier2d", "cybersand_native"):
        suffix = ".linux" if PLATFORM == "linux" else (".windows" if name == "godot-rapier2d" else "")
        manifest = ROOT / "godot/addons" / name / f"runtime-provenance{suffix}.json"
        data = json.loads(manifest.read_text(encoding="utf-8"))
        path = ROOT / data["artifact"]
        actual = sha(path)
        if actual != data["sha256"] or path.stat().st_size != data["size"]:
            raise ValueError(f"Retained runtime differs from provenance: {path}")
        actual_engine = engine_info.get("console_sha256") if PLATFORM == "windows" else engine_info.get("binary_sha256")
        # Published Windows manifests identify the official console launcher;
        # prepare_godot independently authenticates the whole archive and records
        # both executable hashes. Verify the actual launched file as well.
        if sha(engine) != actual_engine:
            raise ValueError("Launched engine differs from verified archive identity")
        if actual_engine != data["godot_sha256"]:
            raise ValueError(f"Engine differs from provenance for {name}: {actual_engine} != {data['godot_sha256']}")
        result[name] = {"path": data["artifact"], "sha256": actual, "bytes": path.stat().st_size,
                        "build_source": data["source_commit"], "manifest_sha256": sha(manifest)}
    return result

def run(args, log, timeout):
    started = time.monotonic()
    try:
        p = subprocess.run([str(arg) for arg in args], cwd=ROOT, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=timeout, check=False)
        raw = p.stdout
        code = p.returncode
    except subprocess.TimeoutExpired as error:
        raw = error.stdout or b""
        code = -1
    log.write_bytes(raw)
    return code, raw.decode("utf-8", errors="replace"), time.monotonic() - started

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--engine-archive", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--graphical", action="store_true", help="Run only one graphical probe; invoke under Xvfb on Linux")
    args = p.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    report = {"status": "FAIL", "platform": PLATFORM, "graphical": args.graphical, "cases": [],
              "head": subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
              "scope": "manual fluid and body space; not native liquid conversion, torque, or owner acceptance"}
    try:
        engine, info = prepare_engine(args.engine_archive.resolve())
        report["engine"] = info
        report["runtime"] = identity(engine, info)
        report["source"] = {str(p.relative_to(ROOT)): sha(p) for p in (ROOT / "godot/experimental/salva_flow").glob("*")
                            if p.suffix in {".gd", ".tscn"}}
        base = [engine, "--audio-driver", "Dummy", "--path", ROOT / "godot"]
        code, log, elapsed = run(base + ["--headless", "--editor", "--import"], out / "import.log", 180)
        report["import"] = {"exit": code, "seconds": elapsed}
        # Import may report unrelated LFS placeholders. Do not mistake import
        # exit 0 for a successful workshop parse; each probe must exit and
        # produce its own positive receipt with no script/runtime errors.
        if code != 0 or re.search(r"(SCRIPT ERROR|Parse Error).*salva|salva_flow/.*Parse Error", log, re.I):
            raise RuntimeError("Cold import failed; see retained log")
        profiles = [(128, True)] if args.graphical else PROFILES
        for n, wheel in profiles:
            name = f"{'wheel' if wheel else 'basin'}-{n}"
            flags = ["--rendering-method", "gl_compatibility"] if args.graphical else ["--headless"]
            user = [f"--salva-probe={n}"]
            if wheel:
                user += ["--salva-wheel"]
            if args.graphical:
                user += ["--salva-graphical"]
            code, log, elapsed = run(base + flags + [SCENE, "--"] + user, out / f"{name}.log", 180)
            receipts = [json.loads(line[len(MARKER):]) for line in log.splitlines() if line.startswith(MARKER)]
            rec = receipts[0] if len(receipts) == 1 else {}
            errors = [line for line in log.splitlines() if re.search(r"(^ERROR:|SCRIPT ERROR:|Parse Error)", line)]
            passed = (code == 0 and len(receipts) == 1 and rec.get("status") == "PASS"
                      and rec.get("particles") == n and rec.get("wheel") == wheel
                      and rec.get("steps") == 60 and not errors)
            report["cases"].append({"name": name, "status": "PASS" if passed else "FAIL",
                                    "exit": code, "wall_seconds": elapsed, "receipt": rec, "errors": errors})
            print(name, report["cases"][-1]["status"], json.dumps(rec, sort_keys=True), flush=True)
            if errors:
                print("Engine errors:", list(dict.fromkeys(errors))[:10], flush=True)
        if not args.graphical:
            code, log, elapsed = run(base + ["--headless", "res://experimental/salva_flow/hybrid_probe.tscn"],
                                     out / "hybrid-frozen-exchange.log", 180)
            marker = "SALVA_HYBRID_RESULT "
            receipts = [json.loads(line[len(marker):]) for line in log.splitlines() if line.startswith(marker)]
            rec = receipts[0] if len(receipts) == 1 else {}
            errors = [line for line in log.splitlines() if re.search(r"(^ERROR:|SCRIPT ERROR:|Parse Error)", line)]
            passed = (code == 0 and len(receipts) == 1 and rec.get("status") == "PASS"
                      and rec.get("transfers") == 6 and rec.get("refusal_checks") == 3
                      and rec.get("native_final") == rec.get("baseline") and rec.get("escrow_final") == 0
                      and rec.get("particle_count_final") == 0 and not errors)
            report["cases"].append({"name": "hybrid-frozen-exchange", "status": "PASS" if passed else "FAIL",
                                    "exit": code, "wall_seconds": elapsed, "receipt": rec, "errors": errors})
            print("hybrid-frozen-exchange", report["cases"][-1]["status"], json.dumps(rec, sort_keys=True), flush=True)
        if not args.graphical:
            # Matched dry rotor is a mechanical control, not an energy balance.
            by_name = {case["name"]: case for case in report["cases"]}
            dry = by_name["wheel-0"]["receipt"].get("wheel_angular_velocity")
            wet = [by_name[f"wheel-{n}"]["receipt"].get("wheel_angular_velocity") for n in (64, 128)]
            reaction_ok = (all(by_name[f"wheel-{n}"]["status"] == "PASS" for n in (0, 64, 128))
                           and isinstance(dry, (int, float)) and abs(dry) < 0.05
                           and all(isinstance(v, (int, float)) and abs(v - dry) > 0.1 for v in wet))
            report["cases"].append({"name": "paired-rotor-reaction", "status": "PASS" if reaction_ok else "FAIL",
                                    "dry_rad_s": dry, "wet_rad_s": wet, "scope": "motion contrast, not calibrated torque"})
            print("paired-rotor-reaction", report["cases"][-1]["status"], flush=True)
        if all(case["status"] == "PASS" for case in report["cases"]) and report["cases"]:
            report["status"] = "PASS"
    except Exception:
        report["exception"] = traceback.format_exc()
        print(report["exception"], file=sys.stderr)
    finally:
        (out / "receipt.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if report["status"] == "PASS" else 1

if __name__ == "__main__":
    raise SystemExit(main())
