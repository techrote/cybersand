from pathlib import Path
import hashlib,json,subprocess,re
root=Path('/workspace/scratch/53dd52080383/dispatch-value-comparison-01');report=json.loads((root/'build-custody.json').read_text());sha=lambda b:hashlib.sha256(b).hexdigest()
out={'schema':'cybersand.material-closure-003.dispatch-abi-independent-review.v1','execution_source':report['source'],'native_source':report['roles']['candidate']['source'],'build_custody_sha256':sha((root/'build-custody.json').read_bytes()),'compiler':'g++14.2.0','actual_cpu':'Intel Xeon Platinum8573C','selected_for_principal':False,'roles':{}}
for role,v in report['roles'].items():
 binary=root/(role+'-ordinary');assert sha(binary.read_bytes())==v['binary']['sha256']
 nm=subprocess.check_output(['taskset','-c','0','nm','-S','--defined-only',str(binary)],text=True);matches={}
 for line in nm.splitlines():
  p=line.split()
  if len(p)!=4 or not ('update_cell' in p[3] or 'update_rule_kernel' in p[3]):continue
  symbol=subprocess.check_output(['c++filt',p[3]],text=True).strip()
  if symbol.startswith('cybersand::World::update_') and '{lambda' not in symbol:matches[symbol]=(int(p[0],16),int(p[1],16))
 assert len(matches)==2
 reviewed=[]
 for s in v['symbols']:
  if s['symbol'] not in matches:continue
  address,size=matches[s['symbol']];assert size==s['bytes']
  raw=subprocess.check_output(['taskset','-c','0','objdump','-d','-C','--no-show-raw-insn','--start-address='+str(address),'--stop-address='+str(address+size),str(binary)])
  assert raw==(root/s['disassembly']).read_bytes() and sha(raw)==s['sha256']
  lines=raw.decode().splitlines();start=next(i for i,l in enumerate(lines) if l.endswith('>:') and '<'+s['symbol']+'>' in l)
  prologue=lines[start:start+21];m=re.search(r'sub\s+\$0x([0-9a-f]+),%rsp','\n'.join(prologue))
  calls=[lines[max(start,i-13):i+4] for i,l in enumerate(lines) if re.search(r'\bcall\b',l) and 'World::update_rule_kernel(' in l] if 'update_cell(' in s['symbol'] else []
  reviewed.append({'symbol':s['symbol'],'bytes':size,'sha256':s['sha256'],'prologue_reservation_bytes':int(m.group(1),16),'prologue':prologue,'rule_call_sites':calls,'actual_binary_regeneration_equal':True})
 out['roles'][role]={'source':v['source'],'actual_binary_sha256':v['binary']['sha256'],'main_symbols':reviewed}
out['interpretation']={'semantic_review':'Two immutable enum classifications are passed in a private transient aggregate; local extraction preserves the complete rule body, recursive Combustible override and observed/literal certificate call sites. No World/cell fields are added.',
 'frozen_sysv_arguments':['rdi=this','rsi=kernel','rdx=material','rcx=x','r8=y','r9=effects','stack=cursor','stack=botanical_evaluation'],
 'candidate_sysv_arguments':['rdi=this','rsi=kernel/material aggregate','rdx=x','rcx=y','r8=effects','r9=cursor','stack=botanical_evaluation'],
 'outgoing_stack':'One eight-byte argument payload is removed, but its push is replaced by eight-byte alignment padding. Ordinary outgoing stack adjustment remains sixteen bytes.',
 'main_code_size':'update_cell grows918 to927 bytes; update_rule_kernel grows73205 to73278. Lambdas excluded.',
 'reservations':'update_cell prologue remains168 bytes; rule dispatcher falls696 to680 bytes.',
 'scope':'Actual GCC14.2 machine-code observations only. These are not complete transitive stack usage, RSS, AMD causality or performance qualification.'}
out['reviewer_sha256']=sha(Path(__file__).read_bytes())
p=Path('/workspace/scratch/53dd52080383/performance-a/dispatch-value-independent-codegen.json');p.write_text(json.dumps(out,indent=2,sort_keys=True)+'\n')
print(json.dumps({'verified_actual_main_symbols':6,'interpretation':out['interpretation']},indent=2))
