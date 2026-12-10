#!/usr/bin/env python3
"""Replay the original B numerical readers over immutable original provider ZIPs."""
from pathlib import Path, PurePosixPath
from types import SimpleNamespace
from functools import lru_cache
import argparse, hashlib, io, json, re, subprocess, sys, zipfile

BASE = Path(__file__).resolve().parent.parent
REPO = BASE / 'wt-correctness'
B = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
EVIDENCE = BASE / 'correctness-evidence/B-final-numerical'
POLICY = '9eaec2e6318073bff7cfbac209d2d959a751b85ffd63cb94c147e9be237516dc'
JOB_IDS = {16349583133:148765257032,16349348730:148766144073,16348126975:148761238984,
    16348766659:148761238921,16348586686:148761238837,16348305752:148761238677,
    16346904337:148761238868,16348866238:148761238105,16349673676:148765257144,
    16349189378:148766144294,16350729090:148765257222,16349197434:148760831813,
    16350248932:148765259502,16348308433:148766144078,16348302478:148760861931}
SOURCE_MARKERS = {
 'test_palette_shader_compile_bounds':('PALETTE_COMPILE_BOUNDS_RESULT ', 'assertions',34),
 'test_palette_rendering_contract':('PALETTE_RENDERING_CONTRACT_TEST ', 'checks',12),
 'test_palette_full_history_variant':('PALETTE_FULL_HISTORY_VARIANT_TEST ', 'checks',139),
 'test_palette_fragment_source_contract':('PALETTE_FRAGMENT_SOURCE_CONTRACT ', 'checks',32),
 'test_palette_material_domain':('PALETTE_MATERIAL_DOMAIN_RESULT ', 'checks',686),
 'test_palette_static_region_cache':('PALETTE_STATIC_REGION_RESULT ', 'checks',54),
 'test_palette_static_region_prefix':('PALETTE_STATIC_REGION_PREFIX_RESULT ', 'checks',86),
}

def require(value, reason):
    if not value: raise ValueError(reason)

def digest(data): return hashlib.sha256(data).hexdigest()

def sha(path):
    with path.open('rb') as f: return hashlib.file_digest(f,'sha256').hexdigest()

@lru_cache(None)
def git_bytes(path, revision=B):
    return subprocess.check_output(['git','-C',str(REPO),'show',revision+':'+path],timeout=60)

def source_sha(path, revision=B): return digest(git_bytes(path,revision))

def rows(raw,prefix):
    return [json.loads(line[len(prefix):]) for line in raw.splitlines() if line.startswith(prefix)]

def one(raw,prefix):
    found=rows(raw,prefix);require(len(found)==1,'Missing/duplicate marker '+prefix);return found[0]

class ZipPath:
    """Read-only virtual path, preserving original reader operations without unpacking raw frames."""
    def __init__(self,z,path=''): self.z,self.path=z,str(path).strip('/')
    def __truediv__(self,other): return ZipPath(self.z,str(PurePosixPath(self.path)/str(other)))
    def read_bytes(self): return self.z.read(self.path)
    def read_text(self,encoding='utf-8',errors='strict'): return self.read_bytes().decode(encoding,errors)
    def is_file(self):
        try:return not self.z.getinfo(self.path).is_dir()
        except KeyError:return False
    def stat(self):return SimpleNamespace(st_size=self.z.getinfo(self.path).file_size)
    def open(self,mode='r',encoding='utf-8',errors='strict'):
        require(mode in ('r','rb'),'Virtual original path is read-only')
        stream=self.z.open(self.path,'r')
        return stream if mode=='rb' else io.TextIOWrapper(stream,encoding=encoding,errors=errors)

READERS = ['tools/ci/probe_foundation_display_split.py','tools/ci/probe_foundation_full_history_visual.py',
 'tools/ci/run_godot_regressions.py','tools/ci/run_windows_godot_regressions.py',
 'tools/admission_003/completion_002/qualification/run_candidate_controls.py',
 'tools/admission_003/completion_002/qualification/static_region_readback.py']
for path in READERS:require((REPO/path).read_bytes()==git_bytes(path),'Original reader source differs '+path)
sys.path[:0]=[str(REPO/'tools/ci'),str(REPO/'tools/admission_003/completion_002/qualification')]
import probe_foundation_display_split as presentation
import probe_foundation_full_history_visual as fullhistory
import run_candidate_controls as scoped
import static_region_readback as regional

