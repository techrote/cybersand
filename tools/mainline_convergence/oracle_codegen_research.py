#!/usr/bin/env python3
"""Isolated oracle-emission research; never an admission/production approval."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
BASE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
CANDIDATE = "c3dfaba15f6687e9f6ddab48124640cd8b7a54e4"
SOURCES = {
    "native_donor": "dcb3d450e14232cea143ff8b2227b9e9f2792c05",
    "cumulative": BASE,
    "guarded_oracle": CANDIDATE,
}
CORE = ["world", "material_rules", "scheduler_geometry", "settled_world_discovery", "render_snapshot", "c_api"]
NATIVE_DELTA = ["native/include/cybersand/world.hpp", "native/src/world_pressure.inc"]
DECLARATION = """    // Regression oracle only: the same stream evaluated by the original serial
    // per-byte FNV-1a. Never a production decision input.
    [[nodiscard]] std::uint64_t physical_state_hash_oracle(
        std::optional<LiquidStateProjection> projection) const;
"""
DEFINITION = """std::uint64_t World::physical_state_hash_oracle(std::optional<LiquidStateProjection> projection) const {
    return physical_state_hash_impl(kPhysicalStateHashInitial, projection);
}
"""
RECEIPT_MAIN = """#include <exception>
#include <iostream>
void test_liquid_run_receipt_native_identity();
int main() {
    std::cout << std::unitbuf;
    try { test_liquid_run_receipt_native_identity(); return 0; }
    catch (const std::exception& e) { std::cerr << e.what() << '\\n'; return 1; }
}
"""

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n", encoding="utf-8")

def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()

def execute(command, log, timeout=3600, env=None):
    log.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    record = {"command": [str(x) for x in command], "timeout_seconds": timeout}
    try:
        result = subprocess.run(record["command"], capture_output=True, text=True,
                                errors="replace", timeout=timeout, env=env)
        log.write_text(result.stdout + "\n--- stderr ---\n" + result.stderr, encoding="utf-8")
        record.update(exit=result.returncode, elapsed_seconds=time.monotonic()-started,
                      log_sha256=digest(log))
        write(log.with_suffix(log.suffix + ".json"), record)
        if result.returncode != 0:
            raise RuntimeError("process failed: " + json.dumps(record))
        return result.stdout, result.stderr
    except subprocess.TimeoutExpired as error:
        out = error.stdout or b""
        err = error.stderr or b""
        if isinstance(out, bytes): out = out.decode("utf-8", "replace")
        if isinstance(err, bytes): err = err.decode("utf-8", "replace")
        log.write_text(out + "\n--- timeout stderr ---\n" + err, encoding="utf-8")
        record.update(status="timeout", elapsed_seconds=time.monotonic()-started,
                      log_sha256=digest(log))
        write(log.with_suffix(log.suffix + ".json"), record)
        raise

def verify_source_change():
    changed = git("diff", "--name-only", BASE, CANDIDATE, "--", "native/include", "native/src").splitlines()
    if changed != NATIVE_DELTA:
        raise RuntimeError("unexpected native change inventory: " + repr(changed))
    for path, block in zip(NATIVE_DELTA, (DECLARATION, DEFINITION)):
        before = subprocess.check_output(["git", "-C", str(ROOT), "show", BASE + ":" + path], text=True)
        after = subprocess.check_output(["git", "-C", str(ROOT), "show", CANDIDATE + ":" + path], text=True)
        if before.count(block) != 1:
            raise RuntimeError("guard anchor is not unique: " + path)
        if after != before.replace(block, "#ifdef CYBERSAND_PHYSICAL_HASH_ORACLE\n" + block + "#endif\n"):
            raise RuntimeError("guard delta contains another change: " + path)
    callers = git("grep", "-n", "physical_state_hash_oracle", CANDIDATE, "--",
                  "native", "Makefile", "build_windows_msvc.bat", "tools/simulation_qualification/build.py")
    return {"native_changed_paths": changed, "exact_guard_transform": True, "caller_inventory": callers}

def build(args):
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    identity = {"status": "building", "scope": "isolated-research", "source_controls": SOURCES,
                "request_commit": git("rev-parse", "HEAD"), "platform": args.platform,
                "compiler": subprocess.check_output([args.cxx, "--version"], text=True),
                "source_review": verify_source_change(), "arms": {}, "extra_builds": {}}
    write(out / "research-build.json", identity)
    suffix = ".exe" if args.platform == "windows" else ""
    try:
        roots = {}
        for role, source in SOURCES.items():
            checkout = args.worktrees.resolve() / role
            checkout.parent.mkdir(parents=True, exist_ok=True)
            execute(["git", "-C", ROOT, "worktree", "add", "--detach", checkout, source],
                    out / "logs" / (role + "-checkout.log"), 600)
            roots[role] = checkout
            target = out / role
            execute([sys.executable, ROOT / "tools/simulation_qualification/build.py",
                     "--source-root", checkout, "--out", target, "--cxx", args.cxx,
                     "--target-platform", args.platform, "--mode", "release", "--targets", "engine_bench"],
                    out / "logs" / (role + "-release-build.log"))
            manifest = json.loads((target / "build.json").read_text())
            if manifest["status"] != "passed" or manifest["source_commit"] != source or manifest["physical_hash_oracle"]:
                raise RuntimeError("release source/build identity differs")
            if manifest["source_worktree_status"]:
                raise RuntimeError("native source worktree changed during release build")
            artifacts = {str((target / ("engine_bench" + suffix)).relative_to(out)):
                         digest(target / ("engine_bench" + suffix))}
            symbols, _ = execute([args.nm, "-S", "-n", "-C", "--defined-only", target / ("engine_bench" + suffix)],
                                 out / "codegen" / (role + "-symbols.txt"))
            assembly, _ = execute([args.objdump, "-d", "-C", target / "world.o"],
                                  out / "codegen" / (role + "-world-assembly.txt"))
            oracle_symbols = [line for line in symbols.splitlines() if "physical_state_hash_oracle(" in line]
            serial_symbols = [line for line in symbols.splitlines()
                              if "physical_state_hash_impl<" in line and "ZeroRunFnv1a" not in line]
            if role == "cumulative" and not oracle_symbols:
                raise RuntimeError("control lacks expected emitted serial oracle")
            if role == "guarded_oracle" and (oracle_symbols or serial_symbols):
                raise RuntimeError("guarded release still emits serial oracle")
            sizes = {}
            for line in symbols.splitlines():
                found = re.match(r"^[0-9a-fA-F]+\s+([0-9a-fA-F]+)\s+\S\s+(.+)$", line.strip())
                if found and "cybersand::World" in found.group(2):
                    sizes[found.group(2)] = int(found.group(1), 16)
            write(out / "codegen" / (role + "-sizes.json"), sizes)
            if role != "native_donor":
                flags = manifest["flags"]
                objects = [str(target / (name + ".o")) for name in CORE]
                link = ["-static"] if args.platform == "windows" else []
                source_define = '-DCYBERSAND_BENCH_SOURCE="' + source + '"'
                receipt_main = target / "receipt_main.cpp"
                receipt_main.write_text(RECEIPT_MAIN, encoding="utf-8")
                extras = {
                    "admission_benchmark": [str(ROOT / "tools/mainline_convergence/admission_benchmark.cpp")],
                    "receipt_witness": [str(receipt_main), str(ROOT / "native/tests/test_liquid_run_receipt.cpp")],
                }
                for name, harness in extras.items():
                    exe = target / (name + suffix)
                    command = [args.cxx, *flags, source_define, *objects, *harness, *link, "-o", str(exe)]
                    execute(command, out / "logs" / (role + "-" + name + "-build.log"))
                    artifacts[str(exe.relative_to(out))] = digest(exe)
                    identity["extra_builds"][role + ":" + name] = {
                        "command": command, "source_sha": source,
                        "harness_sha256": {str(Path(p).name): digest(Path(p)) for p in harness},
                        "core_objects_sha256": {name: digest(target / (name + ".o")) for name in CORE}}
            identity["arms"][role] = {
                "source_sha": source, "source_tree": subprocess.check_output(
                    ["git", "-C", str(checkout), "rev-parse", "HEAD^{tree}"], text=True).strip(),
                "build_manifest_sha256": digest(target / "build.json"),
                "binary_sha256": artifacts, "oracle_symbols": oracle_symbols,
                "serial_template_symbols": serial_symbols,
                "world_object_bytes": (target / "world.o").stat().st_size,
                "engine_binary_bytes": (target / ("engine_bench" + suffix)).stat().st_size,
                "world_function_count": len(sizes)}
            write(out / "research-build.json", identity)
        preprocessed = {}
        for role in ("cumulative", "guarded_oracle"):
            checkout = roots[role]
            command = [args.cxx, "-std=c++20", "-pthread", "-O2",
                       "-I" + str(checkout / "native/include"),
                       "-DCYBERSAND_PHYSICAL_HASH_ORACLE", "-E", "-P",
                       str(checkout / "native/src/world.cpp")]
            result, _ = execute(command, out / "codegen" / (role + "-oracle-preprocessed.cpp"))
            # __FILE__ expands source roots inside assertions. Normalize only this
            # explicitly recorded checkout-path substitution; keep all tokens.
            normalized = result.replace(str(checkout), "$SOURCE")
            preprocessed[role] = {"raw_sha256": hashlib.sha256(result.encode()).hexdigest(),
                                 "source_path_normalized_sha256": hashlib.sha256(normalized.encode()).hexdigest()}
        if len({v["source_path_normalized_sha256"] for v in preprocessed.values()}) != 1:
            raise RuntimeError("oracle-enabled preprocessed World tokens differ")
        identity["oracle_enabled_preprocessing"] = preprocessed
        oracle_out = out / "oracle_enabled"
        execute([sys.executable, ROOT / "tools/simulation_qualification/build.py",
                 "--source-root", roots["guarded_oracle"], "--out", oracle_out, "--cxx", args.cxx,
                 "--target-platform", args.platform, "--mode", "normal",
                 "--physical-hash-oracle", "--targets", "test_physical_hash_oracle"],
                out / "logs" / "oracle-enabled-build.log")
        oracle_manifest = json.loads((oracle_out / "build.json").read_text())
        if (oracle_manifest["status"] != "passed" or not oracle_manifest["physical_hash_oracle"]
                or oracle_manifest["source_commit"] != CANDIDATE or oracle_manifest["source_worktree_status"]):
            raise RuntimeError("oracle-enabled build identity differs")
        identity["oracle_binary_sha256"] = digest(oracle_out / ("test_physical_hash_oracle" + suffix))
        identity["oracle_manifest_sha256"] = digest(oracle_out / "build.json")
        identity["status"] = "passed"
    finally:
        if identity["status"] != "passed": identity["status"] = "failed"
        write(out / "research-build.json", identity)
    print(json.dumps({"build_status": identity["status"], "platform": args.platform,
                      "arms": identity["arms"], "oracle_binary_sha256": identity["oracle_binary_sha256"]}, sort_keys=True))

def clean_environment(overrides=None):
    result = {k: v for k, v in os.environ.items() if not k.startswith("ENGINE_BENCH_")}
    result.update({"ENGINE_BENCH_PJT": "2", **(overrides or {})})
    return result

def row(command, log, expected_ticks, overrides=None):
    stdout, _ = execute(command, log, env=clean_environment(overrides))
    rows = [json.loads(line) for line in stdout.splitlines() if line.startswith("{")]
    if len(rows) != 1 or rows[0].get("completed_ticks") != expected_ticks:
        raise RuntimeError("missing or incomplete semantic tick receipt")
    return rows[0]

def run(args):
    inputs = args.inputs.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    manifest_path = inputs / "research-build.json"
    manifest = json.loads(manifest_path.read_text())
    expected_platform = "windows" if sys.platform == "win32" else "linux"
    if args.platform != expected_platform or manifest["platform"] != args.platform:
        raise RuntimeError("actual target OS differs")
    if manifest["status"] != "passed" or manifest["source_controls"] != SOURCES:
        raise RuntimeError("build manifest is incomplete or binds different controls")
    suffix = ".exe" if args.platform == "windows" else ""
    files = {}
    for role, arm in manifest["arms"].items():
        if arm["source_sha"] != SOURCES[role]:
            raise RuntimeError("unexpected source arm")
        for relative, expected in arm["binary_sha256"].items():
            path = inputs / relative
            if digest(path) != expected: raise RuntimeError("downloaded binary identity differs: " + relative)
            files[path] = expected
        if digest(inputs / role / "build.json") != arm["build_manifest_sha256"]:
            raise RuntimeError("downloaded build manifest differs")
    oracle = inputs / "oracle_enabled" / ("test_physical_hash_oracle" + suffix)
    files[oracle] = manifest["oracle_binary_sha256"]
    if digest(oracle) != files[oracle]: raise RuntimeError("downloaded oracle identity differs")
    if digest(inputs / "oracle_enabled/build.json") != manifest["oracle_manifest_sha256"]:
        raise RuntimeError("downloaded oracle manifest differs")
    receipt = {"status": "running", "scope": "isolated-native-only-research", "physical_owner_acceptance": False,
               "request_commit": git("rev-parse", "HEAD"), "build_request_commit": manifest["request_commit"],
               "source_controls": SOURCES, "build_manifest_sha256": digest(manifest_path),
               "host": {"platform": platform.platform(), "machine": platform.machine(),
                        "processor": platform.processor(), "logical_cpus": os.cpu_count()},
               "exact_traces": [], "admission_witnesses": [], "performance": []}
    write(out / "research-result.json", receipt)
    try:
        if args.platform == "linux" and Path("/proc/cpuinfo").exists():
            (out / "host-cpuinfo.txt").write_text(Path("/proc/cpuinfo").read_text(), encoding="utf-8")
        text, errors = execute([oracle], out / "oracle-witness.log")
        combined = text + errors
        for marker in ("426 direct World comparisons", "3702 production hashes compared with the per-byte oracle in this run, 0 differences",
                       "[pass] exact fingerprint and cumulative capture witnesses"):
            if marker not in combined: raise RuntimeError("oracle witness missing " + marker)
        receipt["oracle"] = {"direct_world_comparisons": 426, "production_hashes": 3702,
                             "differences": 0, "log_sha256": digest(out / "oracle-witness.log")}
        exact_cases = [
            ("mixed-w1", "game_mixed", 512, 1, 0, 260, ["--bodies", "5", "--move-bodies", "--drip"], {}),
            ("mixed-w6", "game_mixed", 512, 6, 0, 260, ["--bodies", "5", "--move-bodies", "--drip"], {}),
            ("wave", "wave_dam", 512, 6, 0, 260, [], {}),
            ("combustion", "react_combustion", 512, 1, 0, 260, [], {}),
            ("blast", "react_blast", 512, 6, 0, 260, [], {}),
            ("island", "island", 2048, 6, 60, 120, [], {"ENGINE_BENCH_ISLANDS":"1","ENGINE_BENCH_CORES":"8192","ENGINE_BENCH_TEMP":"islands"}),
        ]
        for label, workload, side, workers, warmup, ticks, extra, env in exact_cases:
            traces = {}
            hashes = {}
            for role in SOURCES:
                trace = out / "traces" / (label + "-" + role + ".txt")
                trace.parent.mkdir(parents=True, exist_ok=True)
                command = [inputs / role / ("engine_bench" + suffix), workload, str(side), str(workers),
                           str(warmup), str(ticks), *extra, "--diag", "--hash", "--hash-trace", trace]
                result = row(command, out / "logs" / ("trace-" + label + "-" + role + ".log"), warmup+ticks, env)
                lines = trace.read_text().splitlines()
                if len(lines) != warmup+ticks or any(int(line.split()[0]) != i+1 for i, line in enumerate(lines)):
                    raise RuntimeError("trace inventory is incomplete")
                traces[role] = hashlib.sha256("\n".join(lines).encode()).hexdigest()
                hashes[role] = result["physical_hash"]
            if len(set(traces.values())) != 1 or len(set(hashes.values())) != 1:
                raise RuntimeError("exact state trace differs for " + label)
            receipt["exact_traces"].append({"case": label, "ticks": warmup+ticks,
                                            "eight_channel_sha256": traces, "physical_hash": hashes})
        for role in ("cumulative", "guarded_oracle"):
            text, errors = execute([inputs / role / ("receipt_witness" + suffix)], out / (role + "-receipt-witness.log"))
            if "91 receipt assertions passed; host fields remain explicitly qualified" not in text:
                raise RuntimeError("prepared capture/receipt witness incomplete")
        for workers in (1, 6):
            observations = {}
            for role in ("cumulative", "guarded_oracle"):
                stdout, _ = execute([inputs / role / ("admission_benchmark" + suffix), "2", str(workers)],
                                    out / (role + "-admission-w" + str(workers) + ".log"))
                rows = [json.loads(line) for line in stdout.splitlines() if line.startswith("{")]
                expected = {(name, sample) for name in ("mixed2048-current","mixed2048-wave","wave512","dense2048-wave") for sample in (0,1)}
                if len(rows) != 8 or {(r["fixture"],r["sample"]) for r in rows} != expected:
                    raise RuntimeError("admission fixture inventory incomplete")
                if any(r["source"] != SOURCES[role] or r["scope"] != "native-builder-only" or r["workers"] != workers for r in rows):
                    raise RuntimeError("admission source/scope mismatch")
                observations[role] = {(r["fixture"],r["sample"]): (r["cells"],r["physical_hash"],r["state_hash"]) for r in rows}
            if observations["cumulative"] != observations["guarded_oracle"]:
                raise RuntimeError("actual built state/capture identity differs")
            receipt["admission_witnesses"].append({"workers": workers, "observations_per_arm": 8, "exact": True})
        cases = []
        for side in (2048,4096):
            for islands in (1,4):
                cases.append(("island-"+str(side)+"-"+str(islands), "island", side, 6, 60,120,[],
                              {"ENGINE_BENCH_ISLANDS":str(islands),"ENGINE_BENCH_CORES":"8192","ENGINE_BENCH_TEMP":"islands"}))
        for name in ("react_acid","react_lava_water","react_combustion","react_layered","react_compound","react_blast"):
            cases.append((name+"-w6",name,1024,6,60,150,[],{}))
        for name in ("react_combustion","react_blast"):
            cases.append((name+"-w1",name,1024,1,60,150,[],{}))
        for warmup in (0,250):
            cases.append(("wave-"+str(warmup),"wave_dam",512,6,warmup,300,[],{}))
        orders = [("native_donor","cumulative","guarded_oracle"),
                  ("guarded_oracle","cumulative","native_donor"),
                  ("cumulative","guarded_oracle","native_donor"),
                  ("native_donor","guarded_oracle","cumulative"),
                  ("guarded_oracle","native_donor","cumulative"),
                  ("cumulative","native_donor","guarded_oracle")]
        with (out / "performance.jsonl").open("w",encoding="utf-8") as stream:
            for label, workload, side, workers, warmup, ticks, extra, env in cases:
                for repeat, order in enumerate(orders):
                    for position, role in enumerate(order):
                        binary = inputs / role / ("engine_bench" + suffix)
                        command = [binary, workload,str(side),str(workers),str(warmup),str(ticks),*extra,"--diag"]
                        data = row(command,out/"logs"/("perf-"+label+"-"+str(repeat)+"-"+role+".log"),warmup+ticks,env)
                        if data.get("physical_hash") != "0000000000000000":
                            raise RuntimeError("timing run unexpectedly included final fingerprint work")
                        data.update(case=label,role=role,repeat=repeat,position=position,source_sha=SOURCES[role],
                                    binary_sha256=files[binary],scope="native-ticks-only",environment={"ENGINE_BENCH_PJT":"2",**env})
                        stream.write(json.dumps(data,sort_keys=True)+"\n");stream.flush()
                        receipt["performance"].append(data)
        expected_count = len(cases)*len(orders)*len(SOURCES)
        if len(receipt["performance"]) != expected_count:
            raise RuntimeError("performance campaign incomplete")
        metrics = ("tick_p50_ms","tick_p95_ms","tick_p99_ms","tick_max_ms","process_cpu_seconds","measured_elapsed_seconds","rss_mb","peak_mb")
        summary = []
        for label, *_ in cases:
            values = {role:{metric:statistics.median([r[metric] for r in receipt["performance"] if r["case"]==label and r["role"]==role])
                            for metric in metrics} for role in SOURCES}
            ratios = {control:{metric:(values["guarded_oracle"][metric]/values[control][metric]-1)*100
                               if values[control][metric] else None for metric in metrics}
                      for control in ("native_donor","cumulative")}
            summary.append({"case":label,"processes_per_arm":6,"median_observed_metrics":values,"guarded_change_percent":ratios})
        receipt["summary"] = summary
        receipt["expected_performance_observations"] = expected_count
        receipt["completed_performance_observations"] = len(receipt["performance"])
        receipt["status"] = "passed"
    finally:
        for path, expected in files.items():
            if digest(path) != expected:
                receipt["status"] = "failed"
                receipt["binary_integrity_error"] = str(path)
        if receipt["status"] != "passed": receipt["status"] = "failed"
        write(out / "research-result.json", receipt)
    if receipt["status"] != "passed": raise RuntimeError("research incomplete")
    print(json.dumps({k:v for k,v in receipt.items() if k != "performance"},sort_keys=True))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command",required=True)
    p = sub.add_parser("build")
    p.add_argument("--platform",choices=("linux","windows"),required=True)
    p.add_argument("--cxx",required=True)
    p.add_argument("--nm",required=True)
    p.add_argument("--objdump",required=True)
    p.add_argument("--worktrees",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    p = sub.add_parser("run")
    p.add_argument("--platform",choices=("linux","windows"),required=True)
    p.add_argument("--inputs",type=Path,required=True)
    p.add_argument("--out",type=Path,required=True)
    args = parser.parse_args()
    (build if args.command=="build" else run)(args)

if __name__ == "__main__":
    main()
