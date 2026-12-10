#!/usr/bin/env python3
"""Independently replay retained owned-PID CPU samples, without timing credit.

This reader does not trust the generated aggregate counters. It compares every
raw and symbolized sample's identity and addresses, rebuilds the counters, and
records the compiler call ancestry as unweighted sample populations. A matching
public symbol is evidence of the observed call path, not a proof of the closed
source compiler's internal algorithm or asymptotic complexity.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import hashlib
from itertools import zip_longest
import json
from pathlib import Path


INPUT_SHA = "8dfbd46051f6765c39faf2ed7966eefb2e077f4877fd45bfdbd8d25b04a3f342"
DXBC_SHA = "fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f"
COMPILER_SHA = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
COMPILER = "d3dcompiler_47"
PASS_NAMES = ("CProgram::Optimize", "CProgram::Vectorize")


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def strict_json(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "Duplicate JSON key: " + key)
            result[key] = value
        return result
    def bad(value):
        raise ValueError("Nonfinite JSON: " + value)
    return json.loads(raw, object_pairs_hook=pairs, parse_constant=bad)


def key(frame):
    return frame["Module"] + "!" + (frame["Symbol"] or "+" + (frame["Rva"] or "unknown"))


def ranked(counter):
    return [{"name": name, "samples": count} for name, count in sorted(counter.items(), key=lambda item: (-item[1], item[0]))]


def read_profile(directory):
    receipt = strict_json((directory / "compiler-profile.json").read_bytes())
    require(receipt["status"] == "OBSERVED sampled original compiler stacks; coverage and symbols require independent review"
            and not receipt["errors"], "Original profile did not complete its diagnostic observation")
    require(receipt["session_owned"] and receipt["session_closed"], "Owned WPR session was not closed")
    require(receipt["compiler"]["sha256"] == COMPILER_SHA and receipt["input"]["sha256"] == INPUT_SHA
            and receipt["profiled_dxbc"]["sha256"] == DXBC_SHA, "Profile changed the original compiler input/output")
    require(receipt["profiled_watchdog_seconds"] == 180 and receipt["profiled_child"]["returncode"] == 0
            and not receipt["profiled_child"]["timeout"], "Original profiled child failed")
    events = receipt["profiled_api_events"]
    config = [row for row in events if row.get("event") == "configuration"]
    require(len(config) == 1 and (config[0]["flags1"], config[0]["flags2"], config[0]["entry"], config[0]["target"])
            == (49152, 0, "main", "ps_5_0"), "Original compiler configuration changed")
    require(config[0]["loop_flatten_macro"] == "1" and config[0]["source_name"] == "fakepath", "Original macro/source name changed")
    hashes = {}
    pins = dict(receipt["retained_decoding"])
    pins.update({"compiler-cpu.etl": receipt["raw_trace"], "profiled.dxbc": receipt["profiled_dxbc"]})
    for relative, expected in pins.items():
        path = directory / relative
        if not path.exists():
            # Selective unpacking may omit symbol binaries. Their archive-level
            # pins remain recorded; do not label omitted bytes independently read.
            continue
        digest = sha(path)
        require(path.stat().st_size == expected["bytes"] and digest == expected["sha256"],
                "Retained profile file differs: " + relative)
        hashes[relative] = {"bytes": path.stat().st_size, "sha256": digest}
    summaries = {mode: strict_json((directory / "decoded" / (mode + "-summary.json")).read_bytes())
                 for mode in ("raw", "symbols")}
    raw_summary, symbolic = summaries["raw"], summaries["symbols"]
    require(raw_summary["process"] == symbolic["process"], "Raw/symbolized process identity differs")
    process = symbolic["process"]
    require(process["pid"] == receipt["owned_pid"] and process["ExitStatus"] == 0, "Owned process lifetime/exit differs")
    require(symbolic["compiler_sha256"] == COMPILER_SHA, "Symbol reader compiler identity differs")
    module = [row for row in symbolic["modules"] if row["Name"].lower() == COMPILER]
    require(len(module) == 1 and module[0]["pdb_guid"] != "00000000-0000-0000-0000-000000000000"
            and module[0]["pdb_age"] > 0, "No exact compiler symbol identity")
    compiler_base = int(module[0]["image_base"], 16)
    counters = {mode: {name: Counter() for name in ("exclusive", "inclusive", "threads", "sampled_seconds", "stacks")}
                for mode in ("raw", "symbols")}
    sample_count = with_stack = with_compiler = compiler_leaf = compiler_named = 0
    phase_counts, five_second_bins, caller_counts = Counter(), defaultdict(Counter), Counter()
    first, last = {}, {}
    paths = [directory / "decoded" / (mode + "-samples.jsonl") for mode in ("raw", "symbols")]
    with paths[0].open() as raw_stream, paths[1].open() as symbol_stream:
        for raw_line, symbol_line in zip_longest(raw_stream, symbol_stream):
            require(raw_line is not None and symbol_line is not None, "Sample populations differ")
            raw, symbols = strict_json(raw_line), strict_json(symbol_line)
            identity = lambda row: (row["timestamp_ms"], row["thread_id"], row["process_id"], row["compiler_in_stack"],
                                    [(f["Module"], f["Path"], f["Address"], f["Rva"]) for f in row["frames"]])
            require(identity(raw) == identity(symbols), "Symbol lookup altered a raw sample identity/address")
            require(symbols["process_id"] == receipt["owned_pid"]
                    and process["StartTimeRelativeMsec"] <= symbols["timestamp_ms"] <= process["EndTimeRelativeMsec"],
                    "Sample lies outside owned PID/lifetime")
            frames = symbols["frames"]
            names = [key(frame) for frame in frames]
            compiler_frames = [f for f in frames if f["Module"].lower() == COMPILER]
            require(bool(compiler_frames) == symbols["compiler_in_stack"], "Compiler ancestry flag differs")
            for frame in compiler_frames:
                require(int(frame["Address"], 16) - compiler_base == int(frame["Rva"], 16), "Compiler RVA differs from captured load base")
            sample_count += 1
            with_stack += bool(frames)
            with_compiler += bool(compiler_frames)
            compiler_leaf += bool(frames and frames[0]["Module"].lower() == COMPILER)
            compiler_named += bool(frames and frames[0]["Module"].lower() == COMPILER and frames[0]["Symbol"])
            for mode, row in (("raw", raw), ("symbols", symbols)):
                keys = [key(frame) for frame in row["frames"]]
                table = counters[mode]
                table["exclusive"][keys[0] if keys else "NO_STACK"] += 1
                table["inclusive"].update(set(keys))
                table["threads"][str(row["thread_id"])] += 1
                table["sampled_seconds"][str(int(row["timestamp_ms"] / 1000))] += 1
                table["stacks"][";".join(keys)] += 1
            phases = [name for name in PASS_NAMES if COMPILER + "!" + name in names]
            require(len(phases) <= 1, "Observed nested Optimize/Vectorize requires separate attribution")
            phase = phases[0] if phases else "other"
            phase_counts[phase] += 1
            five_second_bins[int(symbols["timestamp_ms"] // 5000)][phase] += 1
            first.setdefault(phase, symbols["timestamp_ms"])
            last[phase] = symbols["timestamp_ms"]
            if compiler_frames and compiler_frames[0]["Symbol"].startswith("CProgram::ReadWriteInfo"):
                caller_counts[";".join(f["Symbol"] for f in compiler_frames[:3])] += 1
    computed = {"samples": sample_count, "samples_with_stack": with_stack, "samples_with_compiler": with_compiler,
                "compiler_leaf_samples": compiler_leaf, "compiler_named_leaf_samples": compiler_named}
    for name, actual in computed.items():
        require(symbolic[name] == actual, "Symbolized counter differs: " + name)
    for mode, tables in counters.items():
        for name, table in tables.items():
            require(dict(table) == {r["name"]: r["samples"] for r in summaries[mode][name]}, "Aggregate differs: " + mode + "/" + name)
    return {"schema": "cybersand.006a.independent-profile-review.v1", "status": "passed",
            "application_admission": False, "performance_credit": False, "numerical_credit": False,
            "source": receipt["source"]["commit"], "host": receipt["host"], "compiler": receipt["compiler"],
            "input": {"sha256": INPUT_SHA, "bytes": receipt["input"]["bytes"]}, "dxbc_sha256": DXBC_SHA,
            "process": process, "compiler_symbol_identity": module[0], "raw_hash_checks": hashes,
            "replayed": computed, "events_lost": symbolic["events_lost"],
            "excluded_unattributed_samples": symbolic["excluded_unattributed_samples"],
            "symbol_failures": symbolic["symbol_failures"], "api_phases": [r for r in events if r.get("event") == "phase_end"],
            "exclusive_top": ranked(counters["symbols"]["exclusive"])[:40],
            "inclusive_top": ranked(counters["symbols"]["inclusive"])[:50],
            "disjoint_outer_pass_samples": ranked(phase_counts),
            "pass_first_last_sample_ms": {name: [first[name], last[name]] for name in first},
            "five_second_bins": [{"start_ms": index * 5000, "samples": dict(value)} for index, value in sorted(five_second_bins.items())],
            "read_write_top_ancestry": ranked(caller_counts)[:25],
            "interpretation_limits": ["Counts are unweighted samples, not measured optimizer-pass durations",
                "Inclusive function populations overlap and must not be added",
                "Public symbol names identify sampled routines; closed-source implementation details remain inferred",
                "One original-input profile does not prove why any candidate improves or regresses",
                "Profiled compiler wall time has uncalibrated recording overhead and no acceptance credit"]}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    require(not args.output.exists(), "Refusing to overwrite independent review")
    result = read_profile(args.profile.resolve())
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": result["status"], "replayed": result["replayed"],
                      "outer_pass_samples": result["disjoint_outer_pass_samples"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
