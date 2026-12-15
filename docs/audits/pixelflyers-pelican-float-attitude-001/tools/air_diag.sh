#!/bin/bash
# air_diag.sh <tree> <label> [ENV=VAL...]: run the lab diagnostic copy in a tree
T=$1; L=$2; shift 2
cd /home/i/air-001/$T
python3 /mnt/c/cs-hydro-003/tools/air_mkdiag.py godot/tests/pixelflyers/test_aircraft_hydromechanics.gd godot/tests/pixelflyers/diag_aircraft_hydro_history.gd
bash /mnt/c/cs-hydro-003/tools/air.sh run $T $L res://tests/pixelflyers/diag_aircraft_hydro_history.gd "$@"