provider_path=BASE/'delivery-evidence/B-terminal-provider-complete.json'
provider=json.loads(provider_path.read_bytes())
require(provider['application_source']==B and provider['application_tree']==TREE,'Provider source differs')
artifacts={a['id']:(entry,a) for entry in provider['runs'] for a in entry['artifacts']['rows']}
windows_full_path=BASE/'delivery-evidence/B-full-windows/windows-godot-headless-0-48431993915-1.zip'
linux_full_path=BASE/'delivery-evidence/B-full-linux/linux-godot-shard-0-48431993915-1.zip'
with zipfile.ZipFile(windows_full_path) as z: windows_full=json.loads(z.read('windows-execution.json'))
with zipfile.ZipFile(linux_full_path) as z: linux_full=json.loads(z.read('godot-regressions/shard-0/identity.json'))
require(windows_full['source_commit']==linux_full['source_sha']==B
        and windows_full['source_tree']==linux_full['source_tree']==TREE,'Full-source join differs')
full_inputs={'windows':windows_full['tested_inputs'],'linux':linux_full['tested_inputs']}
require(len(full_inputs['windows'])==2002 and len(full_inputs['linux'])==89,
        'Original platform-specific full source population differs')

def git_input_bytes(scopes):
    raw=subprocess.check_output(['git','-C',str(REPO),'ls-tree','-r','-z',B,'--',*scopes],timeout=60)
    entries={}
    for line in raw.split(b'\0'):
        if not line:continue
        attrs,path=line.split(b'\t',1);mode,kind,oid=attrs.split();path=path.decode('utf-8')
        if path.startswith('godot/.godot/'):continue
        require(kind==b'blob','Registered source is not a Git blob '+path)
        entries[path]=oid.decode('ascii')
    payload=subprocess.check_output(['git','-C',str(REPO),'cat-file','--batch'],
        input=''.join(oid+'\n' for oid in entries.values()).encode('ascii'),timeout=60)
    stream=io.BytesIO(payload);result={}
    for path,oid in entries.items():
        header=stream.readline().decode('ascii').strip().split()
        require(header[:2]==[oid,'blob'],'Git input batch identity differs')
        data=stream.read(int(header[2]));require(stream.read(1)==b'\n','Git input batch boundary differs')
        require(hashlib.sha1(b'blob '+str(len(data)).encode()+b'\0'+data).hexdigest()==oid,
                'Git input object content differs')
        result[path]=data
    require(not stream.read(),'Unexpected trailing Git input objects')
    return result

require({p:digest(data) for p,data in git_input_bytes(scoped.runner.INPUT_SCOPES).items()}
        ==full_inputs['linux'],'Original Linux full89 input identity differs from B')
linux_scoped_inputs={p:digest(data) for p,data in git_input_bytes(scoped.windows.INPUT_SCOPES).items()}
linux_runtime_bindings={}
for key,relative in [('cybersand_runtime','godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so'),
                     ('rapier_runtime','godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so')]:
    pointer=git_bytes(relative)
    match=re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n',pointer)
    identity=linux_full[key]
    local_runtime=BASE/'cybersand'/relative
    require(match and match[1].decode()==identity['sha256'] and identity['path']==relative
            and int(match[2])==local_runtime.stat().st_size and sha(local_runtime)==identity['sha256'],
            'Original Linux materialized runtime differs from committed B pointer')
    linux_scoped_inputs[relative]=identity['sha256']
    linux_runtime_bindings[relative]={'pointer_sha256':digest(pointer),'sha256':identity['sha256'],'size':int(match[2])}
require(len(linux_scoped_inputs)==2002,'Original Linux scoped input population differs')
scoped_inputs={'windows':full_inputs['windows'],'linux':linux_scoped_inputs}
full_receipts={}
for platform,expected in [('windows','69b01e26'),('linux','0114cc22d187b87d5baf1d75d0fdc98697c73bb8d40452dfe70e91769970198a')]:
    p=BASE/'delivery-evidence/B-full-independent'/platform/'coverage.json'
    require(sha(p).startswith(expected),'Independent complete source receipt differs')
    report=json.loads(p.read_bytes());require(report['status']=='passed','Full source qualification failed')
    full_receipts[platform]={'path':str(p.relative_to(BASE)),'sha256':sha(p),
        'cases':report['applicable_case_count'] if platform=='windows' else report['case_count'],
        'original_source_inputs':report['source_inputs_verified']}

