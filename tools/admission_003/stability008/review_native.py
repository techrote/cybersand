#!/usr/bin/env python3
"""Independently verify every mission008 core-native trace row.

Run against extracted native evidence without access to the producer's analysis.
Timing and task-claim counts are excluded from equality, physical projections
and every ledger/topology field are retained. C1024/C2048 projection hashes
remain distinct because capacity is part of the native contract.
"""
from pathlib import Path
import argparse, json, hashlib, datetime
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence-dir',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
parser.add_argument('--probe-source',required=True,help='Commit containing the exact executed probe source')
parser.add_argument('--native-binary',type=Path,help='Optional executed binary for independently computed SHA256')
args=parser.parse_args()
root=args.evidence_dir.resolve()

errors=[];checks=0

def require(ok,detail):
 global checks
 checks+=1
 if not ok:errors.append(detail)

campaign_path=root/'native-report.json'
campaign=json.loads(campaign_path.read_text()) if campaign_path.is_file() else None
bindings={};filenames={};reference_workers=6
if campaign is not None:
 require(campaign.get('schema')=='cybersand.stability008.native-campaign.v1','hosted campaign schema')
 require(campaign.get('source_commit')==args.probe_source,'hosted campaign source matches requested exact probe source')
 require(campaign.get('compile_exit_code')==0,'hosted native compile succeeded')
 require(len(campaign.get('cases',[]))==10,'hosted full native case population')
 for case in campaign.get('cases',[]):
  start=case['construction'];w=start['workers_requested'];capacity=start['capacity_requested'];variant=start['variant'];fixture=start['fixture']
  require(w in (1,4,6),'hosted supported requested worker count')
  require(case['name']==f'{fixture}-c{capacity}-w{w}-v{variant}-t{start["requested_ticks"]}','hosted exact actual case name')
  filename=case['stdout']
  require(filename==case['name']+'.jsonl' and Path(filename).name==filename and '\\' not in filename,'hosted trace filename is exact and local')
  if fixture=='owner-water' and capacity==1024 and variant==2:kind='control1024'
  elif fixture=='owner-water' and capacity==2048 and variant==2:kind='corrected2048'
  elif fixture=='ordinary-mixed' and capacity==1024 and variant==2:kind='ordinary1024'
  elif fixture=='owner-water' and capacity==2048 and variant==0:
   kind='reference2048';reference_workers=w
  else:
   require(False,'unexpected hosted native construction');continue
  name=f'{kind}-w{w}'
  require(name not in bindings,'hosted duplicate native construction '+name)
  bindings[name]=case;filenames[name]=filename
else:
 references=[w for w in (1,4,6) if (root/f'reference2048-w{w}.jsonl').is_file()]
 require(len(references)==1,'one explicit local literal-reference worker trace')
 if references:reference_workers=references[0]

def trace(name):
 path=root/filenames.get(name,name+'.jsonl');raw=path.read_bytes();data=[json.loads(line) for line in raw.decode().splitlines() if line]
 start=data[0];ticks=[x for x in data if x['event']=='tick'];end=data[-1]
 require(start['workers_requested']==start['workers_effective']==int(name.rsplit('-w',1)[1]),name+' requested/effective worker identity')
 if campaign is not None:
  bound=bindings[name]
  require(hashlib.sha256(raw).hexdigest()==bound['stdout_sha256'],name+' hosted raw trace hash')
  require(start==bound['construction'] and end==bound['final'],name+' hosted original construction/final binding')
  require(bound.get('timeout') is False and bound.get('process_exit_code')==(1 if end['event']=='failure' else 0),name+' hosted actual process outcome')
 require(start['event']=='construction',name+' construction')
 require([x['tick'] for x in ticks]==list(range(1,len(ticks)+1)),name+' contiguous completed ticks')
 require(start['capacity_requested']==start['capacity_applied'],name+' capacity actual')
 require(start['gas_enabled'] and start['gas_cadence']==1 and start['bulk'] and start['inertia'] and start['pour']==8 and start['ballistic_capacity']==32768,name+' exact construction')
 for x in ticks:
  require(x['water_total']==start['expected_water']==x['water_visible']+x['water_overfill']+x['water_ballistic'],name+' Water conservation '+str(x['tick']))
  require(x['gas_live_amount']+x['gas_vented']+x['gas_collapsed']==x['gas_created']+x['gas_absorbed'],name+' gas ledger '+str(x['tick']))
 require(sum(x['identities_created']-x['identities_retired'] for x in ticks)==ticks[-1]['live'],name+' identity creation/retirement balance')
 return {'start':start,'ticks':ticks,'end':end,'file':path.name,'sha256':hashlib.sha256(raw).hexdigest()}

