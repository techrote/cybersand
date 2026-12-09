#!/usr/bin/env python3
"""Build source-bound qualification executables, sharing only identical core objects."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
CORE = ["world", "material_rules", "scheduler_geometry", "settled_world_discovery", "render_snapshot", "c_api"]
VERIFY = ["CYBERSAND_WAVE_VERIFY_NOWET", "CYBERSAND_WAVE_VERIFY_EMPTY_DERIVED",
          "CYBERSAND_EPOCH_CLEAR_VERIFY", "CYBERSAND_VERIFY_ACTIVITY_SUMMARIES", "CYBERSAND_VERIFY_RESIDENT_ORDER"]
TARGETS = {"engine_bench": ["tools/simulation_qualification/engine_bench.cpp"]}
TARGETS["world_lifecycle"] = ["native/bench/world_lifecycle.cpp"]
for name in ("wave_flow", "wave_spill", "wave_empty_derived", "wave_column_invalidation", "wave_body_boundary", "epoch_wrap",
             "wave_mask_extremes", "persistent_area_continuation", "persistent_area_residency_lifetime",
             "stage3b_sparse_activity_deadline", "physical_hash_oracle"):
    TARGETS["test_" + name] = ["native/tests/test_" + name + ".cpp"]


def verification_defines(mode):
    """Keep sanitizers on production Wave paths, with derived-state checks."""
    if mode == "column-literal":
        return ["CYBERSAND_WAVE_VERIFY_NOWET"]
    if mode in ("release", "normal"):
        return []
    if mode not in ("verify", "fallback", "asan", "tsan", "tsan-verify"):
        raise ValueError("unknown build mode: " + mode)
    # NOWET deliberately executes the original Wave loops instead of the
    # skips and prefix trimming. Reserve it for independent control builds.
    return [define for define in VERIFY
            if mode in ("verify", "fallback", "tsan-verify") or
            define != "CYBERSAND_WAVE_VERIFY_NOWET"]

def sha(path):
    return hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, default=ROOT)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--cxx", default="g++")
    parser.add_argument("--target-platform", choices=("linux", "windows"),
                        default="windows" if sys.platform == "win32" else "linux")
    parser.add_argument("--mode", choices=("release", "normal", "verify", "asan", "tsan", "tsan-verify", "fallback", "column-literal"), default="release")
    parser.add_argument("--targets", nargs="+", choices=sorted(TARGETS), default=["engine_bench"])
    parser.add_argument("--physical-hash-oracle", action="store_true",
                        help="Compare every production fingerprint with the independent per-byte oracle; qualification only")
    args = parser.parse_args()
    if args.mode == "column-literal" and args.targets != ["test_wave_column_invalidation"]:
        parser.error("column-literal is restricted to test_wave_column_invalidation")
    if "test_physical_hash_oracle" in args.targets and not args.physical_hash_oracle:
        parser.error("test_physical_hash_oracle requires --physical-hash-oracle")
    source = args.source_root.resolve()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    flags = ["-std=c++20", "-pthread", "-Wall", "-Wextra", "-I" + str(source / "native/include")]
    suffix = ".exe" if args.target_platform == "windows" else ""
    link_flags = ["-static"] if args.target_platform == "windows" else []
    if args.mode in ("asan", "tsan", "tsan-verify"):
        flags += ["-O1", "-g1", "-fno-omit-frame-pointer",
                  "-fsanitize=" + ("address,undefined" if args.mode == "asan" else "thread")]
    elif args.mode == "release":
        flags += ["-O3", "-DNDEBUG"]
    else:
        flags += ["-O2", "-g1"]
    flags += ["-D" + define for define in verification_defines(args.mode)]
    if args.physical_hash_oracle:
        flags += ["-DCYBERSAND_PHYSICAL_HASH_ORACLE"]
    if args.mode == "fallback":
        flags += ["-DCYBERSAND_WAVE_FORCE_RECTANGULAR_MASK"]
    def input_hashes():
        result = {path.relative_to(source).as_posix(): sha(path)
                  for directory in ("native/include", "native/src")
                  for path in sorted((source / directory).rglob("*")) if path.is_file()}
        for target in args.targets:
            for relative in TARGETS[target]:
                result["harness:" + relative] = sha(ROOT / relative)
        return result
    inputs = input_hashes()
    identity = {"source_commit": subprocess.check_output(["git", "-C", str(source), "rev-parse", "HEAD"], text=True).strip(),
                "source_inputs": inputs, "flags": flags, "compiler": subprocess.check_output([args.cxx, "--version"], text=True),
                "targets": args.targets, "mode": args.mode, "target_platform": args.target_platform,
                "physical_hash_oracle": args.physical_hash_oracle,
                "harness_commit": subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "HEAD"], text=True).strip(),
                "source_worktree_status": subprocess.check_output(["git", "-C", str(source), "status", "--porcelain", "--", "native/include", "native/src"], text=True),
                "commands": [], "status": "building"}
    manifest = out / "build.json"
    def execute(command):
        identity["commands"].append(command)
        manifest.write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
        subprocess.run(command, check=True, timeout=3600)
    try:
        objects = []
        for name in CORE:
            obj = out / (name + ".o")
            execute([args.cxx, *flags, "-c", str(source / "native/src" / (name + ".cpp")), "-o", str(obj)])
            objects.append(str(obj))
        for target in args.targets:
            sources = [str(ROOT / path) for path in TARGETS[target]]
            libraries = ["-lpsapi"] if args.target_platform == "windows" and target in ("engine_bench", "world_lifecycle") else []
            source_define = ['-DCYBERSAND_BENCH_SOURCE="' + identity["source_commit"] + '"']
            if target == "test_physical_hash_oracle":
                source_define += ["-DCYBERSAND_PHYSICAL_HASH_ORACLE_STANDALONE"]
            execute([args.cxx, *flags, *source_define, *objects, *sources, *link_flags, *libraries, "-o", str(out / (target + suffix))])
        if inputs != input_hashes():
            raise RuntimeError("source or qualification inputs changed during compilation")
        if identity["source_commit"] != subprocess.check_output(["git", "-C", str(source), "rev-parse", "HEAD"], text=True).strip():
            raise RuntimeError("source commit changed during compilation")
        identity["status"] = "passed"
        identity["executables"] = {target: hashlib.sha256((out / (target + suffix)).read_bytes()).hexdigest() for target in args.targets}
    finally:
        if identity["status"] != "passed":
            identity["status"] = "failed"
        manifest.write_text(json.dumps(identity, indent=2) + "\n", encoding="utf-8")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