def archive_path(aid):
    if aid==16348302478:
        return BASE/'delivery-evidence/B-components'/('foundation-full-history-cost-visual-'+B+'-48432019504.zip')
    return EVIDENCE/(str(aid)+'.zip')

def custody(aid):
    entry,a=artifacts[aid];p=archive_path(aid);run=entry['run']
    require(p.stat().st_size==a['size_in_bytes'] and sha(p)==a['digest'].removeprefix('sha256:'),
            'Provider artifact identity differs '+str(aid))
    require(run['head_sha']==a['workflow_run']['head_sha']==B and run['run_attempt']==1,
            'Original application/provider attempt differs')
    jobs=[j for j in entry['jobs']['rows'] if j['id']==JOB_IDS[aid]]
    require(len(jobs)==1 and jobs[0]['conclusion']=='success','Original producer did not succeed')
    j=jobs[0]
    require(j['started_at']<=a['created_at']<=j['completed_at'],'Artifact outside actual producer lifetime')
    return {'artifact':aid,'name':a['name'],'bytes':p.stat().st_size,'sha256':sha(p),
            'run':run['id'],'attempt':1,'job':j['id'],'job_name':j['name'],'provider_conclusion':j['conclusion'],
            'source':B,'tree':TREE,'path':str(p.relative_to(BASE))}

def process(pr, raw_bytes, declared_sha=None):
    require(pr.get('status')=='passed' and pr.get('natural_completion') is True
            and pr.get('returncode')==0 and pr.get('timeout_kind') is None
            and not pr.get('skip_messages') and pr.get('diagnostic_error') is False,
            'Original natural process/skip/error predicate failed')
    require(pr['seconds']<=pr['timeout_seconds'] and pr['execution_policy']['scale']==1.0
            and pr['execution_policy']['sha256']==POLICY,'Original deadline/policy differs')
    h=digest(raw_bytes)
    if pr.get('log_sha256'):require(pr['log_sha256']==h,'Original process log hash differs')
    if declared_sha:require(declared_sha==h,'Original producer log hash differs')
    return {'name':pr['name'],'seconds':pr['seconds'],'timeout_seconds':pr['timeout_seconds'],
            'natural_completion':True,'returncode':0,'log_sha256':h,'command':pr['command']}

