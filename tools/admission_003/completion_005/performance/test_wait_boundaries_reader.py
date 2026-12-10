#!/usr/bin/env python3
"""Synthetic rejection controls; these are not runtime/performance observations."""
import ast,copy,hashlib,importlib.util,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('reader',ROOT/'run_mature_wait_boundaries.py')
reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
original=ast.parse((ROOT/'test_running_cadence_reader.py').read_text())
ns={'reader':reader}
exec(compile(ast.Module(body=[next(n for n in original.body if isinstance(n,ast.FunctionDef) and n.name=='good')],type_ignores=[]),'<synthetic-original-population>','exec'),ns)
def good():
 rows=ns['good']()
 for row in rows:
  previous=None
  for e in row['trace']['events']:
   t=e['start_usec'];e.update(worker_turn_started_usec=t-10,body_sample=-1,sample_wake=True,deadline_usec=t-10,scheduler_overruns=0)
   wait={}
   if previous is not None:
    start=previous['completed_usec']+100;end=t-40;delay=end-start-50
    wait=dict(started_usec=start,ended_usec=end,tick=previous['tick_index'],world_generation=3,trace_generation=row['trace']['generation'],deadline_before_usec=previous['deadline_usec'],deadline_after_usec=e['deadline_usec'],owner_probe_count=1,owner_probe_total_usec=10,owner_probe_max_usec=10,delay_count=1,delay_total_usec=delay,delay_max_usec=delay,delay_max_started_usec=start+20,delay_max_ended_usec=start+20+delay,os_delay_usec=0,overruns_before=0,overruns_after=0,route='timer')
   e['wait_boundaries']=dict(loop_entered_usec=t-20,entry_latch_completed_usec=t-10,prior_wait=wait,observation_only=True,production_acceptance=False)
   previous=e
 return rows
positive=good();assert reader.validate_observations(positive,'a'*64,'b'*64,True)['status']=='PASS'
assert reader.validate_wait_boundaries(positive)['status']=='PASS'
def event(rows):return rows[1]['trace']['events'][10]
def wait(rows):return event(rows)['wait_boundaries']['prior_wait']
mutations={
 'missing_boundaries':lambda r:event(r).pop('wait_boundaries'),
 'scope_relabel':lambda r:event(r)['wait_boundaries'].update(production_acceptance=True),
 'negative_loop_entry':lambda r:event(r)['wait_boundaries'].update(loop_entered_usec=-1),
 'loop_entry_after_latch':lambda r:event(r)['wait_boundaries'].update(loop_entered_usec=event(r)['start_usec']),
 'wrong_latch_join':lambda r:event(r)['wait_boundaries'].update(entry_latch_completed_usec=event(r)['worker_turn_started_usec']-1),
 'interior_missing_wait':lambda r:event(r)['wait_boundaries'].update(prior_wait={}),
 'stale_wait_tick':lambda r:wait(r).update(tick=wait(r)['tick']-1),
 'crossed_wait_world':lambda r:wait(r).update(world_generation=4),
 'crossed_wait_generation':lambda r:wait(r).update(trace_generation=1),
 'alternate_wait_route':lambda r:wait(r).update(route='completed_sample'),
 'body_fence_present':lambda r:event(r).update(body_sample=0),
 'sample_wake_disabled':lambda r:event(r).update(sample_wake=False),
 'wait_end_after_loop':lambda r:wait(r).update(ended_usec=event(r)['start_usec']+1),
 'negative_counter':lambda r:wait(r).update(delay_count=-1),
 'boolean_counter':lambda r:wait(r).update(delay_count=True),
 'owner_probe_accounting':lambda r:wait(r).update(owner_probe_total_usec=10**9),
 'delay_accounting':lambda r:wait(r).update(delay_total_usec=10**9),
 'missing_owner_check':lambda r:wait(r).update(owner_probe_count=0),
 'false_deadline_join':lambda r:wait(r).update(deadline_after_usec=wait(r)['deadline_after_usec']+1),
 'false_previous_deadline_join':lambda r:wait(r).update(deadline_before_usec=wait(r)['deadline_before_usec']+1),
 'false_overrun_join':lambda r:wait(r).update(overruns_after=1),
 'false_previous_overrun_join':lambda r:wait(r).update(overruns_before=1),
 'delay_max_mismatch':lambda r:wait(r).update(delay_max_usec=wait(r)['delay_max_usec']-1),
 'delay_outside_interval':lambda r:wait(r).update(delay_max_started_usec=wait(r)['started_usec']-1),
 'wait_before_native_end':lambda r:wait(r).update(started_usec=wait(r)['started_usec']-1000),
}
refusals=[]
for name,mutate in mutations.items():
 rows=copy.deepcopy(good());mutate(rows)
 try:reader.validate_wait_boundaries(rows)
 except (ValueError,KeyError,TypeError) as exc:refusals.append({'control':name,'reason':str(exc)})
 else:raise AssertionError('Incorrectly accepted '+name)
report={'status':'PASS','synthetic_positive':1,'adverse_controls':refusals,'actual_execution_credit':False,'reader_sha256':hashlib.sha256((ROOT/'run_mature_wait_boundaries.py').read_bytes()).hexdigest()}
(ROOT/'wait-reader-controls.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'status':'PASS','adverse_controls':len(refusals),'actual_execution_credit':False}))
