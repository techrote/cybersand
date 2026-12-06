from pathlib import Path
import hashlib,io,json,subprocess,sys,tarfile,types
repository=Path('/workspace/scratch/f77d6abb986b/qualification-source-85fc');source='85fcad8363c90688d9049eb90000575bf8e6ecbc'
base=Path('build/hosted-46837479025/artifact-15586954411/extracted').resolve()
def git(*args):return subprocess.check_output(['git','-C',str(repository),*args])
def load(name,path):
 mod=types.ModuleType(name);mod.__file__=str(repository/path);sys.modules[name]=mod
 exec(compile(git('show',source+':'+path),path,'exec'),mod.__dict__);return mod
custody=load('run_material_audition_qualification','tools/ci/run_material_audition_qualification.py')
qualification=load('frozen_botanical_qualification','tools/megaflora002/qualification.py')
candidate=json.loads((base/'build/renaissance-linux/material-audition-candidate.json').read_text())
assert candidate['source_commit']==source and candidate['source_tree']==git('rev-parse',source+'^{tree}').decode().strip()
runtime=base/'build/renaissance-linux/libcybersand_native.linux.x86_64.so'
assert custody.sha(runtime)==candidate['native_sha256'] and runtime.stat().st_size==candidate['native_bytes']
assert custody.sha(base/'build/renaissance-linux/toolchain.txt')==candidate['toolchain_sha256']
archive=git('archive',source,'--',*custody.SOURCE_DIRS,'materials',*custody.SOURCE_EXCLUDES)
inputs={}
with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
 for row in tar:
  if not row.isfile() or row.name.endswith('.uid'):continue
  data=tar.extractfile(row).read();path=Path(row.name)
  if path.suffix in custody.TEXT_SUFFIXES or path.name in custody.TEXT_FILENAMES:data=data.replace(b'\r\n',b'\n')
  inputs[row.name]=hashlib.sha256(data).hexdigest()
assert inputs==candidate['execution_inputs'],set(inputs)^set(candidate['execution_inputs'])
native={name:digest for name,digest in inputs.items() if name.startswith(('native/include/','native/src/','godot/native_extension/')) and Path(name).suffix in custody.NATIVE_SUFFIXES}
assert native==candidate['native_inputs']
directory=base/'evidence/botanical';report=json.loads((directory/'execution.json').read_text());reviewed=qualification.verify_execution(directory,candidate,report['godot_sha256']);value=reviewed['completion']
for row,name in zip(report['cases'],['import.log','app.log']):
 assert row['log_sha256']==custody.sha(directory/name)
 assert not custody.ERRORS.search((directory/name).read_text())
assert custody.completion((directory/'app.log').read_text(),'MEGAFLORA_APP_RESULT')==value
result={'schema':'cybersand.megaflora-performance.independent-linux-application-review.v1','status':'passed','execution_source':source,'source_tree':candidate['source_tree'],'native_sha256':candidate['native_sha256'],'toolchain_sha256':candidate['toolchain_sha256'],'original_artifact':15586954411,'all_execution_inputs_rehashed_against_git':len(inputs),'native_input_count':len(native),'all_thirteen_original_scenes_validated':True,'all_26_original_framebuffers_rehashed':True,'all_native_census_and_authored_generation_checks':True,'ordinary_workbench_observations':value['workbench_frame_observations'],'source_identity':value['source_identity'],'direct_native_smoke':value['direct_native_smoke'],'source_bound_original_graphical_qualification':True,'physical_owner_acceptance':False,'scope':'Independent readback of original hosted Linux graphical execution, not physical Windows owner qualification. Software-rendered frame times are retained separately from native throughput.'}
Path('build/hosted-46837479025/independent-linux-application-review.json').write_text(json.dumps(result,indent=2)+'\n')
print('PASS original Linux app',len(inputs),'source inputs',len(value['landscapes']),'scenes',len(value['frames'])+len(value['comparison_frames']),'actual frames')
