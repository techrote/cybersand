#!/usr/bin/env python3
"""Reduce every retained callback interval, preserving the source/work scope."""
import argparse,collections,hashlib,json,math,statistics
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('input',type=Path);p.add_argument('--output',type=Path,required=True);a=p.parse_args();raw=a.input.read_bytes();d=json.loads(raw)
g=collections.defaultdict(list); pictures=collections.defaultdict(list)
for r in d['rows']:
 assert len(r['interval_usec'])==r['drawn_frames'] and r['png_error']==0
 g[r['kind'],r['arm']].extend(r['interval_usec']);pictures[r['kind'],r['arm']].append(r['png'])
def stats(values):
 s=sorted(v/1000 for v in values);q=lambda k:s[max(0,math.ceil(k*len(s))-1)]
 return dict(count=len(s),mean_ms=statistics.mean(s),mean_callback_fps=1000/statistics.mean(s),p50_ms=q(.5),p95_ms=q(.95),p99_ms=q(.99),worst_ms=max(s))
rows=[dict(kind=k[0],arm=k[1],**stats(v),images=pictures[k])for k,v in g.items()]
out=dict(schema='cybersand007-render-ablation-summary-v1',raw_path=str(a.input.resolve()),raw_sha256=hashlib.sha256(raw).hexdigest(),source=d['source'],renderer=d['renderer'],adapter=d['adapter'],scope=d['scope'],rows=rows,decision='Retain grid shading cache: strong fixed-input software rendering benefit; reject blanket base-finish degradation because it loses appearance and does not beat intact cache for Water or botanical inputs. Actual application and physical GPU qualification remain separate.')
a.output.parent.mkdir(parents=True,exist_ok=True);a.output.write_text(json.dumps(out,indent=2)+'\n')
print(json.dumps(out,indent=2))
