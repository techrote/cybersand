import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {parseMaterialHeader,verifyMaterialPicker,sourceBoundPickerReceipt} from './material_catalogue_identity.mjs';

const bytes=readFileSync(new URL('../../native/include/cybersand/material.hpp',import.meta.url));
const source=bytes.toString('utf8'),expected=parseMaterialHeader(source);
const options=expected.validIds.map(id=>'Material · '+id);
test('compiled source shape: every explicit descriptor identity, including Empty and excluding 10',()=>{
  assert.equal(expected.validIds[0],0);assert(!expected.validIds.includes(10));
  assert.equal(expected.validIds.at(-1),expected.slots-1);
  assert.deepEqual(verifyMaterialPicker(options,expected),expected.validIds);
});
test('old and new slot envelopes use the same exact picker contract',()=>{
  for(const slots of [132,186,198]){
    const validIds=Array.from({length:slots},(_,i)=>i).filter(i=>i!==10);
    assert.deepEqual(verifyMaterialPicker(validIds.map(id=>'Material · '+id),{slots,validIds}),validIds);
    if(slots>132)assert.throws(()=>verifyMaterialPicker(validIds.slice(0,131).map(id=>'Material · '+id),{slots,validIds}));
  }
});
test('truncation, reorder, duplicate, invalid slot and malformed labels refuse',()=>{
  for(const bad of [options.slice(0,-1),[options[1],options[0],...options.slice(2)],
    [...options.slice(0,-1),options[0]],[...options.slice(0,10),'Invalid · 10',...options.slice(10)],
    [...options.slice(0,-1),'broken']]) assert.throws(()=>verifyMaterialPicker(bad,expected));
});
test('native source digest must match the package receipt',()=>{
  const native_inputs={'native/include/cybersand/material.hpp':createHash('sha256').update(bytes).digest('hex')};
  assert.deepEqual(sourceBoundPickerReceipt(options,{source_commit:'fixture',water_runtime:{native_inputs}}).observed_ids,expected.validIds);
  assert.throws(()=>sourceBoundPickerReceipt(options,{source_commit:'fixture',water_runtime:{native_inputs:{'native/include/cybersand/material.hpp':'0'.repeat(64)}}}));
  assert.throws(()=>sourceBoundPickerReceipt(options,{}));
});
test('unknown source grammar is a refusal, not a reduced list',()=>{
  assert.throws(()=>parseMaterialHeader(source.replace('enum class Material :','enum class Unknown :')));
});