reference_name=f'reference2048-w{reference_workers}'
names=[f'{kind}-w{w}' for kind in ['control1024','corrected2048','ordinary1024'] for w in [1,4,6]]+[reference_name]
if campaign is not None:require(set(bindings)==set(names),'hosted complete requested worker matrix and literal reference')
data={name:trace(name) for name in names}
for w in [1,4,6]:
 c=data[f'control1024-w{w}'];p=data[f'corrected2048-w{w}'];o=data[f'ordinary1024-w{w}']
 require(c['end']['event']=='failure' and c['end']['failed_tick_index']==92 and c['end']['last_completed_tick']==91 and c['end']['tick_failure_count']==1 and c['end']['quarantined'] and c['end']['last_tick_error']=='pressure gas compartment capacity exhausted',f'C1024w{w} exact historical failure')
 require(p['end']['event']=='complete' and p['end']['completed_ticks']==900 and p['end']['peak_live']==1082 and p['end']['live_final']==102,f'C2048w{w} complete900 peak')
 require(o['end']['event']=='complete' and o['end']['completed_ticks']==240,f'ordinary C1024w{w} completion')
 require((len(c['ticks']),len(p['ticks']),len(o['ticks']))==(91,900,240),f'w{w} complete raw tick populations')
 for a,b in zip(c['ticks'],p['ticks']):
  exclude={'native_usec','workers_observed','projection'}
  require({k:v for k,v in a.items() if k not in exclude}=={k:v for k,v in b.items() if k not in exclude},f'C1024/C2048w{w} exact ledger/topology prefix{a["tick"]}')
for kind in ['control1024','corrected2048','ordinary1024']:
 baseline=data[f'{kind}-w1']['ticks']
 for w in [4,6]:
  for a,b in zip(baseline,data[f'{kind}-w{w}']['ticks']):
   require({k:v for k,v in a.items() if k not in ['native_usec','workers_observed']}=={k:v for k,v in b.items() if k not in ['native_usec','workers_observed']},f'{kind} worker projection/topology/ledger equality w{w} tick{a["tick"]}')
ref=data[reference_name];require(ref['end']['event']=='complete' and ref['end']['completed_ticks']==180 and len(ref['ticks'])==180,'literal reference180 completes')
for a,b in zip(ref['ticks'],data[f'corrected2048-w{reference_workers}']['ticks']):
 require({k:v for k,v in a.items() if k not in ['native_usec','workers_observed']}=={k:v for k,v in b.items() if k not in ['native_usec','workers_observed']},'literal/cached equivalence projection and exact ledgers tick'+str(a['tick']))
p=data['corrected2048-w6'];peak=max(p['ticks'],key=lambda x:x['live']);first=next(x for x in p['ticks'] if x['live']>1024);owner91=p['ticks'][90]
require((owner91['water_visible'],owner91['water_overfill'],owner91['water_ballistic'])==(173148294,50738009,4030657),'physical owner completed tick91 quantities exactly matched')
if campaign is not None and args.native_binary:require(hashlib.sha256(args.native_binary.read_bytes()).hexdigest()==campaign['executable_sha256'],'hosted executable binary hash independently matched')
report={'schema':'cybersand008.independent-native-review.v1','reviewer':'specialist C','as_of_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'status':'PASS' if not errors else 'FAIL','checks':checks,'errors':errors,'source_probe_commit':args.probe_source,'runtime_binary_sha256':hashlib.sha256(args.native_binary.read_bytes()).hexdigest() if args.native_binary else None,'trace_files':[{k:v for k,v in d.items() if k in ['file','sha256','start','end']} for d in data.values()],
'evidence_layout':'hosted native-report.json' if campaign is not None else 'local named traces','literal_reference_workers':reference_workers,
'hosted_campaign':{'file':campaign_path.name,'sha256':hashlib.sha256(campaign_path.read_bytes()).hexdigest(),'source_commit':campaign['source_commit'],'source_tree':campaign['source_tree'],'reported_executable_sha256':campaign['executable_sha256'],'reported_probe_sha256':campaign['runtime_inputs']['tools/admission_003/stability008/native_probe.cpp']} if campaign is not None else None,
'first_exceeds_1024':first,'peak_row':peak,'physical_owner_tick91':owner91,'scope':'Independent raw JSONL re-read, recomputed conservation/accounting and full deterministic/cached-reference per-tick equality; core-native Linux evidence, not Godot UI or hardware-rendered performance. No new native physics implementation.',
'excluded_prior_controls':'Earlier owner1024/owner2048 generic probe lacked prepared-world thermal halo and configured Baseline table; excluded from claims.'}
args.output.parent.mkdir(parents=True,exist_ok=True)
args.output.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'status':report['status'],'checks':checks,'errors':errors[:8],'peak':{k:peak[k] for k in ['tick','live','one_cell','at_most_four_cells','gas_volume']},'first_above_1024':{k:first[k] for k in ['tick','live']},'path':str(args.output)}))

raise SystemExit(0 if not errors else 1)
