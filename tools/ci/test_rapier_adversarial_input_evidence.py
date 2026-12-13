import copy
import hashlib
import json
import unittest
from input_delivery_evidence import audit, commands, canonical, expected_motion, motion_flags, AXES, DT


def synthetic_queue(treatment='skip_call'):
    # Analytic synthetic reader regression, not a physics engine result.
    cfg = {'input_mode':'queue','input_treatment':treatment,'input_kind':'central',
           'input_properties':'auto_com','bodies':2,'steps':8,'adapter':'owned'}
    reg = {'mode':'queue','treatment':treatment,'input_kind':'central','properties':'auto_com',
           'wrapper':treatment in ('skip_call','skip_sham'),'input_tick':2,'recovery_tick':4,
           'mass':2,'inertia':20,'dt':DT}
    states = [dict(id=i+1,position=[24*i,0],angle=0,velocity=[0,0],angular=0,sleeping=False,
                  mass=2,inertia=20,com=[0,0],inverse_mass=0.5,inverse_inertia=0.05) for i in range(2)]
    sequence=0
    rows, checks, events, samples, forwarded, skipped = [], [], [], [], [], []
    def publication(state, step, seq):
        return {'schema':1,'stride':10,'generation':1,'step':step,'applied_sequence':seq,
                'retired':False,'fixed_delta':DT,'body_ids':[1,2],'states':[
                    x for s in state for x in [*s['position'],s['angle'],*s['velocity'],s['angular'],2,4,4,0]]}
    for tick in range(8):
        old=copy.deepcopy(states)
        before=publication(old,tick,sequence)
        batch=commands('central',tick==4) if tick in (2,4) else []
        original=canonical(batch)
        treated=copy.deepcopy(original)
        caller=copy.deepcopy(batch)
        zl=tick==2 and treatment in ('drop_linear','drop_both','skip_call')
        za=tick==2 and treatment in ('drop_torque','drop_both','skip_call')
        if tick==2 and treatment in ('drop_linear','drop_both'):
            treated[0]['impulse']=[0,0]
        if tick==2 and treatment in ('drop_torque','drop_both'):
            treated[0]['torque']=0
        if tick==2 and treatment=='caller_mutation':
            caller[0].update(body_id=2,impulse=[0,0],torque=0)
        admission={}
        if batch:
            sequence+=1
            admission={'accepted':True,'reason':'queued','generation':1,'sequence':sequence,
                       'target_step':tick+1,'command_count':2}
            events.append({'kind':'input_delivery_submission','step':tick,'values':{
                'tick':tick,'mode':'queue','treatment':treatment,'commands':batch,'admission':admission,
                'queue_before':original,'queue_after':treated,'caller_after':caller}})
            if reg['wrapper']:
                if treatment=='skip_call' and tick==2:
                    skipped.append(original[0]);forwarded.extend(original[1:])
                else:
                    forwarded.extend(original)
        for i,(a,b) in enumerate(zip(old,states)):
            command=batch[i] if batch else None
            v,w=expected_motion(a,command,zl and i==0,za and i==0)
            b.update(velocity=v,angular=w,position=[a['position'][j]+v[j]*DT for j in range(2)],angle=a['angle']+w*DT)
            prefix=('input_delivery' if i==0 else 'input_sentinel') if tick==2 else ('input_recovery' if tick==4 else 'input_coast')
            nominal=expected_motion(a,command)
            for axis,ok in zip(AXES,motion_flags(a,b,*nominal)):
                checks.append({'code':prefix+'_'+axis,'passed':ok,'details':{'tick':tick,'id':i+1}})
            if tick==2:
                for axis in AXES:
                    checks.append({'code':'input_injection_witness_'+axis,'passed':True,'details':{'tick':tick,'id':i+1}})
        outcome={'accepted':True,'reason':'stepped','generation':1,'step':tick+1,
                 'command_count':len(batch),'applied_sequence':sequence}
        projection=json.dumps([[f'input_{i:04d}','dynamic',*s['position'],s['angle'],*s['velocity'],
                                s['angular'],False,2] for i,s in enumerate(states)])
        row={'tick':tick,'completed_before':tick,'completed_after':tick+1,'before':old,
             'after':copy.deepcopy(states),'submitted':batch,'queue_before':original,'queue_after':treated,
             'caller_after':caller,'admission':admission,'immediate':old if batch else [],
             'owner_before':before,'owner_after':publication(states,tick+1,sequence),'outcome':outcome,
             'queue_remaining':[],'wrapper_skipped':copy.deepcopy(skipped),'wrapper_forwarded':copy.deepcopy(forwarded),
             'state_serialized':projection}
        rows.append(row)
        samples.append({'step':tick+1,'semantic_step_executed':True,
                        'state_digest':hashlib.sha256(projection.encode()).hexdigest()})
        events.append({'kind':'input_delivery_observed','step':tick+1,'values':{
            'tick':tick,'outcome':outcome,'queue_remaining':[],'wrapper_skipped':copy.deepcopy(skipped),
            'wrapper_forwarded':copy.deepcopy(forwarded)}})
    return {'metrics':{'input_delivery_registration':reg,'input_delivery_rows':rows},
            'checks':checks,'semantic_steps':8},cfg,samples,events


class DeliveryEvidenceTests(unittest.TestCase):
    def test_valid_references_and_faults(self):
        for treatment in ('reference','sham','caller_mutation','drop_linear','drop_torque','drop_both','skip_sham','skip_call'):
            with self.subTest(treatment=treatment):
                self.assertEqual(audit(*synthetic_queue(treatment))['errors'],[])

    def test_false_green(self):
        r,c,s,e=synthetic_queue()
        for check in r['checks']:
            check['passed']=True
        self.assertIn('independent_motion_check_mismatch',audit(r,c,s,e)['errors'])

    def test_changed_admitted_payload_in_skip_call(self):
        r,c,s,e=synthetic_queue()
        r['metrics']['input_delivery_rows'][2]['queue_after'][0]['impulse']=[0,0]
        self.assertIn('turn_2:queue_custody',audit(r,c,s,e)['errors'])

    def test_fabricated_wrapper_log(self):
        r,c,s,e=synthetic_queue()
        r['metrics']['input_delivery_rows'][2]['wrapper_skipped']=[]
        self.assertIn('turn_2:wrapper_calls',audit(r,c,s,e)['errors'])

    def test_stale_publication(self):
        r,c,s,e=synthetic_queue()
        rows=r['metrics']['input_delivery_rows']
        rows[2]['owner_after']=copy.deepcopy(rows[1]['owner_after'])
        self.assertIn('turn_2:publication',audit(r,c,s,e)['errors'])

    def test_digest_mismatch(self):
        r,c,s,e=synthetic_queue()
        s[2]['state_digest']='0'*64
        self.assertIn('turn_2:sample_digest',audit(r,c,s,e)['errors'])

    def test_missing_event(self):
        r,c,s,e=synthetic_queue()
        e.pop()
        self.assertIn('event_coverage',audit(r,c,s,e)['errors'])

    def test_integration_identity(self):
        r,c,s,e=synthetic_queue()
        s[2]['semantic_step_executed']=False
        self.assertIn('turn_2:integration_identity',audit(r,c,s,e)['errors'])


if __name__=='__main__':
    unittest.main()
