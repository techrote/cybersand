#!/usr/bin/env python3
"""Authenticate forwarding of three principal-gated original jobs to fixed C.

The original focused run remains partial. This observer never changes its
workflow, its branch predicates, any original runner, or the application.
"""
from __future__ import annotations
import argparse,hashlib,importlib.util,json,os,re,subprocess,sys,urllib.request
from pathlib import Path

SOURCE='577016580ef67e05b5beb253f3696d7940dee8c3'
TREE='7fcf13b41f316bc38c54b8394e086cbade3ca3ea'
BASE='cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
OBSERVER_PARENT='e55a9316576f52afd184df000715e67ef8b76ea1'
OBSERVER_BRANCH='codex/admission-003-completion-005-publication-missing'
APPLICATION_BRANCH='codex/admission-003-completion-005-publication-candidate'
PREFIX='tools/admission_003/completion_005/delivery/'
FILES=(PREFIX+'prepare_missing_originals.py',PREFIX+'test_missing_originals.py',
       '.github/workflows/admission-003-completion-005-publication-missing.yml')
SOURCE_GUARD=PREFIX+'dispatch_publication_trial.py'
SOURCE_GUARD_SHA='f06e5dbc20131003523e155501415979ddae97ac72fccc40f51d1128e582a295'
RUN=48434077574
ATTEMPT=1
JOB=148768103101
ARTIFACTS={
    'native':{'id':16348909192,'name':'native-candidate-windows-48434077574-1','bytes':2911475,
        'sha256':'d0926b1742ce9fd04e8b238e095e58b05f9603c9a0fc58755e37ca86c16d9440'},
    'rapier':{'id':16349746243,'name':'windows-lfs-runtime-48434077574-1','bytes':3204410,
        'sha256':'28939f5f0b8ec082294dd822900103895d2d51c0d392bfa5b8bd088b208962a1'},
}
NATIVE='godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'
RAPIER='godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'
NATIVE_SHA='de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26'
ARMS=('water','megaflora','architecture-repeat')

def require(value,message):
    if not value:raise ValueError(message)
def sha(data):return hashlib.sha256(data).hexdigest()
def git(root,*args):return subprocess.check_output(['git','-C',str(root),*args],timeout=30)
def encoded(value):return (json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+'\n').encode()
def write(path,value):path.write_bytes(encoded(value))
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):raise ValueError('Metadata request redirected; credential not forwarded')
def api(path):
    token=os.environ.get('GH_TOKEN','');require(bool(token),'Read-only Actions token absent')
    request=urllib.request.Request('https://api.github.com/repos/techrote/cybersand/'+path,
        headers={'Accept':'application/vnd.github+json','Authorization':'Bearer '+token,'User-Agent':'cybersand-original-route-custody'})
    with urllib.request.build_opener(NoRedirect).open(request,timeout=60) as response:
        return json.load(response)

def validate_provider(run,attempt,job,artifacts):
    for value in (run,attempt):
        require(value.get('id')==RUN and value.get('run_attempt')==ATTEMPT
            and value.get('head_sha')==SOURCE and value.get('head_branch')==APPLICATION_BRANCH
            and value.get('event')=='workflow_dispatch'
            and value.get('path')=='.github/workflows/cumulative-foundation-001.yml',
            'Original C producer run/source/attempt differs')
    require(job.get('id')==JOB and job.get('run_id')==RUN and job.get('run_attempt')==ATTEMPT
        and job.get('name')=='windows x86_64' and job.get('status')=='completed'
        and job.get('conclusion')=='success','Original Windows producer did not complete successfully')
    require(set(artifacts)==set(ARTIFACTS),'Original producer artifact population differs')
    for kind,pin in ARTIFACTS.items():
        actual=artifacts[kind]
        require(actual.get('id')==pin['id'] and actual.get('name')==pin['name']
            and actual.get('size_in_bytes')==pin['bytes'] and actual.get('digest')=='sha256:'+pin['sha256']
            and actual.get('expired') is False and actual.get('workflow_run',{}).get('id')==RUN
            and actual.get('workflow_run',{}).get('head_sha')==SOURCE,
            'Original producer artifact identity differs: '+kind)
    # Overall focused conclusion is deliberately not required to pass: these
    # two original jobs were branch-gated, and other jobs may still be running.
    return {'run':run,'attempt':attempt,'job':job,'artifacts':artifacts}

def observer_identity(root):
    source=os.environ.get('GITHUB_SHA','')
    require(re.fullmatch('[0-9a-f]{40}',source) is not None,'Immutable observer source absent')
    require(os.environ.get('GITHUB_EVENT_NAME')=='push'
        and os.environ.get('GITHUB_REF')=='refs/heads/'+OBSERVER_BRANCH,'Observer event/ref differs')
    require(git(root,'rev-parse','HEAD').decode().strip()==source
        and git(root,'rev-parse',source+'^').decode().strip()==OBSERVER_PARENT,'Observer source/parent differs')
    require(set(git(root,'diff','--name-only',OBSERVER_PARENT,source).decode().splitlines())==set(FILES),
        'Observer delta exceeds fixed three-file frontier')
    result={}
    for name in FILES:
        raw=(root/name).read_bytes();require(raw==git(root,'show',source+':'+name),'Observer source changed')
        result[name]=sha(raw)
    return {'source':source,'tree':git(root,'rev-parse','HEAD^{tree}').decode().strip(),'files':result}

