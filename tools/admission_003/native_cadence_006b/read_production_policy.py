#!/usr/bin/env python3
"""Join actual in-application owner scope to complete measured physical work."""
from __future__ import annotations

OUTER=set('schema requested requested_environment loop_scope_serial phase effective binding_available instance_available native'.split())
BOOL=set('supported enter_attempted main_thread_refused reenter_refused entered active restore_required relative_priority_restored restore_verified handle_open handle_closed thread_terminated policy_interference finish_on_other_thread apply_called apply_succeeded restore_called restore_succeeded qpc_frequency_valid binding_identity_checked binding_identity_valid'.split())
COUNTERS=set('enter_calls finish_calls restore_attempts restore_failures close_attempts close_failures destructor_restore_attempts process_id thread_id finish_thread_id thread_creation_filetime duplicate_error identity_error clock_error apply_error restore_error last_restore_failure_error exit_code_error close_error last_close_failure_error exit_code godot_caller_id godot_main_id qpc_frequency apply_begin_qpc apply_end_qpc restore_begin_qpc restore_end_qpc'.split())
STRINGS=set('schema phase reason identity_operation binding_refusal'.split())
POLICIES=set('before applied before_restore restored last_restore_failure'.split())
PBOOL=set('valid priority_valid process_class_valid boost_valid clock_valid dynamic_boost_disabled'.split())
PINT=set('relative_priority process_priority_class priority_error process_class_error boost_error begin_qpc end_qpc'.split())
ERRORS={k for k in COUNTERS if k.endswith('_error')}|{'restore_failures','close_failures'}


def require(ok, reason):
    if not ok: raise ValueError('owner-policy: '+reason)


def integer(v,low=0): return type(v) is int and low<=v<=2**63-1


def policy_shape(p):
    require(type(p) is dict and set(p)==PBOOL|PINT,'policy snapshot fields')
    require(all(type(p[k]) is bool for k in PBOOL),'policy snapshot booleans')
    require(all(integer(p[k],-15 if k=='relative_priority' else 0) for k in PINT),'policy snapshot integer types')


def native_shape(n):
    require(type(n) is dict and set(n)==BOOL|COUNTERS|STRINGS|POLICIES,'native scope fields')
    require(n['schema']=='cybersand.native-owner-policy.v1','native scope schema')
    require(all(type(n[k]) is bool for k in BOOL) and all(integer(n[k]) for k in COUNTERS),'native scope scalar types')
    require(all(type(n[k]) is str for k in STRINGS),'native scope strings')
    for key in POLICIES: policy_shape(n[key])



def read_account_policy(accounts,platform):
    require(all(a.get("schema")=="cybersand.native-owner-thread-accounting.v3" for a in accounts),
            "actual owner scheduling account unavailable")
    for a in accounts:
        require(type(a.get("priority_valid")) is bool and type(a.get("dynamic_boost_disabled")) is bool
                and integer(a.get("relative_priority"),-15) and integer(a.get("process_priority_class"))
                and all(integer(a.get(k)) for k in ("priority_query_error","process_class_query_error","boost_query_error")),
                "actual owner scheduling account types")
    fields=("priority_valid","relative_priority","process_priority_class","dynamic_boost_disabled",
            "priority_query_error","process_class_query_error","boost_query_error")
    require(all(accounts[0][k]==accounts[1][k] for k in fields),"owner scheduling policy changed during measured work")
    a=accounts[0]
    require(all(a[k]==0 for k in ("priority_query_error","process_class_query_error","boost_query_error")),
            "actual owner scheduling query failed")
    if platform=="Linux":
        require(not a['priority_valid'] and a['relative_priority']==a['process_priority_class']==0
                and not a['dynamic_boost_disabled'],"Linux scheduling policy witness fabricated")
        return {"available":False}
    require(platform=="Windows" and a['priority_valid'] and a['process_priority_class'] in (0x20,0x4000,0x8000),
            "actual Windows scheduling policy unavailable or ineligible")
    return {"available":True,"relative_priority":a['relative_priority'],
            "process_priority_class":a['process_priority_class'],"dynamic_boost_disabled":a['dynamic_boost_disabled']}


