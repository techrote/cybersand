"""Admission for the isolated completed-contact experiment only.

This is not imported by production runtime admission.
"""
import hashlib
import json
from pathlib import Path
import subprocess

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
VARIANT='experimental-completed-contact-impulses'
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def require(ok,message):
    if not ok:raise ValueError(message)

def verify(manifest_path,source,workspace,engine):
    m=json.loads(Path(manifest_path).read_text())
    require(m['schema']=='rapier-completed-contact-experiment-build/v1' and m['variant']==VARIANT,'Wrong explicit experimental variant')
    require(m['ok'] is True and m['production_adoption'] is False,'Unqualified or disguised experiment')
    require(m['source_sha']==source and m['source_tree']==subprocess.check_output(['git','rev-parse',source+'^{tree}'],cwd=ROOT,text=True).strip(),'Wrong experiment source/tree')
    for gate in ('join_regression_exit','core_probe_exit'):
        require(type(m[gate]) is int and m[gate]==0,'Experimental gate missing/failed '+gate)
    require(type(m['diagnostic_no_debuginfo']) is bool and type(m['compiler_jobs']) is int and m['compiler_jobs'] in (1,2),'Untyped compiler profile')
    release=dict(m['build_inputs']['release_overrides'])
    if m['diagnostic_no_debuginfo']:release['CARGO_PROFILE_RELEASE_DEBUG']='0'
    require(m['actual_release_overrides']==release,'Undeclared compiler profile difference')
    for name,value in m['build_inputs_sha256'].items():
        require(not Path(name).is_absolute() and '..' not in Path(name).parts,'Unsafe source path')
        data=subprocess.check_output(['git','show',source+':'+name],cwd=ROOT)
        require(hashlib.sha256(data).hexdigest()==value,'Input Git blob mismatch '+name)
    app=json.loads(subprocess.check_output(['git','show',source+':research/rapier-backend-repair-001/experimental-contact-impulse-applicability.json'],cwd=ROOT))
    require(m['patch_applicability']==app and app['status']=='EXPERIMENTAL_NOT_ADOPTED' and app['separate_from_translated_ccd'] is True,'Patch applicability mismatch')
    require(set(app['packages'])=={'addon','rapier2d'},'Unexpected experiment scope')
    require({r['patch'] for r in app['packages'].values()}=={'experimental-addon-0.35.2-completed-contact-impulses.patch','experimental-rapier-0.35.1-completed-contact-observer.patch'},'Unexpected extra patch')
    workspace=Path(workspace).resolve()
    for package,files in m['source_files_sha256'].items():
        require(package in ('addon','rapier2d'),'Unexpected source package')
        actual={p.relative_to(workspace/package).as_posix():sha(p) for p in sorted((workspace/package/'src').rglob('*.rs'))}
        require(actual==files,'Built source census/hash mismatch '+package)
    for package,record in app['packages'].items():
        for name,value in record['sources'].items():require(m['source_files_sha256'][package][name]==value['result_sha256'],'Patched source mismatch '+name)
    require(sha(workspace/'addon/Cargo.lock')==m['resolved_cargo_lock_sha256'] and sha(workspace/'addon/Cargo.toml')==m['addon_cargo_manifest_sha256'],'Resolved dependency/build manifest changed')
    require(sha(engine)==m['godot_sha256'],'Wrong actual engine')
    baseline=Path(manifest_path).parent/'baseline-rapier-build.json'
    require(sha(baseline)==m['baseline_manifest_sha256'],'Immutable baseline manifest changed')
    b=json.loads(baseline.read_text());require(b['variant']=='production-repair' and b['source_sha']==m['baseline_source'] and b['artifacts']==m['baseline_artifacts'],'Baseline binding differs')
    for name,value in m['artifacts'].items():
        require(Path(name).name==name and sha(Path(manifest_path).parent/name)==value,'Experimental artifact changed '+name)
    return m
