#!/usr/bin/env python3
"""Supplemental exact-source district assembly comparison; no admission waiver."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
BASE = "521cf16d94e16e49811fd4707556b96fcc642c36"
SCRIPT = "godot/scripts/depth/strata_native_districts.gd"
TEST = "godot/tests/test_strata_native_districts.gd"
BENCHMARK = "tools/strata_packed_rows/compare_chunk_assembly.gd"
ENGINE_VERSION = "4.7.stable.official.5b4e0cb0f"
FAMILIES = ["industrial-canyon-metropolis", "subterranean-megastructure",
            "mountainside-transit-arcology", "flooded-industrial-underworks",
            "terraced-coastal-settlement", "suspension-bridge-complex"]


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, timeout=60).strip()


def execute(godot, script, marker, output, name, timeout):
    command = [str(godot), "--headless", "--path", str(ROOT / "godot"), "--script", str(script)]
    started = time.monotonic()
    with (output / (name + ".log")).open("w", encoding="utf-8") as log:
        result = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                                timeout=timeout, check=False)
    text = (output / (name + ".log")).read_text(encoding="utf-8", errors="replace")
    require(result.returncode == 0, name + ": nonzero engine exit")
    require(not any(line.startswith(("ERROR:", "SCRIPT ERROR:")) for line in text.splitlines()),
            name + ": engine error in original log")
    rows = [line[len(marker):] for line in text.splitlines() if line.startswith(marker)]
    require(len(rows) == 1, name + ": missing or duplicate completion marker")
    receipt = json.loads(rows[0])
    require(receipt.get("failures") == [], name + ": assertion failures")
    return {"seconds": time.monotonic() - started, "log_sha256": sha(text.encode()),
            "timeout_seconds": timeout, "result": receipt}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    require(not output.exists(), "Use a new evidence directory; preserve previous attempts")
    output.mkdir(parents=True)
    report = {"schema": 1, "status": "running", "scope": "supplemental detached district source controls",
              "source_commit": args.expected_source, "baseline_commit": BASE, "host": platform.platform()}
    temporary = []
    try:
        require(git("rev-parse", "HEAD").decode() == args.expected_source, "Unexpected checkout source")
        report["source_tree"] = git("rev-parse", "HEAD^{tree}").decode()
        tracked_inputs = [SCRIPT, TEST, BENCHMARK, "tools/strata_packed_rows/qualify.py"]
        before = {path: sha((ROOT / path).read_bytes()) for path in tracked_inputs}
        for path in tracked_inputs:
            require((ROOT / path).read_bytes() == subprocess.check_output(
                ["git", "show", args.expected_source + ":" + path], cwd=ROOT, timeout=60),
                "Uncommitted qualification input: " + path)
        report["qualification_inputs_sha256"] = before
        version = subprocess.check_output([str(args.godot), "--version"], timeout=60, text=True).strip()
        require(version == ENGINE_VERSION, "Pinned Godot version required")
        report["engine"] = {"version": version, "sha256": sha(args.godot.read_bytes())}
        system = "windows" if os.name == "nt" else "linux"
        manifest_name = "runtime-provenance.json" if system == "windows" else "runtime-provenance.linux.json"
        manifest = json.loads((ROOT / "godot/addons/cybersand_native" / manifest_name).read_text(encoding="utf-8"))
        source_inputs = manifest.get("source_inputs", {})
        require(bool(source_inputs), "Missing native source-input custody")
        for relative, expected in source_inputs.items():
            require(sha((ROOT / relative).read_bytes().replace(b"\r\n", b"\n")) == expected,
                    "Native source input requires rebuild: " + relative)
        runtime = (ROOT / manifest["artifact"]).read_bytes()
        require(len(runtime) == manifest["size"] and sha(runtime) == manifest["sha256"],
                "Native runtime bytes differ from admitted provenance")
        report["native"] = {"source_inputs_verified": len(source_inputs), "sha256": sha(runtime),
                            "bytes": len(runtime), "producer_source": manifest["source_commit"]}
        original = subprocess.check_output(["git", "show", BASE + ":" + SCRIPT], cwd=ROOT, timeout=60)
        original_test = subprocess.check_output(["git", "show", BASE + ":" + TEST], cwd=ROOT, timeout=60)
        control = ROOT / "godot/tests/fixtures/post_megamerge_strata_baseline.gd"
        control_test = ROOT / "godot/tests/fixtures/post_megamerge_strata_baseline_test.gd"
        require(not control.exists() and not control_test.exists(), "Baseline staging paths already exist")
        control.write_bytes(original)
        temporary.append(control)
        staged_test = original_test.replace(b"res://scripts/depth/strata_native_districts.gd",
                                            b"res://tests/fixtures/post_megamerge_strata_baseline.gd")
        require(staged_test != original_test, "Original fixture preload was not redirected")
        control_test.write_bytes(staged_test)
        temporary.append(control_test)
        report["baseline_inputs_sha256"] = {SCRIPT: sha(original), TEST: sha(original_test),
                                           "staged_test": sha(staged_test)}
        # The original Strata source-regression driver grants 600 seconds.
        report["baseline"] = execute(args.godot, control_test, "STRATA_NATIVE_DISTRICTS ", output, "baseline", 600)
        report["candidate"] = execute(args.godot, ROOT / TEST, "STRATA_NATIVE_DISTRICTS ", output, "candidate", 600)
        baseline = report["baseline"]["result"]
        candidate = report["candidate"]["result"]
        require([row["id"] for row in baseline["observations"]] == FAMILIES,
                "Original six-family population is incomplete")
        require([row["id"] for row in candidate["observations"]] == FAMILIES,
                "Candidate six-family population is incomplete")
        require(candidate["checks"] == baseline["checks"] + 30,
                "Original assertion population or 30 new assembly controls changed")
        for old, new in zip(baseline["observations"], candidate["observations"]):
            require(old["composition"] == new["composition"] and old["hashes"] == new["hashes"],
                    "Composition, native receipts or four-plane hashes changed: " + old["id"])
        report["equal_family_compositions_and_plane_hashes"] = FAMILIES
        report["comparison"] = execute(args.godot, ROOT / BENCHMARK, "STRATA_CHUNK_ASSEMBLY_COMPARISON ",
                                       output, "comparison", 120)
        comparison = report["comparison"]["result"]
        require(comparison["comparisons"] == 256 and [case["side"] for case in comparison["cases"]] == [128,256,384,512]
                and all(case["pairs"] == 32 for case in comparison["cases"]), "Incomplete matched byte comparison")
        require({path: sha((ROOT / path).read_bytes()) for path in tracked_inputs} == before,
                "Qualification source changed during execution")
        report["status"] = "passed"
    except Exception as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        for path in temporary:
            path.unlink()
        (output / "qualification.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
        print(json.dumps({"status": report["status"], "source": args.expected_source, "output": str(output)}))


if __name__ == "__main__":
    main()
