"""Read the unchanged immediate-sample residency population and actual bytes."""
from pathlib import Path, PurePosixPath
import argparse, hashlib, json, statistics, subprocess, sys, zipfile

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('repository','archive','output'):p.add_argument('--'+n,type=Path,required=True)
    for n in ('source','archive-digest'):p.add_argument('--'+n,required=True)
    for n in ('run-id','artifact-id'):p.add_argument('--'+n,type=int,required=True)
    a=p.parse_args();root=a.repository.resolve()
    sys.path.insert(0,str(root/'tools/material_convergence'))
    import scientific_replay_008 as original
    sha=lambda b:hashlib.sha256(b).hexdigest()
    git=lambda ref,n:subprocess.check_output(['git','show',ref+':'+n],cwd=root)
    tree=lambda ref:subprocess.check_output(['git','rev-parse',ref+'^{tree}'],cwd=root).decode().strip()
    assert sha(a.archive.read_bytes())==a.archive_digest
    with zipfile.ZipFile(a.archive) as z:
        names=z.namelist();prefix='residency/'
        assert len(names)==len(set(names)) and all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names)
        read=lambda n:json.loads(z.read(prefix+n))
        report=read('replay.json');result=report['result'];apparatus=report['observer_commit']
        assert report['status']=='passed' and report['phase']=='residency' and report['protocol']==original.PROTOCOL
        assert report['source_commit']==a.source and report['source_tree']==tree(a.source) and report['observer_tree']==tree(apparatus)
        assert int(report['run_id'])==a.run_id and int(report['run_attempt'])==1 and report['original_admission_changed'] is False
        assert (root/'tools/material_convergence/scientific_replay_008.py').read_bytes()==git(apparatus,'tools/material_convergence/scientific_replay_008.py')
        for n,h in report['execution_inputs'].items():assert sha(git(apparatus,n))==h
        request=git(apparatus,'.github/megaflora-008-supplements.json')
        assert sha(request)==report['request_sha256'] and json.loads(request)['candidate_ref']==a.source
        inventory=read('replay-inventory.json')
        actual={n[len(prefix):] for n in names if n.startswith(prefix) and n!=prefix+'replay-inventory.json'}
        assert set(inventory)==actual
        for n,r in inventory.items():
            raw=z.read(prefix+n);assert len(raw)==r['bytes'] and sha(raw)==r['sha256']
        custody=read('source-build-custody.json');sources,builds=custody['source_inputs'],custody['builds']
        app='native/bench/botanical_process_residency.cpp'
        raw_app=git(apparatus,'tools/material_convergence/probes/botanical_process_residency.cpp')
        assert sources['apparatus_path']==app and sources['apparatus_sha256']==sha(raw_app)
        binaries={}
        for role,ref in [('control',original.EAGER),('candidate',a.source)]:
            source,build=sources[role],builds[role];inputs=original.custody.committed_inputs(root,ref)
            assert source['commit']==ref and source['tree']==tree(ref) and source['dirty'] is False and source['inputs']==inputs
            assert source['native_inputs_sha256']==sha(json.dumps(inputs,sort_keys=True).encode())
            for n,h in inputs.items():assert sha(z.read(prefix+'build-inputs/sources/'+role+'/'+n))==h
            assert z.read(prefix+'build-inputs/sources/'+role+'/'+app)==raw_app
            assert build['source']==source and build['apparatus']==app and build['apparatus_sha256']==sha(raw_app)
            assert build['flags']==original.compare.compiler_flags(False,False,[]) and build['sanitizers'] is False and '13.' in build['compiler'].splitlines()[0]
            bp='build-inputs/build/'+role+'/'
            assert read(bp+'build.json')==build and sha(z.read(prefix+bp+'residency'))==build['binary_sha256']
            processes=build['processes'];assert len(processes)==5
            binary=processes[-1]['command'][-1];binaries[role]=binary;destination=str(PurePosixPath(binary).parent)
            objects=[destination+'/'+n+'.o' for n in original.compare.CORE]
            expected=[['g++-13',*build['flags'],'-c','native/src/'+n+'.cpp','-o',obj] for n,obj in zip(original.compare.CORE,objects)]
            expected.append(['g++-13',*build['flags'],app,*objects,'-o',binary])
            assert [r['command'] for r in processes]==expected
            for r in processes:
                assert r['returncode']==0 and not r.get('timed_out') and r['timeout_seconds']==1800
                assert sha(z.read(prefix+bp+PurePosixPath(r['log']).name))==r['log_sha256']
        assert builds['control']['compiler']==builds['candidate']['compiler']
        expected=[(c,s,r,g,b,w) for c,g,b,w in original.COHORTS for s,r in enumerate(original.ORDER,1)]
        assert [(r['cohort'],r['sequence'],r['role'],r['world_lifetimes']) for r in result['runs']]==[(c,s,r,g) for c,s,r,g,b,w in expected]
        affinity=result['host_affinity'];assert len(affinity)==len(set(affinity))==4
        populations={};worlds=0;retired=[]
        for run,(cohort,sequence,role,generations,botanical,workers) in zip(result['runs'],expected):
            stem=f'{cohort}-{sequence:02d}-{role}';process=run['process']
            assert process['command']==['taskset','-c',','.join(map(str,affinity)),binaries[role],str(generations),str(botanical),str(workers)]
            assert process['returncode']==0 and process['exit_kind']=='natural' and process['wall_timeout_seconds']==600
            assert read(stem+'/process.json')==process
            for name in ('stdout.log','stderr.log'):
                data=z.read(prefix+stem+'/'+name);assert len(data)==process[name]['bytes'] and sha(data)==process[name]['sha256']
            assert z.read(prefix+stem+'/stderr.log')==b''
            rows=[json.loads(s) for s in z.read(prefix+stem+'/stdout.log').splitlines()]
            original.validate_residency_rows(rows,generations,botanical,workers)
            assert sha(z.read(prefix+stem+'/stdout.log'))==run['raw_sha256']
            populations.setdefault(cohort,[]).append((role,rows))
            for row in rows:
                if row['phase']=='world-destroyed':
                    worlds+=1;retired.append({'process':stem,'generation':row['generation'],'process_threads':row['process_threads'],'malloc_mapped_bytes':row['malloc_mapped_bytes']})
        assert worlds==result['world_lifetimes']==112 and result['process_watchdog_seconds']==600
        cohorts={}
        for cohort,observations in populations.items():
            reference=[(r['phase'],r['generation'],r['physical_hash']) for r in observations[0][1]]
            assert all([(r['phase'],r['generation'],r['physical_hash']) for r in rows]==reference for _,rows in observations)
            rss={}
            for phase in ('ordinary-resident','botanical-resident'):
                medians={role:statistics.median(r['rss_bytes'] for actual,rows in observations if actual==role for r in rows if r['phase']==phase) for role in ('control','candidate')}
                rss[phase]={'median_process_rss_bytes':medians,'control_minus_candidate_rss_bytes':medians['control']-medians['candidate']}
            cohorts[cohort]={'all_physical_hashes_equal':True,'rss':rss}
        assert cohorts==result['cohorts']
    value={'schema':'cybersand.megaflora008.independent-original-residency-review.v1','status':'passed','source_commit':a.source,'source_tree':tree(a.source),'apparatus_commit':apparatus,'run_id':a.run_id,'run_attempt':1,'artifact_id':a.artifact_id,'archive_sha256':a.archive_digest,'archive_bytes':a.archive.stat().st_size,'world_lifetimes':worlds,'actual_processes':len(expected),'all_source_binary_command_log_and_inventory_custody_verified':True,'cohorts':cohorts,'retirement_observations':retired,'historical_immediate_sample_failures_erased':False,'native_execution_repeated_by_reader':False,'physical_owner_acceptance':False}
    assert not a.output.exists();a.output.write_text(json.dumps(value,indent=2)+'\n')
    print(value['status'],worlds,'World lifetimes; all 8 original immediate-sample processes independently reduced')

if __name__=='__main__':main()
