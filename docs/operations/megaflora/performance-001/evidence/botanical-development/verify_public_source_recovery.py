#!/usr/bin/env python3
"""Verify every retained native input without needing private specialist commits."""
import gzip,hashlib,io,json,pathlib,shutil,subprocess,tarfile,tempfile
evidence=pathlib.Path(__file__).resolve().parent
root=pathlib.Path(subprocess.check_output(['git','rev-parse','--show-toplevel'],cwd=evidence,text=True).strip())
manifest=json.loads((evidence/'manifest.json').read_text())
baseline=manifest['baseline']
archive=subprocess.check_output(['git','archive',baseline,'native'],cwd=root)
results={}
with tempfile.TemporaryDirectory(prefix='megaflora-native-recovery-') as temporary:
 scratch=pathlib.Path(temporary);base=scratch/'original';base.mkdir()
 with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
  tar.extractall(base,filter='data')
 for name,spec in manifest['sources'].items():
  destination=scratch/name;shutil.copytree(base,destination)
  patch=evidence/spec['native_patch']
  data=patch.read_bytes()
  if hashlib.sha256(data).hexdigest()!=spec['native_patch_sha256']:raise RuntimeError('patch binding changed')
  if spec.get('native_patch_encoding')=='gzip':data=gzip.decompress(data)
  if hashlib.sha256(data).hexdigest()!=spec['native_patch_original_sha256']:raise RuntimeError('original patch binding changed')
  if data:
   subprocess.run(['git','apply','-'],input=data,cwd=destination,check=True,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
  for path,override in spec['native_overrides'].items():
   target=destination/path;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes((evidence/override).read_bytes())
  inputs=json.loads((evidence/spec['build_inputs']).read_text())
  for path,digest in inputs['inputs'].items():
   if hashlib.sha256((destination/path).read_bytes()).hexdigest()!=digest:
    raise RuntimeError(f'Native source recovery failed: {name} {path}')
  if 'target' in inputs:
   if hashlib.sha256((destination/inputs['target']).read_bytes()).hexdigest()!=inputs['target_sha256']:
    raise RuntimeError(f'Target source recovery failed: {name}')
  results[name]={'native_inputs_verified':len(inputs['inputs']),'source_patch_verified':True,
    'target_source_verified':'target' in inputs}
report={'scope':'Source-only recovery verification; no compiler or timing claim','public_base':baseline,'variants':results,'all_pass':True}
(evidence/'public-source-recovery.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report,indent=2))
