from pathlib import Path
import datetime
import hashlib
import json
import subprocess

ROOT = Path('/workspace/scratch/53dd52080383/material-native-aux')
OUT = Path(__file__).parent
BUILD = ROOT / 'build'
BUILD.mkdir(exist_ok=True)
FLAGS = ['-std=c++20', '-O2', '-g0', '-pthread', '-I', str(ROOT/'native/include')]
FLAGS += ['-D'+name for name in (
    'CYBERSAND_EPOCH_CLEAR_VERIFY', 'CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE',
    'CYBERSAND_VERIFY_ACTIVITY_SUMMARIES', 'CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE',
    'CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE', 'CYBERSAND_NATIVE_WORK_PROFILE',
    'CYBERSAND_PHYSICAL_HASH_ORACLE', 'CYBERSAND_VERIFY_RESIDENT_ORDER')]
report = {
    'schema': 'cybersand.material-convergence.native-compatibility-checks.v1',
    'started_utc': datetime.datetime.now(datetime.timezone.utc).isoformat(),
    'compiler': subprocess.check_output(['c++','--version'],text=True),
    'flags': FLAGS, 'commands': [], 'selected_primary_modified': False,
    'source_commit': subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),
    'source_tree': subprocess.check_output(['git','rev-parse','HEAD^{tree}'],cwd=ROOT,text=True).strip(),
    'source_inputs': {name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in subprocess.check_output(['git','ls-files','native/include','native/src','native/tests'],cwd=ROOT,text=True).splitlines()},
    'host_uname':subprocess.check_output(['uname','-a'],text=True).strip(),
    'logical_cpu_affinity':'3-4',
    'scope': 'Focused auxiliary Linux native composition only; no performance, Windows or application claim.',
}

def run(name, command, budget=300):
    log = OUT / (name+'.log')
    receipt = {'name':name, 'command':command, 'cwd':str(ROOT), 'watchdog_seconds':budget,
               'started_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(), 'status':'running'}
    report['commands'].append(receipt)
    (OUT/'focused-checks.json').write_text(json.dumps(report,indent=2)+'\n')
    with log.open('wb') as stream:
        try:
            result = subprocess.run(command,cwd=ROOT,stdout=stream,stderr=subprocess.STDOUT,timeout=budget)
        except subprocess.TimeoutExpired:
            receipt.update(status='incomplete', reason='functional watchdog expired',
                           completed_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                           log_sha256=hashlib.sha256(log.read_bytes()).hexdigest())
            report['status'] = 'incomplete'
            (OUT/'focused-checks.json').write_text(json.dumps(report,indent=2)+'\n')
            raise
    receipt.update(returncode=result.returncode, status='passed' if result.returncode==0 else 'failed',
                   completed_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                   log_sha256=hashlib.sha256(log.read_bytes()).hexdigest())
    (OUT/'focused-checks.json').write_text(json.dumps(report,indent=2)+'\n')
    print(name,receipt['status'],flush=True)
    if result.returncode:
        report['status'] = 'failed'
        (OUT/'focused-checks.json').write_text(json.dumps(report,indent=2)+'\n')
        print(log.read_text(errors='replace')[-6000:],flush=True)
        raise SystemExit(result.returncode)

objects=[]
for source in ('world','material_rules','scheduler_geometry','settled_world_discovery'):
    obj=BUILD/(source+'.o')
    run('build-'+source,['c++',*FLAGS,'-c',str(ROOT/'native/src'/(source+'.cpp')),'-o',str(obj)],600)
    objects.append(str(obj))
for name in ('test_material_convergence_prepared','test_botanical_cache_mutations',
             'test_botanical_cache_residency','test_epoch_clear_certificate','test_epoch_wrap',
             'test_physical_hash_oracle','test_wave_mask_extremes','test_persistent_worker_pool'):
    exe=BUILD/name
    extra = ['-DCYBERSAND_PHYSICAL_HASH_ORACLE_STANDALONE'] if name == 'test_physical_hash_oracle' else []
    # The pool test changes the header layout with TEST_HOOKS and must remain
    # a standalone translation unit; linking normal World objects violates ODR.
    link_objects = [] if name == 'test_persistent_worker_pool' else objects
    run('link-'+name,['c++',*FLAGS,*extra,*link_objects,str(ROOT/'native/tests'/(name+'.cpp')),'-o',str(exe)],600)
    run('run-'+name,[str(exe)],600)
assert subprocess.check_output(['git','diff','--name-only','HEAD'],cwd=ROOT,text=True).strip() == '', 'Auxiliary source changed'
report.update(completed_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),status='passed',
              binary_sha256={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in BUILD.iterdir() if p.is_file()})
(OUT/'focused-checks.json').write_text(json.dumps(report,indent=2)+'\n')
