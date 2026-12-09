"""Reread the three original archives through the unchanged historical reader."""
import hashlib,json,pathlib,subprocess,sys
root=pathlib.Path(__file__).resolve().parent;sys.path.insert(0,str(root/'readers'))
import review,review_causal
observer=pathlib.Path('/workspace/scratch/53dd52080383/material-historical-causal-observer')
assert review_causal.git(observer,'rev-parse','HEAD').decode().strip()==review_causal.OBSERVER
subprocess.run(['git','-C',str(observer),'diff','--exit-code','HEAD'],check=True)
metadata=json.loads((root/'current-api-metadata.json').read_text())
tail=review.private_module('unchanged_original_tail_observer',observer/'tools/material_convergence/tail_causality.py')
maps={role:review_causal.source_inputs(observer,source) for role,source in tail.SOURCES.items()}
results=[];inventories={}
for replica,expected in review_causal.PRODUCERS.items():
 artifact=next(x for x in metadata['artifacts']['artifacts'] if x['id']==expected['id'])
 job=next(x for x in metadata['jobs']['jobs'] if x['id']==expected['job'])
 assert artifact['size_in_bytes']==expected['bytes'] and artifact['digest']=='sha256:'+expected['sha256'] and not artifact['expired']
 assert artifact['workflow_run']['id']==review_causal.RUN and artifact['workflow_run']['head_sha']==review_causal.OBSERVER
 assert artifact['name']==f'material-convergence-tail-causality-{review_causal.OBSERVER}-{review_causal.RUN}-1-{replica}'
 assert job['head_sha']==review_causal.OBSERVER and job['run_attempt']==1 and job['run_id']==review_causal.RUN
 assert job['status']=='completed' and job['conclusion']=='success' and job['name']==f'Collect unchanged ordinary-tail evidence on host {replica}'
 archive=root/(str(expected['id'])+'.zip')
 assert archive.stat().st_size==expected['bytes'] and review.sha(archive)==expected['sha256']
 destination=root/f'expanded-{replica}';assert not destination.exists()
 inventory=review.extract_and_inventory(archive,destination);assert len(inventory)==609
 result=review_causal.replay(observer,destination,replica,tail,maps)
 result['original_artifact']=expected;result['producer_runner_id']=job['runner_id']
 results.append(result);inventories[str(expected['id'])]=inventory
 assert review.sha(archive)==expected['sha256']
 print('REPLAYED',replica,len(inventory),result['original_rows'],result['native_tick_intervals'],flush=True)
assert sum(x['original_rows'] for x in results)==192 and sum(x['native_tick_intervals'] for x in results)==24576
assert all(len({r['binary_identity'][role]['sha256'] for r in results})==1 for role in tail.ROLES)
report={'schema':'cybersand.material-closure.historical-causal-reread.v1','status':'passed',
 'reviewed_for_implementation':'58186571629d0eba0cd9616b14b04b60921c77a5','selected_historical_source':review.SOURCE,
 'historical_observer_source':review_causal.OBSERVER,'original_run':review_causal.RUN,'original_attempt':1,
 'historical_reader_commit':'8202739cd66700c52b056abf72d2d661f82c366c','replicas':results,
 'original_rows':192,'original_native_intervals':24576,'original_raw_members':1827,
 'reader_inputs':{p.name:review.sha(p) for p in [root/'readers/review.py',root/'readers/review_causal.py',root/'replay_existing.py',observer/'tools/material_convergence/tail_causality.py']},
 'new_native_executions':0,'amd_hosts':0,'runtime_publication':False,
 'scope':'Fresh byte/reduction review of the exact historical three-host experiment. No old measurement is relabelled as581865 execution; no AMD admission or botanical performance selection follows.'}
(root/'reread.json').write_text(json.dumps(report,indent=2)+'\n');(root/'inventories.json').write_text(json.dumps(inventories,indent=2)+'\n')
print('PASS: 192 historical processes; 24576 original intervals; 1827 raw members; zero new native executions',flush=True)
