#!/bin/bash
cd /home/i/hydro-003
cp /mnt/c/cs-hydro-003/src/godot/tests/probe_pixelboat_mask_transport.gd cand/godot/tests/
CPUS=2-4 bash /mnt/c/cs-hydro-003/tools/probe.sh cand F-t6 HYDRO3_TICKS=300 | cut -c1-200
CPUS=2-4 bash /mnt/c/cs-hydro-003/tools/probe.sh cand F-t7 HYDRO3_TICKS=300 HYDRO4_GAUGE=1 | cut -c1-200
tr -d '\r' < /mnt/c/cs-hydro-003/tools/jobs_gauge.txt | xargs -P 3 -L 1 bash /mnt/c/cs-hydro-003/tools/job.sh
for d in runs/F-*-g?; do python3 /mnt/c/cs-hydro-003/tools/forced.py $d/probe.json 1; done > runs/forced-gauge.jsonl 2>&1
ls runs | grep -c -- '-g[235]-s'; date -u +%H:%M
