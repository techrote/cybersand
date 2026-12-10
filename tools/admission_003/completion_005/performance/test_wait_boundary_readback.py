#!/usr/bin/env python3
"""Synthetic controls for stricter readback, with no runtime/admission credit."""
from __future__ import annotations
import argparse
import copy
import importlib.util
import json
from pathlib import Path

spec = importlib.util.spec_from_file_location('strict_wait_reader', Path(__file__).with_name('wait_boundary_readback.py'))
strict = importlib.util.module_from_spec(spec); spec.loader.exec_module(strict)


def good():
    rows = []
    for window, first in enumerate((256, 12288, 24576)):
        base = 1_000_000 + window * 20_000_000
        events = []
        previous = None
        for index in range(512):
            t = base + index * 16667
            e = dict(kind='native_tick', start_usec=t, completed_usec=t+50,
                worker_turn_started_usec=t-10, deadline_usec=t-10, lateness_usec=10,
                requested_hz=60, requested_interval_usec=16667, world_generation=3,
                tick_index=first+index+1, revision=10, body_sample=-1, body_publication=21,
                offered_body_sample=-1, offered_body_publication=21, scheduler_overruns=0,
                sample_wake=True)
            wait = {}
            if previous:
                start=previous['completed_usec']+100;end=t-40;delay=end-start-50
                wait=dict(started_usec=start,ended_usec=end,tick=previous['tick_index'],
                    world_generation=3,trace_generation=window+1,
                    deadline_before_usec=previous['deadline_usec'],deadline_after_usec=e['deadline_usec'],
                    owner_probe_count=1,owner_probe_total_usec=10,owner_probe_max_usec=10,
                    delay_count=1,delay_total_usec=delay,delay_max_usec=delay,
                    delay_max_started_usec=start+20,delay_max_ended_usec=start+20+delay,
                    os_delay_usec=0,overruns_before=0,overruns_after=0,route='timer')
            e['wait_boundaries']=dict(loop_entered_usec=t-20,entry_latch_completed_usec=t-10,
                prior_wait=wait,observation_only=True,production_acceptance=False)
            events.append(e);previous=e
        frame=dict(generation=3,published_generation=3,native_generation=3,render_generation=3,
            read_started_usec=base+100,paused=False,step_pending=False,worker_failed=False,
            domain_active=True,domain_mask=7,domain_owner_supported=True,
            pacing={'target_hz':60,'interval_usec':16667})
        frame.update({key:0 for key in ('native_ms','worker_step_ms','snapshot_copy_ms',
            'snapshot_publication_ms','render_exchange_ms','hard_surface_packet_ms','observer_read_usec')})
        rows.append(dict(schema='cybersand.completion005.running-cadence.v1',source=strict.APPLICATION,
            observer_sha256=strict.PROBE_SHA256,original_fixture_sha256=strict.FIXTURE_SHA256,
            original_acceptance=False,physical_acceptance=False,index=window,window=window,
            requested_first_tick=first,actual_first_tick=first,window_ticks=512,finished=True,
            trace={'dropped':0,'capacity':16384,'generation':window+1,'started_usec':base-100,
                   'ended_usec':events[-1]['completed_usec']+100,'events':events},frames=[frame]))
    return rows


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--original-reader',type=Path,default=Path(__file__).with_name('run_mature_wait_boundaries.py'))
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();original=strict.load_original(args.original_reader)
    assert strict.validate(good(),original)['native_events']==1536
    controls=[]
    for key in strict.INTEGER_FIELDS:
        for kind in ('boolean','float','missing'):
            rows=good();e=rows[1]['trace']['events'][10]
            if kind=='missing':e.pop(key)
            else:e[key]=False if kind=='boolean' else float(e[key])
            try:strict.validate(rows,original)
            except (ValueError,KeyError,TypeError) as error:controls.append({'field':key,'mutation':kind,'refused':str(error)})
            else:raise AssertionError(f'Accepted {key}/{kind}')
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
      'incorrect_lateness':lambda r:event(r).update(lateness_usec=11),
      'negative_revision':lambda r:event(r).update(revision=-1),
      'invalid_offered_sample':lambda r:event(r).update(offered_body_sample=-2),
    }
    for name,mutate in mutations.items():
        rows=good();mutate(rows)
        try:strict.validate(rows,original)
        except (ValueError,KeyError,TypeError) as error:controls.append({'control':name,'refused':str(error)})
        else:raise AssertionError('Accepted '+name)
    result={'status':'PASS','synthetic_positive':1,'native_events_in_positive':1536,
        'integer_fields':len(strict.INTEGER_FIELDS),'type_controls':len(strict.INTEGER_FIELDS)*3,
        'retained_wait_adverse_controls':25,'additional_arithmetic_range_controls':3,
        'controls':controls,'original_reader_sha256':strict.ORIGINAL_READER_SHA256,
        'readback_sha256':strict.digest(Path(strict.__file__).read_bytes()),'actual_execution_credit':False}
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({'status':'PASS','adverse_controls':len(controls),'actual_execution_credit':False}))


if __name__=='__main__':main()
