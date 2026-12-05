"""Independent numeric replay of the cold-input / delivery fixture's raw observations.

This is an evidence reader, not another engine integration. A genuine physical
failure may have completely valid custody and independently reproduced oracles.
"""
from __future__ import annotations
import copy
import hashlib
import json
import math
from collections import Counter

DT = 1 / 60
MASS, INERTIA = 2.0, 20.0
VE, PE, AE, OE = 0.001, 0.02, 0.002, 0.0001
PREFIXES = ('input_cold_', 'input_queue_')
AXES = ('linear', 'angular', 'translation', 'rotation')
TREATMENTS = ('reference', 'sham', 'caller_mutation', 'drop_linear', 'drop_torque',
              'drop_both', 'skip_sham', 'skip_call')


def commands(kind, recovery=False):
    if recovery:
        return [{'kind': 'impulse', 'body_id': 1, 'impulse': [-2, 4], 'torque': -10},
                {'kind': 'impulse', 'body_id': 2, 'impulse': [4, 2], 'torque': 20}]
    if kind == 'velocity':
        return [{'kind': 'velocity', 'body_id': 1, 'linear': [6, -4], 'angular': 2},
                {'kind': 'velocity', 'body_id': 2, 'linear': [-2, 3], 'angular': -1}]
    return [{'kind': 'impulse', 'body_id': 1, 'impulse': [12, -8], 'torque': 40},
            {'kind': 'impulse', 'body_id': 2, 'impulse': [-4, 6], 'torque': -20}]


def canonical(batch):
    return [dict({k: v for k, v in c.items() if k != 'body_id'}, slot=c['body_id']-1)
            for c in batch]


def finite(x):
    return type(x) in (float, int) and math.isfinite(x)


def vector(v):
    return isinstance(v, list) and len(v) == 2 and all(finite(x) for x in v)


def close(a, b, eps):
    return finite(a) and finite(b) and abs(a-b) <= eps


def vclose(a, b, eps):
    return vector(a) and vector(b) and math.dist(a, b) <= eps


def physical(s):
    return [s['id'], s['position'], s['angle'], s['velocity'], s['angular'], s['sleeping']]


def state_valid(states, n):
    return (isinstance(states, list) and len(states) == n and
            all(isinstance(s, dict) and s.get('id') == i+1 and
                vector(s.get('position')) and vector(s.get('velocity')) and
                vector(s.get('com')) and vclose(s['com'], [0, 0], VE) and
                close(s.get('mass'), MASS, VE) and close(s.get('inertia'), INERTIA, VE) and
                finite(s.get('angle')) and finite(s.get('angular')) and
                s.get('sleeping') is False and
                all(s.get(k) is None or finite(s[k]) for k in ('inverse_mass', 'inverse_inertia'))
                for i, s in enumerate(states)))


def published(pub, states, step, seq, generation):
    if not (pub.get('schema') == 1 and pub.get('stride') == 10 and
            pub.get('generation') == generation and pub.get('step') == step and
            pub.get('applied_sequence') == seq and pub.get('retired') is False and
            close(pub.get('fixed_delta'), DT, 1e-9)):
        return False
    ids, values = pub.get('body_ids'), pub.get('states')
    if not isinstance(ids, list) or sorted(ids) != list(range(1, len(states)+1)):
        return False
    if not isinstance(values, list) or len(values) != 10*len(states):
        return False
    for i, ident in enumerate(ids):
        s = states[ident-1]
        wanted = [*s['position'], s['angle'], *s['velocity'], s['angular'],
                  MASS, 4, 4, 0]
        if not all(close(a, b, OE) for a, b in zip(values[i*10:i*10+10], wanted)):
            return False
    return True


def expected_motion(old, command, zero_linear=False, zero_angular=False):
    v, w = list(old['velocity']), old['angular']
    if command:
        if command['kind'] == 'velocity':
            v, w = command['linear'], command['angular']
        else:
            if not zero_linear:
                v = [v[i]+command['impulse'][i]/MASS for i in range(2)]
            if not zero_angular:
                w += command['torque']/INERTIA
    return v, w


def motion_flags(old, new, v, w):
    return (vclose(new['velocity'], v, VE), close(new['angular'], w, VE),
            vclose(new['position'], [old['position'][i]+v[i]*DT for i in range(2)], PE),
            abs(math.remainder(new['angle']-old['angle']-w*DT, 2*math.pi)) <= AE)


