#!/bin/bash
for T in src fix; do
  cp /mnt/c/cs-hydro-003/air/test_aircraft_hydrostatic_witness.gd /home/i/air-001/$T/godot/tests/pixelflyers/
done
CPUS=2-5 bash /mnt/c/cs-hydro-003/tools/air.sh run src W-src res://tests/pixelflyers/test_aircraft_hydrostatic_witness.gd &
CPUS=6-9 bash /mnt/c/cs-hydro-003/tools/air.sh run fix W-fix res://tests/pixelflyers/test_aircraft_hydrostatic_witness.gd &
wait
for L in W-src W-fix; do echo $L; grep -a "PIXELFLYERS_HYDROSTATIC_WITNESS\|SCRIPT ERROR\|Parse Error" /home/i/air-001/runs/$L/log.txt | cut -c1-900; done