def read(before,after,platform,accounts,clock):
    for row in (before,after):
        require(type(row) is dict and set(row)==OUTER and row['schema']=='cybersand.owner-policy-scope.v1','wrapper schema')
        require(row['requested'] in ('normal','owner_plus_one') and type(row['requested_environment']) is str,'requested policy')
        require(integer(row['loop_scope_serial'],1) and type(row['binding_available']) is bool
                and type(row['instance_available']) is bool and type(row['native']) is dict,'wrapper scalar types')
    require(all(before[k]==after[k] for k in ('schema','requested','requested_environment','loop_scope_serial','binding_available','instance_available')),'scope changed during work')
    require(before['phase']=='running' and after['phase']=='finished','scope did not finish before joined result')
    requested=before['requested']
    require((before['requested_environment']=='owner_plus_one')==(requested=='owner_plus_one'),'environment/effective request mismatch')
    require(after['effective']=='normal','restoration unresolved')
    receipt={'requested':requested,'scope_serial':before['loop_scope_serial'],'supported':platform=='Windows',
             'policy_applied':False,'complete_measured_work_covered':False,'restoration_verified':False}
    observed = read_account_policy(accounts,platform) if platform=='Windows' or accounts[0].get('schema')=='cybersand.native-owner-thread-accounting.v3' else {"available":False}
    receipt['observed_policy']=observed
    if requested=='normal':
        require(not observed['available'] or observed['relative_priority']==0,'normal arm has non-normal actual owner priority')
        require(before['effective']=='normal' and before['instance_available'] is False
                and before['native']==after['native']=={},'normal arm constructed or changed owner scope')
        return receipt
    require(before['binding_available'] is True and before['instance_available'] is True,'requested binding unavailable')
    a,b=before['native'],after['native']
    native_shape(a);native_shape(b)
    require(all(n['binding_identity_checked'] and n['binding_identity_valid'] and n['godot_caller_id']>0
                and n['godot_main_id']>0 and n['godot_caller_id']!=n['godot_main_id']
                and not n['main_thread_refused'] and not n['reenter_refused'] and not n['binding_refusal'] for n in (a,b)),
            'owner was not independently distinct from Main')
    require(a['enter_attempted'] and b['enter_attempted'],'native scope entry was not attempted')
    require(a['enter_calls']==b['enter_calls']==1 and a['finish_calls']==0 and b['finish_calls']==1,'scope lifetime counts')
    require(all(a[k]==b[k] for k in ('process_id','thread_id','thread_creation_filetime','godot_caller_id','godot_main_id')),'scope owner identity changed')
    zero_policy={k:False for k in PBOOL}|{k:0 for k in PINT}
    if platform=='Linux':
        allowed_bool={'enter_attempted','binding_identity_checked','binding_identity_valid'}
        allowed_counts={'enter_calls','finish_calls','godot_caller_id','godot_main_id'}
        require(all(all(n[k] is (k in allowed_bool) for k in BOOL)
                    and all(n[k]==0 for k in COUNTERS-allowed_counts)
                    and all(n[k]==zero_policy for k in POLICIES)
                    and not n['identity_operation'] for n in (a,b)),
                'Linux inapplicable receipt contains Windows state')
        require(before['effective']=='normal' and all(n['supported'] is False and n['phase']=='inapplicable'
                and n['reason']=='windows_only' and not n['entered'] and not n['active'] and not n['apply_called']
                and not n['restore_called'] and not n['restore_required'] and not n['handle_open'] for n in (a,b)),
                'Linux policy changed scheduling')
        return receipt
    require(platform=='Windows' and before['effective']=='owner_plus_one','Windows policy not active')
    require(observed['available'] and observed['relative_priority']==1
            and observed['process_priority_class']==b['before']['process_priority_class']
            and observed['dynamic_boost_disabled']==b['before']['dynamic_boost_disabled'],
            'actual measured owner scheduling differs from scope')
    require(a['phase']=='active' and b['phase']=='restored','actual native scope phases')
    require(all(a[k] is False for k in ('restore_succeeded','relative_priority_restored','restore_verified','handle_closed'))
            and all(a[k]==0 for k in ('finish_thread_id','close_attempts','destructor_restore_attempts',
                                     'restore_begin_qpc','restore_end_qpc','exit_code'))
            and all(a[k]==zero_policy for k in ('before_restore','restored','last_restore_failure')),
            'active scope contains impossible future restoration state')
    require(b['exit_code']==259 and b['last_restore_failure']==zero_policy,
            'healthy restoration contains terminal/failure history')
    require(a['active'] and a['restore_required'] and a['handle_open'] and not a['handle_closed']
            and not b['active'] and not b['restore_required'] and not b['handle_open'] and b['handle_closed']
            and b['relative_priority_restored'] and b['restore_verified'],'actual native scope restoration')
    require(all(n['supported'] and n['entered'] and n['apply_called'] and n['apply_succeeded']
                and n['qpc_frequency_valid'] and not n['thread_terminated'] and not n['policy_interference']
                and not n['finish_on_other_thread'] and not n['reason'] and not n['identity_operation']
                and all(n[k]==0 for k in ERRORS) for n in (a,b)),'failed/interfered native scope')
    require(not a['restore_called'] and b['restore_called'] and b['restore_succeeded']
            and a['restore_attempts']==0 and b['restore_attempts']==1 and b['close_attempts']==1
            and b['destructor_restore_attempts']==0,'normal explicit restoration path')
    require(all(a[k]==b[k] for k in ('before','applied','qpc_frequency','apply_begin_qpc','apply_end_qpc')),'entry witness changed')
    require(all(account['valid'] and account['process_id']==a['process_id'] and account['thread_id']==a['thread_id'] for account in accounts)
            and b['finish_thread_id']==a['thread_id'] and a['thread_creation_filetime']>0,'scope/account actual owner mismatch')
    snapshots=[b[k] for k in ('before','applied','before_restore','restored')]
    require(all(p['valid'] and p['priority_valid'] and p['process_class_valid'] and p['boost_valid'] and p['clock_valid']
                and p['begin_qpc']>0 and p['end_qpc']>=p['begin_qpc']
                and p['priority_error']==p['process_class_error']==p['boost_error']==0 for p in snapshots),'actual policy query refusal')
    require([p['relative_priority'] for p in snapshots]==[0,1,1,0],'actual priority intervention/restoration')
    require(len({(p['process_priority_class'],p['dynamic_boost_disabled']) for p in snapshots})==1
            and snapshots[0]['process_priority_class'] in (0x20,0x4000,0x8000),'process class/boost policy changed')
    require(0<b['before']['begin_qpc']<=b['before']['end_qpc']<=b['apply_begin_qpc']
            <=b['applied']['begin_qpc']<=b['applied']['end_qpc']<=b['apply_end_qpc']
            <=b['before_restore']['begin_qpc']<=b['before_restore']['end_qpc']<=b['restore_begin_qpc']
            <=b['restored']['begin_qpc']<=b['restored']['end_qpc']<=b['restore_end_qpc'],'actual policy QPC ordering')
    require(type(clock) is dict and clock.get('available') is True and clock['frequency']==b['qpc_frequency'],'paired native clock witness absent')
    require(b['apply_end_qpc']<=clock['measured_native_begin_qpc_bounds'][0]
            and b['restore_begin_qpc']>=clock['measured_native_end_qpc_bounds'][1],
            'policy does not provably cover every measured native tick')
    receipt.update(policy_applied=True,complete_measured_work_covered=True,restoration_verified=True,
                   process_id=b['process_id'],thread_id=b['thread_id'],thread_creation_filetime=b['thread_creation_filetime'],
                   priority_before=0,priority_active=1,priority_restored=0,
                   process_priority_class=b['before']['process_priority_class'],
                   dynamic_boost_disabled=b['before']['dynamic_boost_disabled'],
                   policy_qpc_bounds=[b['apply_end_qpc'],b['restore_begin_qpc']],
                   exposure_upper_seconds=(b['restore_end_qpc']-b['apply_begin_qpc'])/b['qpc_frequency'])
    return receipt
