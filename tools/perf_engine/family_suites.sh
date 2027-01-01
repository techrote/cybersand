#!/usr/bin/env bash
# PERF-ENGINE-001E: run the CI native families (aggregate tests, ASan/UBSan, TSan,
# soliding contract suite plain + sanitized) for a source tarball, optionally with
# extra -D flags (e.g. candidate verify modes). WSL, g++ 13.
# Usage: family_suites.sh <source.tar> <label> <out-dir> [extra flags]
# Exit codes are recorded in <out-dir>/summary.txt, never hidden.
set -u
archive="$1"; label="$2"; out="$3"; extra="${4:-}"
src=$HOME/perf-engine-src/family-$label
rm -rf "$src"; mkdir -p "$src" "$out"
tar -x -C "$src" -f "$archive"
cd "$src"
CF="-std=c++20 -Wall -Wextra -Wpedantic -Wconversion -Wshadow -Inative/include $extra"
: > "$out/summary.txt"
step() {  # name command...
  local n=$1; shift; local s=$(date +%s)
  timeout 7200 "$@" > "$out/$n.log" 2>&1
  echo "$n exit $? $(( $(date +%s) - s ))s" >> "$out/summary.txt"
}
step build-tests make -j4 COMMON_FLAGS="$CF" build/tests build/tests_sanitized build/tests_tsan
step tests ./build/tests
step tests-sanitized env ASAN_OPTIONS=detect_leaks=0:strict_string_checks=1 UBSAN_OPTIONS=halt_on_error=1 ./build/tests_sanitized
step tests-tsan env TSAN_OPTIONS=halt_on_error=1 setarch "$(uname -m)" -R ./build/tests_tsan
step soliding-test make -j4 COMMON_FLAGS="$CF" soliding-test
step soliding-sanitize env ASAN_OPTIONS=detect_leaks=0:strict_string_checks=1 UBSAN_OPTIONS=halt_on_error=1 make -j4 COMMON_FLAGS="$CF" soliding-sanitize
cat "$out/summary.txt"
