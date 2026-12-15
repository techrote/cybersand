#!/bin/bash
cd /home/i/hydro-003
bash /mnt/c/cs-hydro-003/tools/sync.sh cand >/dev/null
cp /mnt/c/cs-hydro-003/src/godot/tests/probe_pixelboat_mask_transport.gd cand/godot/tests/
CPUS=2-4 bash /mnt/c/cs-hydro-003/tools/probe.sh cand F-t5 HYDRO3_TICKS=300 | cut -c1-200
tr -d '\r' < /mnt/c/cs-hydro-003/tools/jobs_cancel.txt | xargs -P 3 -L 1 bash /mnt/c/cs-hydro-003/tools/job.sh
ls runs | grep -c -- '-cx-s'; date -u +%H:%M
