import json,sys,collections
for f in sys.argv[1:]:
    rows=[json.loads(l) for l in open(f,encoding='utf-8') if l.strip()]
    d=[r for r in rows if r.get('role')=='diag']
    print('##',f,'diag rows',len(d),collections.Counter((r['ctx'],r.get('event','fail')) for r in d))
    for r in [r for r in d if 'error' in r][:5]: print('   ',r['ctx'],'conv',r['conversions'],'table',r['table'],r['error'][:70],'|',r.get('stage','')[:200])
    pe=[r for r in rows if r.get('role')=='lifecycle' or r.get('event')]
