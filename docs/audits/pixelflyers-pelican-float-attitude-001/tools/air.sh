#!/bin/bash
# air.sh build <label> | run <tree> <label> <res script> [env...]
H=/home/i/air-001
if [ "$1" = build ]; then
  L=$2; mkdir -p $H/builds/$L; s=$(date +%s)
  taskset -c ${BCPUS:-8-11} env GODOT_CPP_ROOT=/home/i/tower-006/godot-cpp CYBERSAND_NATIVE_BUILD_JOBS=2 CYBERSAND_NATIVE_OUTPUT=$H/builds/$L/libcybersand_native.linux.x86_64.so \
    bash ${SRC:-$H/src}/tools/build_native_extension.sh > $H/builds/$L/build.log 2>&1
  echo "rc=$? seconds=$(( $(date +%s)-s ))"; sha256sum $H/builds/$L/libcybersand_native.linux.x86_64.so
  exit
fi
T=$2; L=$3; S=$4; shift 4; O=$H/runs/$L; mkdir -p $O
for kv in "$@"; do export "$kv"; done
export PIXELFLYERS_FLIGHT_REPORT=$O/report.json
s=$(date +%s)
( cd $H/$T && XDG_DATA_HOME=$O/x XDG_CONFIG_HOME=$O/c XDG_CACHE_HOME=$O/k taskset -c ${CPUS:-2-5} timeout ${TMO:-1200} /home/i/hydro-002/godot-bin/Godot_v4.7-stable_linux.x86_64 --headless --path godot --script $S > $O/log.txt 2>&1 )
echo "$L rc=$? $(( $(date +%s)-s ))s"; grep -a "ERROR: PIXELFLYERS\|SCRIPT ERROR" $O/log.txt | head -8 | cut -c1-200
