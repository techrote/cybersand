"""Independently replay frozen application validators over downloaded raw artifacts."""
import argparse,hashlib,importlib.util,json,sys,tempfile,types,zipfile
from pathlib import Path,PurePosixPath
import subprocess

S='7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
ROOT=Path(__file__).resolve().parents[2]
OBSERVER_COMMIT='5310e6d6827f3960442592ae814aa1bd55d6b507'
OBSERVER_PATH='.github/qualification/megaflora_delivery_008_sitecustomize.py'
R=None
pub=None
observer=None
observer_path=ROOT/OBSERVER_PATH


def initialize(checkout):
 global R,pub,observer
 R=checkout.resolve()
 need(subprocess.check_output(['git','-C',str(R),'rev-parse','HEAD']).decode().strip()==S,
      'Original validator checkout must be the exact R2 frozen source')
 original=subprocess.check_output(['git','-C',str(ROOT),'show',OBSERVER_COMMIT+':'+OBSERVER_PATH])
 need(observer_path.read_bytes()==original,'Registered exact48 observer apparatus changed')
 spec=importlib.util.spec_from_file_location('desktop_observer008',observer_path)
 observer=importlib.util.module_from_spec(spec);spec.loader.exec_module(observer);observer.install()
 sys.path.insert(0,str(R/'tools/material_convergence'))
 spec=importlib.util.spec_from_file_location('desktop_frozen_publication008',R/'tools/material_convergence/publication.py')
 pub=importlib.util.module_from_spec(spec);sys.modules[spec.name]=pub;spec.loader.exec_module(pub)

def sha(b):return hashlib.sha256(b).hexdigest()
def need(test,why):
 if not test:raise ValueError(why)
def original_modules():
 found={};pending=[pub];seen=set()
 while pending:
  module=pending.pop()
  if id(module) in seen:continue
  seen.add(id(module));raw=getattr(module,'__file__',None)
  if not raw:continue
  path=Path(raw).resolve()
  if not path.is_relative_to(R):continue
  relative=path.relative_to(R).as_posix();frozen=pub.custody.git(R,'show',S+':'+relative);need(path.read_bytes()==frozen,'Validator changed: '+relative);found[relative]=sha(frozen)
  pending.extend(value for value in vars(module).values() if isinstance(value,types.ModuleType))
 return found

def archive(path,expected,destination):
 need(sha(path.read_bytes())==expected,'Artifact digest differs: '+str(path));members={}
 with zipfile.ZipFile(path) as z:
  need(len(z.namelist())==len(set(z.namelist())),'Duplicate artifact member')
  for info in z.infolist():
   p=PurePosixPath(info.filename);need(not p.is_absolute() and '..' not in p.parts and '\\' not in info.filename,'Unsafe artifact member')
   if info.is_dir():continue
   data=z.read(info);members[info.filename]=sha(data)
   if 'userdata' not in p.parts:
    target=destination/info.filename;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
 return members

