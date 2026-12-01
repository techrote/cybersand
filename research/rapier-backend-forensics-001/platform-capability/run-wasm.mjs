// Node executes the raw module; no wasm-bindgen, browser, or Godot is implied.
import fs from 'node:fs';
const [file, tickArg = '768', repeatArg = '2'] = process.argv.slice(2);
if (!file) throw new Error('Usage: node run-wasm.mjs module.wasm [ticks] [repetitions]');
const bytes = fs.readFileSync(file);
const module = await WebAssembly.compile(bytes);
const imports = WebAssembly.Module.imports(module);
if (imports.length) throw new Error(`Unexpected imports: ${JSON.stringify(imports)}`);
const instance = await WebAssembly.instantiate(module);
const e = instance.exports;
const targetFeatures = [];
for (const section of WebAssembly.Module.customSections(module, 'target_features')) {
  const data = new Uint8Array(section);
  let offset = 0;
  const uleb = () => {
    let value = 0, shift = 0, byte;
    do { byte = data[offset++]; value |= (byte & 127) << shift; shift += 7; } while (byte & 128);
    return value;
  };
  const count = uleb();
  for (let i = 0; i < count; ++i) {
    const prefix = String.fromCharCode(data[offset++]);
    const length = uleb();
    targetFeatures.push(prefix + new TextDecoder().decode(data.slice(offset, offset + length)));
    offset += length;
  }
}
const names = ['dynamic_bodies', 'ticks', 'sleeping_at_end', 'query_hits', 'finite_values',
  'allocations', 'reallocations', 'peak_live_bytes', 'live_bytes_after_drop',
  'first_64_tick_allocations', 'last_64_tick_allocations', 'configured_threads',
  'parallel_compiled', 'deterministic_compiled'];
const records = [];
for (let repeat = 0; repeat < Number(repeatArg); ++repeat) {
  const pagesBefore = e.memory.buffer.byteLength / 65536;
  const digest = BigInt.asUintN(64, e.probe_run(Number(tickArg))).toString(16).padStart(16, '0');
  const stats = Object.fromEntries(names.map((name, index) => [name, e.probe_stat(index)]));
  records.push({repeat, digest, ...stats, memory_pages_before: pagesBefore,
    memory_pages_after: e.memory.buffer.byteLength / 65536});
}
console.log(JSON.stringify({runtime: process.version, module_bytes: bytes.length, imports,
  target_features: targetFeatures, shared_memory: e.memory.buffer instanceof SharedArrayBuffer,
  records, current_rayon_threads: e.probe_current_threads(),
  explicit_pool_status: e.probe_configure_threads(2)}, null, 2));
