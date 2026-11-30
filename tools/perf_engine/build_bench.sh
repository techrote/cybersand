#!/usr/bin/env bash
# PERF-ENGINE-001: build engine_bench from a source tarball (WSL Ubuntu 24.04).
# Usage: build_bench.sh <source.tar> <label> <out-dir>
#   <source.tar> contains native/ and tools/perf_engine/ (git archive or tar).
# Produces:
#   <out>/engine_bench_gxx      g++ -O3 -DNDEBUG, frame pointers + symbols (profiling, no PIE)
#   <out>/engine_bench_clang.exe llvm-mingw clang 23.1 -O3 -DNDEBUG static (the GDExtension compiler)
# BENCH_DEFS (env) adds -D flags, e.g. a verify build. Neither defines CYBERSAND_PHYSICAL_HASH_ORACLE.
set -euo pipefail
archive="$1"; label="$2"; out="$3"
T="${WB800_TOOLCHAIN:-$HOME/cs-consolidation-b/windows-toolchain}"
src=$HOME/perf-engine-src/$label
rm -rf "$src"; mkdir -p "$src" "$out"
tar -x -C "$src" -f "$archive"
cd "$src"
SRC="native/src/world.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp"
g++ --version | head -1 > "$out/build-$label.log"
g++ -std=c++20 -O3 -DNDEBUG ${BENCH_DEFS:-} -g -fno-omit-frame-pointer -no-pie -pthread -Inative/include $SRC tools/perf_engine/engine_bench.cpp \
  -o "$out/engine_bench_gxx" >> "$out/build-$label.log" 2>&1 &
"$T/llvm-mingw/bin/x86_64-w64-mingw32-g++" -std=c++20 -O3 -DNDEBUG ${BENCH_DEFS:-} -pthread -static -Wno-c++11-narrowing -Inative/include \
  $SRC tools/perf_engine/engine_bench.cpp -lpsapi -o "$out/engine_bench_clang.exe" >> "$out/build-$label.log" 2>&1 &
wait
ls -la "$out"/engine_bench_* | tee -a "$out/build-$label.log"
