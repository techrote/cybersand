// Emscripten-style convertJsFunctionToWasm for signature "v" (no params, no result):
// one tiny module per JS function, as Firefox (no WebAssembly.Function) requires.
const BYTES = new Uint8Array([0,97,115,109,1,0,0,0, 1,4,1,96,0,0, 2,7,1,1,101,1,102,0,0, 7,5,1,1,102,0,0]);
export function convert(fn){ const m=new WebAssembly.Module(BYTES); return new WebAssembly.Instance(m,{e:{f:fn}}).exports.f; }
export function fill(n, keep){ let i=0; try{ for(;i<n;i++) keep.push(convert(()=>{})); return {count:i}; } catch(e){ return {count:i, error:String(e)}; } }
