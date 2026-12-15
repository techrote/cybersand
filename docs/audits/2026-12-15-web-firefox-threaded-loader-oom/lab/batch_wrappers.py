"""Post-link transform for the pinned Emscripten dynamic-linking loader (index.js).

Firefox has no WebAssembly.Function, so the pinned loader's addFunction wraps every
unresolved JS import in its own one-function wasm module (convertJsFunctionToWasm).
reportUndefinedSymbols does that for each GOT.func entry in every context: the main
thread and every pthread worker. With 357 such imports and 1 + 32 contexts, one
document compiles ~11,800 modules (~1.4 GiB of Firefox's ~2 GiB per-process
executable budget measured at ~128 KiB per module).

This transform keeps reportUndefinedSymbols' exact semantics and table-slot order
(identical function-pointer indices in every context are required for pthreads),
but builds ONE module per context that re-exports all K typed imports.
The pinned toolchain and its output are otherwise unchanged; a missing or changed
pattern fails closed (the build refuses rather than silently skipping)."""
ORIGINAL = ('reportUndefinedSymbols=()=>{for(var[symName,entry]of Object.entries(GOT)){if(entry.value==-1)'
            '{var value=resolveGlobalSymbol(symName,true).sym;if(!value&&!entry.required){entry.value=0;continue}'
            'if(typeof value=="function"){entry.value=addFunction(value,value.sig)}else if(typeof value=="number")'
            '{entry.value=value}else if(typeof value.value=="number"){entry.value=value}else{throw new Error(`bad '
            'export type for \'${symName}\': ${typeof value} (${value})`)}}}};')
REPLACEMENT = ('reportUndefinedSymbols=()=>{var cybersandBatch=[];for(var[symName,entry]of Object.entries(GOT))'
               '{if(entry.value==-1){var value=resolveGlobalSymbol(symName,true).sym;if(!value&&!entry.required)'
               '{entry.value=0;continue}if(typeof value=="function"){var known=getFunctionAddress(value);if(known)'
               '{entry.value=known;continue}var slot=getEmptyTableSlot();try{setWasmTableEntry(slot,value);'
               'functionsInTableMap.set(value,slot);entry.value=slot}catch(err){if(!(err instanceof TypeError))'
               '{throw err}cybersandBatch.push([entry,value,slot])}}else if(typeof value=="number"){entry.value=value}'
               'else if(typeof value.value=="number"){entry.value=value}else{throw new Error(`bad export type for '
               '\'${symName}\': ${typeof value} (${value})`)}}}cybersandBatchWrap(cybersandBatch)};'
               # One module per context: K typed imports, each re-exported (same calling
               # semantics as convertJsFunctionToWasm's single import re-export).
               'var cybersandBatchWrap=pending=>{if(!pending.length)return;var leb=n=>{var o=[];do{var b=n&127;'
               'n>>>=7;if(n)b|=128;o.push(b)}while(n);return o};var name=s=>[...leb(s.length),...Array.from(s,'
               'c=>c.charCodeAt(0))];var section=(id,body)=>[id,...leb(body.length),...body];var types=[],typeIndex='
               'new Map(),imports=[],exports=[],functions={};pending.forEach(([entry,func,slot],i)=>{var sig=func.sig;'
               'if(!typeIndex.has(sig)){typeIndex.set(sig,types.length);types.push([96,...generateTypePack(sig.slice(1)),'
               '...generateTypePack(sig[0]==="v"?"":sig[0])])}imports.push(...name("e"),...name(""+i),0,'
               '...leb(typeIndex.get(sig)));exports.push(...name(""+i),0,...leb(i));functions[""+i]=func});'
               'var bytes=Uint8Array.from([0,97,115,109,1,0,0,0,...section(1,[...leb(types.length),...types.flat()]),'
               '...section(2,[...leb(pending.length),...imports]),...section(7,[...leb(pending.length),...exports])]);'
               'var instance=new WebAssembly.Instance(new WebAssembly.Module(bytes),{e:functions});'
               'pending.forEach(([entry,func,slot],i)=>{setWasmTableEntry(slot,instance.exports[""+i]);'
               'functionsInTableMap.set(func,slot);entry.value=slot})};')

def transform(text: str) -> str:
    if text.count(ORIGINAL) != 1:
        raise RuntimeError("pinned Emscripten reportUndefinedSymbols shape not found exactly once; "
                           "refusing to emit an unbatched Firefox Threaded loader")
    return text.replace(ORIGINAL, REPLACEMENT)

if __name__ == "__main__":
    import sys, pathlib
    p = pathlib.Path(sys.argv[1]); p.write_text(transform(p.read_text(encoding="utf-8")), encoding="utf-8", newline="")
    print("batched", p)
