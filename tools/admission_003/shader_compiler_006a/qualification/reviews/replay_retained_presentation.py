#!/usr/bin/env python3
"""Read a retained original presentation artifact using its unchanged readers."""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import subprocess
import sys
import zipfile

p=argparse.ArgumentParser()
p.add_argument('directory', type=Path)
p.add_argument('--repo', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
a=p.parse_args()
ROOT = a.repo.resolve()
sys.path.insert(0, str(ROOT / 'tools/admission_003/shader_compiler_006a/qualification'))
import run_original_controls as controls
import run_original_presentation as original
from run_original_full_history import validate_child_custody

directory=a.directory.resolve()
custody=json.loads((directory/'ARTIFACT-CUSTODY.json').read_text())
archive=directory/'original-artifact.zip'
sha=lambda data:hashlib.sha256(data).hexdigest()
assert sha(archive.read_bytes())==custody['archive_sha256']==custody['provider']['digest'].removeprefix('sha256:')
assert archive.stat().st_size==custody['provider']['size_in_bytes']
source=custody['provider']['workflow_run']['head_sha']
readback=directory/'reader-inputs'
readback.mkdir(exist_ok=True)
members={r['path']:r for r in custody['members']}
with zipfile.ZipFile(archive) as z:
    assert len(z.namelist())==len(set(z.namelist()))==len(members)
    for info in z.infolist():
        pp=PurePosixPath(info.filename)
        assert not pp.is_absolute() and '..' not in pp.parts and '\\' not in info.filename
        data=z.read(info)
        assert len(data)==members[info.filename]['bytes'] and sha(data)==members[info.filename]['sha256']
        # Readers need original staged source, logs, receipts and cache-before
        # inventories. Cached binary programs remain verbatim in the sealed ZIP.
        if '/profiles/' in info.filename or '/.godot/' in info.filename:
            continue
        target=readback/pp
        target.parent.mkdir(parents=True,exist_ok=True)
        target.write_bytes(data)
report=json.loads((readback/'original/original-presentation.json').read_text())
assert report['source']['source']==source if 'source' in report['source'] else report['source']['commit']==source
for name,row in report['observer_inputs'].items():
    expected=subprocess.check_output(['git','-C',str(ROOT),'show',source+':'+name])
    digest=row['sha256'] if isinstance(row,dict) else row
    assert sha(expected)==digest, name
    # Mutable review prose is authenticated at the tested commit. Executable
    # readers must additionally be identical to the local code being replayed.
    if name.endswith('.py'):
        assert (ROOT/name).read_bytes()==expected,name
result=original.validate_original(readback/'original/original',report['family'],source)
assert result==report['readback']
tree=subprocess.check_output(['git','-C',str(ROOT),'rev-parse',source+'^{tree}']).decode().strip()
cache=validate_child_custody(readback/'original/child-observations',source,tree,len(original.registration(report['family'])))
assert cache==report['cache_custody']
assert report['registered_cases']==original.registration(report['family'])
assert report['status']=='passed' and report['errors']==[] and report['original_exit_code']==0
receipt={'schema':'cybersand.006a.parent-original-presentation-replay.v1','source':source,'tree':tree,'artifact':custody['provider'],'all_members':len(members),'all_member_sha256_and_crc':'passed','unchanged_original_reader':result,'cache_custody':'independently_replayed','reader_script_sha256':sha(Path(__file__).read_bytes()),'status':'passed','scope':'Original numerical population only; no gameplay throughput or full admission claim'}
a.output.write_text(json.dumps(receipt,indent=2,sort_keys=True)+'\n')
print(json.dumps(receipt,indent=2))
