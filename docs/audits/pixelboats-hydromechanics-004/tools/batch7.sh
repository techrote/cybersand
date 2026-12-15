#!/bin/bash
cd /home/i/hydro-003
tr -d '\r' < /mnt/c/cs-hydro-003/tools/jobs_fseed.txt | xargs -P 3 -L 1 bash /mnt/c/cs-hydro-003/tools/job.sh
for d in runs/F-[mp]*-A?-P*; do [ -f $d/probe.json ] && python3 /mnt/c/cs-hydro-003/tools/forced.py $d/probe.json 1; done > runs/forced-all.jsonl 2>&1
for v in m1 p1 m2; do for x in "" -x166 -x170; do for P in 60 90 110 150; do
  r=runs/F-$v-hold$x; [ -f $r/probe.json ] && python3 /mnt/c/cs-hydro-003/tools/forced.py $r/probe.json 0 $P 3; done; done; done > runs/forced-noise.jsonl 2>&1
wc -l runs/forced-all.jsonl runs/forced-noise.jsonl; date -u +%H:%M