def review(a):
 initialize(a.checkout)
 validators=original_modules();report={'schema':'cybersand.megaflora008.current-desktop-byte-review.v1','source_commit':S,'platform':a.platform,'workflow_run':47628568126,'status':'INCOMPLETE','unchanged_validator_source_sha256':validators,'reviewer_sha256':sha(Path(__file__).read_bytes()),'observer_apparatus_commit':OBSERVER_COMMIT,'observer_contract':{'id':'original40-plus-living8-exact-v1','adapter_sha256':sha(observer_path.read_bytes()),'original_contract_sha256':observer.CONTRACT_SHA256,'additional_frames':list(observer.LIVING),'required_frames':48,'frozen_source_files_changed':False,'predicates_changed':False},'physical_owner_acceptance':False,'runtime_publication_eligible':False}
 try:
  with tempfile.TemporaryDirectory(prefix='megaflora-c-current-',dir=a.temporary) as tmp:
   t=Path(tmp);report['archive_member_sha256']={}
   for label in ('build','application','legacy'):
    path=getattr(a,label);digest=getattr(a,label+'_sha');directory=t/label;directory.mkdir();report['archive_member_sha256'][label]=archive(path,digest,directory)
   candidates=list((t/'build').rglob('material-audition-candidate.json'));need(len(candidates)==1,'Ambiguous runtime candidate')
   c=json.loads(candidates[0].read_text());build=candidates[0].parent
   need(c['source_commit']==S and c['platform']==a.platform,'Candidate source/platform differs')
   runtime=build/Path(c['artifact']).name;need(pub.custody.sha(runtime)==c['native_sha256'],'Actual runtime bytes differ')
   # Complete native/application input ledger already independently reduced in
   # the exact outer-build review, and is joined again by source here.
   input_review=json.loads(a.runtime_review.read_text());need(input_review['status']=='PASS-RUNTIME-BYTE-CUSTODY' and input_review['source_commit']==S and input_review['artifact_sha256']==a.build_sha and input_review['native_sha256']==c['native_sha256'],'Independent complete input review differs')
   need(len(c['execution_inputs'])==input_review['execution_inputs_verified']==2990 and len(c['native_inputs'])==input_review['native_inputs_verified']==132,'Complete input population differs')
   base=t/'application'
   if (base/'evidence').is_dir():base=base/'evidence'
   need((base/('windows' if a.platform=='windows' else 'graphical')).is_dir(),'Unexpected application artifact layout')
   engine='d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c' if a.platform=='windows' else 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'
   scenes=base/('windows' if a.platform=='windows' else 'headless');displayed=scenes if a.platform=='windows' else base/'graphical';results={}
   results['material_audition']=pub.renaissance.audition_package.verified_execution(scenes/'audition',c,graphical=a.platform=='windows',platform=a.platform,godot_digest=engine,additional_frames=pub.captures.AUDITION_SCENES)
   results['renaissance']=pub.renaissance.verify_execution(scenes/'renaissance',c,a.platform=='windows',engine)
   if a.platform=='linux':
    results['graphical_material_audition']=pub.renaissance.audition_package.verified_execution(displayed/'audition',c,graphical=True,platform=a.platform,godot_digest=engine,additional_frames=pub.captures.AUDITION_SCENES)
    results['graphical_renaissance']=pub.renaissance.verify_execution(displayed/'renaissance',c,True,engine)
   results['198_slot_presentation']=pub.renaissance.verify_presentation(displayed/'presentation',c,engine)
   results['botanical13']=pub.botanical.verify_execution(base/('windows-botanical' if a.platform=='windows' else 'botanical'),c,engine)
   results['legacy10']=pub.evaluator.legacy_app.verify_execution(t/'legacy/legacy-botanical',c,engine)
   results['mature_application']=pub.app.verify_execution(R,base/('windows-performance-app' if a.platform=='windows' else 'performance-app'),c,engine)
   native_dir=base/('windows-renaissance-native' if a.platform=='windows' else 'renaissance-native')
   if native_dir.is_dir():
    native_build=build/'native' if a.platform=='windows' else base/'renaissance-build'
    results['renaissance_native']=pub.verify_native(native_build,native_dir,c,sanitizers=False)
   report['scope_results']={key:{k:v for k,v in value.items() if k in ('status','schema','graphical','source_commit','source_tree','native_sha256','checks','failures','godot_sha256','required_frames','script')} for key,value in results.items()}
   for key in ('botanical13','legacy10'):
    completion=results[key]['completion'];report[key]={'checks':completion['checks'],'scenes':len(completion['landscapes']),'frames':len(completion['frames'])+len(completion['comparison_frames']),'workbench_frame_observations':completion['workbench_frame_observations']}
   mature=results['mature_application'];v=mature['completion'] if 'completion' in mature else json.loads((base/('windows-performance-app' if a.platform=='windows' else 'performance-app')/'frames/megaflora-performance-app.json').read_text());report['mature_application']={k:v[k] for k in ('checks','failures','play_windows') if k in v};report['mature_application']['samples']=len(v.get('samples',[]));report['mature_application']['performance_summary']={k:v['performance'][k] for k in ('natural_shutdown','cut_tick','response_steps','cut_cells','regrown_cut_cells')}
   report.update(status='PASS-ORIGINAL-CURRENT-AND-LEGACY-DESKTOP-SCOPES',source_tree=c['source_tree'],native_sha256=c['native_sha256'],godot_sha256=engine,runtime_review_sha256=pub.custody.sha(a.runtime_review),artifacts={label:{'id':getattr(a,label+'_id'),'sha256':getattr(a,label+'_sha'),'bytes':getattr(a,label).stat().st_size} for label in ('build','application','legacy')},extracted_archive_execution_claimed=False)
 except BaseException as error:report.update(status='FAIL-DESKTOP-REVIEW',error=str(error));raise
 finally:a.output.write_text(json.dumps(report,sort_keys=True,indent=2)+'\n')
 print(json.dumps({k:report[k] for k in ('status','source_commit','platform','native_sha256')},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--checkout',type=Path,required=True);p.add_argument('--platform',choices=['linux','windows'],required=True)
 for label in ('build','application','legacy'):
  p.add_argument('--'+label,type=Path,required=True);p.add_argument('--'+label+'-sha',required=True);p.add_argument('--'+label+'-id',type=int,required=True)
 for key in ('runtime-review','output','temporary'):p.add_argument('--'+key,type=Path,required=True)
 review(p.parse_args())
