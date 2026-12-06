"""Recompute the complete original legacy ordinary population from raw intervals."""
from pathlib import Path, PurePosixPath
import argparse,hashlib,importlib.util,json,subprocess,sys,zipfile

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('repository','archive','output'):p.add_argument('--'+n,type=Path,required=True)
    for n in ('source','archive-digest'):p.add_argument('--'+n,required=True)
    for n in ('run-id','artifact-id'):p.add_argument('--'+n,type=int,required=True)
    a=p.parse_args();root=a.repository.resolve();sys.path.insert(0,str(root/'tools/material_renaissance'))
    import benchmark
    spec=importlib.util.spec_from_file_location('amd_interval_reader',Path(__file__).with_name('reduce-amd-cohort008.py'))
    interval=importlib.util.module_from_spec(spec);spec.loader.exec_module(interval)
    sha=lambda b:hashlib.sha256(b).hexdigest()
    git=lambda ref,n:subprocess.check_output(['git','show',ref+':'+n],cwd=root)
    assert sha(a.archive.read_bytes())==a.archive_digest
    assert (root/'tools/material_renaissance/benchmark.py').read_bytes()==git(a.source,'tools/material_renaissance/benchmark.py')
    with zipfile.ZipFile(a.archive) as z:
        names=z.namelist();expected_names={'candidate-build.log','baseline-build.log','accepted-source.txt','candidate-source.txt','performance.json','performance.runs.jsonl','probe-binaries.sha256'}
        assert len(names)==len(set(names)) and set(names)==expected_names
        report=json.loads(z.read('performance.json'));raw=[json.loads(s) for s in z.read('performance.runs.jsonl').splitlines()]
        assert report['baseline_source']==benchmark.BASELINE_SOURCE==z.read('accepted-source.txt').decode().strip()
        assert report['candidate_source']==a.source==z.read('candidate-source.txt').decode().strip()
        assert report['completed'] is True and report['registered_coverage_complete'] is True
        assert report['compiler_description']=='g++-13 -std=c++20 -O2 -pthread; identical apparatus and accepted/candidate sources'
        assert report['configuration']=={'sizes':[512,1024,2048],'workers':[1,4],'repeats':3,'ticks':128,'sparse_ticks':4096,'warmup':32,'mature_warmup':1024,'seed':807}
        registration=report['registration']
        assert registration['minimum_median_throughput_retention']==.95 and registration['tail_review_ratio']==1.10
        assert registration['required_sizes']==[512,1024,2048] and registration['required_workers']==[1,4] and registration['minimum_repeats']==3
        assert registration['minimum_measured_ticks']==128 and registration['minimum_sparse_ticks']==4096
        assert registration['required_mature_warmup']==1024 and registration['required_unchanged_warmup']==32
        expected=[(scene,side,workers,repeat,role) for scene in benchmark.UNCHANGED+benchmark.NEW for side in (512,1024,2048) for workers in (1,4) for repeat in range(3) for role in ((('baseline','candidate') if repeat%2==0 else ('candidate','baseline')) if scene in benchmark.UNCHANGED else ('candidate',))]
        assert [(r['scene'],r['side'],r['workers'],r['repeat'],r['role']) for r in raw]==expected
        interval.check_intervals(raw,report)
        groups=[benchmark.reduce_group(scene,side,workers,[r for r in raw if (r['scene'],r['side'],r['workers'])==(scene,side,workers)]) for scene in benchmark.UNCHANGED+benchmark.NEW for side in (512,1024,2048) for workers in (1,4)]
        assert groups==report['groups']
        parity=[{'scene':scene,'side':side,'pass':len({r['final_tuple_digest'] for r in raw if r['role']=='candidate' and r['scene']==scene and r['side']==side})==1} for scene in benchmark.UNCHANGED+benchmark.NEW for side in (512,1024,2048)]
        assert parity==report['candidate_worker_parity']
        unchanged=[g for g in groups if g['unchanged_default_workload']]
        hard=all(g['median_throughput_gate_pass'] and g['tuple_identity_pass'] for g in unchanged) and all(p['pass'] for p in parity) and all(g[role]['deterministic_repeat_digests'] for g in groups for role in ('baseline','candidate') if role in g)
        tail=any(g['tail_review_required'] for g in unchanged)
        assert report['mandatory_numeric_and_identity_gates_pass'] is hard and report['tail_review_required'] is tail
        recorded={n:h for h,n in [line.split(None,1) for line in z.read('probe-binaries.sha256').decode().splitlines()]}
        assert recorded['native/bench/material_renaissance.cpp']==sha(git(a.source,'native/bench/material_renaissance.cpp'))
        assert set(recorded)=={'native/bench/material_renaissance.cpp',*(r['path'] for r in report['executables'].values())}
        for row in report['executables'].values():assert recorded[row['path']]==row['sha256']
        assert z.read('candidate-build.log')==z.read('baseline-build.log')==b''
    value={'schema':'cybersand.megaflora008.independent-legacy-ordinary-review.v1','status':'passed' if hard and not tail else 'failed','source_commit':a.source,'control_source':benchmark.BASELINE_SOURCE,'run_id':a.run_id,'run_attempt':1,'artifact_id':a.artifact_id,'archive_sha256':a.archive_digest,'archive_bytes':a.archive.stat().st_size,'hardware':report['hardware'],'configuration':report['configuration'],'native_processes':len(raw),'raw_intervals':sum(len(r['tick_ms']) for r in raw),'minimum_median_retention':.95,'tail_ratio_ceiling':1.10,'minimum_observed_retention':min(g['throughput_retention'] for g in unchanged),'maximum_observed_p95_ratio':max(g['p95_tail_ratio'] for g in unchanged),'maximum_observed_p99_ratio':max(g['p99_tail_ratio'] for g in unchanged),'groups':groups,'worker_parity':parity,'all_raw_intervals_nearest_rank_percentiles_sums_and_tuples_independently_reduced':True,'producer_summary_reproduced':True,'actual_executable_bytes_retained':False,'actual_executable_bytes_independently_rehashed':False,'executable_identity_scope':'Producer source/build/execution receipts and reported executable SHA256; original artifact does not retain executable bytes. The separately required actual AMD cohort retains both executables and full staged sources.','native_execution_repeated_by_reader':False,'physical_owner_acceptance':False}
    assert not a.output.exists();a.output.write_text(json.dumps(value,indent=2)+'\n')
    print(value['status'],value['native_processes'],value['raw_intervals'],value['minimum_observed_retention'],value['maximum_observed_p99_ratio'])

if __name__=='__main__':main()
