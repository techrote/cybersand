"""Independent actual earlier-claim custody at later native credit boundaries."""
import argparse, copy, json
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import reduce_source_partition
from reduce_micro_material import inventory
from reduce_partial_native_credit import phase, no_write, progress
from reduce_transition_queue import direct_motion, owner_identity, check_transfer
MARKER = 'M5_PENDING_NATIVE_MOTION_RESULT '

def observed(row):
    return direct_motion({'m5_status': row['status'], 'live_native_readback': row['actual_motion']}, bool(row['status'].get('pending',False)))

def reduce_report(report):
    require(report.get('ok') is True and report.get('failures') == [], 'Actual pending-motion fixture failed')
    rows=report['records']; summaries=[]
    require(len(rows)==2 and [r['dynamic'] for r in rows]==[True,False], 'Missing ordered dynamic/stationary cases')
    for row in rows:
        dynamic=row['dynamic']; seed=row['seed']; final=row['transfer']
        require(type(dynamic) is bool and row['case_id']=='M5-native-pending-motion-'+('dynamic' if dynamic else 'stationary')+'-001','Changed witness identity')
        check_transfer(seed,{},43)
        earlier=direct_motion({'m5_status':seed,'live_native_readback':row['seed_actual_motion']}); identity=owner_identity(seed)
        require(len(earlier)==9,'Missing earlier exact nine-claim cohort')
        initial=inventory(row['initial_inventory']); source=reduce_source_partition(final)
        require(initial['complete'][43]==302 and initial['native'][43]==9 and initial['micro']==initial['held']==[],'Changed initial material population')
        require(source['count']==9 and final['dynamic'] is dynamic and final['destination']=='native_lattice' and source['capture']['source_id']!=seed['capture']['source_id'],'Changed source or policy')
        for name,count,stage in [('reservation',0,'DestinationReserved'),('partial',4,'WorldPartiallyCommitted'),('after_refusal',4,'WorldPartiallyCommitted'),('credited',9,'WorldCommitted'),('completed',9,'Complete')]:
            value=row[name]; state=value['status']; phase(value,source,initial,final,count,stage,motion_admission_on_completion=9 if dynamic else 0)
            claims=observed(value); expected=18 if dynamic and name=='completed' else 9
            require(owner_identity(state)==identity and len(claims)==expected and all(claims.get(k)==v for k,v in earlier.items()),'Earlier claims, motion or identity changed')
            require(digest_value(state['debris']['admitted'])==expected and digest_value(state['debris']['deposited'])==digest_value(state['debris']['revoked'])==0,'Premature claim admission or retirement')
        require(row['prefix_receipt'].get('ok') is True and row['suffix_receipt'].get('ok') is True and row['refusal'].get('ok') is False,'Wrong prefix/cursor dispositions')
        no_write(row['partial'],row['after_refusal'])
        progress(row['partial']['status']['last_credit_progress'],0,4,0,4,False,source)
        progress(row['credited']['status']['last_credit_progress'],4,9,4,5,True,source)
        for name in ['partial','credited']:
            require(row[name]['status']['last_credit_progress'].get('motion_reconciled') is True,'Missing witnessed motion reconciliation')
        completed=observed(row['completed']); complete_inventory=inventory(row['completed']['inventory'])
        require(len(row['progression'])==4 and row['owner_retired'] is True,'Missing continuation or actual owner retirement')
        for offset,value in enumerate(row['progression'],1):
            require(value['native_tick']==source['tick']+offset and value['physics_step']==4*offset,'Changed continuing frontier')
            claims=direct_motion(value)
            require(owner_identity(value['m5_status'])==identity and set(claims).issubset(completed) and all(claims[k][2]==completed[k][2] for k in claims),'Continuing motion identity or payload changed')
            require(inventory(value['inventory'])==complete_inventory,'Continuing material custody changed')
        summaries.append({'case_id':row['case_id'],'prior_claims':9,'bounded_prefix':4,'total_credit':9,'pending_observations':4,'final_claims':len(completed),'continuing_intervals':4,'owner_retired':True})
    return {'schema':'cybersand.m5.pending-native-motion-reduction.v1','ok':True,'assertions':report['checks'],'cases':summaries,'disposition':'EXPERIMENTAL_DRAFT_HOLD','physical_equivalence':'NOT_CLAIMED'}

def read_report(path):
    records=[]
    with Path(path).open(encoding='utf-8') as f:
        for line in f:
            require(not line.lstrip().startswith(('SCRIPT ERROR:','ERROR:','FATAL:')),'Actual engine diagnostic')
            if line.startswith(MARKER):records.append(json.loads(line[len(MARKER):]))
    require(len(records)==1,'Exactly one actual terminal required')
    return records[0]

def adverse_controls(report):
    reduce_report(report)
    controls={
        'missing_partial_motion':lambda r:r['records'][0]['partial']['status'].pop('motion'),
        'missing_stationary_credited_motion':lambda r:r['records'][1]['credited']['status'].pop('motion'),
        'changed_prior_velocity':lambda r:r['records'][0]['partial']['status']['motion'][0].update(velocity_q=[999,0]),
        'altered_actual_payload':lambda r:r['records'][0]['credited']['actual_motion'][0]['actual'].update(temperature=201),
        'premature_admission':lambda r:r['records'][0]['partial']['status'].update(motion_admitted=4),
        'altered_held_suffix':lambda r:r['records'][0]['partial']['status']['held_inventory'].pop(),
        'missing_reconciliation':lambda r:r['records'][0]['credited']['status']['last_credit_progress'].pop('motion_reconciled'),
        'changed_lane_generation':lambda r:r['records'][1]['partial']['status'].update(motion_lane_generation='99999'),
        'invented_tick':lambda r:r['records'][0]['partial'].update(tick=99999),
        'duplicate_cursor_accepted':lambda r:r['records'][0]['refusal'].update(ok=True),
        'missing_actual_prior_claim':lambda r:r['records'][1]['credited']['actual_motion'].pop(),
        'missing_retirement':lambda r:r['records'][1].update(owner_retired=False),
    }
    rejected=[]
    for name,mutate in controls.items():
        changed=copy.deepcopy(report);mutate(changed)
        try:reduce_report(changed)
        except (ValueError,AssertionError,KeyError,TypeError,IndexError):rejected.append(name)
        else:raise ValueError('Adverse evidence accepted: '+name)
    return rejected

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('log',type=Path);p.add_argument('--output',type=Path,required=True);a=p.parse_args()
    report=read_report(a.log);result=reduce_report(report);result['adverse_controls']=adverse_controls(report);a.output.write_text(json.dumps(result,indent=2)+'\n')
if __name__=='__main__':main()
