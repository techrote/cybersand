#!/bin/bash
# HYDROMECHANICS-004 batch: forced sweep + closed-loop counterfactual matrix.
cd /home/i/hydro-003
for d in runs/F-m* runs/F-p* runs/M-*-d[124]-s? runs/M-*-norel-s?; do
  [ -d "$d" ] && [ ! -f "$d/probe.json" ] && rm -rf "$d"
done
( tr -d '\r' < /mnt/c/cs-hydro-003/tools/jobs_forced.txt
  tr -d '\r' < /mnt/c/cs-hydro-003/tools/jobs_cf.txt ) | xargs -P 3 -L 1 bash /mnt/c/cs-hydro-003/tools/job.sh
for d in runs/F-[mp]*; do [ -f $d/probe.json ] && python3 /mnt/c/cs-hydro-003/tools/forced.py $d/probe.json 1; done > runs/forced.jsonl 2>&1
ls runs | grep -c 'M-.*-\(d[124]\|norel\)-s'; date -u +%H:%M
