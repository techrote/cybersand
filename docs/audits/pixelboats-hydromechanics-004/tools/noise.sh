cd /home/i/hydro-003/runs
for r in F-m1-hold F-m1-hold-norel F-p1-hold F-m2-hold; do for P in 30 60 90 110 150; do
python3 /mnt/c/cs-hydro-003/tools/forced.py $r/probe.json 0 $P 3 | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['label'], d['P'], 'buoyW', d['buoy']['work_per_cycle'], 'totalW', d['total']['work_per_cycle'])"
done; done
