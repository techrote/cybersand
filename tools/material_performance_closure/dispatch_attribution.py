#!/usr/bin/env python3
"""Separately instrument frozen sources for deterministic sampled kernel costs.

Every sample and source delta is retained. Sampling changes execution cost and
code generation; these observations never replace uninstrumented performance.
"""
from __future__ import annotations
import argparse
import hashlib
import io
import json
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import tarfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/megaflora_performance"))
import compare
import timing


def replace_once(value: str, old: str, new: str) -> str:
    if value.count(old) != 1:
        raise ValueError("instrumentation anchor is absent or ambiguous: " + old[:60])
    return value.replace(old, new, 1)


def instrument(stage: Path) -> dict:
    header = stage / "native/include/cybersand/native_work_profile.hpp"
    text = header.read_text()
    text = replace_once(text, "    std::array<std::uint64_t, 4> phase_execute_ns{};",
        "    std::array<std::uint64_t, 4> phase_execute_ns{};\n"
        "    std::array<std::uint64_t, 34> dispatch_counts{}, dispatch_samples{}, dispatch_sample_ns{};")
    header.write_text(text)
    source = stage / "native/src/world.cpp"
    text = source.read_text()
    text = replace_once(text, "struct World::JobEffects {", "struct World::JobEffects {\n"
        "    NativeWorkProfile* dispatch_profile = nullptr;")
    text = replace_once(text, "            result.effects.reset();\n            result.effects.prepare_activity",
        "            result.effects.reset();\n"
        "            result.effects.dispatch_profile = &result.stats.native_work;\n"
        "            result.effects.prepare_activity")
    start = text.index("bool World::update_cell(")
    position = text.index("    const bool changed =", start)
    prefix = """    // Development-only sampling in this copied source. Random values are pure
    // coordinate/tick hashes; this new stream changes no simulation state.
    auto* dispatch_profile = effects != nullptr ? effects->dispatch_profile : nullptr;
    const auto dispatch_kind = static_cast<unsigned>(kernel);
    const bool dispatch_sampled = dispatch_profile != nullptr &&
        deterministic_random(x, y, 0x4d504630U) == 0U;
    if (dispatch_profile != nullptr) ++dispatch_profile->dispatch_counts[dispatch_kind];
    const auto dispatch_begin = dispatch_sampled ? NativeProfileClock::now() : NativeProfileClock::time_point{};
"""
    text = text[:position] + prefix + text[position:]
    anchor = "#if defined(CYBERSAND_BOTANICAL_NOOP_CACHE)\n    // The kernel has already classified"
    text = replace_once(text, anchor, """    if (dispatch_sampled) {
        ++dispatch_profile->dispatch_samples[dispatch_kind];
        dispatch_profile->dispatch_sample_ns[dispatch_kind] += native_profile_elapsed(dispatch_begin);
    }
""" + anchor)
    anchor = "            merge_job_effects(result.effects);"
    text = replace_once(text, anchor, """            for (std::size_t k = 0; k < 34; ++k) {
                stats.native_work.dispatch_counts[k] += result.stats.native_work.dispatch_counts[k];
                stats.native_work.dispatch_samples[k] += result.stats.native_work.dispatch_samples[k];
                stats.native_work.dispatch_sample_ns[k] += result.stats.native_work.dispatch_sample_ns[k];
            }
""" + anchor)
    source.write_text(text)
    apparatus = stage / "native/bench/material_dispatch_profile.cpp"
    text = (ROOT / "native/bench/material_dispatch_profile.cpp").read_text()
    anchor = '            std::cout << ",\\\"phase_execute_ns\\\":[";'
    addition = r'''            const auto emit_dispatch = [&](const char* name, const auto& array) {
                std::cout << ",\"" << name << "\":[";
                for (std::size_t k = 0; k < array.size(); ++k)
                    std::cout << (k ? "," : "") << array[k];
                std::cout << ']';
            };
            emit_dispatch("dispatch_counts", work.dispatch_counts);
            emit_dispatch("dispatch_samples", work.dispatch_samples);
            emit_dispatch("dispatch_sample_ns", work.dispatch_sample_ns);
'''
    text = replace_once(text, anchor, addition + anchor)
    apparatus.write_text(text)
    return {str(p.relative_to(stage)): compare.digest(p) for p in (header, source, apparatus)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", action="append", required=True, help="ROLE=COMMIT, exactly three roles")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++")
    args = parser.parse_args()
    output = args.output.resolve()
    if output.exists():
        parser.error("output must be new")
    refs = dict(pair.split("=", 1) for pair in args.source)
    if len(refs) != 3:
        parser.error("exactly three distinct roles are required")
    output.mkdir(parents=True)
    compiler = shutil.which(args.compiler)
    if compiler is None:
        parser.error("compiler unavailable")
    refs = {role: compare.git("rev-parse", ref + "^{commit}") for role, ref in refs.items()}
    report = {"schema": "cybersand.material-closure-004.dispatch-attribution.v1", "status": "registered",
              "source_refs": refs, "hardware": timing.cpu(), "builds": {}, "runs": [],
              "production_timing": False, "registration": {"repeats": 6, "workers": 4, "side": 512,
                  "warmup": 32, "measured_ticks": 128, "sample_predicate": "pure deterministic_random stream0x4d504630 equals0",
                  "sample_probability": "one of256 hash byte values; fixed deterministic sample, not iid random trials"},
              "limits": "Sample intervals include preemption. Their overlapping sum is not CPU utilization or native elapsed time. Added counters, sampling and timer code alter compilation and execution."}
    compare.write(output / "registration.json", report)
    try:
        binaries = {}
        for role, ref in refs.items():
            stage = output / "sources" / role
            stage.mkdir(parents=True)
            archive = subprocess.check_output(["git", "archive", ref, "native/src", "native/include", "native/bench/material_renaissance.cpp"], cwd=ROOT)
            with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
                bundle.extractall(stage, filter="data")
            before = compare.native_inputs(stage)
            deltas = instrument(stage)
            inputs = compare.native_inputs(stage)
            source = {"commit": ref, "tree": compare.git("rev-parse", ref + "^{tree}"),
                      "dirty": True, "scope": "copied source with separately identified diagnostic delta",
                      "original_inputs": before, "inputs": inputs, "instrumentation_outputs": deltas,
                      "native_inputs_sha256": hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()}
            binaries[role], receipt = compare.build(output, role, compiler, False, ["CYBERSAND_NATIVE_WORK_PROFILE"],
                source, apparatus=Path("native/bench/material_dispatch_profile.cpp"), binary_name="dispatch-profile")
            report["builds"][role] = receipt
            compare.write(output / "report.json", report)
        roles = tuple(refs)
        for repeat in range(6):
            shift = repeat % 3
            order = roles[shift:] + roles[:shift]
            if repeat >= 3:
                order = order[::-1]
            for position, role in enumerate(order):
                command = [str(binaries[role]), "--scene", "active_liquids", "--size", "512", "--workers", "4",
                           "--ticks", "128", "--warmup", "32", "--seed", "807"]
                path = output / f"r{repeat}-{position}-{role}.json"
                process = compare.execute(command, path, output, timeout=600)
                if process["returncode"]:
                    report["runs"].append({"role": role, "process": process})
                    raise ValueError("diagnostic process failed")
                row = json.loads(path.read_text())
                report["runs"].append({"role": role, "process": process, "row": row})
                compare.write(output / "report.json", report)
        report["same_state"] = len({(r["row"]["setup_tuple_digest"], r["row"]["final_tuple_digest"])
                                     for r in report["runs"]}) == 1
        work_keys = ("tick", "visited_cells", "moved_cells", "active_blocks", "scheduled_cores",
                     "scanned_cells", "botanical_visits", "epoch_clear_cells", "dispatch_counts", "dispatch_samples")
        report["same_per_tick_work_trace"] = len({tuple(json.dumps([t[key] for key in work_keys])
            for t in r["row"]["rows"]) for r in report["runs"]}) == 1
        report["summary"] = {}
        for role in roles:
            runs = [r["row"] for r in report["runs"] if r["role"] == role]
            kinds = []
            for k in range(34):
                count = sum(t["dispatch_counts"][k] for r in runs for t in r["rows"])
                if not count:
                    continue
                samples = sum(t["dispatch_samples"][k] for r in runs for t in r["rows"])
                elapsed = sum(t["dispatch_sample_ns"][k] for r in runs for t in r["rows"])
                kinds.append({"kernel": k, "dispatch_count": count, "samples": samples,
                              "sample_ns": elapsed, "sample_mean_ns": elapsed / samples if samples else None})
            ticks = [t for r in runs for t in r["rows"]]
            report["summary"][role] = {"kernels": kinds,
                "median_tick_sampled_mean_ns": {str(k["kernel"]): statistics.median(
                    t["dispatch_sample_ns"][k["kernel"]] / t["dispatch_samples"][k["kernel"]]
                    for t in ticks if t["dispatch_samples"][k["kernel"]]) for k in kinds},
                "phase_native_elapsed_share": {key: sum(t[key] for t in ticks) /
                    sum(t["elapsed_ns"] for t in ticks) for key in ("execute_ns", "merge_ns", "prepare_ns", "gather_ns")},
                "median_execute_ns": statistics.median(sum(t["execute_ns"] for t in r["rows"]) for r in runs),
                "median_total_ns": statistics.median(sum(t["elapsed_ns"] for t in r["rows"]) for r in runs)}
        report["same_dispatch_counts"] = len({tuple((x["kernel"], x["dispatch_count"], x["samples"])
            for x in row["kernels"]) for row in report["summary"].values()}) == 1
        report["status"] = "completed" if report["same_state"] and report["same_dispatch_counts"] and report["same_per_tick_work_trace"] else "failed"
        print(json.dumps({"status": report["status"], "summary": report["summary"]}), flush=True)
        return 0 if report["status"] == "completed" else 1
    except BaseException as error:
        report.update(status="failed", error=str(error))
        raise
    finally:
        compare.write(output / "report.json", report)


if __name__ == "__main__":
    raise SystemExit(main())
