#!/bin/bash
# Export HYDROMECHANICS-004 tables, manifest and tools into the lab audit folder.
cd /home/i/hydro-003/runs
T=/mnt/c/cs-hydro-003/tools
A=/mnt/c/cs-hydro-003/src/docs/audits/pixelboats-hydromechanics-004
mkdir -p $A/tools
python3 $T/manifest.py > $A/runs.tsv
python3 $T/cfagg.py > $A/closed-loop-medians.txt 2>&1
( python3 $T/forcedsum.py forced-all.jsonl forced-noise.jsonl; echo
  echo "# per run (seed x=168 unless -x suffix; -norel = resolve_overlaps false)"
  python3 $T/forcedtab.py forced-all.jsonl; echo
  echo "# lab native gauge offset 3 (diag3)"; python3 $T/forcedtab.py forced-gauge.jsonl ) > $A/forced-heave.txt
python3 $T/work.py C-m1/probe.json C-m2/probe.json C-p1/probe.json C-p2/probe.json C-mh/probe.json > $A/work-to-work.txt
( echo "# autocorrelation period (ticks) of free runs, last 600 ticks"
  python3 $T/period.py C-m1/probe.json C-m2/probe.json C-p1/probe.json C-p2/probe.json C-mh/probe.json
  echo "# gauge std per 300-tick window (columns 24,96,256,488); C-dry has no hull contact"
  python3 $T/gaugewin.py C-dry/probe.json C-m1/probe.json C-p1/probe.json ) > $A/periods.txt
for f in gd.sh sync.sh build.sh bt.sh probe.sh job.sh ledger.py table.py agg.py cfagg.py forced.py forcedsum.py forcedtab.py work.py period.py gaugewin.py manifest.py noise.sh batch4.sh batch5.sh batch6.sh batch7.sh export4.sh jobs_forced.txt jobs_cf.txt jobs_cancel.txt jobs_gauge.txt jobs_fseed.txt jobs.txt jobs_calm.txt mkjobs.py; do
  tr -d '\r' < $T/$f > $A/tools/$f; done
wc -l $A/runs.tsv; cut -f17 $A/runs.tsv | sort | uniq -c; cut -f15 $A/runs.tsv | sort | uniq -c
