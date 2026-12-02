"""Read-only accounting diagnosis of the original failed source6 Windows run."""
from collections import Counter
import argparse,ast,hashlib,json,math,re,struct,zipfile
from pathlib import Path
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--archive', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args=parser.parse_args()
folder=args.evidence.resolve(); archive=args.archive.resolve(); audit=Path(__file__).resolve().parents[1]
assert hashlib.sha256(archive.read_bytes()).hexdigest()=='5cfb36d3c5eef75bc01da8436d5d3c79655585641752e3b76a5a99bd572bd041'
ns={'checks':0,'math':math,'hashlib':hashlib,'Counter':Counter,'struct':struct,'re':re,'FOLDER':folder,'file_map':{},'recounted_files':set()}
for path,functions in [(audit/'fixtures/replay_coupled_three_worlds.py',{'require','sha','group'}),(audit/'fixtures/replay_hosted4_windows_material.py',{'find_inventories','raw','inventory','clocks'})]:
 tree=ast.parse(path.read_text());exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in functions],type_ignores=[]),str(path),'exec'),ns)
require,sha,group,inventory,clocks=(ns[k] for k in ('require','sha','group','inventory','clocks'))
raw_manifest=(folder/'FOCUSED-QUALIFICATION.json').read_bytes(); manifest=json.loads(raw_manifest)
require(manifest['source']=={'source_commit':'fca186a5ebbaae34889a4cb17e9fc6671e50c33e','source_tree':'9373bf00f95d266bcfef26c29d1ca1ab19a60dc6'} and manifest['status']=='failed' and manifest['failures']==['Engine case failed: test_object_shard_m4_resilience'],'retain exact failed source6 disposition')
require(manifest['platform']=='windows' and manifest['rendered'] is True and manifest['physical_owner_accepted'] is False,'actual hosted Windows without owner acceptance')
require(manifest['runtime']['runtime_source_commit']==manifest['source']['source_commit'] and manifest['runtime']['runtime_build_commit']=='ecc9ed6f2aef8e171b1d36ddcad678080f9470db' and manifest['runtime']['cybersand_runtime']['sha256']=='b35a6104c413db8afea625600f93692c684cadca81fbec6e0157ff34282760d7','original ECC runtime identity preserved')
expected_failure='thermally released small fragments genuinely fall into Water after live support erosion'
case_map={}; inventories=[]; log_hashes={}
def descriptors(value):
 if isinstance(value,dict):
  if value.get('retained') is True and {'path','bytes','sha256'}<=value.keys():yield value
  else:
   for item in value.values():yield from descriptors(item)
 elif isinstance(value,list):
  for item in value:yield from descriptors(item)
