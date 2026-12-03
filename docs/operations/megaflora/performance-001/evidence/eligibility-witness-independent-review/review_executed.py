from pathlib import Path
import hashlib, json, sys
sys.path.insert(0,str(Path('tools/megaflora_performance').resolve()))
import compare, delivery_contract as custody, atlas, review

ROOT=Path('/workspace/scratch/f77d6abb986b/qualification')
BASE=Path('/workspace/scratch/f77d6abb986b/botanical/build')
CONTROL='ce75b9ca4ca5b706ddbaa75a4eeeed30a6789dff'
CANDIDATE='5414ead06a1bb840a42b8e0c155d31f50aa43b89'
native={role:custody.committed_inputs(ROOT,ref) for role,ref in [('control',CONTROL),('candidate',CANDIDATE)]}

def source_check(report,defines):
    assert report['status']=='passed'
    for role,ref in [('control',CONTROL),('candidate',CANDIDATE)]:
        source=report['source_inputs'][role];build=report['builds'][role]
        assert source['commit']==ref and source['dirty'] is False
        assert source['inputs']==native[role]
        assert source['tree']==custody.git(ROOT,'rev-parse',ref+'^{tree}').decode().strip()
        assert source['native_inputs_sha256']==hashlib.sha256(json.dumps(native[role],sort_keys=True).encode()).hexdigest()
        assert build['source']==source and build['flags']==compare.compiler_flags(False,False,defines,False)
        assert build['sanitizers'] is False and all(custody.successful(x) for x in build['processes'])
    assert report['builds']['control']['compiler']==report['builds']['candidate']['compiler']

exact=BASE/'eligibility-witness-oracle';receipt=json.loads((exact/'report.json').read_text())
source_check(receipt,['CYBERSAND_BOTANICAL_ELIGIBILITY_WITNESS','CYBERSAND_VERIFY_BOTANICAL_ELIGIBILITY_WITNESS','CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE'])
comparisons=[]
for item in receipt['comparisons']:
    value=compare.compare_directories(exact/'runs/control'/item['case'],exact/'runs/candidate'/item['case']);assert value['passed'];comparisons.append({'case':item['case'],**value})
workers=[]
for item in receipt['worker_parity']:
    prefix=item['scenario']+'-c'+str(item['chunk_size'])+'-w';a,b=item['workers']
    value=compare.compare_directories(exact/'runs'/item['role']/(prefix+str(a)),exact/'runs'/item['role']/(prefix+str(b)),allow_worker_difference=True);assert value['passed'];workers.append({'case':prefix,'role':item['role'],'workers':item['workers'],**value})
for process in receipt['processes']:
    path=exact/(process['role']+'-'+process['case']+'.log');assert compare.digest(path)==process['log_sha256'] and process['returncode']==0

timed=BASE/'eligibility-witness-scale-abba';original,groups=atlas.matched_report(timed/'report.json')
source_check(original,['CYBERSAND_BOTANICAL_ELIGIBILITY_WITNESS'])
apparatus='native/bench/megaflora_scale.cpp'
assert custody.git(ROOT,'show',CONTROL+':'+apparatus)==custody.git(ROOT,'show',CANDIDATE+':'+apparatus)==custody.git(ROOT,'show',custody.BASE+':'+apparatus)
for group in groups:
    assert group['qualified_comparison'] and [x['role'] for x in group['runs']]==['control','candidate','candidate','control']
    ledgers=[]
    for run in group['runs']:
        name=f"{group['case']}-w{group['workers']}";seq=f"{run['sequence']}-{run['role']}"
        assert compare.digest(timed/(name+'-'+seq+'.log'))==run['process']['log_sha256']
        ledgers.append(review.work_ledger(timed/'runs'/name/seq/group['case']))
    assert all(x==ledgers[0] for x in ledgers[1:])
result={'schema':'cybersand.megaflora-performance.experimental-witness-independent-review.v1','status':'passed-bounded-development-evidence','control':CONTROL,'candidate':CANDIDATE,'default_candidate_changed':False,'exact_source_pairs':comparisons,'worker_pairs':workers,'timing_groups':groups,'reports':{str(p):compare.digest(p) for p in [exact/'report.json',timed/'report.json']},'source_review':'Invocation-local classification equals the original cache predicate for unchanged/no-write nonaquatic kernels: identical eight visible neighbours, hot/chemical set, masks and pair-reaction exclusions; no persistent storage or invalidation rule changes.','limitations':['16+16 quick matrix only; full matrix and sanitized run not established here','Ordinary material retention pending at this review','Local shared development host, not a new hosted/Windows owner result','No promotion or transfer to selected359 candidate']}
Path('build/independent-eligibility-witness-review.json').write_text(json.dumps(result,indent=2)+'\n')
print('Bounded experimental readback PASS',len(comparisons),'source',len(workers),'worker pairs')
for g in groups:print(g['case'],g['workers'],g['speedups']['active']['candidate_over_control'])
