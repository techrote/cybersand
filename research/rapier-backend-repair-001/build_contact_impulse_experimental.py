#!/usr/bin/env python3
"""Rebuild a distinct completed-contact experiment from verified selected source.

This never includes translated CCD or changes production runtime selection.
"""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import tomllib

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
VARIANT='experimental-completed-contact-impulses'
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def require(ok,message):
    if not ok:raise ValueError(message)
def call(command,cwd,env=None):
    print('+',subprocess.list2cmdline([str(x) for x in command]),flush=True)
    subprocess.run([str(x) for x in command],cwd=cwd,env=env,check=True,timeout=2400)
def extract(tar,destination,prefix=''):
    for member in tar.getmembers():
        if not member.isfile():continue
        name=member.name
        if prefix:
            require(name.startswith(prefix),'Wrong crate prefix');name=name[len(prefix):]
        path=Path(name);require(not path.is_absolute() and '..' not in path.parts,'Unsafe source archive')
        target=destination/path;target.parent.mkdir(parents=True,exist_ok=True)
        target.write_bytes(tar.extractfile(member).read())

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ('godot','baseline-manifest','addon-repository','core-crate','workspace','output','target-cache'):
        p.add_argument('--'+name,type=Path,required=True)
    p.add_argument('--jobs',type=int,choices=(1,2),default=1,help='Compiler concurrency only; physics settings and selected release flags are unchanged')
    p.add_argument('--diagnostic-no-debuginfo',action='store_true',help='Explicitly different diagnostic build after compiler resource failures; never production or matched performance evidence')
    a=p.parse_args();out=a.output.resolve();work=a.workspace.resolve();out.mkdir(parents=True,exist_ok=False);work.mkdir(parents=True,exist_ok=False)
    source=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
    report={'schema':'rapier-completed-contact-experiment-build/v1','variant':VARIANT,'production_adoption':False,'ok':False,
            'source_sha':source,'source_tree':subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
            'build_inputs_sha256':{},'artifacts':{}}
    try:
        lock=json.loads((ROOT/'third_party/rapier-bvh-build.lock.json').read_text())
        baseline=json.loads(a.baseline_manifest.read_text());app=json.loads((HERE/'experimental-contact-impulse-applicability.json').read_text())
        require(baseline['variant']=='production-repair' and baseline['build_inputs']==lock and app['variant']==VARIANT,'Wrong baseline/experiment')
        for gate in ('core_probe_exit','join_regression_exit'):
            require(type(baseline[gate]) is int and baseline[gate]==0,'Unqualified baseline gate '+gate)
        for name,value in baseline['artifacts'].items():
            require(Path(name).name==name and sha(a.baseline_manifest.parent/name)==value,'Baseline artifact changed '+name)
        engine=a.godot.resolve();require(sha(engine)==baseline['godot_sha256'],'Engine differs from baseline')
        require(sha(a.core_crate)==lock['crate_sha256'],'Pinned crate mismatch')
        require(subprocess.check_output(['git','rev-parse','HEAD'],cwd=a.addon_repository,text=True).strip()==lock['addon_commit'],'Wrong addon archive source')
        addon_patches=['addon-0.35.2-shape-replacement-ownership.patch','addon-0.35.2-retired-object-shape-owners.patch']
        addon_patches += [n for n in baseline['boundary_patch_sha256'] if n.startswith('addon-')]
        addon_patches += list(baseline['production_patch_sha256'])
        core_patches=[n for n in baseline['boundary_patch_sha256'] if n.startswith('rapier-')]
        inputs=[Path(__file__).resolve(),HERE/'core_boundary_probe.rs',HERE/'experimental-contact-impulse-applicability.json',ROOT/'third_party/rapier-bvh-build.lock.json',ROOT/lock['patch']]
        inputs += [HERE/'patches'/n for n in addon_patches+core_patches]
        inputs += [HERE/'patches'/r['patch'] for r in app['packages'].values()]
        for file in inputs:
            relative=file.relative_to(ROOT).as_posix()
            require(file.read_bytes()==subprocess.check_output(['git','show',source+':'+relative],cwd=ROOT),'Uncommitted build input '+relative)
            report['build_inputs_sha256'][relative]=sha(file)
        expected={**baseline['boundary_patch_sha256'],**baseline['production_patch_sha256'],
                  addon_patches[0]:baseline['addon_patch_sha256'],addon_patches[1]:baseline['retirement_patch_sha256']}
        require(all(sha(HERE/'patches'/n)==expected[n] for n in addon_patches+core_patches),'Production patch drift')
        require(sha(ROOT/lock['patch'])==lock['patch_sha256'],'Cooperative join patch drift')
        addon=work/'addon';core=work/'rapier2d';addon.mkdir();core.mkdir()
        archived=subprocess.check_output(['git','archive','--format=tar',lock['addon_commit']],cwd=a.addon_repository)
        with tarfile.open(fileobj=io.BytesIO(archived)) as tar:extract(tar,addon)
        with tarfile.open(a.core_crate) as tar:extract(tar,core,'rapier2d-0.35.1/')
        for folder,patches in ((addon,[HERE/'patches'/n for n in addon_patches]),(core,[ROOT/lock['patch']]+[HERE/'patches'/n for n in core_patches])):
            for patch in patches:call(['git','apply','--check',patch],folder);call(['git','apply',patch],folder)
        for package,record in app['packages'].items():
            folder=addon if package=='addon' else core
            for name,identity in record['sources'].items():require(sha(folder/name)==identity['base_sha256'],'Wrong qualified base '+name)
            patch=HERE/'patches'/record['patch'];require(sha(patch)==record['patch_sha256'],'Extra patch drift')
            call(['git','apply','--check',patch],folder);call(['git','apply',patch],folder)
            for name,identity in record['sources'].items():require(sha(folder/name)==identity['result_sha256'],'Wrong patched source '+name)
            shutil.copy2(patch,out/patch.name)
        require(sha(addon/'Cargo.lock')==lock['upstream_cargo_lock_sha256'],'Upstream lock drift')
        shutil.copy2(a.baseline_manifest.parent/'Cargo.lock',addon/'Cargo.lock')
        with (addon/'Cargo.toml').open('a') as file:file.write('\n[patch.crates-io]\nrapier2d = { path = '+json.dumps(core.as_posix())+' }\n')
        env=os.environ.copy();env.update(lock['release_overrides']);env['CARGO_BUILD_JOBS']=str(a.jobs);env['GDRUST_GODOT_BIN']=str(engine);env['CARGO_TARGET_DIR']=str(a.target_cache.resolve())
        if a.diagnostic_no_debuginfo:env['CARGO_PROFILE_RELEASE_DEBUG']='0'
        toolchain='+'+lock['rust_toolchain']
        report.update(baseline_manifest_sha256=sha(a.baseline_manifest),baseline_source=baseline['source_sha'],baseline_artifacts=baseline['artifacts'],
                      build_inputs=lock,godot_sha256=sha(engine),godot_version=subprocess.check_output([str(engine),'--version'],text=True).strip(),
                      rustc=subprocess.check_output(['rustc',toolchain,'-Vv'],text=True),patch_applicability=app,compiler_jobs=a.jobs,
                      diagnostic_no_debuginfo=a.diagnostic_no_debuginfo,actual_release_overrides={k:env[k] for k in lock['release_overrides']},
                      addon_cargo_manifest_sha256=sha(addon/'Cargo.toml'),resolved_cargo_lock_sha256=sha(addon/'Cargo.lock'))
        (out/'partial-build.json').write_text(json.dumps(report,indent=2)+'\n')
        join=(core/'src/pipeline/physics_pipeline/mod.rs').read_text()
        helper=join.split('// CYBERSAND_BVH_JOIN_BEGIN',1)[1].split('// CYBERSAND_BVH_JOIN_END',1)[0]
        tests=join[join.index('#[cfg(all(test, feature = "parallel"))]'):join.index('\nmod quarantine;')]
        harness=work/'join-regression';(harness/'src').mkdir(parents=True)
        (harness/'src/lib.rs').write_text(helper+tests)
        (harness/'Cargo.toml').write_text('[package]\nname="cybersand-contact-join-regression"\nversion="0.0.0"\nedition="2024"\n[features]\ndefault=["parallel"]\nparallel=[]\n[dependencies]\nrayon="=1.12.0"\n')
        call(['cargo',toolchain,'generate-lockfile','--offline'],harness,env)
        packages=tomllib.loads((addon/'Cargo.lock').read_text())['package']
        require(all('source' not in x or x in packages for x in tomllib.loads((harness/'Cargo.lock').read_text())['package']),'Join dependency drift')
        with (out/'join-regression.log').open('wb') as log:
            join_code=subprocess.run(['cargo',toolchain,'test','--locked','--','--nocapture'],cwd=harness,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=300).returncode
        report['join_regression_exit']=join_code;require(join_code==0,'Cooperative join regression')
        call(['cargo',toolchain,'build','--locked','--release','--features',','.join(lock['features'])],addon,env)
        require(sha(addon/'Cargo.lock')==report['resolved_cargo_lock_sha256'],'Compilation changed dependency lock')
        binary='godot_rapier.dll' if os.name=='nt' else 'libgodot_rapier.so'
        shutil.copy2(a.target_cache/'release'/binary,out/binary)
        probe=HERE/'core_boundary_probe.rs';require(probe.exists(),'Missing retained core probe')
        (addon/'examples').mkdir(exist_ok=True)
        shutil.copy2(probe,addon/'examples/cybersand_core_probe.rs')
        with (out/'core-boundary.log').open('wb') as log:
            code=subprocess.run(['cargo',toolchain,'run','--locked','--release','--example','cybersand_core_probe','--features',','.join(lock['features']),'--','boundary-repair',str(out/'core-boundary.json')],cwd=addon,env=env,stdout=log,stderr=subprocess.STDOUT,timeout=600).returncode
        report['core_probe_exit']=code;report['core_probe_sha256']=sha(probe);require(code==0,'Retained core probe failed')
        shutil.copy2(addon/'Cargo.lock',out/'Cargo.lock');shutil.copy2(a.baseline_manifest,out/'baseline-rapier-build.json');shutil.copy2(a.core_crate,out/'rapier.crate')
        report['source_files_sha256']={package:{f.relative_to(work/package).as_posix():sha(f) for f in sorted((work/package/'src').rglob('*.rs'))} for package in ('addon','rapier2d')}
        report['ok']=True
    except Exception as error:
        report['error']=f'{type(error).__name__}: {error}';print(report['error'],flush=True)
    report['artifacts']={f.name:sha(f) for f in out.iterdir() if f.is_file() and f.name!='rapier-build.json'}
    (out/'rapier-build.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:report.get(k) for k in ('source_sha','variant','ok','error','core_probe_exit')}))
    return 0 if report['ok'] else 1

if __name__=='__main__':raise SystemExit(main())
