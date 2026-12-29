#!/usr/bin/env python3
"""Run original #405 and exact pre-Hybrid controls without production edits.

Linux + g++-13 required. Sources are git archives of three exact revisions;
only the identical benchmark and serial byte observer are overlaid in private
copies. Raw streams are compared before retiring each case's private files.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time

from bridge import (BASELINE, PRE_INTEGRATION, compare_stream, compare_work,
                    enable_native_fnv, instrument_world, require, verify_policy)
from literal_report import write_literal_report

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ("world", "material_rules", "scheduler_geometry", "settled_world_discovery")


def git(*args: str) -> str:
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True,
                                   timeout=120).strip()


def write_json(path: Path, value: dict) -> None:
    path.write_text(json.dumps(value, indent=2) + "\n", encoding="utf-8")


def prepare(source: str, destination: Path, harness: bytes, output: Path, label: str) -> Path:
    destination.mkdir()
    archive = destination / "source.tar"
    subprocess.run(["git", "-C", str(ROOT), "archive", "-o", str(archive), source,
                    "native/include", "native/src"], check=True, timeout=120)
    with tarfile.open(archive) as bundle:
        for member in bundle.getmembers():
            target = (destination / member.name).resolve()
            require(target.is_relative_to(destination.resolve()) and not member.issym() and
                    not member.islnk(), "archive path escapes private copy")
        bundle.extractall(destination, filter="data")
    archive.unlink()
    world = destination / "native/src/world.cpp"
    world.write_text(instrument_world(world.read_text()), encoding="utf-8")
    benchmark = destination / "probe.cpp"
    benchmark.write_bytes(harness)
    binary = destination / "probe"
    command = ["nice", "-n", "10", "g++-13", "-std=c++20", "-O3", "-DNDEBUG", "-flto",
               "-pthread", "-DCYBERSAND_PF_BRIDGE_CAPTURE", "-DCYBERSAND_PHYSICAL_HASH_ORACLE",
               "-I", "native/include", *[f"native/src/{name}.cpp" for name in SOURCES],
               "probe.cpp", "-o", str(binary)]
    with (output / f"{label}-build.log").open("w", encoding="utf-8") as log:
        log.write(json.dumps(command) + "\n"); log.flush()
        subprocess.run(command, cwd=destination, stdout=log, stderr=subprocess.STDOUT,
                       check=True, timeout=600)
    return binary


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--candidate-source", default="HEAD")
    args = parser.parse_args()
    require(sys.platform == "linux", "bridge requires Linux")
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    candidate = git("rev-parse", args.candidate_source)
    require(candidate == git("rev-parse", "HEAD"), "candidate must be actual checkout HEAD")
    require(git("merge-base", PRE_INTEGRATION, candidate) == PRE_INTEGRATION,
            "candidate does not retain exact pre-integration source")
    harness = (ROOT / "native/bench/pf_gas_exact_pairs.cpp").read_bytes()
    identity = {"baseline_source": BASELINE, "pre_integration_source": PRE_INTEGRATION,
                "candidate_source": candidate, "platform": platform.platform(),
                "compiler": subprocess.check_output(["g++-13", "--version"], text=True).splitlines()[0],
                "harness_sha256": hashlib.sha256(harness).hexdigest(),
                "tool_sha256": {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                                for p in sorted(Path(__file__).parent.iterdir()) if p.is_file()},
                "build_timeout_seconds": 600, "child_timeout_seconds": 180,
                "original_failure": "152150871282: PHYSICAL HASH MISMATCH gas=0 variant=0 workers=1 mask=0 repetition=0 tick=0",
                "timings": "diagnostic only: stream capture and serial oracle enabled"}
    (output / "harness.cpp").write_bytes(harness)
    tool_source = output / "tool-source"
    tool_source.mkdir()
    for name in identity["tool_sha256"]:
        shutil.copyfile(Path(__file__).with_name(name), tool_source / name)
    write_json(output / "identity.json", identity)
    rows = []
    start = time.monotonic()
    parity = {}
    status = {"status": "RUNNING", "completed_pairs": 0, "completed_samples": 0}
    write_json(output / "status.json", status)
    try:
        with tempfile.TemporaryDirectory(prefix="cybersand-pf-bridge-") as private:
            temp = Path(private)
            reducer = temp / "fnv.so"
            subprocess.run(["nice", "-n", "10", "g++-13", "-std=c++20", "-O3", "-shared", "-fPIC",
                            str(Path(__file__).with_name("fnv.cpp")), "-o", str(reducer)],
                           check=True, timeout=60)
            enable_native_fnv(str(reducer))
            binaries = {}
            for label, source in (("historical", BASELINE), ("pre", PRE_INTEGRATION), ("candidate", candidate)):
                print(f"BUILD {label} {source}", flush=True)
                binaries[label] = prepare(source, temp / label, harness, output, label)
                identity.setdefault("runtime_sha256", {})[label] = hashlib.sha256(binaries[label].read_bytes()).hexdigest()
                write_json(output / "identity.json", identity)
            records_log = (output / "records.jsonl").open("w", encoding="utf-8")
            samples_log = (output / "samples.jsonl").open("w", encoding="utf-8")
            try:
                for gas, variant, workers, mask in itertools.product((0, 1), (0, 1, 2), (1, 4), (0, 1)):
                    for repetition in range(3):
                        case = {"gas": gas, "variant": variant, "workers": workers,
                                "mask": mask, "repetition": repetition}
                        case_dir = temp / "case"
                        case_dir.mkdir()
                        pair = {}
                        order = ("historical", "pre", "candidate") if repetition % 2 == 0 else ("candidate", "pre", "historical")
                        for label in order:
                            directory = case_dir / label
                            directory.mkdir()
                            env = os.environ.copy()
                            env["CYBERSAND_PF_BRIDGE_OUTPUT"] = str(directory)
                            result = subprocess.run(["nice", "-n", "10", str(binaries[label]),
                                str(gas), str(variant), str(workers), str(mask), str(repetition)],
                                text=True, capture_output=True, check=True, timeout=180, env=env)
                            (directory / "record.json").write_text(result.stdout, encoding="utf-8")
                            pair[label] = json.loads(result.stdout)
                        records_log.write(json.dumps({"case": case, "records": pair}) + "\n"); records_log.flush()
                        digests = {label: verify_policy(record, role=label,
                                                       gas=gas, variant=variant) for label, record in pair.items()}
                        compare_work(pair["pre"], pair["candidate"])
                        for key in ("gas_seed_cells", "gas_bfs_cells", "gas_relabel_cells"):
                            require(pair["historical"][key] == pair["candidate"][key],
                                    f"historical work count differs: {key}, {case}")
                        for label, record in pair.items():
                            key = (label, gas, variant, mask, repetition)
                            hashes = [record["initial_hash"], *record["hashes"]]
                            if workers == 1:
                                parity[key] = hashes
                            else:
                                require(parity[key] == hashes, f"worker physical parity differs: {key}")
                            require(set(p.name for p in (case_dir / label).glob("*.bin")) ==
                                    {"initial.bin", *[f"tick{i}.bin" for i in range(40)]},
                                    "incomplete physical sample files")
                        for index, sample in enumerate(("initial", *[f"tick{i}" for i in range(40)])):
                            raw = {label: (case_dir / label / f"{sample}.bin").read_bytes() for label in pair}
                            hashes = {label: record["initial_hash"] if index == 0 else record["hashes"][index - 1]
                                      for label, record in pair.items()}
                            # The roster grew after the pre-integration source, so its literal bytes can
                            # differ in two places only: the 32-byte policy identity and the one
                            # appended ledger row, which must be zero.
                            earlier = compare_stream(raw["pre"], raw["candidate"],
                                digests["pre"], digests["candidate"], hashes["pre"], hashes["candidate"])
                            proof = compare_stream(raw["historical"], raw["candidate"],
                                digests["historical"], digests["candidate"], hashes["historical"], hashes["candidate"])
                            samples_log.write(json.dumps({"case": case, "sample": sample,
                                "pre_integration": earlier, **proof}) + "\n")
                            status["completed_samples"] += 1
                        samples_log.flush()
                        rows.append(case)
                        status["completed_pairs"] += 1
                        write_json(output / "status.json", status)
                        print(f"PASS pair {len(rows)}/72 {case}", flush=True)
                        if len(rows) == 1:
                            shutil.copytree(case_dir, output / "first-case")
                        shutil.rmtree(case_dir)
            except BaseException:
                if (temp / "case").exists():
                    shutil.copytree(temp / "case", output / "failed-case")
                raise
            finally:
                records_log.close(); samples_log.close()
        require(len(rows) == 72 and status["completed_samples"] == 2952, "incomplete matrix")
        write_literal_report(output)
        status.update(status="PASS", elapsed_seconds=round(time.monotonic() - start, 3),
                      historical_literal_hash_comparison="retained historical failure; not relabelled PASS",
                      pre_integration_policy_substitution_only_stream_equality="PASS",
                      original_405_policy_substitution_only_stream_equality="PASS",
                      worker_parity_and_gas_work_counts="PASS")
        write_json(output / "status.json", status)
        print(json.dumps(status), flush=True)
        return 0
    except BaseException as exc:
        status.update(status="FAIL", error=f"{type(exc).__name__}: {exc}",
                      elapsed_seconds=round(time.monotonic() - start, 3))
        write_json(output / "status.json", status)
        raise


if __name__ == "__main__":
    raise SystemExit(main())
