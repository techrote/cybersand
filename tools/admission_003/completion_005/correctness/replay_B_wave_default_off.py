#!/usr/bin/env python3
"""Reconcile actual B dated Wave execution without relabelling its failure."""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path, PurePosixPath
import stat
import sys
import types
import zipfile

import join_927_scientific_evidence as prior

SOURCE='cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE='907bb921f42375afae6b2b909019b5682c7a3ecc'
RUN=48432084494
JOB=148761093096
ARTIFACT=16349030859
OUTER_BYTES=1221411
OUTER_SHA='79f52c513c6c2c4eb622d29549b5204328a08221bdb5459806e649c8af880a25'
AUTH_SOURCE='ecb45d4a72bd5f0a914d5271038c37589d5fe016'
B_JOIN_SHA='37d98269c4ebb1c9437ecf8e4abc4ddea0a2dccaf07d4b6c87519b3ab356c273'
require,sha,git=prior.require,prior.sha,prior.git

OBSERVED_DIFFERENCES = [
    {'process_index':2,'arm':'baseline','Q':4,'B':3},
    {'process_index':3,'arm':'candidate','Q':4,'B':3},
    {'process_index':19,'arm':'baseline','Q':4,'B':3},
    {'process_index':34,'arm':'baseline','Q':4,'B':3},
]


def differences(left,right,path=''):
    """Retain every differing protected field; never normalize an observation."""
    if type(left) is not type(right):
        return [{'path':path,'Q':left,'B':right}]
    if isinstance(left,dict):
        require(set(left)==set(right),'Protected field population differs: '+path)
        return [row for key in sorted(left) for row in differences(left[key],right[key],path+'.'+key if path else key)]
    if isinstance(left,list):
        require(len(left)==len(right),'Protected list population differs: '+path)
        return [row for index,(a,b) in enumerate(zip(left,right,strict=True))
                for row in differences(a,b,path+f'[{index}]')]
    return [] if left==right else [{'path':path,'Q':left,'B':right}]


