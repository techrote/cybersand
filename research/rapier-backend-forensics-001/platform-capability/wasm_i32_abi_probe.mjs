// Minimal ABI witness: (module (func (export "bits") (result i32) i32.const -1)).
// This tests WebAssembly/JavaScript integer representation, not Rapier physics.
import {createHash} from 'node:crypto';
const bytes = Uint8Array.from([
  0,97,115,109,1,0,0,0, 1,5,1,96,0,1,127, 3,2,1,0,
  7,8,1,4,98,105,116,115,0,0, 10,6,1,4,0,65,127,11,
]);
const {instance} = await WebAssembly.instantiate(bytes);
const signed = instance.exports.bits();
const unsigned = signed >>> 0;
if (signed !== -1 || unsigned !== 4294967295) throw new Error('Unexpected i32 ABI');
console.log(JSON.stringify({schema:'wasm-i32-js-representation-witness/v1',
  node:process.version, module_sha256:createHash('sha256').update(bytes).digest('hex'),
  wasm_i32_all_ones_as_js_number:signed, normalized_u32:unsigned,
  interpretation:'The same 32 bits require unsigned normalization at the JS boundary.'}, null, 2));
