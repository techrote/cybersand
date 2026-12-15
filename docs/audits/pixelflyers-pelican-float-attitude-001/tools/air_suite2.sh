#!/bin/bash
T=$1; C=$2; H=/home/i/air-001; cd $H/$T
for t in pixelflyers/test_aircraft_hydromechanics pixelflyers/test_catalogue_flight pixelflyers/test_sustained_expedition test_pixelboats_maritime_hydrodynamics; do
  n=$(basename $t)
  r=$(CPUS=$C TMO=1500 bash /mnt/c/cs-hydro-003/tools/air.sh run $T S2-$T-$n res://tests/$t.gd | head -1)
  echo "$n ${r##* rc=} $(grep -a -o '[0-9]* checks, [0-9]* failures\|"checks": *[0-9]*' $H/runs/S2-$T-$n/log.txt | tail -1) errors=$(grep -a -c 'ERROR: \|SCRIPT ERROR' $H/runs/S2-$T-$n/log.txt) $(grep -a 'ERROR: \|SCRIPT ERROR' $H/runs/S2-$T-$n/log.txt | head -3 | cut -c1-150 | tr '\n' '|')"
done
