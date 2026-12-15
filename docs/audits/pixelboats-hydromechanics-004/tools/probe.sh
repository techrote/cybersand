#!/bin/bash
# probe.sh <tree> <label> [KEY=VAL ...]  (HYDRO3_* env)
H=/home/i/hydro-003; T=$1; L=$2; shift 2
for kv in "$@"; do export "$kv"; done
mkdir -p $H/runs/$L; export HYDRO3_OUTPUT=$H/runs/$L/probe.json
[ $T != cand ] || bash /mnt/c/cs-hydro-003/tools/sync.sh cand >/dev/null
cp /mnt/c/cs-hydro-003/src/godot/tests/probe_pixelboat_mask_transport.gd $H/$T/godot/tests/ 2>/dev/null
bash /mnt/c/cs-hydro-003/tools/gd.sh $T $L res://tests/probe_pixelboat_mask_transport.gd
grep -a "HYDRO3_PROBE\|SCRIPT ERROR\|HYDRO3_OPTION\|REFUSAL" $H/runs/$L/log.txt | cut -c1-300