def reconcile(rows,q_rows,metadata,expected,original):
    # The stronger historical check remains literally unchanged and rejecting.
    prior.verify_results(q_rows,expected,metadata)
    try:
        prior.verify_results(rows,expected,metadata)
    except ValueError as error:
        strict={'status':'FAIL','error':str(error),'reader_unchanged':True}
    else:
        raise ValueError('Expected stronger historical auxiliary equality refusal disappeared')
    require(len(rows)==len(q_rows)==48,'Original process population differs')
    checks=[]; actual_differences=[]
    for index,(row,qrow) in enumerate(zip(rows,q_rows,strict=True)):
        require(row['status']=='PASS' and row['returncode']==0 and row['error']==''
                and row['result']==json.loads(row['stdout']),'Original process outcome differs')
        require(row['arm']==qrow['arm'] and row['configuration']==qrow['configuration'],
                'Original configuration or process order differs')
        require(row['executable_sha256']==metadata['executables'][row['arm']]['sha256'],
                'Original executable differs')
        # Execute the actual original validator and comparison functions, with
        # no altered tolerances, field lists, fingerprints or worker policy.
        original.validate_row(row['result'],row['configuration'])
        original.validate_row(qrow['result'],qrow['configuration'])
        original.compare_pair(qrow['result'],row['result'])
        left,right=prior.original.protected(qrow['result']),prior.original.protected(row['result'])
        delta=differences(left,right)
        for entry in delta:
            require(entry['path']=='workers_observed','Non-utilization protected field differs')
            actual_differences.append({'process_index':index,'arm':row['arm'],'Q':entry['Q'],'B':entry['B']})
        checks.append({'process_index':index,'arm':row['arm'],'configuration':row['configuration'],
            'original_row_validator':'PASS','unchanged_original_same_arm_compare_pair':'PASS',
            'Q_full_protected_sha256':sha(prior.encoded(left)),
            'B_full_protected_sha256':sha(prior.encoded(right)),
            'complete_protected_differences':delta})
    require(actual_differences==OBSERVED_DIFFERENCES,'Actual auxiliary difference inventory changed')
    strict['differences']=actual_differences
    return checks,strict

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo',type=Path,required=True)
    parser.add_argument('--archive',type=Path,required=True)
    parser.add_argument('--Q-archive',dest='q_archive',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args();root=args.repo.resolve()
    for module in (prior,prior.original):
        path=prior.DIRECTORY+Path(module.__file__).name
        require(Path(module.__file__).read_bytes()==git(root,'show',AUTH_SOURCE+':'+path),
                'Sealed historical scientific reader changed')
    original_path='tools/wave_mt/run_default_off_pair.py'
    original_bytes=git(root,'show',SOURCE+':'+original_path)
    require(original_bytes==git(root,'show',prior.original.Q+':'+original_path),
            'Original dated comparator changed')
    sys.path.insert(0,str(root/'tools/ci'))
    original=types.ModuleType('unchanged_original_B_wave_reader')
    original.__file__=str(root/original_path)
    exec(compile(original_bytes,original.__file__,'exec'),original.__dict__)
    require(git(root,'rev-parse',SOURCE+'^{tree}').decode().strip()==TREE,'Actual B tree differs')
    approved_raw=git(root,'show',AUTH_SOURCE+':'+prior.DIRECTORY+'B-scientific-application-source-join.json')
    require(sha(approved_raw)==B_JOIN_SHA,'Independently reviewed B applicability join differs')
    approved=json.loads(approved_raw)
    joined=prior.sealed_record(root,'Q-scientific-source-join.json',prior.Q_JOIN_SHA)
    raw=args.archive.read_bytes();require(len(raw)==OUTER_BYTES and sha(raw)==OUTER_SHA,'Actual B original archive differs')
    members=[]
    with zipfile.ZipFile(args.archive) as archive:
        infos=archive.infolist();names=[i.filename for i in infos]
        require(len(names)==len(set(names))==161,'Actual complete B member inventory differs')
        for info in infos:
            p=PurePosixPath(info.filename)
            require(not info.is_dir() and not p.is_absolute() and '..' not in p.parts
                    and '\\' not in info.filename and ':' not in info.filename
                    and not stat.S_ISLNK(info.external_attr>>16) and not info.flag_bits&1,'Unsafe original member')
            data=archive.read(info)
            members.append({'path':info.filename,'bytes':len(data),'sha256':sha(data)})
        meta=json.loads(archive.read('campaign/metadata.json'))
        summary=json.loads(archive.read('campaign/summary.json'))
        require(meta['inputs_before']==meta['inputs_after'],'B actual before/after source differs')
        require(meta['inputs_before']['candidate']['commit']==SOURCE and meta['inputs_before']['candidate']['tree']==TREE
                and meta['inputs_before']['baseline']['commit']==prior.original.BASE,'Actual compared source domain differs')
        inputs={}
        for arm,source in [('baseline',prior.original.BASE),('candidate',SOURCE)]:
            inputs[arm]=prior.original.inventory(root,source,['native/include','native/src'])
            require({p:r['sha256'] for p,r in inputs[arm].items()}==meta['inputs_before'][arm]['files'],'Actual native input population differs')
            require(sha(archive.read('campaign/'+arm))==meta['executables'][arm]['sha256']==meta['executables_after'][arm]
                    ==joined['same_GCC13_binaries'][arm]['sha256'],'Actual B executable differs from reproduced P/Q binary')
        require(meta['executables']==joined['same_GCC13_binaries'],'Actual executable identity population differs')
        for path,digest in meta['inputs_before']['apparatus'].items():
            require(sha(git(root,'show',SOURCE+':'+path))==digest,'Actual apparatus differs from B source')
        require(archive.read('campaign/harness.cpp')==git(root,'show',SOURCE+':native/bench/wave_default_off_pair.cpp'),
                'Actual compiled original harness differs')
        require(meta['status']==summary['status']=='failed' and len(summary['errors'])==24
                and all('policy_hash' in e for e in summary['errors']),'Original dated failure was lost')
        rows=[json.loads(line) for line in archive.read('campaign/runs.jsonl').splitlines()]
        for index,row in enumerate(rows):
            prefix=f'campaign/processes/{index:03d}-{row["arm"]}/'
            process=json.loads(archive.read(prefix+'process.json'))
            require(all(row.get(k)==v for k,v in process.items()),'Original per-process receipt differs')
            require(archive.read(prefix+'stdout.txt')==row['stdout'].encode()
                    and archive.read(prefix+'stderr.txt')==row['stderr'].encode(),'Original stdout/stderr custody differs')
            require(len(row['result']['timing']['tick_ns'])==row['configuration']['ticks']==180
                    and row['timeout_seconds']==process['timeout_seconds'],'Original actual work/deadline population differs')
        q_outer=args.q_archive.read_bytes()
        require(len(q_outer)==joined['original_artifact_custody']['Q']['archive_bytes']
                and sha(q_outer)==joined['original_artifact_custody']['Q']['archive_sha256'],
                'Q reference archive differs')
        with zipfile.ZipFile(args.q_archive) as qzip:
            qmeta=json.loads(qzip.read('campaign/metadata.json'))
            qsummary=json.loads(qzip.read('campaign/summary.json'))
            q_rows=[json.loads(line) for line in qzip.read('campaign/runs.jsonl').splitlines()]
            require(meta['compiler']==qmeta['compiler']
                    and meta['inputs_before']['compiler_sha256']==qmeta['inputs_before']['compiler_sha256']
                    and meta['inputs_before']['apparatus']==qmeta['inputs_before']['apparatus']
                    and summary['errors']==qsummary['errors'],'Original compiler/apparatus/failure population differs')
        protected,strict=reconcile(rows,q_rows,meta,joined['same_arm_protected_results'],original)
        reread=original.reduce_results(rows,48,[])
        require(reread==summary,'Unchanged original reducer did not reproduce actual failure')
    adverse={}
    for name,mutation in [
        ('missing_process',lambda x:x.pop()),
        ('changed_configuration',lambda x:x[0]['configuration'].update(ticks=179)),
        ('changed_original_executable',lambda x:x[0].update(executable_sha256='0'*64)),
        ('changed_original_policy',lambda x:x[0]['result'].update(policy_hash='0'*64)),
        ('unknown_protected_field',lambda x:x[0]['result'].update(unregistered_physics=1)),
        ('changed_observed_participation',lambda x:x[2]['result'].update(workers_observed=2)),
        ('out_of_range_observed_participation',lambda x:x[2]['result'].update(workers_observed=5)),
        ('changed_configured_population',lambda x:x[2]['result'].update(workers_configured=3)),
        ('changed_actual_work',lambda x:x[0]['result'].update(visited_cells_total=x[0]['result']['visited_cells_total']+1)),
        ('changed_checkpoint_physical_hash',lambda x:x[0]['result']['checkpoints']['final'].update(physical_hash='0'*16)),
    ]:
        bad=copy.deepcopy(rows);mutation(bad)
        if name not in ('missing_process','changed_configuration','changed_original_executable'):
            for row in bad:row['stdout']=json.dumps(row['result'])
        try:reconcile(bad,q_rows,meta,joined['same_arm_protected_results'],original)
        except ValueError as e:adverse[name]=str(e)
        else:raise ValueError('Accepted actual-result adverse '+name)
    observation_sources={}
    for path in ('native/include/cybersand/world.hpp','native/src/world.cpp',
                 'native/src/persistent_worker_pool.hpp','native/bench/wave_default_off_pair.cpp'):
        data=git(root,'show',SOURCE+':'+path)
        require(data==git(root,'show',prior.original.Q+':'+path),'Participation implementation changed')
        observation_sources[path]=sha(data)
    report={'schema':'cybersand.completion005.B-wave-executed-reconciliation.v1',
        'status':'Original scientific predicates reproduced; original dated comparison FAIL and stronger auxiliary equality FAIL retained',
        'actual_source':{'commit':SOURCE,'tree':TREE},'run':RUN,'attempt':1,'job':JOB,
        'original_artifact':{'id':ARTIFACT,'bytes':OUTER_BYTES,'sha256':OUTER_SHA,'members':members},
        'actual_original_processes':48,'actual_paired_configurations':24,
        'actual_dated_result':{'status':'failed','errors':summary['errors']},
        'actual_same_arm_original_scientific_predicates':protected,
        'stronger_historical_all_protected_fields_comparison':strict,
        'original_compared_scientific_fields_changed':False,
        'auxiliary_observed_participation_changed':True,
        'original_row_validation_observed_worker_rule':'integer 0 <= workers_observed <= configured workers',
        'original_compare_pair_requires_observed_worker_equality':False,
        'original_comparator_sha256':sha(original_bytes),
        'worker_observation_source_sha256':observation_sources,
        'worker_observation_meaning':'Maximum distinct workers executing real tasks in one dispatch, then maximum across measured ticks. Configuration and all physical/work results remain identical; actual utilization differs in four retained rows. No scheduler trace establishes why those workers claimed the tasks.',
        'only_excluded_host_measurements':['timing','peak_rss_bytes'],
        'actual_binaries':meta['executables'],'actual_compiler':meta['compiler'],
        'actual_compiler_sha256':meta['inputs_before']['compiler_sha256'],
        'actual_native_input_inventory':inputs,'actual_apparatus':meta['inputs_before']['apparatus'],
        'actual_before_after_source_seals_match':True,
        'authenticated_B_applicability':{'publication':AUTH_SOURCE,'sha256':B_JOIN_SHA},
        'owner_authorization':approved['owner_authorization'],'adverse_controls':adverse,
        'historical_evidence_limitations':approved['historical_evidence_limitations'],
        'scientific_scope':'All48 actual same-arm results pass the unchanged original comparison and row validator against authenticated Q. Every protected field outside workers_observed is equal, including all physical/policy/work fields. The four observed-participant differences remain explicit; the unchanged stronger historical equality check remains FAIL. Original24 baseline/candidate policy mismatches remain FAIL. No owner authorization is extended to normalize this auxiliary observation or any result.',
        'production_policy_or_goldens_changed':False,'new_original_dated_pass_claimed':False,
        'rendering_approval':False,'physical_windows_approval':False,'merge_approval':False}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True,allow_nan=False)+'\n')
    print(json.dumps({'status':report['status'],'actual_original_processes':48,'original_failed_pairs':24,
        'source':SOURCE,'sha256':sha(args.output.read_bytes())},indent=2))

if __name__=='__main__':main()
