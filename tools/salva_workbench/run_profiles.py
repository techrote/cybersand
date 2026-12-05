#!/usr/bin/env python3
"""Bounded actual-Workbench population campaign with resident memory."""
import argparse, ctypes, json, os, signal, subprocess, time
from pathlib import Path
from run_probes import ROOT, PLATFORM, head, sha, source, identity, native_runtime, prepare_engine

def resident(pid):
    if os.name != 'nt':
        fields = {}
        for line in Path('/proc', str(pid), 'status').read_text().splitlines():
            key, _, value = line.partition(':')
            if key in {'VmRSS','VmHWM'}: fields[key] = int(value.split()[0])*1024
            if key == 'Threads': fields[key] = int(value)
        return {'rss_bytes':fields.get('VmRSS'), 'peak_rss_bytes':fields.get('VmHWM'), 'threads':fields.get('Threads')}
    from ctypes import wintypes
    class Counters(ctypes.Structure):
        _fields_ = [('cb',wintypes.DWORD),('PageFaultCount',wintypes.DWORD)] + [(name,ctypes.c_size_t) for name in
            ('PeakWorkingSetSize','WorkingSetSize','QuotaPeakPagedPoolUsage','QuotaPagedPoolUsage',
             'QuotaPeakNonPagedPoolUsage','QuotaNonPagedPoolUsage','PagefileUsage','PeakPagefileUsage','PrivateUsage')]
    kernel = ctypes.WinDLL('kernel32',use_last_error=True)
    kernel.OpenProcess.argtypes = [wintypes.DWORD,wintypes.BOOL,wintypes.DWORD]
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    psapi = ctypes.WinDLL('psapi',use_last_error=True)
    psapi.GetProcessMemoryInfo.argtypes = [wintypes.HANDLE,ctypes.POINTER(Counters),wintypes.DWORD]
    handle = kernel.OpenProcess(0x410,False,pid)
    if not handle: raise OSError(ctypes.get_last_error(),'OpenProcess')
    try:
        values = Counters(); values.cb = ctypes.sizeof(values)
        if not psapi.GetProcessMemoryInfo(handle,ctypes.byref(values),values.cb): raise OSError(ctypes.get_last_error(),'GetProcessMemoryInfo')
        return {'rss_bytes':values.WorkingSetSize,'peak_rss_bytes':values.PeakWorkingSetSize,'threads':None}
    finally: kernel.CloseHandle(handle)

