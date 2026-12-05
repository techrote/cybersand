import json,sys,statistics as st,collections
f=sys.argv[1]; key=sys.argv[2] if len(sys.argv)>2 else 'tick_p50_ms'
rows=[json.loads(l) for l in open(f)]
g=collections.defaultdict(lambda: collections.defaultdict(list)); err=collections.Counter()
for r in rows:
    k=(r.get('cmd',''), json.dumps(r.get('env',{}),sort_keys=True))
    if r.get('exit')!=0 or key not in r: err[r['variant']]+=1; continue
    g[k][r['variant']].append(r[key])
vs=sorted({r['variant'] for r in rows}, key=lambda v:(v!='main',v))
print('errors',dict(err))
for k,d in g.items():
    m=st.mean(d['main']) if d.get('main') else None
    cells=[]
    for v in vs:
        if d.get(v): x=st.mean(d[v]); cells.append(f"{v} {x:8.2f}"+(f" ({100*(x/m-1):+.0f}%)" if m and v!='main' else ''))
    env=json.loads(k[1]); e=' '.join(f"{a.split('_')[-1]}={b}" for a,b in env.items())
    print(f"{k[0][:44]:44s} {e:38s} | "+' | '.join(cells))
