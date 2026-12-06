"""Authenticate the actual complete-population registration against frozen Git."""
from pathlib import Path
import argparse,hashlib,json,subprocess,zipfile

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for n in ('repository','archive','output'):p.add_argument('--'+n,type=Path,required=True)
    for n in ('source','archive-digest'):p.add_argument('--'+n,required=True)
    for n in ('run-id','artifact-id'):p.add_argument('--'+n,type=int,required=True)
    a=p.parse_args();sha=lambda b:hashlib.sha256(b).hexdigest()
    git=lambda *args:subprocess.check_output(['git',*args],cwd=a.repository)
    assert sha(a.archive.read_bytes())==a.archive_digest
    with zipfile.ZipFile(a.archive) as z:
        assert sorted(z.namelist())==['provider-policy.json','registration.json']
        policy=json.loads(z.read('provider-policy.json'));record=json.loads(z.read('registration.json'))
        assert policy['status']=='passed' and policy['errors']==[]
        request=git('show',a.source+':.github/megaflora-008-qualification.json')
        assert record['source_commit']==a.source and record['source_tree']==git('rev-parse',a.source+'^{tree}').decode().strip()
        assert int(record['run_id'])==a.run_id and int(record['run_attempt'])==1
        assert sha(request)==record['request_sha256'] and json.loads(request)==record['request']
        r=record['request']
        assert (r['original_requirements'],r['original_mandatory'],r['ordinary_median_floor'],r['ordinary_p99_ceiling'],r['original_largest_forest_candidate_seconds'])==(45,37,.95,1.10,600)
        assert r['disposition']=='Draft/HOLD' and all(r[k] is False for k in ('direction_elision_selected','ordinary_bypass_selected','production_publication_authorised','physical_owner_acceptance'))
        for name,oid in r['implementation_inputs'].items():assert git('rev-parse',a.source+':'+name).decode().strip()==oid
        for name in ('native/include','native/src'):
            assert git('rev-parse',a.source+':'+name)==git('rev-parse',r['selected_predecessor']+':'+name)
    value={'schema':'cybersand.megaflora008.independent-registration-review.v1','status':'passed','source_commit':a.source,'source_tree':record['source_tree'],'run_id':a.run_id,'run_attempt':1,'artifact_id':a.artifact_id,'archive_sha256':a.archive_digest,'archive_bytes':a.archive.stat().st_size,'request_sha256':sha(request),'original_requirements':45,'original_mandatory_requirements':37,'all_registered_product_inputs_authenticated':True,'selected_native_input_identity_retained':True,'qualification_population_results_inferred':False,'production_publication_authorized':False,'physical_owner_acceptance':False}
    assert not a.output.exists();a.output.write_text(json.dumps(value,indent=2)+'\n')
    print(value['status'],a.source)

if __name__=='__main__':main()
