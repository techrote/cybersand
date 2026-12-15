#!/bin/bash
# air_suite.sh <tree> <cpus>: focused suites on a tree
T=$1; C=$2; H=/home/i/air-001
cd $H/$T
for t in tests/pixelflyers/test_aircraft_hydromechanics test_pixelboat_flotation_damping test_pixelboats_hydromechanics test_pixelboats_maritime_hydrodynamics test_pixelboats_hydro_geometry test_pixelboats_hydro_cavities test_owner_playthrough_flotation_readback; do
  n=$(basename $t); [ -f godot/tests/$t.gd ] || { echo "$n missing"; continue; }
  r=$(CPUS=$C TMO=1500 bash /mnt/c/cs-hydro-003/tools/air.sh run $T S-$T-$n res://tests/$t.gd | head -1)
  echo "$n ${r##* rc=} $(grep -a -o '[0-9]* checks, [0-9]* failures\|"checks":[0-9]*' $H/runs/S-$T-$n/log.txt | tail -1) fails=$(grep -a -c 'ERROR: ' $H/runs/S-$T-$n/log.txt) $(grep -a 'ERROR: ' $H/runs/S-$T-$n/log.txt | head -3 | cut -c1-140 | tr '\n' '|')"
done
