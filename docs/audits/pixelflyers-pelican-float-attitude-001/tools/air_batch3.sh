#!/bin/bash
D=/mnt/c/cs-hydro-003/tools/air_diag.sh
CPUS=2-4 bash $D fix F-base &
CPUS=5-7 bash $D fix F-dym4 AIR_DY=-4 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_STEPS=900 &
CPUS=8-10 bash $D fix F-dym2 AIR_DY=-2 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_STEPS=900 &
wait
CPUS=2-4 bash $D fix F-dyp2 AIR_DY=2 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_STEPS=900 &
CPUS=5-7 bash $D fix F-dyp4 AIR_DY=4 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_STEPS=900 &
CPUS=8-10 bash $D fix F-dym1 AIR_DY=-1 AIR_CASES=intact_float,damaged_float,heavy_ballast,unweight_float AIR_STEPS=900 &
wait
cd /home/i/air-001/runs
python3 /mnt/c/cs-hydro-003/tools/air_hist.py F-base/report.json F-dym4/report.json F-dym2/report.json F-dym1/report.json F-dyp2/report.json F-dyp4/report.json | grep -E '##|intact_float |damaged_float |heavy|unweight|d angle' | cut -c1-260
python3 /mnt/c/cs-hydro-003/tools/air_sum.py F-base/report.json | head -12
date -u +%H:%M