def engine(d,platform='windows'):
    e=d.get('godot_identity',d.get('engine'))
    require(e['version']=='4.7.stable.official.5b4e0cb0f','Original engine version differs')
    require(e['runtime_sha256']==('b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8'
            if platform=='windows' else 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'),
            'Original engine bytes differ')
    if platform=='windows':
        require(e['console_sha256']=='d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'
                and e['archive_sha512']==scoped.windows.GODOT_SHA512 and e['archive_size']==83764371,
                'Original Windows engine archive/console identity differs')
    return e

def native_domain_rows(text,case_name):
    summary=one(text,'PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ')
    mask_case=case_name in scoped.MASK_CASES
    batch=scoped.MASK_CASES.get(case_name)
    count=len(scoped.MASK_BATCHES[batch]) if mask_case else 59
    require(summary['driver']=='opengl3' and summary['failures']==0
            and summary['rows']==summary['exact_rows']==summary['adverse_rows']==count
            and summary['smoke_only'] is False and summary.get('additional_mask_coverage',False) is mask_case
            and presentation.hdr_readback_control_complete(text),'Original Linux rendered source population failed')
    detail=rows(text,'PALETTE_MATERIAL_DOMAIN_RENDER_ROW ')
    require(len(detail)==len({r.get('name') for r in detail})==count
            and all(r['exact'] is True and r['adverse_control_differs'] is True for r in detail),
            'Original Linux HDR details incomplete')
    require(all(r['variant']['variant']=='angle_bounded_crossfade'
                and r['variant']['program_specialization']==('material_domain' if r['domain']['active'] is True else 'none')
                for r in detail),'Native backend forced shader variant/specialization differs')
    if mask_case:
        population=sorted(set(range(32))-{31,30,29,27,23,15});expected=set(scoped.MASK_BATCHES[batch])
        require(summary['additional_mask_batch']==batch and summary['additional_mask_population']==26
                and summary['mask_population_indices']==[population.index(m) for m in scoped.MASK_BATCHES[batch]],
                'Original native mask batch ordinals differ')
        require({r['domain']['absent_families'] for r in detail}==expected
                and all(r['name']=='mask_'+str(r['domain']['absent_families'])
                    and r['domain']['active'] is (r['domain']['absent_families']!=0) for r in detail),
                'Original native mask active/fallback population differs')
    else:
        require(all(r['domain']['active'] is True and r['domain']['absent_families']>0 for r in detail),
                'Original native default controls did not exercise active variants')
    return {'summary':summary,'rows':detail}

def standalone_inputs(d,z,prefix):
    inp=d.get('standalone_inputs',d.get('inputs',{}))
    for name,h in inp.items():
        require(h==source_sha('godot/'+name),'Staged source differs from actual B '+name)
        member=prefix+'standalone-project/godot/'+name
        require(member in z.namelist() and digest(z.read(member))==h,'Actual retained stage differs '+name)
    for label,record in d.get('frozen_shaders',{}).items():
        path='godot/shaders/material_emission.gdshader' if label=='F4_emission' else 'godot/shaders/material_palette.gdshader'
        require(record['sha256']==source_sha(path,record['source_commit']),'Frozen original source differs')
        if 'bounded_sha256' in record:
            require(record['bounded_sha256']==digest(b'#define CYBER_BOUNDED_CROSSFADE\n'+git_bytes(path,record['source_commit'])),
                    'Frozen bounded source differs')
    return inp

def replay_presentation(aid):
    binding=custody(aid);groups=[]
    with zipfile.ZipFile(archive_path(aid)) as z:
        reports=[name for name in z.namelist() if name.endswith('diagnostics.json')]
        require(reports,'Original presentation report missing')
        for name in reports:
            d=json.loads(z.read(name));prefix=name[:-len('diagnostics.json')]
            require(d['source_commit']==B and d['source_tree']==TREE and d['status']=='completed'
                    and not d['source_drift'] and not d.get('standalone_source_drift'), 'Original presentation source/drift differs')
            identity=engine(d)
            inp=standalone_inputs(d,z,prefix)
            if d.get('particle_probe'):
                require(d['cybersand_runtime']['sha256']==windows_full['cybersand_runtime']['sha256']
                        and d['rapier_runtime']['sha256']==windows_full['rapier_runtime']['sha256']
                        and d['native_source_inputs']==windows_full['native_source_inputs'], 'Native particle compiled custody differs')
            if d.get('history_probe'):
                require(d['history_sources']=={k:source_sha(p) for k,p in {
                    'main':'godot/scripts/main.gd','palette':'godot/shaders/material_palette.gdshader',
                    'vapour':'godot/shaders/material_vapour_trail.gdshader'}.items()},'History inputs differ')
            if d.get('sampling_probe'):
                require(d['candidate_bounded_sha256']==digest(b'#define CYBER_BOUNDED_CROSSFADE\n'+git_bytes('godot/shaders/material_palette.gdshader')),
                        'Actual B bounded input differs')
            cases=[];smoke_pair=[]
            for c in d['cases']:
                folder=prefix+c['directory'];pr=c['receipt'];log=folder+'/'+pr['log'];raw=z.read(log)
                p=process(pr,raw);p['log_member']=log
                if pr['name']=='import':
                    require(pr['timeout_seconds']==1200,'Original import deadline differs')
                    p['role']='import';cases.append(p);continue
                directory=ZipPath(z,folder);smoke='-smoke' in c['directory']
                require(pr['timeout_seconds']==(180 if smoke else 1200),'Original presentation deadline differs')
                if d.get('sampling_probe'):
                    ok=presentation.sampling_complete(directory,smoke,inp['shaders/material_palette.gdshader'],d['candidate_bounded_sha256'],d['frozen_shaders']['P3_palette']['bounded_sha256']);marker='FOUNDATION_PALETTE_SAMPLING ';rowmarker='FOUNDATION_PALETTE_SAMPLING_ROW '
                elif d.get('history_probe'):
                    ok=presentation.history_complete(directory,smoke,d['history_sources']);marker='FOUNDATION_VIEWPORT_HISTORY ';rowmarker='FOUNDATION_VIEWPORT_HISTORY_ROW '
                elif d.get('cache_probe'):
                    ok=presentation.cache_complete(directory,smoke);marker='FOUNDATION_PALETTE_PREPASS ';rowmarker='FOUNDATION_PALETTE_PREPASS_ROW '
                elif d.get('emission_probe'):
                    ok=presentation.emission_complete(directory,smoke);marker='FOUNDATION_EMISSION_HOTPATH ';rowmarker='FOUNDATION_EMISSION_HOTPATH_ROW '
                elif d.get('particle_probe'):
                    ok=presentation.particle_complete(directory,smoke);marker='FOUNDATION_PARTICLE_BOUNDS ';rowmarker='FOUNDATION_PARTICLE_BOUNDS_ROW '
                else:
                    marker='FOUNDATION_PALETTE_HOTPATH ';rowmarker='FOUNDATION_PALETTE_HOTPATH_ROW '
                    arm='F2' if c['directory'].endswith('-f2') else 'Candidate' if c['directory'].endswith('-candidate') else ''
                    ok=presentation.palette_complete(directory,smoke,d['candidate_palette'],arm)
                    if arm:
                        original=git_bytes('godot/shaders/material_palette.gdshader',
                            d['frozen_shaders'][arm]['source_commit'] if arm!='Candidate' else B)
                        expected=digest(b'#define CYBER_BOUNDED_CROSSFADE\n'+original)
                        smoke_pair.append(presentation.palette_smoke_arm(directory,arm,d['candidate_palette'],expected))
                require(ok,'Original numerical reader rejected '+str(aid)+'/'+c['directory'])
                text=raw.decode('utf-8',errors='replace');summary=one(text,marker)
                require(summary.get('driver')=='opengl3_angle','Original actual backend marker differs')
                require('--rendering-driver' in pr['command'] and 'opengl3_angle' in pr['command'], 'Actual process did not request original ANGLE route')
                p.update(role='smoke' if smoke else 'full',original_reader='probe_foundation_display_split',
                         original_reader_pass=True,summary=summary,raw_rows=len(rows(text,rowmarker)))
                if marker=='FOUNDATION_PALETTE_HOTPATH ':
                    detail=rows(text,rowmarker);require(len(detail)==summary['rows'],'Original palette row population differs')
                    for row in detail:
                        member=folder+'/probe_foundation_palette_hotpath-artifacts/variant-'+str(row['variant'])+'-'+row['arm']+'.bin'
                        require(z.getinfo(member).file_size==960*540*16 and digest(z.read(member))==row['frame_sha256'],
                                'Original palette raw framebuffer differs')
                    for variant in {row['variant'] for row in detail}:
                        require(len({r['frame_sha256'] for r in detail if r['variant']==variant and r['arm']!='F3'})==1,
                                'Original palette fixed-time reference/candidate bytes differ')
                    p['raw_framebuffer_rows_verified']=len(detail)
                cases.append(p)
            if smoke_pair:require(presentation.palette_smoke_pair(smoke_pair)==d['palette_smoke_comparison'],'Independent original smoke pair differs')
            groups.append({'report_member':name,'engine':identity,'staged_input_count':len(inp),
                           'staged_input_hashes':inp,'cases':cases,'scope':d['scope']})
    return binding|{'status':'PASS','groups':groups}

def replay_strict(aid):
    binding=custody(aid)
    with zipfile.ZipFile(archive_path(aid)) as z:
        d=json.loads(z.read('experiment.json'));require(d['status']=='passed' and d['source_commit']==B
             and d['source_tree']==TREE and not d['source_drift'],'Original strict source/status differs')
        identity=engine(d);inp=standalone_inputs(d,z,'')
        require(d['reference']['source']==fullhistory.REFERENCE and d['reference']['sha256']==fullhistory.REFERENCE_SHA256
                ==source_sha('godot/shaders/material_palette.gdshader',fullhistory.REFERENCE),'Original strict historical baseline differs')
        variant=digest(fullhistory.TRANSPORT_PREFIX+git_bytes('godot/shaders/material_palette.gdshader'))
        require(d['expected_variant_sha256']==variant,'Full-history variant identity differs')
        flags={'smoke-opaque':(True,False,False),'smoke-transparent':(True,True,False),
               'full-opaque':(False,False,False),'full-transparent':(False,True,False),'full1080-row-wrap':(False,False,True)}
        require([c['name'] for c in d['cases']]==list(flags),'Original strict population/order differs')
        cases=[];count=0
        for c in d['cases']:
            member=c['name']+'/'+c['process']['log'];raw=z.read(member);pr=process(c['process'],raw,c['log_sha256'])
            require(c['process']['timeout_seconds']==(600 if flags[c['name']][0] else 1200),
                    'Original strict visual deadline differs')
            result=fullhistory.validate(raw.decode('utf-8'),inp,*flags[c['name']],variant)
            require(result==c['result'],'Independent original strict result differs from producer')
            n=len(result['rows']);count+=n
            cases.append(pr|{'population':c['name'],'log_member':member,'rows':n,'first_and_steady_comparisons':n*2,
                             'adverse_rows':result['summary']['adverse_rows'],'original_reader_pass':True,
                             'summary':result['summary']})
        require(count==106,'Original strict106-row population incomplete')
    return binding|{'status':'PASS','engine':identity,'cases':cases,'rows':count,'comparisons':count*2,
                    'scope':'Original full-history visual experiment only; no Main60, cold90 or physical acceptance'}

def replay_scoped(aid,platform):
    binding=custody(aid)
    with zipfile.ZipFile(archive_path(aid)) as z:
        names=[n for n in z.namelist() if n.endswith('scoped-candidate.json')];require(len(names)==1,'Scoped report population differs')
        name=names[0];prefix=name[:-len('scoped-candidate.json')];d=json.loads(z.read(name))
        require(d['status']=='passed' and d['errors']==[] and d['source_drift'] is False
                and d['source']['commit']==B and d['source']['tree']==TREE
                and d['source']['inputs']==scoped_inputs[platform], 'Original scoped2002 source input join differs')
        identity=engine(d,platform);cases=[]
        if platform=='windows':
            require(d['runtime']=={key:windows_full[key] for key in d['runtime']},
                    'Original Windows scoped source-built runtime custody differs')
        else:
            require(d['runtime']==linux_full['runtime_qualification'],
                    'Original Linux scoped source-built runtime custody differs')
        expected_plan=[scoped.runner.case_dict(c) for c in scoped.select_cases(d['group'],platform,scoped.runner.discover_cases())]
        require(d['plan']==expected_plan and len(d['cases'])==len(expected_plan)+1,'Original scoped registered descriptors differ')
        for index,c in enumerate(d['cases']):
            pr=c['process'];case=c['case'];member=prefix+str(index).zfill(2)+'-'+case['name']+'/'+pr['log'];raw=z.read(member)
            result=process(pr,raw,c['log_sha256']);require(c['failed'] is False,'Original scoped case failed')
            result.update(log_member=member,descriptor=case)
            if index:
                require(case==expected_plan[index-1] and case['timeout_seconds']==1200,'Original case descriptor/deadline changed')
                text=raw.decode('utf-8',errors='replace');case_name=case['name']
                if case_name in SOURCE_MARKERS:
                    marker,key,count=SOURCE_MARKERS[case_name];s=one(text,marker)
                    require(s.get(key)==count and s.get('failures') in ([],0),'Original source contract failed '+case_name)
                    result['original_source_contract']={'checks':count,'summary':s}
                elif case_name=='test_presentation_material_domain':
                    require([re.fullmatch(r'MATERIAL_DOMAIN_BINDING checks=(\d+) failures=(\d+)',line).groups()
                             for line in text.splitlines() if line.startswith('MATERIAL_DOMAIN_BINDING ')]==[('20','0')],
                            'Original immutable binding controls differ')
                    result['original_source_contract']={'checks':20,'failures':0}
                elif case_name in ('test_palette_material_domain_render',*scoped.MASK_CASES):
                    if platform=='windows':
                        value=scoped.validate_domain_render(text,case_name in scoped.MASK_CASES,scoped.MASK_CASES.get(case_name))
                        require(value==c['numerical'],'Original domain reader result differs')
                    else:
                        value=native_domain_rows(text,case_name)
                    result['original_domain_controls']={'summary':value['summary'],'rows':len(value['rows'])}
                    retained=rows(text,'PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_ROW ')
                    if case_name=='test_palette_material_domain_render':
                        footer=one(text,'PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ')
                        require(footer['failures']==0 and footer['rows']==footer['exact_rows']==footer['adverse_rows']==footer['retained_rows']==2,
                                'Retained R8/RG8 population incomplete')
                        require(len(retained)==2 and [r['channels'] for r in retained]==[1,2]
                                and all(r.get('exact') is True and r.get('adverse_control_differs') is True and r.get('retained') is True for r in retained),
                                'Retained R8/RG8 controls failed')
                        result['retained_binding_rows']=retained
                elif case_name in scoped.REGION_CONTROLS:
                    hashes={key:source_sha(path) for key,path in {
                        'shader_sha256':'godot/shaders/material_palette.gdshader','helper_sha256':'godot/scripts/palette_static_region_cache.gd',
                        'certificate_sha256':'godot/scripts/palette_material_domain_certificate.gd','fixture_sha256':'godot/tests/probe_palette_static_region.gd',
                        'oracle_sha256':'godot/tests/probe_foundation_palette_prepass.gd','hdr_reader_sha256':'godot/tests/hdr_framebuffer_readback.gd'}.items()}
                    validator=regional.validate_render
                    if case_name in ('test_palette_static_region_cache_domain_render','test_palette_static_region_prefix_render'):
                        hashes['base_fixture_sha256']=hashes['fixture_sha256'];hashes['fixture_sha256']=source_sha('godot/tests/probe_palette_static_region_domain.gd')
                        hashes['selector_sha256']=source_sha('godot/scripts/palette_shader_selector.gd');validator=regional.validate_domain_render
                    if case_name=='test_palette_static_region_prefix_render':
                        hashes['domain_fixture_sha256']=hashes['fixture_sha256'];hashes['fixture_sha256']=source_sha('godot/tests/probe_palette_static_region_prefix.gd');validator=regional.validate_prefix_render
                    value=validator(text,B,platform,hashes,presentation.hdr_readback_control_complete)
                    require(value==c['regional_numerical'],'Original regional reader result differs')
                    result['original_regional_controls']={'rows':len(value['rows']),'summary':value['summary'],'oracle':value['oracle']}
                elif case_name=='test_palette_side_alpha_transport_render':
                    alpha=one(text,'PALETTE_SIDE_ALPHA_TRANSPORT ');rgb=one(text,'PALETTE_SIDE_RGB_TRANSPORT ')
                    palette=git_bytes('godot/shaders/material_palette.gdshader')
                    functions=palette[palette.index(b'float material_side_rgb_component('):palette.index(b'vec4 material_side_colour(')]
                    fixture=git_bytes('godot/tests/test_palette_side_alpha_transport_render.gd').decode('utf-8')
                    expected=[int(s.strip(),0) for s in re.search(r'var expected: Array\[int\] = \[([^\]]+)\]',fixture).group(1).split(',')]
                    require(alpha['failures']==rgb['failures']==0 and alpha['values']==5127 and alpha['mismatches']==[]
                            and alpha['production_sha256']==digest(palette) and alpha['functions_sha256']==digest(functions)
                            and alpha['driver']==('opengl3_angle' if platform=='windows' else 'opengl3')
                            and len(rgb['values'])==len(expected)==26
                            and [v['expected_bits'] for v in rgb['values']]==expected
                            and all(v['expected_bits']==v['observed_bits'] for v in rgb['values']), 'Original side transport precision failed')
                    result['side_transport']={'alpha':alpha,'rgb_values':len(rgb['values'])}
                else:raise ValueError('Unregistered original numerical case '+case_name)
            cases.append(result)
    return binding|{'status':'PASS','platform':platform,'group':d['group'],'engine':identity,
                    'source_inputs_exactly_joined':2002,'source_input_map_sha256':digest(json.dumps(d['source']['inputs'],sort_keys=True).encode()),
                    'cases':cases,'original_descriptor_population_unchanged':True}

def main():
    result={'schema':'cybersand.completion005.B-final-rendering-gate-crosswalk.v1','application_source':B,'application_tree':TREE,
        'status':'running','original_reader_sha256':{p:source_sha(p) for p in READERS},
        'independent_replayer_sha256':sha(Path(__file__)),
        'full_original_source_receipts':full_receipts,
        'source_scope_note':'Original Linux full runner retains89 ancillary inputs; Windows full and both scoped readers retain2002. Linux scoped2002 are independently reconstructed from actual B Git blobs with only the two canonical B Linux LFS runtime identities materialized. No cross-platform text normalization.',
        'linux_scoped_materialized_runtime_bindings':linux_runtime_bindings,
        'provider_ledger_sha256':sha(provider_path),'artifacts':[]}
    for aid in [16346904337,16348126975,16348305752,16348586686,16348766659,16349197434,16350248932]:
        result['artifacts'].append(replay_presentation(aid))
    for aid in [16348866238,16348302478]:result['artifacts'].append(replay_strict(aid))
    for aid,platform in [(16349583133,'windows'),(16349348730,'linux'),(16350729090,'windows'),
                         (16348308433,'linux'),(16349673676,'windows'),(16349189378,'linux')]:
        result['artifacts'].append(replay_scoped(aid,platform))
    gates=[]
    for artifact in result['artifacts']:
        common={k:artifact[k] for k in ('artifact','run','attempt','job','status','source','tree')}
        for group in artifact.get('groups',[]):
            populations={}
            for case in group['cases']:
                if case['role']=='import':continue
                name=case['name'];populations.setdefault(name,[]).append({
                    'role':case['role'],'rows':case['raw_rows'],'log_member':case['log_member'],
                    'log_sha256':case['log_sha256'],'seconds':case['seconds'],
                    'original_deadline_seconds':case['timeout_seconds']})
            for name,records in populations.items():
                gates.append(common|{'gate':name,'platform':'Windows ANGLE','populations':records,
                    'scope':group['scope']})
        if artifact.get('rows')==106:
            gates.append(common|{'gate':'strict_full_history_visual','platform':'Windows ANGLE',
                'rows':106,'comparisons':212,'scope':artifact['scope']})
        domain=[]
        for case in artifact.get('cases',[]):
            if 'original_source_contract' in case:
                gates.append(common|{'gate':case['name'],'platform':artifact['platform'],
                    'checks':case['original_source_contract']['checks'],'log_member':case['log_member'],
                    'log_sha256':case['log_sha256']})
            if 'original_regional_controls' in case:
                value=case['original_regional_controls'];gates.append(common|{'gate':case['name'],
                    'platform':artifact['platform'],'rows':value['rows'],'checks':value['summary']['checks'],
                    'log_member':case['log_member'],'log_sha256':case['log_sha256'],'scope':value['summary']['scope']})
            if 'original_domain_controls' in case:domain.append(case)
            if 'side_transport' in case:
                gates.append(common|{'gate':'side_transport_precision','platform':artifact['platform'],
                    'alpha_values':case['side_transport']['alpha']['values'],'rgb_values':case['side_transport']['rgb_values'],
                    'log_member':case['log_member'],'log_sha256':case['log_sha256']})
        if domain:
            original=[c for c in domain if c['name']=='test_palette_material_domain_render']
            require(len(original)==1 and original[0]['original_domain_controls']['rows']==59,
                    'Crosswalk lost original59 domain rows')
            masks=sum(c['original_domain_controls']['rows'] for c in domain if c['name'] in scoped.MASK_CASES)
            require(masks==26,'Crosswalk lost original26 mask rows')
            gates.append(common|{'gate':'material_domain_render_and_retained_publication','platform':artifact['platform'],
                'original_exact_and_adverse_rows':59,'additional_mask_rows':masks,
                'retained_R8_RG8_exact_and_adverse_rows':len(original[0]['retained_binding_rows']),
                'scope':'Original own-full versus own-specialized exact HDR controls; Linux runs the explicitly forced bounded shader on native GL. This is separate from the historical native-byte-exact atlas.'})
    result['gates']=gates
    result.update(status='PASS',scope='Original named rendering/numerical populations replayed under their original readers, predicates, source/runtime identities and process deadlines. This does not qualify original Main60 repeatability, graphical Mature, full-history cold90, physical owner or Ready/merge.',
        unresolved_outside_numerical_scope=['Original Main60 repeatability/source-causal improvement','Original graphical Mature/focused timeouts','Original full-history cold90 failure','Physical Windows owner21+23 execution','Remaining admission/Ready-only gates'])
    path=EVIDENCE/'B-final-rendering-gate-crosswalk.json';path.write_text(json.dumps(result,sort_keys=True,indent=2)+'\n')
    print(json.dumps({'status':result['status'],'artifacts':len(result['artifacts']),'report':str(path),'sha256':sha(path)}))

if __name__=='__main__':main()
