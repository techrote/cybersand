import json,sys,collections
for f in sys.argv[1:]:
    rows=[json.loads(l) for l in open(f,encoding='utf-8') if l.strip()]
    d=[r for r in rows if r.get('role')=='diag']
    t0=min((r['wall'] for r in d), default=0)
    begins=collections.Counter(r['ctx'] for r in d if r.get('event')=='loadDylibs-begin')
    fails=[r for r in d if 'error' in r]
    print('##',f,'loadDylibs-begin',dict(begins),'failures',len(fails))
    for r in fails[:6]: print('   ',r['ctx'],'conv',r['conversions'],'table',r['table'],r['error'][:60],'t+%d'%(r['wall']-t0))
    tr=[r for r in rows if r.get('role') in ('contender','owner') or r.get('step')]
