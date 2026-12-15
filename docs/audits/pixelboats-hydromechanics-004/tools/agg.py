import json,glob,os,re,statistics as st,sys
sys.path.insert(0,'/mnt/c/cs-hydro-003/tools')
from ledger import summary
from table import drive_stats
R='/home/i/hydro-003/runs/'
groups={}
for path in sorted(glob.glob(R+'M-*/probe.json')):
    l=os.path.basename(os.path.dirname(path)); m=re.match(r'M-(\w+)-(\w+)-(\w+)-(s\d)',l)
    key=(m.group(1),m.group(2)); arm=m.group(3)
    s=summary(l); ds=drive_stats(l)
    s['dist']=ds[0] if ds else None; s['vmax']=ds[1] if ds else None; s['coast']=ds[4] if ds else None
    groups.setdefault(key,{}).setdefault(arm,[]).append(s)
TH={'late_heave':1.5,'late_peak_vy':4.0,'late_pitch':0.08}
def fmt(vals):
    vals=[v for v in vals if v is not None]
    if not vals: return '      -       '
    return f"{st.median(vals):6.2f} [{min(vals):5.1f},{max(vals):5.1f}]"
out=[]
for key in sorted(groups):
    out.append(f"== {key[0]} {key[1]}")
    out.append(f"   {'arm':5} {'heave med[min,max]':>20} {'peak_vy':>20} {'pitch':>20} {'drift':>20} {'dist':>20} {'us_med':>7} {'us_p99':>7} n")
    for arm in ['off','calm','c60','c80','x50','both']:
        rs=groups[key].get(arm,[])
        if not rs: continue
        out.append(f"   {arm:5} {fmt([r['late_heave'] for r in rs]):>20} {fmt([r['late_peak_vy'] for r in rs]):>20} {fmt([r['late_pitch'] for r in rs]):>20} {fmt([r['drift'] for r in rs]):>20} {fmt([r['dist'] for r in rs]):>20} {st.median([r['us_total'] for r in rs]):7.0f} {st.median([r['us_p99'] for r in rs]):7.0f} {len(rs)} water={all(r['water_equal'] for r in rs)}")
print('\n'.join(out))
json.dump({f"{k[0]}-{k[1]}":{a:v for a,v in g.items()} for k,g in groups.items()},open(R+'matrix_summary.json','w'))
