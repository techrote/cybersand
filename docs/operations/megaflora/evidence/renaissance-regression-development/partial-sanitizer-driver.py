#!/usr/bin/env python3
"""Development ASan+UBSan matrix with leak detection explicitly absent."""
import hashlib, importlib.util, json, os, pathlib, shutil, time
BASE=pathlib.Path(__file__).resolve().parent
ROOT=BASE/'megaflora002-xeno-qualification-source'
SUITE=BASE/'megaflora002-xeno-renaissance-sanitizers'
OUT=BASE/'megaflora002-xeno-asan-ubsan-no-leak-run'
spec=importlib.util.spec_from_file_location('mr002',ROOT/'tools/material_renaissance_002/qualification.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
custody=module.custody
identity=custody.source_identity(ROOT)
assert not OUT.exists()
OUT.mkdir()
report={'schema':'cybersand.megaflora002.partial-sanitizer-development','schema_version':1,'scope':'Local GCC14.2 Linux AddressSanitizer and UndefinedBehaviorSanitizer only. Leak detection is disabled because the required leak-enabled process inspection failed. This does not satisfy the inherited full sanitizer gate.','status':'running','source_commit':identity['source_commit'],'source_tree':identity['source_tree'],'native_inputs':identity['native_inputs'],'leak_qualification':False,'environment':{'ASAN_OPTIONS':'detect_leaks=0:halt_on_error=1','UBSAN_OPTIONS':'halt_on_error=1:print_stacktrace=1'},'tests':[]}
environment=dict(os.environ);environment.update(report['environment'])
deadline=time.monotonic()+2700
try:
 for name in module.legacy.NATIVE_TESTS:
  ready=SUITE/(name+'.build.receipt.json')
  while not ready.is_file():
   if time.monotonic()>deadline:raise TimeoutError('Sanitizer build did not complete '+name)
   time.sleep(1)
  build_process=json.loads(ready.read_text())
  assert build_process['exit_code']==0 and build_process['status']=='passed'
  binary=SUITE/name
  binary_sha=custody.sha(binary)
  if name=='test_material_renaissance_quality':
   prior=json.loads((BASE/'cybersand/docs/operations/megaflora/evidence/renaissance-regression-development/sanitizer-environment.json').read_text())
   assert prior['binary_sha256']==binary_sha and prior['partial_exit_code']==0 and prior['partial_environment']==report['environment']
   source=BASE/'megaflora002-xeno-asan-no-leak-quality.log';log=OUT/(name+'.log');shutil.copy2(source,log)
   assert custody.sha(log)==prior['outputs']['asan-ubsan-no-leak-quality-smoke.log']['sha256']
   process={'status':'passed','exit_code':0,'command':[str(binary)],'log_sha256':custody.sha(log),'origin':'Previously executed exact-binary no-leak environment smoke; original log copied unchanged.'}
   custody.write(OUT/(name+'.receipt.json'),process)
  else:process=custody.run_process([str(binary)],OUT/(name+'.log'),environment,1200)
  assert custody.sha(binary)==binary_sha
  report['tests'].append({'name':name,'binary_sha256':binary_sha,**process})
  custody.write(OUT/'partial-sanitizer-execution.json',report)
  print('PARTIAL_NO_LEAK_PASS',name,flush=True)
 while not (SUITE/'native-build.json').is_file():
  if time.monotonic()>deadline:raise TimeoutError('Missing complete sanitizer build receipt')
  time.sleep(1)
 build=json.loads((SUITE/'native-build.json').read_text())
 assert build['status']=='built-not-executed' and build['sanitizers'] is True
 assert {r['name']:r['binary_sha256'] for r in report['tests']}=={r['name']:r['binary_sha256'] for r in build['tests']}
 after=custody.source_identity(ROOT)
 assert after==identity
 report.update(status='passed-without-leak-qualification',source_unchanged=True,build_sha256=custody.sha(SUITE/'native-build.json'))
except BaseException as error:
 report.update(status='failed',error=str(error))
 raise
finally:
 report['files_sha256']=module.legacy.inventory(OUT,('partial-sanitizer-execution.json',))
 custody.write(OUT/'partial-sanitizer-execution.json',report)
