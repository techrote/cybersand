#!/usr/bin/env python3
"""Independently reduce completed mixed-owner observations and exact worker parity.
Arguments: evidence directory; reverse, obstruction, or obstruction_long.
"""
from pathlib import Path
import json,gzip,hashlib,sys
root=Path(sys.argv[1]);kind=sys.argv[2]
raw=gzip.decompress((root/'actual-case.log.gz').read_bytes());provenance=json.loads((root/'process.json').read_text())
assert hashlib.sha256(raw).hexdigest()==provenance['log_sha256'] and provenance['returncode']==0
prefix={'reverse':'M5_REVERSE_OWNER_SELECTION_RESULT ','obstruction':'M5_OBSTRUCTED_DEPOSITION_V3 ','obstruction_long':'M5_OBSTRUCTED_DEPOSITION_V3_LONG '}[kind]
results=[json.loads(line[len(prefix):]) for line in raw.decode().splitlines() if line.startswith(prefix)]
assert len(results)==1;data=results[0];assert not data['failures'];rows=[];parity={}
if kind=='reverse':
 assert len(data['records'])==24
 keys=['mask_id','broad_phase_mask_id','source','destination','normal','fraction','fraction_lower','sweep_from_q','sweep_to_q','native_before','native_after','body_before','body_after','native_impulse','angular_impulse','energy_before','energy_after','unrounded_energy_after','lattice_projection_angular_change']
 for r in data['records']:
  first=r['first_contact'];assert first['mask_id']==r['lower_mask']
  assert first['destination']==([49.,40.] if r['mask_miss'] else [47.,40.])
  assert r['completed_intervals']==len(r['samples']) and all(s['accepted'] for s in r['samples'])
  normalized=[];contacts=0
  for s in r['samples']:
   status=s['status'];assert int(status['debris']['revoked'])==0 and len(status['motion'])==1
   b=s['native_boundary']
   assert all(b[x+'_before']['pose'][:3]==b[x+'_after']['pose'][:3] for x in ['upper','lower'])
   receipts=status['native_contact']['receipts'];contacts+=len(receipts)
   for c in receipts:
    assert c['unrounded_energy_after']<=c['energy_before']+c['energy_numerical_bound']
    assert c['energy_after']<=c['energy_before']+c['backend_rounding_bound']+c['energy_numerical_bound']
   normalized.append({'interval':s['interval'],'motion':status['motion'],'upper':s['upper']['pose'],'lower':s['lower']['pose'],'receipts':[{k:c[k] for k in keys} for c in receipts]})
  digest=hashlib.sha256(json.dumps(normalized,sort_keys=True,separators=(',',':')).encode()).hexdigest()
  group=(r['mask_miss'],r['earlier_id_first'],r['segments']);parity.setdefault(group,[]).append(digest)
  rows.append({'case_id':r['case_id'],'workers':r['workers'],'segments':r['segments'],'completed_intervals':len(r['samples']),'completed_segments':len(r['samples'])*r['segments'],'contacts':contacts,'normalized_physical_sha256':digest,'first_recipient_correct':True,'first_frontier_correct':True})
 assert len(parity)==12 and all(len(v)==2 and v[0]==v[1] for v in parity.values())
else:
 assert len(data['records'])==6
 intervals=120 if kind=='obstruction_long' else 4
 for r in data['records']:
  before,after=r['blocked_before'],r['blocked_after'];initial=r['initial'];completion=r['completion']
  assert r['same_transaction'] and not r['original_81_credit'] and r['diagnostic_injection']
  assert not r['blocked_receipt']['ok'] and r['blocked_receipt']['reason']=='DestinationUnavailable'
  for key in ['world_hash','tick','physics_step','inventory','source_resource','targets','terrain_resources']:assert before[key]==after[key],key
  assert before['status']['held_inventory']==after['status']['held_inventory']==initial['status']['held_inventory']
  assert len(initial['status']['held_inventory'])==9 and completion['accepted'] and completion['phase']=='Complete'
  assert completion['transaction']==initial['status']['transaction'] and not completion['held_inventory'] and len(completion['native_credit'])==9
  assert r['final_inventory']['complete_material_counts']==initial['inventory']['complete_material_counts']
  assert len(r['progression'])==intervals and all(s['accepted'] for s in r['progression'])
  normalized=[]
  for i,s in enumerate(r['progression'],1):
   state=s['status'];stats=state['debris']
   assert s['tick']==initial['tick']+i and s['physics_step']==initial['physics_step']+i*r['segments']
   assert int(stats['revoked'])==0 and int(stats['active'])+int(stats['deposited'])==9
   normalized.append({'interval':i,'motion':state.get('motion'),'active':stats['active'],'deposited':stats['deposited']})
  digest=hashlib.sha256(json.dumps(normalized,sort_keys=True,separators=(',',':')).encode()).hexdigest();parity.setdefault(r['segments'],[]).append(digest)
  rows.append({'case_id':r['case_id'],'workers':r['workers'],'segments':r['segments'],'same_transaction':True,'retained_held_atoms':9,'completed_intervals':intervals,'completed_segments':intervals*r['segments'],'revocations':0,'final_census_equal':True,'normalized_native_sha256':digest})
 assert len(parity)==3 and all(len(v)==2 and v[0]==v[1] for v in parity.values())
result={'schema':'cybersand.objectshard.mixed-completion.independent-reduction.v1','kind':kind,'runtime':provenance,'checks':data['checks'],'failures':[],'original_population_credit':False,'cases':len(rows),'completed_intervals':sum(r['completed_intervals'] for r in rows),'completed_segments':sum(r['completed_segments'] for r in rows),'exact_worker_pairs':len(parity),'records':rows}
(root/'reduction.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps({k:v for k,v in result.items() if k not in ['records','runtime']}))