with zipfile.ZipFile(archive) as z:
 require(z.testzip() is None and len(z.namelist())==len(set(z.namelist())),'original provider ZIP CRC and unique inventory')
 require(z.read('resilience-focused/FOCUSED-QUALIFICATION.json')==raw_manifest,'original focused record bytes')
 for case in manifest['cases']:
  if case['name']=='import':continue
  name=case['name'];raw=(folder/case['log']).read_bytes()
  require(sha(raw)==case['log_sha256'] and raw==z.read('resilience-focused/'+case['log']),'original source-bound physical log')
  records=[]
  for line in raw.decode().splitlines():
   if not line.startswith('{'):continue
   try:value=json.loads(line)
   except json.JSONDecodeError:continue
   if value.get('schema')==manifest['cases_selected'][name]:records.append(value)
  require(len(records)==1,'one complete semantic receipt even for explicit failed fixture')
  receipt=records[0];log_hashes[name]=sha(raw);case_map[name]=receipt
  if name=='test_object_shard_m4_resilience':
   require(receipt['checks']==4216 and receipt['failures']==[expected_failure] and case['returncode']==1 and case['error_or_skip'] is True and case['timed_out'] is False,'one actual failed observer assertion; not a passed case')
   require('receipt' not in case and 'inventory_files' not in case,'driver retained failed raw files but omitted validated per-case receipt/map')
  else:
   require(receipt==case['receipt'] and receipt['failures']==[] and case['returncode']==0 and case['natural_completion'] is True and case['error_or_skip'] is False,'other nine physical fixtures actually passed')
  expected={}
  for descriptor in descriptors(receipt):
   normal=descriptor['path'].replace('\\','/');match=re.search(r'(?:^|/)inventory/'+re.escape(name)+r'/([^/]+)$',normal)
   require(match is not None,'strict original raw namespace in failed or successful semantic log')
   key='inventory/'+name+'/'+match[1];value={'bytes':descriptor['bytes'],'sha256':descriptor['sha256']}
   require(key not in expected or expected[key]==value,'no conflicting raw identity')
   expected[key]=value
  require(name=='test_object_shard_m4_resilience' or expected==case['inventory_files'],'passed wrappers and complete raw descriptors agree')
  actual={p.relative_to(folder).as_posix() for p in (folder/'inventory'/name).glob('*') if p.is_file()}
  require(actual==set(expected),'all and only original case raw files retained')
  for key,identity in expected.items():
   raw=(folder/key).read_bytes();require(raw==z.read('resilience-focused/'+key) and len(raw)==identity['bytes'] and sha(raw)==identity['sha256'],'provider ZIP raw buffer equals semantic descriptor')
   ns['file_map'][key]=identity
  for record in ns['find_inventories'](receipt):inventories.append(inventory(name,record))
require(len(case_map)==10 and len(ns['recounted_files'])==len(ns['file_map'])==134 and len(inventories)==21,'all134 retained raw files and21 complete inventory reports independently recounted')
material=case_map['test_object_shard_m4_resilience']['evidence']
require(list(material)==['cases','display','owner_snapshot_exact_replay'] and len(material['cases'])==7,'failed run stopped before second combined repetition and editing; no missing case credit')
require([c['kind'] for c in material['cases']]==['water','mixed','exhausted','exhausted_multiple','water','lava','combined'],'exact seven observed cases')
material_results=[]
for row in material['cases']:
 first,last=row['before'],row['after'];kind=row['kind'];clocks(row)
 require(last['held_reason']=='' and first['native_instance_id']==last['native_instance_id'] and last['motion_recovery_failures']==first['motion_recovery_failures']==0,'same native authority and no terminal hold in actual retained interval')
 require(last['physical_steps']>first['physical_steps'] and last['native_pose_acknowledgements']>first['native_pose_acknowledgements'],'real physical/native receipts advanced')
 for a,b in zip(row['samples'],row['samples'][1:]):require(all(b[k]>=a[k] for k in ('native_tick','physical_steps','physical_intervals','actor_tick')),'no observed native or physical clock rewind')
 before,after=row['before_inventory'],row['after_inventory']
 if kind not in ('lava','combined'):
  require(all(before['total_material_counts'][m]==after['total_material_counts'][m] for m in (2,7)) and before['water']['independent_total_quantity']==after['water']['independent_total_quantity'],'nonchemical Wood/Sand carriers and full Water quanta conserved')
 else:
  require(before['total_material_counts'][7]==96 and after['total_material_counts'][7]==42 and row['thermal_fragments'],'native thermal material effect and small release actually occurred')
 material_results.append({'kind':kind,'native_ticks':row['after_tick']-row['before_tick'],'terminal_hold':'','recovery_failures':0,'wood_before':before['total_material_counts'][7],'wood_after':after['total_material_counts'][7],'water_quanta_before':before['water']['independent_total_quantity'],'water_quanta_after':after['water']['independent_total_quantity'],'acknowledged_recoveries':last['motion_recoveries']-first['motion_recoveries']})
