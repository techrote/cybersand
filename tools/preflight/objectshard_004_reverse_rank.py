#!/usr/bin/env python3
"""Independently rank the two unit targets in the versioned reverse-contact fixture.

Uses exact rational arithmetic over the observed binary64 pose and trigonometric
inputs. This fixture-specific oracle does not reuse production sweep advancement
or grant original405-case credit. Argument: directory containing actual-case.log.gz.
"""
from fractions import Fraction as F
from pathlib import Path
import gzip,json,math,sys
root=Path(sys.argv[1])
with gzip.open(root/'actual-case.log.gz','rt') as src:
 data=next(json.loads(line.split(' ',1)[1]) for line in src if line.startswith('M5_REVERSE_OWNER_SELECTION_RESULT '))
def exact_interval(pose,begin,end):
 x,y,angle=pose[:3];x,y=F(x),F(y);c,s=F(math.cos(angle)),F(math.sin(angle));half=F(1,2)
 vertices=[(x+c*lx-s*ly,y+s*lx+c*ly) for lx,ly in [(1,1),(2,1),(2,2),(1,2)]]
 start=[F(v,256) for v in begin];delta=[F(b-a,256) for a,b in zip(begin,end)]
 entry,leave=F(0),F(1)
 for nx,ny in [(F(1),F(0)),(F(0),F(1)),(c,s),(-s,c)]:
  projections=[px*nx+py*ny for px,py in vertices]
  radius=half*(abs(nx)+abs(ny));low=min(projections)-radius;high=max(projections)+radius
  at=start[0]*nx+start[1]*ny;speed=delta[0]*nx+delta[1]*ny
  if not speed:
   if not low<at<high:return None
   continue
  first,last=(low-at)/speed,(high-at)/speed
  if last<first:first,last=last,first
  entry,leave=max(entry,first),min(leave,last)
  if entry>=leave:return None
 return entry,leave
rows=[]
for r in data['records']:
 first=r['first_contact'];sample=next(s for s in r['samples'] if s['status'].get('native_contact',{}).get('receipts'))
 before=sample['native_boundary'];begin=first['sweep_from_q'];end=first['sweep_to_q']
 upper=exact_interval(before['upper_before']['pose'],begin,end);lower=exact_interval(before['lower_before']['pose'],begin,end)
 correct=lower is not None and (upper is None or lower[0]<upper[0])
 actual_correct=first['mask_id']==r['lower_mask'];velocity_only=all(before[o+'_before']['pose'][:3]==before[o+'_after']['pose'][:3] for o in ['upper','lower'])
 rows.append({'case_id':r['case_id'],'exact_binary64_input_rational_rank_correct':correct,'actual_recipient_correct':actual_correct,'upper_exact_entry':None if upper is None else float(upper[0]),'lower_exact_entry':None if lower is None else float(lower[0]),'reported_entry':first['fraction'],'coherent_transforms_unchanged':velocity_only})
result={'schema':'cybersand.objectshard.reverse-owner-selection.exact-rational-rank.v1','geometry':'exact rational expressions over authenticated binary64 pose/trigonometric input; unit-square SAT interval oracle independent of production conservative advancement','cases':len(rows),'rank_passes':sum(r['exact_binary64_input_rational_rank_correct'] and r['actual_recipient_correct'] and r['coherent_transforms_unchanged'] for r in rows),'records':rows,'original_405_credit':False}
(root/'independent-rational-rank.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({k:v for k,v in result.items() if k!='records'}))
for row in rows:
 if not row['exact_binary64_input_rational_rank_correct']:print(row)