def execute(engine, folder, config, graphical, rayon=None, script='measure_workbench_salva.gd', extra_args=()):
    folder.mkdir()
    flags = ['--rendering-method','gl_compatibility','--resolution','1920x1080'] if graphical else ['--headless']
    command = [str(engine),'--audio-driver','Dummy','--path',str(ROOT/'godot'),*flags,
               '--script','res://tests/'+script,'--']
    command += ['--profile-'+key+'='+(str(value).lower() if isinstance(value,bool) else str(value)) for key,value in config.items()]
    command += list(extra_args)
    memory, errors = [], []
    started = time.monotonic()
    timed_out = False
    env = dict(os.environ,CYBERSAND_TEST_ARTIFACT_DIR=str(folder))
    if rayon == 'auto': env.pop('RAYON_NUM_THREADS',None)
    elif rayon is not None: env['RAYON_NUM_THREADS'] = str(rayon)
    with (folder/'process.log').open('wb') as log:
        child = subprocess.Popen(command,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,env=env,start_new_session=os.name!='nt')
        pid = None
        while child.poll() is None:
            if time.monotonic()-started > 360:
                timed_out = True
                if os.name=='nt': subprocess.run(['taskkill','/PID',str(child.pid),'/T','/F'],capture_output=True,check=False)
                else: os.killpg(child.pid,signal.SIGKILL)
                break
            ready = folder/'profile-process.json'
            try:
                if pid is None and ready.exists(): pid = int(json.loads(ready.read_text())['pid'])
                if pid is not None: memory.append(dict(resident(pid),elapsed_seconds=time.monotonic()-started))
            except (OSError,ValueError,KeyError) as error:
                if len(errors)<8: errors.append(str(error))
            time.sleep(0.1)
        child.wait(timeout=15)
    result_file = folder/'workbench-salva-profile.json'
    result = json.loads(result_file.read_text()) if result_file.exists() else {}
    row = {'config':config,'rayon_threads':rayon,'effective_rayon_num_threads':env.get('RAYON_NUM_THREADS'),
           'process_exit':child.returncode,'timed_out':timed_out,'natural_completion':not timed_out,
           'wall_seconds':time.monotonic()-started,'result':result,'memory_samples':len(memory),'memory_errors':errors,
           'memory_scope':'Whole engine process including startup and warmup; 100 ms resident samples and OS lifetime high-water mark',
           'maximum_observed_rss_bytes':max((x['rss_bytes'] for x in memory if x['rss_bytes'] is not None),default=None),
           'process_peak_rss_bytes':max((x['peak_rss_bytes'] for x in memory if x['peak_rss_bytes'] is not None),default=None),
           'maximum_threads':max((x['threads'] for x in memory if x['threads'] is not None),default=None),
           'log_sha256':sha(folder/'process.log'),
           'samples_sha256':sha(folder/'profile-samples.json') if (folder/'profile-samples.json').exists() else None}
    row['status'] = 'PASS' if not timed_out and child.returncode==0 and result.get('ok') is True else 'FAIL'
    (folder/'process.json').write_text(json.dumps(row,indent=2)+'\n')
    (folder/'resident-samples.json').write_text(json.dumps(memory,indent=2)+'\n')
    return row

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--engine-archive',type=Path,required=True)
    parser.add_argument('--native-manifest',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--graphical',action='store_true')
    args = parser.parse_args()
    out = args.output.resolve(); out.mkdir(parents=True,exist_ok=False)
    engine, info = prepare_engine(args.engine_archive.resolve())
    runtime = identity(engine,info,args.native_manifest.resolve())
    custody = source()
    configs = [('native-0',{'mode':'native','particles':0}),('selected-0',{'mode':'salva','particles':0})]
    populations = [64,128,256,512,1024,2048,4096,8192] if not args.graphical else [256,1024]
    configs += [('particles-'+str(n),{'particles':n}) for n in populations]
    configs += [('bodies-and-native-water',{'particles':256,'bodies':3,'native-water':True})]
    if not args.graphical:
        configs += [('sustained-'+str(n),{'particles':n,'rayon':1,
            'horizon':'fixed_intervals','seconds':0,'intervals':3600}) for n in [1024,2048]]
        # Same 512-cell basin, particle coordinates and physical horizon;
        # only the authored native World extent changes in this group.
        configs += [('world-'+str(n),{'particles':256,'extent':n,'basin':512,
            'horizon':'fixed_intervals','seconds':0,'intervals':600}) for n in [512,1024,2048]]
        configs += [('native-workers-'+str(n),{'particles':512,'workers':n,
            'horizon':'fixed_intervals','seconds':0,'intervals':600}) for n in [0,1]]
        # Explicit auto removes inherited settings. All four cases advance
        # the same 600 full intervals after the same 30-interval warmup.
        configs += [('rayon-'+str(n),{'particles':512,'rayon':n,
            'horizon':'fixed_intervals','seconds':0,'intervals':600}) for n in ['auto',1,2,4]]
    else:
        configs += [('sustained-512',{'particles':512,'rayon':1,
            'horizon':'fixed_intervals','seconds':0,'intervals':1800})]
    receipt = {'head':head(),'platform':PLATFORM,'graphical':args.graphical,'runtime':runtime,'engine':info,
               'source':custody,'cases':[],'status':'FAIL','owner_physical_acceptance':False}
    largest_failed = None
    for label, overrides in configs:
        config = dict(mode='salva',particles=256,extent=1024,seconds=10,intervals=120,workers=0)
        config.update(overrides)
        rayon = config.pop('rayon',None)
        population_case = label.startswith(('particles-','sustained-'))
        if population_case and largest_failed is not None and config['particles']>largest_failed:
            receipt['cases'].append({'name':label,'status':'NOT_RUN','reason':'Lower population did not complete bounded campaign','config':config})
            continue
        row = execute(engine,out/label,config,args.graphical,rayon)
        row['name'] = label
        receipt['cases'].append(row)
        if population_case and row['status']!='PASS': largest_failed = config['particles']
        (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
        print(label,row['status'],flush=True)
    if source()!=custody or identity(engine,info,args.native_manifest.resolve())!=runtime: raise ValueError('Performance source/runtime changed')
    statuses = [row['status'] for row in receipt['cases']]
    receipt['status'] = 'PASS' if all(x=='PASS' for x in statuses) else 'PARTIAL'
    (out/'receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print(json.dumps({'status':receipt['status'],'cases':len(statuses),'head':head()}))
    return 0 if any(row['status']=='PASS' and row.get('result',{}).get('population_requested',0)>0 for row in receipt['cases']) else 1

if __name__=='__main__': raise SystemExit(main())
