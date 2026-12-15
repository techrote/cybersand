#!/bin/bash
D=/mnt/c/cs-hydro-003/tools/air_diag.sh
CPUS=2-4 bash $D lab L-off &
CPUS=5-7 bash $D lab L-excl AIR_V1_WATER_EXCLUSION=1 &
CPUS=8-10 bash $D src D-v2 AIR_MODEL_V2=1 &
wait
CPUS=2-4 bash $D lab L-excl-dym2 AIR_V1_WATER_EXCLUSION=1 AIR_DY=-2 AIR_CASES=intact_float,damaged_float AIR_STEPS=900 &
CPUS=5-7 bash $D lab L-excl-dyp2 AIR_V1_WATER_EXCLUSION=1 AIR_DY=2 AIR_CASES=intact_float,damaged_float AIR_STEPS=900 &
CPUS=8-10 bash $D lab L-excl-dyp4 AIR_V1_WATER_EXCLUSION=1 AIR_DY=4 AIR_CASES=intact_float,damaged_float AIR_STEPS=900 &
wait; date -u +%H:%M
