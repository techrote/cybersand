import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {parseMaterialHeader,verifyMaterialPicker,sourceBoundPickerReceipt,materialPickerNavigation} from './material_catalogue_identity.mjs';

const bytes=readFileSync(new URL('../../native/include/cybersand/material.hpp',import.meta.url));
const source=bytes.toString('utf8'),expected=parseMaterialHeader(source);
const groups=new Map([[132,'Industrial & energetic'],[139,'Programmable matter'],
  [150,'Living flora'],[157,'Living critters'],[161,'Experimental laboratory']]);
function fixture(validIds){
  const options=[],option_rows=[];
  function add(label,id,separator=false){
    const index=options.length;options.push(label);
    option_rows.push({index,id,separator,disabled:false,selectable:!separator});
  }
  for(const id of validIds){
    // Pinned Godot add_separator defaults to ID -1 and disabled=false;
    // its separator role still makes it nonselectable.
    if(groups.has(id))add(groups.get(id),-1,true);
    add('Material · '+id,id);
  }
  return {options,option_rows,selected:0,selected_id:validIds[0]};
}
const item=fixture(expected.validIds);
const clone=()=>JSON.parse(JSON.stringify(item));
test('compiled source shape: every explicit descriptor identity, including Empty and excluding 10',()=>{
  assert.equal(expected.validIds[0],0);assert(!expected.validIds.includes(10));
  assert.equal(expected.validIds.at(-1),expected.slots-1);
  assert.deepEqual(verifyMaterialPicker(item,expected).observed,expected.validIds);
  if(expected.slots===198){
    assert.equal(expected.validIds.length,197);
    assert.equal(item.options.length,202);
    assert.deepEqual(verifyMaterialPicker(item,expected).separators.map(row=>row.before_id),[132,139,150,157,161]);
  }
});
test('old and new slot envelopes use the same exact picker contract',()=>{
  for(const slots of [132,186,198]){
    const validIds=Array.from({length:slots},(_,i)=>i).filter(i=>i!==10);
    assert.deepEqual(verifyMaterialPicker(fixture(validIds),{slots,validIds}).observed,validIds);
    if(slots>132)assert.throws(()=>verifyMaterialPicker(fixture(validIds.slice(0,131)),{slots,validIds}));
  }
});
test('truncation, reorder, duplicate, invalid slot, wrong index, malformed label and forged popup role refuse',()=>{
  const mutations=[
    x=>{x.options.pop();x.option_rows.pop();},
    x=>{[x.options[0],x.options[1]]=[x.options[1],x.options[0]];},
    x=>{x.option_rows[1].id=x.option_rows[0].id;x.options[1]=x.options[0];},
    x=>{x.option_rows[10].id=10;x.options[10]='Invalid · 10';},
    x=>{x.option_rows[0].index=1;},
    x=>{x.options[0]='broken';},
    x=>{x.option_rows[0].disabled=true;x.option_rows[0].selectable=false;},
    x=>{x.selected_id=10;},
    x=>{delete x.option_rows;},
  ];
  if(expected.slots>132)mutations.push(
    x=>{const row=x.option_rows.find(r=>r.separator);row.disabled=false;row.selectable=true;},
    x=>{const row=x.option_rows.find(r=>r.separator);row.separator=false;row.disabled=false;row.selectable=true;},
    x=>{const row=x.option_rows.find(r=>r.separator);x.options[row.index]='Unrecognized category';},
    x=>{const row=x.option_rows.find(r=>r.separator);x.selected=row.index;x.selected_id=row.id;},
    x=>{const row=x.option_rows.find(r=>r.separator);x.option_rows.splice(row.index,1);x.options.splice(row.index,1);x.option_rows.forEach((r,i)=>r.index=i);}
  );
  for(const mutate of mutations){const bad=clone();mutate(bad);assert.throws(()=>verifyMaterialPicker(bad,expected));}
});
test('navigation uses the selectable rank but acknowledges the real popup index and native ID',()=>{
  const {mapping,separators}=verifyMaterialPicker(item,expected);
  for(const id of [0,131,132,139,150,157,161,197].filter(id=>expected.validIds.includes(id))){
    const row=mapping.find(r=>r.id===id),rank=expected.validIds.indexOf(id);
    const nav=materialPickerNavigation(item,row.index);
    assert.equal(nav.id,id);assert.equal(nav.presses,Math.min(rank+1,mapping.length-rank));
    const selected={...item,selected:row.index,selected_id:id};
    assert.deepEqual(verifyMaterialPicker(selected,expected).observed,expected.validIds);
  }
  for(const row of separators)assert.throws(()=>materialPickerNavigation(item,row.index));
});
test('native source digest must match the package receipt',()=>{
  const native_inputs={'native/include/cybersand/material.hpp':createHash('sha256').update(bytes).digest('hex')};
  assert.deepEqual(sourceBoundPickerReceipt(item,{source_commit:'fixture',water_runtime:{native_inputs}}).observed_ids,expected.validIds);
  assert.throws(()=>sourceBoundPickerReceipt(item,{source_commit:'fixture',water_runtime:{native_inputs:{'native/include/cybersand/material.hpp':'0'.repeat(64)}}}));
  assert.throws(()=>sourceBoundPickerReceipt(item,{}));
});
test('unknown source grammar is a refusal, not a reduced list',()=>{
  assert.throws(()=>parseMaterialHeader(source.replace('enum class Material :','enum class Unknown :')));
});

test('separator role remains nonselectable regardless of disabled flag',()=>{
  const ordinary=clone();
  assert(ordinary.option_rows.filter(row=>row.separator).every(row=>!row.disabled&&!row.selectable&&row.id===-1));
  assert.deepEqual(verifyMaterialPicker(ordinary,expected).observed,expected.validIds);
  for(const row of ordinary.option_rows)if(row.separator)row.disabled=true;
  assert.deepEqual(verifyMaterialPicker(ordinary,expected).observed,expected.validIds);
});
