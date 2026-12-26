import json,sys,math
p=sys.argv[1]
try: j=json.load(open(p))
except Exception as e: print(p,'no data',e); sys.exit()
R=[dict(zip(j['keys'],l)) for l in j['samples']]; I=j['info']; ph={}
for (_,a),(_,b) in zip(j['events'],j['events'][1:]+[['',len(R)]]):
    if R[a:b] and R[a]['phase']!='paused': ph.setdefault(R[a]['phase'],[]).append(R[a:b])
print(p.split('/')[-1][:-5],'scope',I['scope'],'workers',I['workers'],'focus',all(r.get('focus') for v in ph.values() for b in v for r in b))
for k,v in ph.items():
    us=sum(b[-1]['us']-b[0]['us'] for b in v)/1e6
    if us<=0: continue
    n=sum(b[-1]['native']-b[0]['native'] for b in v); f=[(y['us']-x['us'])/1000 for b in v for c in [[r for r in b if r['callback']]] for x,y in zip(c,c[1:])]; f.sort()
    ms=[r['native_ms'] for b in v for x,r in zip(b,b[1:]) if r['snapshot_tick']>x['snapshot_tick'] and r.get('native_ms',-1)>=0]
    print(f"  {k:10} {us:5.1f} s  steps/s {n/us:5.1f}  frames/s {len(f)/us:5.1f}  p99 {f[math.ceil(len(f)*.99)-1]:5.1f}  worst {f[-1]:6.1f}  >33ms {sum(x>33 for x in f):3}  water+world {sum(ms)/max(1,len(ms)):5.1f} ms")
