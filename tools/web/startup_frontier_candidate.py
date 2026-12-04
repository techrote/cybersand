"""Produce a separate, sealed diagnostic derivative of the pinned Threaded evaluator.
No production export is modified. Exact generated anchors are deliberately fail-closed.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
from payload_integrity import verify_payload


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def transform(source, arm):
    if arm not in ('observe', 'reject'):
        raise ValueError('unknown startup arm')
    def replace(old, new):
        nonlocal source
        if source.count(old) != 1:
            raise ValueError('generated startup anchor mismatch: ' + old[:100])
        source = source.replace(old, new, 1)
    # Main realm only. No extra worker messages or scheduler callbacks.
    replace('var Module=moduleArg;', '''var Module=moduleArg;var csStartup=(event,detail={})=>{if(typeof window==="undefined")return;try{var state=window.__csStartupFrontier??=( {events:[],omitted:0} );if(state.events.length<512)state.events.push({event,t:performance.now(),...detail});else state.omitted++}catch{}};csStartup("factory-entry");var csWorkerIds=new WeakMap(),csNextWorker=0;''')
    replace('function receiveInstance(instance,module){', 'function receiveInstance(instance,module){csStartup("main-instance-received",{memory_bytes:wasmMemory?.buffer?.byteLength??null});')
    replace('var loadDylibs=async()=>{', 'var loadDylibs=async()=>{csStartup("dylibs-begin",{libraries:dynamicLibraries.slice()});')
    replace('for(var lib of dynamicLibraries){await loadDynamicLibrary(lib,{loadAsync:true,global:true,nodelete:true,allowUndefined:true})}', '''for(var lib of dynamicLibraries){csStartup("dylib-begin",{lib});try{await loadDynamicLibrary(lib,{loadAsync:true,global:true,nodelete:true,allowUndefined:true});csStartup("dylib-complete",{lib})}catch(error){csStartup("dylib-rejected",{lib,error:String(error).slice(0,320)});throw error}}''')
    replace('removeRunDependency("loadDylibs")', 'csStartup("dylibs-complete");removeRunDependency("loadDylibs")')
    replace('({module:binary,instance}=await WebAssembly.instantiate(binary,info))', 'csStartup("dylib-wasm-instantiate-begin",{lib:libName,bytes:binary.byteLength});({module:binary,instance}=await WebAssembly.instantiate(binary,info));csStartup("dylib-wasm-instantiate-complete",{lib:libName})')
    replace('worker=new Worker(pthreadMainJs,{name:"em-pthread"});', 'var csId=++csNextWorker;csStartup("worker-construct-begin",{id:csId});worker=new Worker(pthreadMainJs,{name:"em-pthread"});csWorkerIds.set(worker,csId);csStartup("worker-constructed",{id:csId});')
    replace('worker.postMessage({cmd:"load",handlers,wasmMemory,wasmModule,dynamicLibraries,sharedModules})', 'csStartup("pthread-load-send",{id:csWorkerIds.get(worker)});worker.postMessage({cmd:"load",handlers,wasmMemory,wasmModule,dynamicLibraries,sharedModules})')
    replace('worker.loaded=true;onFinishedLoading(worker)', 'csStartup("pthread-loaded-ack",{id:csWorkerIds.get(worker)});worker.loaded=true;onFinishedLoading(worker)')
    replace('worker.postMessage(msg,threadParams.transferList)', 'csStartup("pthread-run-send",{id:csWorkerIds.get(worker)});worker.postMessage(msg,threadParams.transferList)')
    replace('function initRuntime(){runtimeInitialized=true;', 'function initRuntime(){csStartup("runtime-init-enter");runtimeInitialized=true;')
    replace('Module["calledRun"]=true;if(ABORT)return;initRuntime();preMain();', 'Module["calledRun"]=true;if(ABORT)return;initRuntime();preMain();csStartup("runtime-init-complete");')
    # Actual Godot loader callbacks; the separate page report observes scene and controls.
    replace("function done(result) {", "function done(result) {\n                    window.__csStartupFrontier?.events.push({event:'main-wasm-instantiate-complete',t:performance.now()});")
    replace('WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done);', "window.__csStartupFrontier?.events.push({event:'main-wasm-streaming-begin',t:performance.now()});\n                    WebAssembly.instantiateStreaming(Promise.resolve(r), imports).then(done);")
    replace('me.rtenv = module;', "window.__csStartupFrontier?.events.push({event:'godot-rtenv-publication',t:performance.now()});\n                                    me.rtenv = module;")
    if arm == 'reject':
        # The failure occurs before preRun/worker load dispatch. Do not release the
        # dependency or run partial modules. Retain the original failure and refuse.
        replace('var readyPromiseResolve,readyPromiseReject;', 'var readyPromiseResolve,readyPromiseReject,csStartupFailure;')
        replace('LDSO.init();loadDylibs();wasmModule=module;', '''LDSO.init();loadDylibs().catch(error=>{if(ENVIRONMENT_IS_PTHREAD||runtimeInitialized)throw error;csStartupFailure=error;ABORT=true;csStartup("startup-refused",{error:String(error).slice(0,320)});try{PThread.terminateAllThreads();csStartup("worker-pool-termination-requested")}catch(cleanup){csStartup("worker-pool-termination-error",{error:String(cleanup).slice(0,320)})}readyPromiseReject?.(error)});wasmModule=module;''')
        replace('readyPromiseResolve=resolve;readyPromiseReject=reject', 'readyPromiseResolve=resolve;readyPromiseReject=reject;if(csStartupFailure)reject(csStartupFailure)')
        # Exact indentation/ordering from the pinned SafeEngine wrapper.
        replace('resolve();\n\t\t\t\t\t\t\t\t});\n\t\t\t\t\t\t\t});\n\t\t\t\t\t\t});', 'resolve();\n\t\t\t\t\t\t\t\t}, reject);\n\t\t\t\t\t\t\t}, reject);\n\t\t\t\t\t\t}, reject);')
    return source


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--destination', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--arm', choices=('observe', 'reject'), required=True)
    args = parser.parse_args()
    identity = verify_payload(args.source)
    if identity['source_commit'] != '5f67d6730e51877ecb129b69272855b5e83ebf7a' or identity['profile'] != 'threaded':
        raise ValueError('unexpected predecessor identity')
    if args.destination.exists() or args.destination.resolve().is_relative_to(args.source.resolve()):
        raise ValueError('diagnostic destination must be new and separate')
    original = args.source / 'index.js'
    original_sha = sha(original)
    original_inventory = sha(args.source / 'SHA256SUMS')
    if original_sha != '878c9ae7fb3c27ce886faea8da0670dc1a97fb93930fac4b433a1bb56e662d3a' or original_inventory != 'e205d28859c8712bcac487f4bac6de13f839c43599535541ffd794c86331f25a':
        raise ValueError('unexpected predecessor payload')
    # Read/write bytes to preserve generated line endings.
    modified = transform(original.read_bytes().decode('utf-8'), args.arm)
    shutil.copytree(args.source, args.destination)
    target = args.destination / 'index.js'
    target.write_bytes(modified.encode('utf-8'))
    subprocess.run(['node', '--check', str(target)], check=True)
    sizes = args.destination / 'hosting/HOST-FILE-SIZES.json'
    data = json.loads(sizes.read_text(encoding='utf-8'))
    data['files']['index.js'] = target.stat().st_size
    sizes.write_bytes((json.dumps(data, indent=2)+'\n').encode('utf-8'))
    inventory = args.destination / 'SHA256SUMS'
    lines = inventory.read_text(encoding='utf-8').splitlines()
    changed = {'index.js', 'hosting/HOST-FILE-SIZES.json'}
    inventory.write_bytes(('\n'.join(f'{sha(args.destination/name)}  {name}' if name in changed else line
                                   for line in lines for name in [line.split('  ',1)[1]])+'\n').encode('utf-8'))
    verify_payload(args.destination)
    verify_payload(args.source)
    if sha(original) != original_sha or sha(args.source / 'SHA256SUMS') != original_inventory:
        raise RuntimeError('original payload changed')
    args.evidence.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(target, args.evidence / 'diagnostic-index.js')
    shutil.copyfile(inventory, args.evidence / 'diagnostic-SHA256SUMS')
    receipt = {'schema':'cybersand-startup-derivative-v1','arm':args.arm,'base_source':identity['source_commit'],
               'base_tree':identity['source_tree'],'original_index_sha256':original_sha,
               'candidate_index_sha256':sha(target),'original_inventory_sha256':original_inventory,
               'candidate_inventory_sha256':sha(inventory),'changed_payloads':sorted(changed),
               'scope':'diagnostic derivative; not production package or root-cause correction'}
    (args.evidence / 'derivative.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(receipt))


if __name__ == '__main__':
    main()
