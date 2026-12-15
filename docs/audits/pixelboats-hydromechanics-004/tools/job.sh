#!/bin/bash
# job.sh <index> <label> [KEY=VAL...] : one probe run on lane index%3
lanes=(2-5 6-9 10-11); i=$1; shift; L=$1; shift
[ -f /home/i/hydro-003/runs/$L/probe.json ] && exit 0
CPUS=${lanes[$((i%3))]} bash /mnt/c/cs-hydro-003/tools/probe.sh cand $L "$@" > /dev/null 2>&1
