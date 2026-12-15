import sys,json
sys.path.insert(0,'/mnt/c/cs-hydro-003/tools')
from ledger import summary
import json as _j
def drive_stats(l):
    d=_j.load(open('/home/i/hydro-003/runs/'+l+'/probe.json')); c={k:i for i,k in enumerate(d['columns'])}; rows=d['rows']
    if not d.get('drive'): return None
    a,b,_=d['drive'].split(':'); a=int(a); b=int(b)
    win=[r for r in rows if a<=r[c['tick']]<b]; after=[r for r in rows if b<=r[c['tick']]<b+240]
    vx=[r[c['vx']] for r in win]
    dist=win[-1][c['x']]-win[0][c['x']] if win else 0
    t90=next((i for i,v in enumerate(vx) if abs(v)>=0.9*max(abs(x) for x in vx)),-1)
    pitch=[r[c['rotation']] for r in win]
    coast=after[-1][c['x']]-after[0][c['x']] if after else 0
    return dist,max(abs(x) for x in vx),t90,max(pitch)-min(pitch),coast
print(f"{'run':16} {'heave':>6} {'pk_vy':>6} {'pitch':>6} {'drift':>7} {'Wbuoy/s':>8} {'PE/s':>7} {'us_med':>7} {'us_p99':>7} water hash  [drive: dist vmax t90 pitch coast]")
for l in sys.argv[1:]:
    try: s=summary(l)
    except Exception as e: print(l,'ERR',e); continue
    print(f"{l:16} {s['late_heave']:6.2f} {s['late_peak_vy']:6.2f} {s['late_pitch']:6.3f} {s['drift']:7.1f} {s['late_W_buoy_rate']:8.0f} {s['late_PE_rate']:7.0f} {s['us_total']:7.0f} {s['us_p99']:7.0f} {s['water_equal']} {s['hash']} {drive_stats(l) or ''}")
