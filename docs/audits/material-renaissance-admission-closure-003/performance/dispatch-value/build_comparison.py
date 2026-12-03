"""Fresh source-bound builds for the unselected dispatch-value comparison."""
import hashlib, io, json, pathlib, subprocess, sys, tarfile, time

repository=pathlib.Path(sys.argv[1]).resolve()
output=pathlib.Path(sys.argv[2]).resolve()
output.mkdir(parents=True,exist_ok=False)
registration_path=pathlib.Path(__file__).with_name('registration.json')
registration=json.loads(registration_path.read_bytes())
sha=lambda data:hashlib.sha256(data).hexdigest()
def git(*args):return subprocess.check_output(['git','-C',str(repository),*args])
def save(value): (output/'build-custody.json').write_text(json.dumps(value,indent=2)+'\n')
roles={'baseline':registration['ordinary_control'],'frozen':registration['frozen_control'],'candidate':registration['native_candidate']}
apparatus=git('show',registration['apparatus_source']+':'+registration['apparatus_path'])
(output/'material_renaissance.cpp').write_bytes(apparatus)
(output/'registration.json').write_bytes(registration_path.read_bytes())
custody={'schema':'cybersand.dispatch-value.build-custody.v1','source':git('rev-parse','HEAD').decode().strip(),
 'registration_sha256':sha(registration_path.read_bytes()),'compiler':subprocess.check_output(['g++','--version'],text=True),
 'apparatus_source':registration['apparatus_source'],'apparatus_sha256':sha(apparatus),
 'apparatus_blob':git('rev-parse',registration['apparatus_source']+':'+registration['apparatus_path']).decode().strip(),
 'cpuinfo':pathlib.Path('/proc/cpuinfo').read_text(),'roles':{}}
save(custody)
for role,source in roles.items():
 directory=output/(role+'-source'); directory.mkdir()
 raw=git('archive','--format=tar',source,'native/include','native/src')
 with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
  for member in archive:
   relative=pathlib.Path(member.name)
   assert not relative.is_absolute() and '..' not in relative.parts
   target=directory/relative
   if member.isdir():target.mkdir(parents=True,exist_ok=True)
   elif member.isfile():
    target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(archive.extractfile(member).read())
   else:raise RuntimeError('Unexpected native input '+member.name)
 row={'source':source,'tree':git('rev-parse',source+'^{tree}').decode().strip(),'archive_sha256':sha(raw),
      'inputs':[{'path':p.relative_to(directory).as_posix(),'bytes':p.stat().st_size,'sha256':sha(p.read_bytes())}
                for p in sorted(directory.rglob('*')) if p.is_file()]}
 binary=output/(role+'-ordinary')
 command=['taskset','-c','3','g++','-std=c++20','-O2','-pthread','-I',str(directory/'native/include')]
 command += [str(directory/'native/src'/name) for name in ['world.cpp','material_rules.cpp','scheduler_geometry.cpp','settled_world_discovery.cpp']]
 command += [str(output/'material_renaissance.cpp'),'-o',str(binary)]
 start=time.monotonic()
 try:
  proc=subprocess.run(command,capture_output=True,timeout=600)
  stdout,stderr=proc.stdout,proc.stderr
  receipt={'command':command,'returncode':proc.returncode,'natural_exit':proc.returncode>=0,'timed_out':False}
 except subprocess.TimeoutExpired as error:
  stdout,stderr=error.stdout or b'',error.stderr or b''
  receipt={'command':command,'returncode':None,'natural_exit':False,'timed_out':True}
 receipt.update(wall_seconds=time.monotonic()-start,stdout_sha256=sha(stdout),stderr_sha256=sha(stderr))
 (output/(role+'-build.stdout')).write_bytes(stdout);(output/(role+'-build.stderr')).write_bytes(stderr)
 row['build']=receipt;custody['roles'][role]=row;save(custody)
 if receipt['returncode']!=0:raise RuntimeError('Original build failed '+role)
 row['binary']={'bytes':binary.stat().st_size,'sha256':sha(binary.read_bytes())}
 nm=subprocess.check_output(['nm','-S','--defined-only',str(binary)],text=True)
 (output/(role+'.nm.txt')).write_text(nm);row['symbols']=[]
 for line in nm.splitlines():
  parts=line.split()
  if len(parts)!=4 or not any(token in parts[3] for token in ['update_rule_kernel','update_cell']):continue
  address,size,kind,name=parts
  body=subprocess.check_output(['objdump','-d','-C','--no-show-raw-insn','--start-address='+str(int(address,16)),
                               '--stop-address='+str(int(address,16)+int(size,16)),str(binary)])
  filename=role+'.symbol-'+str(len(row['symbols']))+'.disassembly.txt';(output/filename).write_bytes(body)
  row['symbols'].append({'symbol':subprocess.check_output(['c++filt',name],text=True).strip(),'bytes':int(size,16),
                         'disassembly':filename,'sha256':sha(body)})
 assert row['symbols'];save(custody)
 print('BUILT',role,row['binary']['sha256'],flush=True)
