#!/usr/bin/env python3
"""Read a retained original presentation artifact using its unchanged readers."""
import argparse
import hashlib
import importlib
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
# Authenticate every observer input at its actual tested source. Later changes
# to unrelated recovery utilities do not alter a reader. Independently require
# every locally imported repository reader module to match that same source.
controls.modules()
importlib.import_module('probe_foundation_display_split')
reader_modules=[]
for module_name,module in sorted(sys.modules.copy().items()):
    filename=getattr(module,'__file__',None)
    if module_name=='__main__' or not filename:
        continue
    path=Path(filename).resolve()
    if not path.is_relative_to(ROOT) or path.suffix!='.py':
        continue
    name=path.relative_to(ROOT).as_posix()
    expected=subprocess.check_output(['git','-C',str(ROOT),'show',source+':'+name])
    assert path.read_bytes()==expected,name
    reader_modules.append({'path':name,'sha256':sha(expected)})
assert {'run_original_controls','run_original_presentation','run_original_full_history'} <= set(sys.modules)
result=original.validate_original(readback/'original/original',report['family'],source)
assert result==report['readback']
tree=subprocess.check_output(['git','-C',str(ROOT),'rev-parse',source+'^{tree}']).decode().strip()
cache=validate_child_custody(readback/'original/child-observations',source,tree,len(original.registration(report['family'])))
assert cache==report['cache_custody']
assert report['registered_cases']==original.registration(report['family'])
assert report['status']=='passed' and report['errors']==[] and report['original_exit_code']==0
receipt={'schema':'cybersand.006a.parent-original-presentation-replay.v1','source':source,'tree':tree,'artifact':custody['provider'],'all_members':len(members),'all_member_sha256_and_crc':'passed','unchanged_original_reader':result,'source_identical_imported_reader_modules':reader_modules,'cache_custody':'independently_replayed','reader_script_sha256':sha(Path(__file__).read_bytes()),'status':'passed','scope':'Original numerical population only; no gameplay throughput or full admission claim'}
a.output.write_text(json.dumps(receipt,indent=2,sort_keys=True)+'\n')
print(json.dumps(receipt,indent=2))
