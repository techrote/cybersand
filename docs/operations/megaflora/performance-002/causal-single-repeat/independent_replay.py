"""Audit the one explicitly requested host1 repeat without changing its samples."""
import hashlib,json,pathlib,sys
import review
import review_causal_attempt2 as frozen
import tail_causality as tail
ROOT=pathlib.Path(__file__).resolve().parent
REPO=pathlib.Path('/tmp/cybersand-mrc002/cybersand')
producer=json.loads((ROOT/'producer.json').read_text());artifact=producer['artifact']
assert producer['run_id']==47016308236 and producer['run_attempt']==2 and producer['job_id']==143981004503
assert artifact['name']=='material-convergence-tail-causality-4b442c2cef94cd9b9cfb892ac838e5eaf7965203-47016308236-2-1'
assert artifact['workflow_run']['head_sha']=='4b442c2cef94cd9b9cfb892ac838e5eaf7965203'
assert artifact['workflow_run']['id']==47016308236
assert hashlib.sha256((ROOT/'original.zip').read_bytes()).hexdigest()==artifact['digest'].removeprefix('sha256:')
original=(ROOT/'review_causal.py').read_bytes()
before=b'metadata["workflow"]["GITHUB_RUN_ATTEMPT"] == "1"';after=b'metadata["workflow"]["GITHUB_RUN_ATTEMPT"] == "2"'
assert original.count(before)==1 and original.replace(before,after)==(ROOT/'review_causal_attempt2.py').read_bytes()
maps={role:frozen.source_inputs(REPO,source) for role,source in tail.SOURCES.items()}
observed=frozen.replay(REPO,ROOT/'expanded',1,tail,maps)
assert observed['original_rows']==64 and observed['native_tick_intervals']==8192
prior={'legacy':'2815612f2ae26a5efe6fdd7aafa924c27603fb2dac691929eb674b7330b17404','selected':'f08445866d069a82b159a0768279da5d0db7bec42344f9e8490c3153bc20dd38','outlined':'a975a638e2ace9286f79d91c399680277d92b4a52b4a091394366a6f48b17d2a','miss_outlined':'8a484190b4d346b7830c0138848bb19315171495443dec3d64cb65fb8de22d9f'}
result={'schema':'cybersand.material-convergence.single-causal-repeat-independent.v1','status':'passed','run_id':47016308236,'run_attempt':2,'job_id':143981004503,'artifact':artifact,'observer_source':'4b442c2cef94cd9b9cfb892ac838e5eaf7965203','requested_repeats':1,'observation':observed,'binary_match_to_original_attempt':{role:row['sha256']==prior[role] for role,row in observed['binary_identity'].items()},'review_inputs':json.loads((ROOT/'review-inputs.json').read_text()),'scope':'One naturally allocated host only. No CPU selection or additional rerun. All4 roles,2 original cases,8 repeats and8192 native intervals retained. Original AMD ordinary tail HOLD and every earlier adverse observation remain unchanged.','primary_changed':False,'admission_changed':False,'physical_owner_acceptance':False}
(ROOT/'independent-review.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
print(json.dumps({'status':result['status'],'cpu_models':observed['cpu_models'],'binary_match':result['binary_match_to_original_attempt'],'comparisons':observed['original_reduction']['comparisons']},indent=2))
