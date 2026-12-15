"""Regression for the Firefox Threaded loader-wrapper batching in tools/build_web.py.

Executes the pinned Emscripten reportUndefinedSymbols and the batched replacement
in Node against the same symbol table and a real WebAssembly.Table, and checks:
- identical table-slot assignment, GOT values and cache entries (pthread contexts
  must agree on function-pointer indices);
- identical call results through the table, including i64 (BigInt) signatures;
- one wasm module per context instead of one per JS import;
- the transform fails closed on an unexpected loader shape.
"""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
SPEC = importlib.util.spec_from_file_location("cybersand_build_web_batch", ROOT / "tools/build_web.py")
build = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(build)

# Pinned Emscripten 4.0.20 helpers, copied verbatim from the exported loader.
PINNED_HELPERS = (
    'var uleb128EncodeWithLen=arr=>{const n=arr.length;return[n%128|128,n>>7,...arr]};'
    'var wasmTypeCodes={i:127,p:127,j:126,f:125,d:124,e:111};'
    'var generateTypePack=types=>uleb128EncodeWithLen(Array.from(types,type=>{var code=wasmTypeCodes[type];return code}));'
    'var convertJsFunctionToWasm=(func,sig)=>{var bytes=Uint8Array.of(0,97,115,109,1,0,0,0,1,...uleb128EncodeWithLen('
    '[1,96,...generateTypePack(sig.slice(1)),...generateTypePack(sig[0]==="v"?"":sig[0])]),2,7,1,1,101,1,102,0,0,7,5,'
    '1,1,102,0,0);var module=new WebAssembly.Module(bytes);var instance=new WebAssembly.Instance(module,{e:{f:func}});'
    'var wrappedFunc=instance.exports["f"];return wrappedFunc};'
    'var addFunction=(func,sig)=>{var rtn=getFunctionAddress(func);if(rtn){return rtn}var ret=getEmptyTableSlot();'
    'try{setWasmTableEntry(ret,func)}catch(err){if(!(err instanceof TypeError)){throw err}'
    'var wrapped=convertJsFunctionToWasm(func,sig);setWasmTableEntry(ret,wrapped)}functionsInTableMap.set(func,ret);return ret};'
)

HARNESS = r"""
let modules = 0;
const NativeModule = WebAssembly.Module;
WebAssembly.Module = function (bytes) { modules++; return new NativeModule(bytes); };
var wasmTable = new WebAssembly.Table({initial: 1, element: 'anyfunc'});
var freeTableIndexes = [];
var functionsInTableMap = new Map();
var getEmptyTableSlot = () => { if (freeTableIndexes.length) return freeTableIndexes.pop(); return wasmTable.grow(1); };
var setWasmTableEntry = (i, f) => wasmTable.set(i, f);
var getFunctionAddress = f => functionsInTableMap.get(f) || 0;
// A real wasm function (directly settable) and JS functions of several signatures.
const direct = new WebAssembly.Instance(new NativeModule(Uint8Array.of(0,97,115,109,1,0,0,0,1,6,1,96,1,127,1,127,
  3,2,1,0,7,5,1,1,100,0,0,10,9,1,7,0,32,0,65,1,106,11))).exports.d;
const shared = Object.assign((a, b) => a * 10 + b, {sig: 'iii'});
const SYMS = {
  a_void: Object.assign(() => { globalThis.calls = (globalThis.calls || 0) + 1; }, {sig: 'v'}),
  b_int: Object.assign(x => x + 7, {sig: 'ii'}),
  c_shared: shared, c_shared_again: shared,
  d_i64: Object.assign((x, y) => x + BigInt(y), {sig: 'jji'}),
  e_float: Object.assign(x => x * 2, {sig: 'dd'}),
  f_direct: direct, g_number: 4242, h_missing: undefined,
};
var GOT = {};
for (const name of Object.keys(SYMS)) GOT[name] = {value: -1, required: name !== 'h_missing'};
var resolveGlobalSymbol = name => ({sym: SYMS[name]});
__HELPERS__
var reportUndefinedSymbols;
__SNIPPET__
reportUndefinedSymbols();
const slot = n => GOT[n].value;
const call = (n, ...a) => { const f = wasmTable.get(slot(n)); return String(f(...a)); };
console.log(JSON.stringify({
  got: Object.fromEntries(Object.entries(GOT).map(([k, v]) => [k, v.value])),
  table: wasmTable.length,
  results: [call('a_void'), call('b_int', 5), call('c_shared', 3, 4), call('c_shared_again', 1, 2),
            call('d_i64', 5n, 6), call('e_float', 1.25), call('f_direct', 41)],
  calls: globalThis.calls || 0,
  cache: [...functionsInTableMap.values()],
  modules,
}));
"""


def run_node(snippet: str) -> dict:
    script = HARNESS.replace("__HELPERS__", PINNED_HELPERS).replace("__SNIPPET__", snippet)
    result = subprocess.run(["node", "--input-type=commonjs", "-e", script],
                            capture_output=True, text=True, timeout=60)
    if result.returncode != 0:
        raise AssertionError(result.stderr)
    return json.loads(result.stdout)


@unittest.skipUnless(shutil.which("node"), "Node is required for the loader semantic regression")
class LoaderWrapperBatchTest(unittest.TestCase):
    def test_batched_loader_matches_pinned_semantics_with_one_module(self):
        original = run_node(build._UNDEFINED_SYMBOLS_ORIGINAL)
        batched = run_node(build._UNDEFINED_SYMBOLS_BATCHED)
        for key in ("got", "table", "results", "calls"):
            self.assertEqual(batched[key], original[key], key)
        # functionsInTableMap is a lookup cache; only its contents are observable.
        self.assertEqual(sorted(batched["cache"]), sorted(original["cache"]))
        # Five distinct JS functions (one backs two symbols): five wrapper modules
        # before, exactly one after.
        self.assertEqual(original["modules"], 5)
        self.assertEqual(batched["modules"], 1)
        self.assertEqual(original["got"]["h_missing"], 0)
        self.assertEqual(original["got"]["g_number"], 4242)

    def test_transform_replaces_exactly_once_and_fails_closed(self):
        loader = "prefix;var " + build._UNDEFINED_SYMBOLS_ORIGINAL + "var loadDylibs=1;"
        out = build.batch_undefined_symbol_wrappers(loader)
        self.assertIn("cybersandBatchWrap", out)
        self.assertNotIn(build._UNDEFINED_SYMBOLS_ORIGINAL, out)
        with self.assertRaises(RuntimeError):
            build.batch_undefined_symbol_wrappers("var reportUndefinedSymbols=()=>{};")
        with self.assertRaises(RuntimeError):
            build.batch_undefined_symbol_wrappers(loader + build._UNDEFINED_SYMBOLS_ORIGINAL)


if __name__ == "__main__":
    unittest.main()