def audit(receipt, cfg, samples, events):
    """Check full receipts. No dependence on fixture-provided expected deltas."""
    errors = []
    def need(ok, code):
        if not ok:
            errors.append(code)
    checks = Counter()
    mode, treatment, kind = cfg['input_mode'], cfg['input_treatment'], cfg['input_kind']
    n, steps, owned = cfg['bodies'], cfg['steps'], cfg['adapter'] == 'owned'
    first, recovery = (2, 4) if mode == 'queue' else (0, 1)
    wrapper = treatment in ('skip_sham', 'skip_call')
    metrics = receipt.get('metrics', {})
    registration = metrics.get('input_delivery_registration', {})
    need(mode in ('cold', 'queue') and treatment in TREATMENTS and kind in ('central','offset','force','velocity')
         and n >= 2 and steps >= 8, 'registration_schema')
    need(registration.get('mode') == mode and registration.get('treatment') == treatment and
         registration.get('properties') == cfg['input_properties'] and registration.get('input_kind') == kind and
         registration.get('input_tick') == first and registration.get('recovery_tick') == recovery and
         registration.get('wrapper') is wrapper and close(registration.get('mass'), MASS, VE) and
         close(registration.get('inertia'), INERTIA, VE) and close(registration.get('dt'), DT, 1e-9), 'registration_binding')
    rows = metrics.get('input_delivery_rows')
    if not isinstance(rows, list) or len(rows) != steps or len(samples) != steps:
        return {'errors': errors+['turn_coverage']}
    sequence, generation = 0, None
    forwarded, skipped = [], []
    previous = None
    submission_events = [e for e in events if e.get('kind') == 'input_delivery_submission']
    observation_events = [e for e in events if e.get('kind') == 'input_delivery_observed']
    need(len(submission_events) == 2 and len(observation_events) == steps, 'event_coverage')
    if cfg['input_properties'] == 'custom_after_attach':
        authored = [e for e in events if e.get('kind') == 'input_properties_after_attach']
        need(len(authored) == n and [e['values']['id'] for e in authored] == list(range(1,n+1))
             and all(e['step'] == 0 and e['values']['inertia'] == INERTIA and e['values']['com'] == [0,0]
                     for e in authored), 'post_attachment_registration')
    summary = {}
    for tick, row in enumerate(rows):
        tag = f'turn_{tick}:'
        need(row.get('tick') == tick and row.get('completed_before') == tick and
             row.get('completed_after') == tick+1 and samples[tick].get('step') == tick+1 and
             samples[tick].get('semantic_step_executed') is True, tag+'integration_identity')
        old, new = row.get('before'), row.get('after')
        if not state_valid(old, n) or not state_valid(new, n):
            errors.append(tag+'state_schema')
            continue
        if previous is not None:
            need([physical(s) for s in old] == [physical(s) for s in previous], tag+'continuity')
        previous = new
        if tick == 0:
            need(all(vclose(s['velocity'], [0,0], VE) and close(s['angular'], 0, VE) and
                     close(s['angle'], 0, AE) and vclose(s['position'], [(i%32)*24, (i//32)*24], OE)
                     for i,s in enumerate(old)), tag+'initial_rest')
        expected = commands(kind, tick == recovery) if tick in (first,recovery) else []
        need(row.get('submitted') == expected, tag+'original_payload')
        original = canonical(expected)
        intended = copy.deepcopy(original)
        caller = copy.deepcopy(expected)
        zl = mode == 'queue' and tick == first and treatment in ('drop_linear','drop_both','skip_call')
        za = mode == 'queue' and tick == first and treatment in ('drop_torque','drop_both','skip_call')
        if owned:
            if generation is None:
                generation = row['owner_before'].get('generation')
            need(type(generation) is int and generation > 0 and
                 published(row['owner_before'], old, tick, sequence, generation), tag+'prior_publication')
            if expected:
                sequence += 1
                admission = row.get('admission', {})
                need(admission.get('accepted') is True and admission.get('reason') == 'queued' and
                     admission.get('generation') == generation and admission.get('sequence') == sequence and
                     admission.get('target_step') == tick+1 and admission.get('command_count') == 2,
                     tag+'admission')
                if tick == first and treatment in ('drop_linear','drop_both'):
                    intended[0]['impulse'] = [0,0]
                if tick == first and treatment in ('drop_torque','drop_both'):
                    intended[0]['torque'] = 0
                if tick == first and treatment == 'caller_mutation':
                    caller[0].update(body_id=2, impulse=[0,0], torque=0)
                need(state_valid(row.get('immediate'), n) and
                     [physical(s) for s in row['immediate']] == [physical(s) for s in old], tag+'deferred')
            else:
                need(row.get('admission') == {} and row.get('immediate') == [], tag+'unexpected_admission')
            need(row.get('queue_before') == original and row.get('queue_after') == intended and
                 row.get('caller_after') == caller and row.get('queue_remaining') == [], tag+'queue_custody')
            outcome = row.get('outcome', {})
            need(outcome.get('accepted') is True and outcome.get('reason') == 'stepped' and
                 outcome.get('generation') == generation and outcome.get('step') == tick+1 and
                 outcome.get('command_count') == len(expected) and outcome.get('applied_sequence') == sequence,
                 tag+'consumption')
            need(published(row['owner_after'], new, tick+1, sequence, generation), tag+'publication')
            if wrapper and expected:
                if treatment == 'skip_call' and tick == first:
                    skipped.append(original[0])
                    forwarded.extend(original[1:])
                else:
                    forwarded.extend(original)
            need(row.get('wrapper_skipped') == skipped and row.get('wrapper_forwarded') == forwarded,
                 tag+'wrapper_calls')
        else:
            need(all(row.get(key) == value for key,value in
                 {'admission':{},'outcome':{},'owner_before':{},'owner_after':{},'queue_before':[],
                  'queue_after':[],'queue_remaining':[],'caller_after':[],'wrapper_skipped':[],
                  'wrapper_forwarded':[]}.items()), tag+'direct_boundary')
            need(state_valid(row.get('immediate'),n) if expected else row.get('immediate') == [], tag+'immediate_state')
        if len(observation_events) == steps:
            e = observation_events[tick]
            need(e.get('step') == tick+1 and e.get('values') == {
                'tick':tick, 'outcome':row['outcome'], 'queue_remaining':row['queue_remaining'],
                'wrapper_skipped':row['wrapper_skipped'], 'wrapper_forwarded':row['wrapper_forwarded']},
                tag+'observation_event')
        if expected and len(submission_events) == 2:
            e = submission_events[0 if tick == first else 1]
            need(e.get('step') == tick and e.get('values') == {
                'tick':tick,'mode':mode,'treatment':treatment,'commands':expected,'admission':row['admission'],
                'queue_before':row['queue_before'],'queue_after':row['queue_after'],'caller_after':row['caller_after']},
                tag+'submission_event')
        for i,(a,b) in enumerate(zip(old,new)):
            cmd = next((c for c in expected if c['body_id'] == i+1), None)
            v,w = expected_motion(a,cmd)
            prefix = ('input_delivery' if i == 0 else 'input_sentinel') if tick == first else (
                'input_recovery' if tick == recovery else 'input_coast')
            for axis,ok in zip(AXES,motion_flags(a,b,v,w)):
                checks[(prefix+'_'+axis,tick,i+1,ok)] += 1
            if not owned and kind != 'force' and expected and state_valid(row['immediate'],n):
                immediate = row['immediate'][i]
                prefix = 'input_immediate_first' if tick == first else 'input_immediate_recovery'
                checks[(prefix+'_linear',tick,i+1,vclose(immediate['velocity'],v,VE))] += 1
                checks[(prefix+'_angular',tick,i+1,close(immediate['angular'],w,VE))] += 1
            if mode == 'queue' and tick == first:
                tv,tw = expected_motion(a,cmd,zl and i==0,za and i==0)
                for axis,ok in zip(AXES,motion_flags(a,b,tv,tw)):
                    checks[('input_injection_witness_'+axis,tick,i+1,ok)] += 1
        if expected:
            summary['first' if tick == first else 'recovery'] = {
                'turn':tick, 'response':[{'id':s['id'],
                    'delta_v':[s['velocity'][j]-old[i]['velocity'][j] for j in range(2)],
                    'delta_omega':s['angular']-old[i]['angular'],
                    'inverse_inertia_before':old[i]['inverse_inertia'],
                    'inverse_inertia_after':s['inverse_inertia']} for i,s in enumerate(new)],
                'admission':row['admission'], 'consumption':row['outcome'],
                'queue_original':row['queue_before'], 'queue_treatment':row['queue_after'],
                'wrapper_skipped':row['wrapper_skipped'],'wrapper_forwarded':row['wrapper_forwarded']}
        serialized = row.get('state_serialized')
        if not isinstance(serialized,str):
            errors.append(tag+'sample_projection_missing')
        else:
            try:
                projected = json.loads(serialized)
                wanted = [[f'input_{i:04d}','dynamic',*s['position'],s['angle'],*s['velocity'],
                           s['angular'],False,MASS] for i,s in enumerate(new)]
                need(len(projected)==n and all(len(a)==10 and a[:2]==b[:2] and a[8] is False and
                     all(close(a[j],b[j],0.000051) for j in (2,3,4,5,6,7,9))
                     for a,b in zip(projected,wanted)),tag+'sample_projection')
                need(hashlib.sha256(serialized.encode()).hexdigest()==samples[tick].get('state_digest'),
                     tag+'sample_digest')
            except (ValueError,TypeError,IndexError):
                errors.append(tag+'sample_projection_schema')
    names = {k[0] for k in checks}
    actual_checks = Counter()
    for check in receipt.get('checks',[]):
        if check.get('code') in names:
            d = check.get('details',{})
            actual_checks[(check['code'],d.get('tick'),d.get('id'),check.get('passed'))] += 1
    need(actual_checks == checks, 'independent_motion_check_mismatch')
    need(receipt.get('semantic_steps') == steps, 'semantic_steps')
    return {'errors':sorted(set(errors)), 'recomputed_motion_checks':sum(checks.values()),
            'recomputed_failed_motion_codes':sorted({k[0] for k in checks if not k[3]}),
            'summary':summary}
