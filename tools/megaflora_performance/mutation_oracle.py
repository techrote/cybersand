#!/usr/bin/env python3
"""Build and run the complete botanical mutation oracle from one exact commit.

This is semantic qualification, including Wave's owner-before-cellular boundary.
Its observer-bearing runtime is not performance evidence. The complete source,
compiler receipt, binary and execution log are retained even when checks fail.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

import compare
import timing

APPARATUS = Path("native/tests/test_botanical_cache_mutations.cpp")
TOOLS = tuple(Path("tools/megaflora_performance") / name for name in
              ("mutation_oracle.py", "compare.py", "timing.py"))
DEFINES = ("CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE", "CYBERSAND_BOTANICAL_NOOP_CENSUS",
           "CYBERSAND_BOTANICAL_WORK_CENSUS", "CYBERSAND_VERIFY_LOCAL_NEIGHBOUR")
EXPECTED_WORKERS = {("phased", chunk, workers) for chunk in (18, 32, 48, 128)
                    for workers in (1, 2, 4, 6)} | {("serial", 48, 1), ("wave", 128, 1), ("wave", 128, 4)}


def inspect_log(value: str) -> dict:
    summaries = re.findall(r"^BOTANICAL_MUTATION PASS checks=(\d+) cache_hits=(\d+) certificates=(\d+)$",
                           value, re.MULTILINE)
    if len(summaries) != 1 or "BOTANICAL_MUTATION FAIL" in value:
        raise ValueError("Missing unique successful complete mutation oracle receipt")
    checks, hits, certificates = map(int, summaries[0])
    if checks < 10000 or hits <= 100 or certificates <= 100:
        raise ValueError("Mutation oracle did not exercise substantial literal and cached work")
    veto = re.findall(r"^BOTANICAL_EPOCH_VETO overlaps=(\d+) scans=(\d+) releases=(\d+)$",
                      value, re.MULTILINE)
    if len(veto) != 1:
        raise ValueError("Missing unique epoch refinement coverage receipt")
    overlaps, scans, releases = map(int, veto[0])
    if not overlaps >= scans >= releases > 0:
        raise ValueError("Epoch refinement receipt has absent or inconsistent work")
    workers = [dict(family=family, chunk=int(chunk), configured=int(configured), observed=int(observed))
               for family, chunk, configured, observed in re.findall(
                   r"^BOTANICAL_MUTATION_WORKERS family=(\w+) chunk=(\d+) configured=(\d+) observed=(\d+)$",
                   value, re.MULTILINE)]
    observed_scope = {(row["family"], row["chunk"], row["configured"]) for row in workers}
    if observed_scope != EXPECTED_WORKERS or len(workers) != len(EXPECTED_WORKERS):
        raise ValueError("Missing or duplicate geometry/backend/worker coverage, including Wave")
    if any(not 0 <= row["observed"] <= row["configured"] or
           (row["family"] != "serial" and row["observed"] == 0) for row in workers):
        raise ValueError("Invalid actual worker participation receipt")
    return dict(checks=checks, cache_hits=hits, certificates=certificates,
                epoch_veto=dict(overlaps=overlaps, scans=scans, releases=releases),
                workers=workers, wave_restore_support_claimed=False,
                configured_workers_are_not_actual_participation=True)


def stage(output: Path, source_sha: str) -> dict:
    commit = compare.git("rev-parse", "--verify", source_sha + "^{commit}")
    if source_sha != commit:
        raise ValueError("--source-sha requires a complete exact commit identity")
    target = output / "sources/candidate"
    target.mkdir(parents=True)
    archive = subprocess.check_output(["git", "archive", commit, "native/include", "native/src",
                                       APPARATUS.as_posix()], cwd=compare.ROOT)
    with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
        bundle.extractall(target, filter="data")
    inputs = compare.native_inputs(target)
    if not inputs or not (target / APPARATUS).is_file():
        raise ValueError("Committed native inputs or mutation oracle are absent")
    tools = {}
    for relative in TOOLS:
        committed = subprocess.check_output(["git", "show", commit + ":" + relative.as_posix()], cwd=compare.ROOT)
        actual = (compare.ROOT / relative).read_bytes()
        if actual != committed:
            raise ValueError("Qualification tool differs from requested source: " + relative.as_posix())
        tools[relative.as_posix()] = hashlib.sha256(actual).hexdigest()
    result = dict(commit=commit, tree=compare.git("rev-parse", commit + "^{tree}"), dirty=False,
                  snapshot_path="sources/candidate", inputs=inputs,
                  native_inputs_sha256=hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest(),
                  apparatus=APPARATUS.as_posix(), apparatus_sha256=compare.digest(target / APPARATUS),
                  qualification_tools_sha256=tools)
    compare.write(output / "source-inputs.json", result)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-sha", required=True)
    parser.add_argument("--compiler", default="g++")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--timeout-seconds", type=int, default=1200)
    parser.add_argument("--sanitizers", action="store_true")
    parser.add_argument("--static-runtime", action="store_true")
    args = parser.parse_args()
    if not 1 <= args.timeout_seconds <= 1800:
        parser.error("--timeout-seconds must be in 1..1800; no unbounded native execution")
    output = args.output.resolve()
    if output.exists():
        parser.error("Choose a fresh output directory; previous adverse evidence is immutable")
    output.mkdir(parents=True)
    report = dict(schema="cybersand.botanical-mutation-oracle.v1", status="running",
                  requested_source=args.source_sha, hardware=timing.cpu(),
                  compiler_step_timeout_seconds=1800, native_timeout_seconds=args.timeout_seconds,
                  performance_acceptance_claimed=False, physical_owner_acceptance=False)
    compare.write(output / "report.json", report)
    try:
        source = report["source"] = stage(output, args.source_sha)
        compiler = shutil.which(args.compiler)
        if not compiler:
            raise ValueError("Compiler not available: " + args.compiler)
        binary, report["build"] = compare.build(output, "candidate", compiler, args.sanitizers,
            list(DEFINES), source, apparatus=APPARATUS, binary_name="botanical-mutation-oracle",
            static_runtime=args.static_runtime)
        compare.write(output / "report.json", report)
        if args.sanitizers:
            # Preserve explicit external instrumentation options in the receipt.
            os.environ.setdefault("ASAN_OPTIONS", "detect_leaks=1:halt_on_error=1")
            os.environ.setdefault("UBSAN_OPTIONS", "halt_on_error=1:print_stacktrace=1")
            report["sanitizer_environment"] = {key: os.environ[key] for key in ("ASAN_OPTIONS", "UBSAN_OPTIONS")}
        log = output / "execution.log"
        process = report["execution"] = compare.execute([str(binary)], log, output,
            timeout=args.timeout_seconds, measure_memory=True)
        if compare.digest(binary) != report["build"]["binary_sha256"]:
            raise ValueError("Native binary changed during execution")
        if process["returncode"] != 0:
            raise ValueError("Native mutation oracle failed or exceeded its fixed allowance")
        report["coverage"] = inspect_log(log.read_text())
        report["status"] = "passed"
        return 0
    except Exception as error:
        report.update(status="failed", error=str(error))
        return 1
    finally:
        compare.write(output / "report.json", report)
        print(json.dumps(dict(status=report["status"], source=args.source_sha,
                              report=str(output / "report.json"), error=report.get("error"))))


if __name__ == "__main__":
    raise SystemExit(main())
