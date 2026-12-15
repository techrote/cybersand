"""Closed-loop counterfactual aggregation: median [min,max] over 3 seeds of late
(last 240 ticks) heave p-p, peak |vy|, pitch p-p, drift, drive distance, step cost.
Arms: off (existing matrix), calm (0.4), c80, d1/d2/d4 (data-age delay), norel."""
import glob, json, os, statistics as st, sys
sys.path.insert(0, '/mnt/c/cs-hydro-003/tools')
from ledger import summary
from table import drive_stats
R = '/home/i/hydro-003/runs'
def fmt(v): return f"{st.median(v):7.2f} [{min(v):6.1f},{max(v):6.1f}]" if v else " "*24
for case in ['m1-neu', 'p1-neu', 'm2-neu', 'm1-drv', 'p1-drv', 'm1-kick']:
    print(f"== {case}\n   arm      heave                     peak_vy                   pitch                     drift                     dist      us_med  W_buoy/s(late) n")
    for arm in ['off', 'calm', 'c80', 'cx', 'd1', 'd2', 'd4', 'norel', 'g2', 'g3', 'g5']:
        labs = sorted(glob.glob(f"{R}/M-{case}-{arm}-s?/probe.json"))
        S = [summary(os.path.basename(os.path.dirname(p))) for p in labs]
        if not S: continue
        dist = [drive_stats(os.path.basename(os.path.dirname(p)))[0] for p in labs] if 'drv' in case else []
        print(f"   {arm:6} {fmt([s['late_heave'] for s in S])} {fmt([s['late_peak_vy'] for s in S])} {fmt([s['late_pitch'] for s in S])} {fmt([s['drift'] for s in S])} "
              f"{st.median(dist) if dist else 0:7.1f} {st.median([s['us_total'] for s in S]):7.0f} {st.median([s['late_W_buoy_rate'] for s in S]):8.0f} {len(S)} water={all(s['water_equal'] for s in S)}")
