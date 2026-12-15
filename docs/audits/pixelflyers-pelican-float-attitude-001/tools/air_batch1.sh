#!/bin/bash
D=/mnt/c/cs-hydro-003/tools/air_diag.sh
bash $D D-base >/dev/null 2>&1; cat /home/i/air-001/runs/D-base/log.txt | grep -a "ERROR: PIX" | cut -c1-150
run(){ CPUS=$1 bash $D ${@:2} | head -1; }
run 2-4 D-ho-ids AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_HYDRO_ONLY=1 AIR_STEPS=900 &
run 5-7 D-900 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float,legacy_water AIR_STEPS=900 &
run 8-10 D-dym2 AIR_CASES=intact_float,damaged_float AIR_DY=-2 AIR_STEPS=900 &
wait
run 2-4 D-dym1 AIR_CASES=intact_float,damaged_float AIR_DY=-1 AIR_STEPS=900 &
run 5-7 D-dyp1 AIR_CASES=intact_float,damaged_float AIR_DY=1 AIR_STEPS=900 &
run 8-10 D-dyp2 AIR_CASES=intact_float,damaged_float AIR_DY=2 AIR_STEPS=900 &
wait
run 2-4 D-dyp4 AIR_CASES=intact_float,damaged_float AIR_DY=4 AIR_STEPS=900 &
run 5-7 D-dym4 AIR_CASES=intact_float,damaged_float AIR_DY=-4 AIR_STEPS=900 &
run 8-10 D-nht AIR_CASES=intact_float,damaged_float AIR_NO_HYDRO_TORQUE=1 AIR_STEPS=900 &
wait; date -u +%H:%M