failed=material['cases'][-1];final_bodies={str(b['id']):b for b in failed['after']['physics']['bodies']};travels=[]
for owner,initial in failed['thermal_fragments'].items():
 final=final_bodies.get(owner)
 if final and initial['geometry_revision']==final['geometry_revision'] and initial['mass']==final['mass']:
  distance=math.hypot(final['x']-initial['x'],final['y']-initial['y'])
  travels.append({'owner':int(owner),'mass':initial['mass'],'geometry_revision':initial['geometry_revision'],'first_observed_tick':initial['native_tick'],'first_observed_actual_pose':[initial['x'],initial['y']],'final_observed_actual_pose':[final['x'],final['y']],'euclidean_travel':distance})
require(failed['small_fragment_travel']==0 and failed['floor_open_tick']==154 and failed['before_tick']==23 and failed['after_tick']==646,'preserve exact erroneous observer scalar and interval')
require(any(t['owner']==7 and t['euclidean_travel']>75 for t in travels),'same mass1 geometry fragment actually moved over75 cells despite zero observer scalar')
coupled=case_map['test_object_shard_m4_coupled_recovery']['evidence']['fixed_pair_contacts'];coupled_results=[]
require(len(coupled)==3,'all three coupled Worlds executed')
for row in coupled:
 first,last=row['before'],row['after'];session=row['before_inventory']['source']['session'];generation=first['world_generation'];clocks(row)
 require(first['native_instance_id']==last['native_instance_id'] and last['held_reason']=='' and last['motion_recovery_failures']==first['motion_recovery_failures']==0 and last['native_tick']-first['native_tick']>=200,'actual coupled interval continued without unresolved ownership')
 require(row['before_inventory']['total_material_counts'][7]==row['after_inventory']['total_material_counts'][7]==1586 and row['before_inventory']['water']['independent_total_quantity']==row['after_inventory']['water']['independent_total_quantity']==10444800,'exact coupled Wood and complete Water quantum conservation')
 events=[group(e,row['unrelated_owner'],generation,session) for e in row['coupled_events']]
 require(events and sum(e['departure_pairs']>0 for e in events)==row['contact_departure_events']>0,'positive actual group and initial-contact departure witnesses')
 coupled_results.append({'ticks':last['native_tick']-first['native_tick'],'observed_ack_recoveries':row['unique_recoveries_observed'],'completed_ack_counter_delta':last['motion_recoveries']-first['motion_recoveries'],'groups':events})
report={'schema':'objectshard-source6-windows-failed-observer-independent-material-review-v1','qualification_status':'failed','accounting_review_status':'passed','source':manifest['source'],'runtime_build_source':'ecc9ed6f2aef8e171b1d36ddcad678080f9470db','provider_artifact_id':15365304673,'provider_archive_sha256':sha(archive.read_bytes()),'focused_record_sha256':sha(raw_manifest),'independent_checks':ns['checks'],'complete_inventory_reports_recounted':21,'raw_files_recounted':134,'failed_case':{'checks':4216,'failures':[expected_failure],'observer_small_fragment_travel':0,'native_ticks':[23,646],'floor_open_tick':154,'physical_observed_fragment_travel':travels,'later_second_combined_and_editing':'not executed'},'material_cases':material_results,'coupled_cases':coupled_results,'inventory_summaries':inventories,'log_sha256':log_hashes,'scope':'Original failed qualification remains failed. Raw material/parcel/presentation recount and recorded full Water quantity ledger joins reveal no material or ownership loss in the retained seven adverse intervals and three separate coupled Worlds. Observed actual fragment endpoints contradict the zero test observer scalar; captured starting-anchor map was not retained, so the diagnosed lagging-frame observer cause must be verified separately. No new engine run or acceptance claim.'}
p=args.output;p.write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({'status':report['qualification_status'],'accounting_review_status':'passed','checks':ns['checks'],'raw_files':134,'inventory_reports':21,'failed_actual_fragment7':next(t for t in travels if t['owner']==7),'coupled_ticks':[r['ticks'] for r in coupled_results],'coupled_groups':sum(len(r['groups']) for r in coupled_results),'report_sha256':sha(p.read_bytes())},indent=2))
