"""Read-only authentication of the exact retained rejected c9 raw archive."""
import hashlib, io, json, pathlib, subprocess, sys, tarfile
repo=pathlib.Path(sys.argv[1]).resolve();output=pathlib.Path(sys.argv[2]).resolve()
source='ccf94a165dc2d89ced036ebcf60def33f384160d'
prefix='docs/operations/megaflora/performance-002/outlined-cache-miss-experiment/'
implementation='58186571629d0eba0cd9616b14b04b60921c77a5'
def git(*args):return subprocess.check_output(['git','-C',str(repo),*args])
def sha(data):return hashlib.sha256(data).hexdigest()
assert git('rev-parse','HEAD').decode().strip()==implementation
paths=git('diff-tree','--no-commit-id','--name-only','-r',source).decode().splitlines()
assert len(paths)==7 and all(path.startswith(prefix) for path in paths)
blobs={}
for path in paths:
 data=git('show',source+':'+path);identity=git('rev-parse',source+':'+path).decode().strip()
 assert hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()==identity
 blobs[path]={'git_blob':identity,'bytes':len(data),'sha256':sha(data)}
manifest_bytes=git('show',source+':'+prefix+'archive-manifest.json');manifest=json.loads(manifest_bytes)
raw=git('show',source+':'+prefix+'raw-evidence.tar.gz')
assert len(raw)==manifest['archive']['bytes'] and sha(raw)==manifest['archive']['sha256']
members={}
with tarfile.open(fileobj=io.BytesIO(raw),mode='r:gz') as archive:
 for member in archive:
  if member.isdir():continue
  assert member.isfile() and member.name not in members
  data=archive.extractfile(member).read();expected=manifest['files'][member.name]
  digest=expected if isinstance(expected,str) else expected['sha256'];assert sha(data)==digest
  if isinstance(expected,dict) and 'bytes' in expected:assert len(data)==expected['bytes']
  members[member.name]={'bytes':len(data),'sha256':sha(data)}
assert len(members)==95 and set(members)==set(manifest['files'])
disposition=json.loads(git('show',source+':'+prefix+'disposition.json'))
assert disposition['disposition']=='UNSELECTED_AUXILIARY_EXPERIMENT'
report={'schema':'cybersand.material-closure.historical-c9-byte-review.v1','status':'passed',
 'reviewed_for_implementation':implementation,'historical_evidence_commit':source,
 'historical_evidence_tree':git('rev-parse',source+'^{tree}').decode().strip(),
 'historical_native_source':manifest['source'],'historical_native_public_alias':disposition['public_identical_tree_source'],
 'reviewer_sha256':sha(pathlib.Path(__file__).read_bytes()),'original_archive':manifest['archive'],
 'original_manifest_sha256':sha(manifest_bytes),'verified_git_blobs':blobs,'verified_raw_members':members,
 'native_processes_executed_by_this_review':0,'experiment_selected':False,
 'scope':'Current read-only custody review of the historical seven-file/95-member requirement. No timing or native execution is relabelled as final-source execution; unavailable pre-reset supplements remain invalid.'}
output.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'status':'passed','git_blobs':len(blobs),'raw_members':len(members),'archive_sha256':sha(raw)}))
