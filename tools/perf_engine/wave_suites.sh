#!/usr/bin/env bash
# PERF-ENGINE-001C: native Wave regression suites + sanitizers for a source tarball (WSL, g++ 13).
# Usage: wave_suites.sh <source.tar> <label> <out-dir> [extra -D flags]
# Builds and runs test_wave_flow, test_wave_spill, test_wave_empty_derived,
# test_wave_body_boundary (test_ballistic_water has no main; CI links it into an aggregate) and tools/perf_engine/wave_mask_extremes:
#   plain  : -O2 -DNDEBUG
#   asan   : -O1 -g -fsanitize=address,undefined -fno-sanitize-recover=undefined
#   tsan   : -O1 -g -fsanitize=thread (test_wave_flow, test_wave_spill, wave_mask_extremes)
# Logs and a summary land in <out-dir>; exit codes are recorded, never hidden.
set -u
archive="$1"; label="$2"; out="$3"; extra="${4:-}"
src=$HOME/perf-engine-src/suite-$label
rm -rf "$src"; mkdir -p "$src" "$out"
tar -x -C "$src" -f "$archive"
cd "$src"
LIB="native/src/world.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp native/src/render_snapshot.cpp native/src/c_api.cpp"
TESTS="test_wave_flow test_wave_spill test_wave_empty_derived test_wave_body_boundary"
build() {  # flavour flags name source
  g++ -std=c++20 $2 $extra -pthread -Inative/include $LIB $4 -o "$out/$3.$1" > "$out/build-$3.$1.log" 2>&1 \
    || echo "BUILD_FAILED $3.$1" >> "$out/summary.txt"
}
: > "$out/summary.txt"
PLAIN="-O2 -DNDEBUG"; ASAN="-O1 -g -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=undefined"
TSAN="-O1 -g -fsanitize=thread"
for t in $TESTS; do build plain "$PLAIN" $t native/tests/$t.cpp & build asan "$ASAN" $t native/tests/$t.cpp & done; wait
for t in test_wave_flow test_wave_spill; do build tsan "$TSAN" $t native/tests/$t.cpp & done
for f in plain asan tsan; do build $f "$( [ $f = plain ] && echo "$PLAIN" || ([ $f = asan ] && echo "$ASAN" || echo "$TSAN"))" wave_mask_extremes tools/perf_engine/wave_mask_extremes.cpp & done
wait
run() {  # binary args...
  local b=$1; shift
  [ -x "$out/$b" ] || return
  local s=$(date +%s)
  timeout 3600 "$out/$b" "$@" > "$out/run-$b.log" 2>&1
  echo "$b exit $? $(( $(date +%s) - s ))s" >> "$out/summary.txt"
}
# TSan on WSL2 needs ASLR disabled for the process (setarch -R; no privileges).
run_t() { local b=$1; shift; [ -x "$out/$b" ] || return; local s=$(date +%s)
  timeout 3600 setarch "$(uname -m)" -R "$out/$b" "$@" > "$out/run-$b.log" 2>&1
  echo "$b exit $? $(( $(date +%s) - s ))s" >> "$out/summary.txt"; }
for t in $TESTS; do run $t.plain; done
for t in $TESTS; do run $t.asan; done
for t in test_wave_flow test_wave_spill; do TSAN_OPTIONS="halt_on_error=1" run_t $t.tsan; done
run wave_mask_extremes.plain 150 4
run wave_mask_extremes.asan 150 4
TSAN_OPTIONS="halt_on_error=1" run_t wave_mask_extremes.tsan 60 4
cat "$out/summary.txt"
