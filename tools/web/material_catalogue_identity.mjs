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

export function verifyMaterialPicker(options, expected) {
  if(!Array.isArray(options))throw new Error('Material picker has no published options.');
  const observed=options.map((label,index)=>{
    const row=typeof label==='string'&&label.match(/^[^\n]+ · (0|[1-9]\d*)$/);
    if(!row)throw new Error(`Malformed material identity at option ${index}.`);
    return Number(row[1]);
  });
  if(observed.length!==expected.validIds.length||observed.some((id,index)=>id!==expected.validIds[index]))
    throw new Error(`Material picker does not match source-bound ordered IDs (expected ${expected.validIds.length}, observed ${observed.length}).`);
  return observed;
}

export function sourceBoundPickerReceipt(options, buildInfo) {
  const headerPath='native/include/cybersand/material.hpp';
  const bytes=readFileSync(new URL('../../'+headerPath,import.meta.url));
  const headerSha=createHash('sha256').update(bytes).digest('hex');
  if(buildInfo?.water_runtime?.native_inputs?.[headerPath]!==headerSha)
    throw new Error('Material picker qualification header does not match sealed native input digest.');
  const expected=parseMaterialHeader(bytes.toString('utf8'));
  const observed=verifyMaterialPicker(options,expected);
  return {source_commit:buildInfo.source_commit,header_sha256:headerSha,
    slots:expected.slots,valid_ids:expected.validIds,observed_ids:observed};
}
