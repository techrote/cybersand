"""Re-read the actual source-dependent Reciprocal build and native execution."""
from pathlib import Path, PurePosixPath
import argparse, hashlib, json, subprocess, sys, tempfile, zipfile

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('repository','build-archive','execution-archive','output'):
        p.add_argument('--'+n,type=Path,required=True)
    for n in ('source','build-digest','execution-digest'):
        p.add_argument('--'+n,required=True)
    for n in ('run-id','build-artifact-id','execution-artifact-id'):
        p.add_argument('--'+n,type=int,required=True)
    p.add_argument('--build-prefix',default='')
    p.add_argument('--execution-prefix',default='')
    a=p.parse_args();root=a.repository.resolve()
    sys.path.insert(0,str(root/'tools/material_convergence'))
    import reciprocal_renewal as reader
    sha=lambda b:hashlib.sha256(b).hexdigest()
    rel='tools/material_convergence/reciprocal_renewal.py'
    assert (root/rel).read_bytes()==subprocess.check_output(['git','show',a.source+':'+rel],cwd=root)
    assert sha(a.build_archive.read_bytes())==a.build_digest
    assert sha(a.execution_archive.read_bytes())==a.execution_digest
    with tempfile.TemporaryDirectory(prefix='reciprocal008-',dir=a.build_archive.parent) as scratch:
        scratch=Path(scratch);roots={}
        for name,archive in [('build',a.build_archive),('execution',a.execution_archive)]:
            directory=scratch/name;directory.mkdir()
            with zipfile.ZipFile(archive) as z:
                names=z.namelist()
                assert len(names)==len(set(names)) and all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names)
                z.extractall(directory)
            relative=a.build_prefix if name=='build' else a.execution_prefix
            assert not PurePosixPath(relative).is_absolute() and '..' not in PurePosixPath(relative).parts
            roots[name]=directory/relative
        result=reader.verify(a.source,roots['build'],roots['execution'])
        assert result['build_context']['run_id']==result['execution_context']['run_id']==a.run_id
        assert result['build_context']['run_attempt']==result['execution_context']['run_attempt']==1
        assert result['build_context']['workflow']==reader.MEGAFLORA_WORKFLOW
        manifest=json.loads((roots['build']/reader.MANIFEST).read_text())
        execution=json.loads((roots['execution']/reader.EXECUTION).read_text())
        result['cli_payload']='ephemeral independent extraction; identify delivered bytes using cli_payload_relative and the authenticated build inventory'
        result['independent_input_count']=len(manifest['source_inputs_sha256'])+len(manifest['build_inputs_sha256'])
        result['actual_native_test_processes']=len(execution['tests'])
        result['actual_repeated_cli_processes']=len(execution['cli_runs'])
        result['retained_executables_rehashed']=len(manifest['files'])
        result['retained_linked_objects_rehashed']=len(manifest['object_files'])
        result['artifact_custody']=[
            {'role':'source-build','run_id':a.run_id,'run_attempt':1,'artifact_id':a.build_artifact_id,'sha256':a.build_digest,'bytes':a.build_archive.stat().st_size},
            {'role':'actual-platform-execution','run_id':a.run_id,'run_attempt':1,'artifact_id':a.execution_artifact_id,'sha256':a.execution_digest,'bytes':a.execution_archive.stat().st_size},
        ]
        result['native_execution_repeated_by_reader']=False
        result['reviewer_sha256']=sha(Path(__file__).read_bytes())
    assert not a.output.exists();a.output.write_text(json.dumps(result,indent=2)+'\n')
    print(result['status'],result['platform'],result['actual_native_test_processes'],result['actual_repeated_cli_processes'],result['retained_executables_rehashed'])

if __name__=='__main__':main()
