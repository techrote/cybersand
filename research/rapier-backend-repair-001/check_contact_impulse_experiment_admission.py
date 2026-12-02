#!/usr/bin/env python3
"""Positive and deliberate-invalid admission checks for the isolated impulse ledger."""
import argparse
import copy
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import tempfile

HERE=Path(__file__).resolve().parent
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('manifest','workspace','godot','output'):p.add_argument('--'+name,type=Path,required=True)
    p.add_argument('--expected-source',required=True);a=p.parse_args();a.output.mkdir(parents=True,exist_ok=False)
    spec=importlib.util.spec_from_file_location('impulse_admission',HERE/'contact_impulse_experiment_admission.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
    original=json.loads(a.manifest.read_text());before={f.name:sha(f) for f in a.manifest.parent.iterdir() if f.is_file()}
    names=['positive','disguised-production','failed-build','adopted-claim','wrong-source','wrong-tree','boolean-core','boolean-join','wrong-patch','missing-source-file','wrong-baseline','wrong-library-digest','changed-library','wrong-input-blob','disguised-profile']
    rows=[]
    with tempfile.TemporaryDirectory(prefix='contact-ledger-controls-') as td:
        for name in names:
            stage=Path(td)/name;stage.mkdir()
            for f in a.manifest.parent.iterdir():
                if f.is_file() and f.name!='rapier-build.json':
                    try:os.link(f,stage/f.name)
                    except OSError:shutil.copy2(f,stage/f.name)
            value=copy.deepcopy(original);library='godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'
            if name=='disguised-production':value['variant']='production-repair'
            elif name=='failed-build':value['ok']=False
            elif name=='adopted-claim':value['production_adoption']=True
            elif name=='wrong-source':value['source_sha']='0'*40
            elif name=='wrong-tree':value['source_tree']='0'*40
            elif name=='boolean-core':value['core_probe_exit']=False
            elif name=='boolean-join':value['join_regression_exit']=False
            elif name=='wrong-patch':value['patch_applicability']['packages']['rapier2d']['patch_sha256']='0'*64
            elif name=='missing-source-file':value['source_files_sha256']['rapier2d'].pop(next(iter(value['source_files_sha256']['rapier2d'])))
            elif name=='wrong-baseline':value['baseline_manifest_sha256']='0'*64
            elif name=='wrong-library-digest':value['artifacts'][library]='0'*64
            elif name=='changed-library':
                target=stage/library;target.unlink();data=(a.manifest.parent/library).read_bytes();target.write_bytes(bytes([data[0]^1])+data[1:])
            elif name=='wrong-input-blob':value['build_inputs_sha256'][next(iter(value['build_inputs_sha256']))]='0'*64
            elif name=='disguised-profile':value['diagnostic_no_debuginfo']=not value['diagnostic_no_debuginfo']
            path=stage/'rapier-build.json';path.write_text(json.dumps(value)+'\n')
            accepted=False;error=None
            try:m.verify(path,a.expected_source,a.workspace,a.godot);accepted=True
            except Exception as e:error=f'{type(e).__name__}: {e}'
            rows.append({'id':name,'accepted':accepted,'expected_accepted':name=='positive','ok':accepted==(name=='positive'),'error':error})
    unchanged=before=={f.name:sha(f) for f in a.manifest.parent.iterdir() if f.is_file()}
    report={'schema':'contact-ledger-admission-controls/v1','ok':unchanged and all(x['ok'] for x in rows),'source':a.expected_source,
            'original_artifacts_unchanged':unchanged,'manifest_sha256':sha(a.manifest),'admission_source_sha256':sha(HERE/'contact_impulse_experiment_admission.py'),'rows':rows}
    (a.output/'controls.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report,indent=2));return 0 if report['ok'] else 1

if __name__=='__main__':raise SystemExit(main())