def current_source(root,observer,out):
    raw=git(observer,'show',OBSERVER_PARENT+':'+SOURCE_GUARD)
    require(sha(raw)==SOURCE_GUARD_SHA,'Reviewed original source guard changed')
    path=out/'frozen_source_guard.py';path.write_bytes(raw)
    spec=importlib.util.spec_from_file_location('frozen_publication_trial_guard',path)
    module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
    return module.source_snapshot(root)

def verify_native(root,candidate):
    sys.path.insert(0,str(root/'tools/ci'))
    import native_candidate_identity
    require(Path(native_candidate_identity.__file__).read_bytes()
        ==git(root,'show',SOURCE+':tools/ci/native_candidate_identity.py'),'Original native reader changed')
    result=native_candidate_identity.verify(root,candidate)
    require(result['sha256']==NATIVE_SHA,'Actual C native producer bytes differ')
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('phase',choices=('prepare','finish'));p.add_argument('--arm',choices=ARMS,required=True)
    p.add_argument('--application',type=Path,required=True);p.add_argument('--observer',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--native-candidate',type=Path,required=True)
    a=p.parse_args();root=a.application.resolve(strict=True);observer=a.observer.resolve(strict=True);out=a.output.resolve()
    require(not out.is_relative_to(root) and not out.is_relative_to(observer),'Evidence must be outside application and observer')
    identity=observer_identity(observer)
    if a.phase=='prepare':
        require(not out.exists(),'Fresh forwarding evidence required');out.mkdir(parents=True)
        source=current_source(root,observer,out)
        run=api(f'actions/runs/{RUN}');attempt=api(f'actions/runs/{RUN}/attempts/{ATTEMPT}')
        job=api(f'actions/jobs/{JOB}');artifacts={k:api('actions/artifacts/'+str(v['id'])) for k,v in ARTIFACTS.items()}
        provider=validate_provider(run,attempt,job,artifacts)
        native=verify_native(root,a.native_candidate.resolve(strict=True))
        require(git(root,'show',SOURCE+':tools/ci/run_foundation_regressions.py')
            ==git(root,'show',BASE+':tools/ci/run_foundation_regressions.py'),'Original foundation runner changed')
        require(git(root,'show',SOURCE+':tools/ci/run_windows_godot_regressions.py')
            ==git(root,'show',BASE+':tools/ci/run_windows_godot_regressions.py'),'Original Architecture runner changed')
        report={'schema':'cybersand.completion005.isolated-original-forwarding.v1','status':'PREPARED; original workload pending',
            'application':source,'observer':identity,'original_producer':provider,'native':native,'arm':a.arm,
            'original_focused_run':RUN,'original_branch_gated_jobs_preserved':'SKIP; not counted as passes',
            'original_workflow_sha256':'95747d414103d29ef1fb9f19627329e377572d1ca9637ffac2df0007e6ecf84a',
            'qualification_claimed':False,'production_workflow_modified':False,'principal_mutated':False,
            'physical_acceptance':False,'original_execution_budget_seconds':14000,
            'original_recovery_case_timeout_seconds':1200,'scope':'Only omitted original water/Megaflora/Architecture-repeat workload; not a successful original focused8 aggregate.'}
        write(out/'forwarding-custody.json',report)
    else:
        report=json.loads((out/'forwarding-custody.json').read_text())
        require(report['observer']==identity and report['arm']==a.arm,'Observer or route changed during execution')
        require(git(root,'rev-parse','HEAD').decode().strip()==SOURCE
            and git(root,'rev-parse','HEAD^{tree}').decode().strip()==TREE,'Application source changed')
        changes=git(root,'diff','--name-only','HEAD').decode().splitlines()
        require(set(changes)<=set([NATIVE,RAPIER]),'Application source changed outside authenticated runtime materialization')
        native=verify_native(root,a.native_candidate.resolve(strict=True))
        require(sha((root/NATIVE).read_bytes())==native['sha256']==NATIVE_SHA,'Installed native runtime changed')
        for relative in (NATIVE,RAPIER):
            pointer=git(root,'show',SOURCE+':'+relative)
            match=re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n',pointer)
            require(match is not None and (root/relative).stat().st_size==int(match[2])
                and sha((root/relative).read_bytes())==match[1].decode(),'Installed committed runtime identity differs')
        report['custody_after']={'observer':identity,'source':SOURCE,'tree':TREE,'changed_paths':changes,
            'native_sha256':NATIVE_SHA,'runtimes_match_original_committed_pointers':True}
        report['status']='SOURCE CUSTODY VERIFIED; original execution result retained separately'
        write(out/'forwarding-custody.json',report)
    print(json.dumps({'status':report['status'],'application':SOURCE,'observer':identity['source'],'arm':a.arm}))
    return 0
if __name__=='__main__':raise SystemExit(main())
