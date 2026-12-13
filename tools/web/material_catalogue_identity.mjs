// Qualification-only source-bound picker check; no simulation or UI writes.
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';

export function parseMaterialHeader(header) {
  const text=header.replace(/\/\*[\s\S]*?\*\//g,'').replace(/\/\/[^\n]*/g,'');
  const enumBody=text.match(/enum class Material\s*:\s*std::uint8_t\s*\{([\s\S]*?)\};/);
  const table=text.match(/std::array<MaterialDefinition,\s*(\d+)>\s+kMaterialDefinitions\s*\{\{([\s\S]*?)\}\};/);
  if(!enumBody||!table)throw new Error('Unrecognized source material catalogue; review the parser, never guess.');
  const slots=Number(table[1]), names=new Map(), ids=new Set();
  if(!Number.isInteger(slots)||slots<132||slots>256)throw new Error('Material slot envelope is outside the byte identity contract.');
  for(const declaration of enumBody[1].split(',').map(s=>s.trim()).filter(Boolean)){
    const row=declaration.match(/^([A-Za-z_]\w*)\s*=\s*(\d+|[A-Za-z_]\w*)$/);
    if(!row||names.has(row[1]))throw new Error('Unrecognized or duplicate material enumerator: '+declaration);
    if(/^\d+$/.test(row[2])){
      const id=Number(row[2]);
      if(id<0||id>=slots||ids.has(id))throw new Error('Invalid or duplicate numeric material ID: '+id);
      names.set(row[1],id);ids.add(id);
    }else{
      if(!names.has(row[2]))throw new Error('Unknown material alias: '+declaration);
      names.set(row[1],names.get(row[2]));
    }
  }
  // Parse the descriptor prefix through its explicit valid flag; do not assume
  // that every catalogue slot is selectable, or confuse alias count with IDs.
  const rows=[...table[2].matchAll(/\{\s*"([^"]+)"\s*,\s*MaterialState::\w+\s*,\s*[\d']+\s*,\s*\{[^}]+\}\s*,\s*(true|false)\s*,\s*(true|false)\s*,/g)];
  if(rows.length!==slots)throw new Error(`Source catalogue declared ${slots} slots but parsed ${rows.length}.`);
  const validIds=rows.flatMap((row,i)=>row[3]==='true'?[i]:[]);
  if(rows[10][3]!=='false'||rows[10][1]!=='invalid'||ids.has(10)||
     validIds.length!==ids.size||validIds.some(id=>!ids.has(id)))throw new Error('Enum/descriptor validity mismatch or reserved ID 10 changed.');
  return {slots,validIds};
}

// Explicit presentation roles are observed from the real OptionButton/PopupMenu.
// Do not infer a separator from its label, position or automatically assigned ID.
const groups=new Map([[132,'Industrial & energetic'],[139,'Programmable matter'],
  [150,'Living flora'],[157,'Living critters'],[161,'Experimental laboratory']]);

export function verifyMaterialPicker(item, expected) {
  const {options,option_rows:rows,selected,selected_id:selectedId}=item??{};
  if(!Array.isArray(options)||!Array.isArray(rows)||options.length!==rows.length)
    throw new Error('Material picker lacks complete popup role and identity observations.');
  const observed=[],mapping=[],separators=[];
  let groupPending=false;
  for(let index=0;index<rows.length;index++){
    const row=rows[index],label=options[index];
    if(!row||row.index!==index||!Number.isInteger(row.id)||typeof label!=='string'||
       typeof row.separator!=='boolean'||typeof row.disabled!=='boolean'||
       row.selectable!==(!row.separator&&!row.disabled))
      throw new Error('Malformed material popup metadata at option '+index+'.');
    const nextId=expected.validIds[observed.length];
    if(row.separator){
      if(row.selectable||groupPending||groups.get(nextId)!==label)
        throw new Error('Unexpected, selectable or misplaced material separator at option '+index+'.');
      separators.push({index,before_id:nextId,label,popup_id:row.id});
      groupPending=true;continue;
    }
    const match=label.match(/^[^\n]+ · (0|[1-9]\d*)$/);
    if(!row.selectable||!match||Number(match[1])!==row.id||row.id!==nextId||
       groupPending!==groups.has(nextId))
      throw new Error('Material picker identity/order/role mismatch at option '+index+'.');
    observed.push(row.id);mapping.push({index,id:row.id});groupPending=false;
  }
  if(groupPending||observed.length!==expected.validIds.length)
    throw new Error('Material picker does not match the complete source-bound ordered IDs.');
  if(!Number.isInteger(selected)||!Number.isInteger(selectedId)||
     (selected===-1?selectedId!==-1:!mapping.some(row=>row.index===selected&&row.id===selectedId)))
    throw new Error('Material picker selected index/identity mismatch.');
  return {observed,mapping,separators};
}

export function materialPickerNavigation(item,index) {
  const selectable=item.option_rows.filter(row=>row.selectable);
  const rank=selectable.findIndex(row=>row.index===index);
  if(rank<0)throw new Error('Target material popup row is not selectable.');
  const down=rank+1,up=selectable.length-rank;
  return {key:up<down?'ArrowUp':'ArrowDown',presses:Math.min(up,down),id:selectable[rank].id};
}

export function sourceBoundPickerReceipt(item, buildInfo) {
  const headerPath='native/include/cybersand/material.hpp';
  const bytes=readFileSync(new URL('../../'+headerPath,import.meta.url));
  const headerSha=createHash('sha256').update(bytes).digest('hex');
  if(buildInfo?.water_runtime?.native_inputs?.[headerPath]!==headerSha)
    throw new Error('Material picker qualification header does not match sealed native input digest.');
  const expected=parseMaterialHeader(bytes.toString('utf8'));
  const {observed,mapping,separators}=verifyMaterialPicker(item,expected);
  return {source_commit:buildInfo.source_commit,header_sha256:headerSha,
    slots:expected.slots,valid_ids:expected.validIds,observed_ids:observed,
    popup_mapping:mapping,separators,selected_index:item.selected,selected_id:item.selected_id};
}
