#!/usr/bin/env python3
"""Separate active/rest costs in an already independently authenticated full predecessor artifact.

No native execution, window change, numeric admission gate or cross-lineage
semantic equality is introduced. The existing full/recovery reductions must
reproduce exactly before any additional activity-phase result is emitted.
"""
import argparse,csv,gzip,hashlib,io,json,math,pathlib,statistics,zipfile
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--archive',type=pathlib.Path,required=True)
p.add_argument('--archive-sha256',required=True)
p.add_argument('--full-review',type=pathlib.Path,required=True)
p.add_argument('--full-review-sha256',required=True)
p.add_argument('--source',required=True)
p.add_argument('--output',type=pathlib.Path,required=True)
a=p.parse_args()
sha=lambda raw:hashlib.sha256(raw).hexdigest()
def require(ok,why):
 if not ok:raise ValueError(why)
def window(rows):
 require(bool(rows),'empty registered phase')
 values=sorted(r['native_ns'] for r in rows)
 return {'ticks':len(rows),'native_seconds':sum(values)/1e9,'p99_ms':values[math.ceil(len(values)*.99)-1]/1e6,
         'visited_cells':sum(r['visited_cells'] for r in rows),'moved_cells':sum(r['moved_cells'] for r in rows)}
raw=a.archive.read_bytes();require(sha(raw)==a.archive_sha256,'archive identity differs')
prior_raw=a.full_review.read_bytes();require(sha(prior_raw)==a.full_review_sha256,'independent review identity differs')
prior=json.loads(prior_raw)
require(prior['candidate_source']==a.source and prior['required_worker_population_complete'] and
        prior['worker_semantics_exact_within_source'] and prior['timing_literal_witness_semantics_exact_within_source'],
        'complete prior independent source/worker/witness qualification required')
require(not a.output.exists(),'immutable output exists')
runs=[]
with zipfile.ZipFile(io.BytesIO(raw)) as z:
 names=z.namelist();require(len(names)==len(set(names)),'duplicate archive member')
 report_raw=z.read('report.json');require(sha(report_raw)==prior['report_sha256'],'reviewed report differs')
 report=json.loads(report_raw)
 require(report['source_inputs']['candidate']['commit']==a.source,'candidate identity differs')
 for run in report['runs']:
  if run['mode']!='timing':continue
  prefix=run['directory']+'/'
  inventory=json.loads(z.read(prefix+'raw-inventory.json'))
  entry=next(r for r in inventory if r['path']=='ticks.csv')
  packed=z.read(prefix+entry['retained_as']);require(sha(packed)==entry['retained_sha256'],'sealed ledger differs')
  raw_ticks=gzip.decompress(packed)
  require(sha(raw_ticks)==entry['sha256'] and len(raw_ticks)==entry['bytes'],'literal tick ledger differs')
  rows=[{k:int(v) for k,v in row.items()} for row in csv.DictReader(io.StringIO(raw_ticks.decode()))]
  require([r['tick'] for r in rows]==list(range(1,49153)),'complete original updates required')
  active=lambda r:r['visited_cells']!=0 or r['active_blocks_after']!=0
  selections={'full':rows,'active':[r for r in rows if active(r)],'rest':[r for r in rows if not active(r)],
              'pre_damage':[r for r in rows if r['tick']<32768],
              'pre_damage_active':[r for r in rows if r['tick']<32768 and active(r)],
              'matched_post_damage':[r for r in rows if 32768<=r['tick']<=40960],
              'matched_post_damage_active':[r for r in rows if 32768<=r['tick']<=40960 and active(r)],
              'full_post_damage':[r for r in rows if r['tick']>=32768],
              'full_post_damage_active':[r for r in rows if r['tick']>=32768 and active(r)],
              'verified_quiet_pre_cut':[r for r in rows if 32512<=r['tick']<=32767]}
  require(len(selections['verified_quiet_pre_cut'])==256 and all(not active(r) for r in selections['verified_quiet_pre_cut']),
          'original separately witnessed quiet interval differs')
  phases={name:window(values) for name,values in selections.items()}
  previous=next(r for r in prior['runs'] if r['mode']=='timing' and all(r[k]==run[k] for k in ('role','workers','sequence')))
  for name in ('full','matched_post_damage','full_post_damage'):
   require(phases[name]['native_seconds']==previous[name]['native_seconds'] and phases[name]['p99_ms']==previous[name]['p99_ms']
           and phases[name]['ticks']==previous[name]['ticks'],'independent existing phase did not reproduce')
  require(phases['active']['ticks']==previous['active_ticks'],'existing active population differs')
  runs.append({k:run[k] for k in ('role','workers','sequence')}|{'raw_tick_sha256':sha(raw_ticks),'phases':phases})
require(len(runs)==8,'complete pure-timing ABBA population required')
groups=[]
for worker in (1,4):
 group=[r for r in runs if r['workers']==worker]
 require([(r['sequence'],r['role']) for r in group]==[(0,'control'),(1,'candidate'),(2,'candidate'),(3,'control')],
         'same-host original ABBA order differs')
 phases={}
 for name in runs[0]['phases']:
  role_values={role:[r['phases'][name] for r in group if r['role']==role] for role in ('control','candidate')}
  phases[name]={'predecessor_ticks':[v['ticks'] for v in role_values['control']],
                'candidate_ticks':[v['ticks'] for v in role_values['candidate']],
                'predecessor_native_seconds':[v['native_seconds'] for v in role_values['control']],
                'candidate_native_seconds':[v['native_seconds'] for v in role_values['candidate']],
                'candidate_over_predecessor_elapsed':statistics.median(v['native_seconds'] for v in role_values['candidate'])/statistics.median(v['native_seconds'] for v in role_values['control']),
                'candidate_over_predecessor_p99':statistics.median(v['p99_ms'] for v in role_values['candidate'])/statistics.median(v['p99_ms'] for v in role_values['control'])}
 groups.append({'workers':worker,'phases':phases})
result={'schema':'cybersand.megaflora-008.independent-predecessor-activity-costs.v1','source_commit':a.source,
        'archive_sha256':a.archive_sha256,'prior_independent_review_sha256':a.full_review_sha256,
        'reader_sha256':sha(pathlib.Path(__file__).read_bytes()),'hardware':prior['hardware'],
        'status':'COMPLETE-DERIVED-COST-OBSERVATIONS','native_execution_repeated':False,'numeric_admission_claimed':False,
        'active_and_rest_partition':'Active iff visited_cells!=0 or active_blocks_after!=0; rest iff both are0, matching the original scale contract.',
        'different_biological_active_tick_counts_preserved':True,'fixed_delayed_cut_is_protocol_b':False,
        'existing_complete_and_recovery_reductions_reproduced':True,'runs':runs,'groups':groups}
a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print(json.dumps({'status':result['status'],'source':a.source,'pure_timing_processes':len(runs),
 'groups':[{'workers':g['workers'],'active_elapsed_ratio':g['phases']['active']['candidate_over_predecessor_elapsed'],
            'rest_elapsed_ratio':g['phases']['rest']['candidate_over_predecessor_elapsed']} for g in groups]}))
