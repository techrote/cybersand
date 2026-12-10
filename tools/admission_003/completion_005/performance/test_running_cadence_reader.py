#!/usr/bin/env python3
"""Adverse provenance, ordering and timing tests for the additive observer."""
import copy, importlib.util, json
from pathlib import Path

root = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('cadence_reader',root/'run_mature_wait_boundaries.py')
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)

def good():
    rows = []
    for w, first in enumerate((256,12288,24576)):
        frame = {'generation':3,'published_generation':3,'native_generation':3,'render_generation':3,'read_started_usec':w*100000000+9000000,'paused':False,'step_pending':False,'worker_failed':False,
                 'domain_active':True,'domain_mask':7,'domain_owner_supported':True,
                 'pacing':{'target_hz':60,'interval_usec':16667}}
        frame.update({k:0.1 for k in ('native_ms','worker_step_ms','snapshot_copy_ms','snapshot_publication_ms',
                                     'render_exchange_ms','hard_surface_packet_ms','observer_read_usec')})
        rows.append({'schema':'cybersand.completion005.running-cadence.v1','source':reader.SOURCE,
                     'observer_sha256':'a'*64,'original_fixture_sha256':'b'*64,
                     'original_acceptance':False,'physical_acceptance':False,'index':w,
                     'window':w,'requested_first_tick':first,'actual_first_tick':first,'window_ticks':512,
                     'finished':True,'trace':{'dropped':0,'capacity':16384,'generation':w+1,'started_usec':w*100000000+1,'ended_usec':w*100000000+9100000,
                       'events':[{'kind':'native_tick','start_usec':w*100000000+i*16667,'completed_usec':w*100000000+i*16667+100,
                                  'world_generation':3,'requested_hz':60,'requested_interval_usec':16667,
                                  'tick_index':first+i} for i in range(1,513)]},'frames':[frame]})
    return rows

accepted = reader.validate_observations(good(),'a'*64,'b'*64,True)
assert accepted['status']=='PASS' and len(accepted['windows'])==3
def changed_whole_world(rows):
    for event in rows[1]["trace"]["events"]:event["world_generation"] = 4
    for frame in rows[1]["frames"]:
        for key in ("generation","published_generation","native_generation","render_generation"):frame[key] = 4

mutations = {
    'changed_world_between_windows': changed_whole_world,
    'negative_first_tick': lambda r:r[0].update(actual_first_tick=-1),
    'floating_first_tick': lambda r:r[0].update(actual_first_tick=256.0),
    'foreign_source': lambda r:r[0].update(source='0'*40),
    'foreign_observer': lambda r:r[0].update(observer_sha256='c'*64),
    'foreign_fixture': lambda r:r[0].update(original_fixture_sha256='c'*64),
    'physical_relabelling': lambda r:r[0].update(physical_acceptance=True),
    'reordered_windows': lambda r:r.__setitem__(slice(None),[r[1],r[0],r[2]]),
    'duplicate_trace_generation': lambda r:r[1]['trace'].update(generation=1),
    'dropped_events': lambda r:r[0]['trace'].update(dropped=1),
    'different_native_world': lambda r:r[0]['trace']['events'][0].update(world_generation=4),
    'missing_start_boundary': lambda r:r[0]['trace'].pop('started_usec'),
    'missing_end_boundary': lambda r:r[0]['trace'].pop('ended_usec'),
    'different_published_world': lambda r:r[0]['frames'][0].update(published_generation=4),
    'floating_tick_identity': lambda r:r[0]['trace']['events'][0].update(tick_index=257.0),
    'different_frame_world': lambda r:r[0]['frames'][0].update(generation=4),
    'missing_tick': lambda r:r[0]['trace']['events'].pop(200),
    'duplicate_tick': lambda r:r[0]['trace']['events'][2].update(tick_index=r[0]['trace']['events'][1]['tick_index']),
    'changed_cadence': lambda r:r[0]['trace']['events'][0].update(requested_hz=61),
    'negative_time': lambda r:r[0]['trace']['events'][0].update(completed_usec=-1),
    'nonfinite_phase': lambda r:r[0]['frames'][0].update(snapshot_publication_ms=float('nan')),
    'stale_domain': lambda r:r[0]['frames'][0].update(domain_mask=31),
    'missing_last_window': lambda r:r.pop(),
}
refusals=[]
for name, mutate in mutations.items():
    data=copy.deepcopy(good());mutate(data)
    try:reader.validate_observations(data,'a'*64,'b'*64,True)
    except (ValueError,KeyError) as error:refusals.append({'control':name,'reason':str(error)})
    else:raise AssertionError('Incorrectly accepted '+name)
report={'status':'PASS','synthetic_positive':1,'adverse_controls':refusals,
        'actual_engine_or_performance_credit':False}
(root/'original-reader-controls.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'status':'PASS','adverse_controls':len(refusals)}))
