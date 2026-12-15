#!/bin/bash
# gd.sh <tree> <label> <res script> [args...]
H=/home/i/hydro-003; T=$1; L=$2; S=$3; shift 3; O=$H/runs/$L; mkdir -p $O
s=$(date +%s)
( cd $H/$T && XDG_DATA_HOME=$O/x XDG_CONFIG_HOME=$O/c XDG_CACHE_HOME=$O/k taskset -c ${CPUS:-6-9} timeout ${TMO:-900} /home/i/hydro-002/godot-bin/Godot_v4.7-stable_linux.x86_64 --headless --path godot --script $S -- "$@" > $O/log.txt 2>&1 )
echo "$L rc=$? $(( $(date +%s)-s ))s"
