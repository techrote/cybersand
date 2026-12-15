#!/bin/bash
# build.sh <tree> <label>
set -uo pipefail
H=/home/i/hydro-003; SRC=$H/$1; L=$2
mkdir -p $H/builds/$L; start=$(date +%s)
taskset -c ${BCPUS:-8-11} env GODOT_CPP_ROOT=/home/i/tower-006/godot-cpp CYBERSAND_NATIVE_BUILD_JOBS=2 CYBERSAND_NATIVE_OUTPUT=$H/builds/$L/libcybersand_native.linux.x86_64.so \
  bash $SRC/tools/build_native_extension.sh > $H/builds/$L/build.log 2>&1
echo "rc=$? seconds=$(( $(date +%s)-start ))" >> $H/builds/$L/build.log
sha256sum $H/builds/$L/libcybersand_native.linux.x86_64.so 2>/dev/null | cut -c1-16
tail -1 $H/builds/$L/build.log; grep -n " error" $H/builds/$L/build.log | head -5
