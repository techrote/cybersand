"use strict";
// Read-only fictional appearance selection and symbolic preview acceptance.
// No engine, physical model, world writes, graphics, or live tool integration.
const assert=require("node:assert/strict");
const {isDeepStrictEqual:equal}=require("node:util");
const STEEL=63, BONE=20, PETROL=43, PLUM=123;
const permitted=new Set([0,19,20,21,30,31,43,110,111,122,123,124]);
const accents=[BONE,PETROL,PLUM];
const good={authoring:true,coherent:true,sameDomain:true,accepted:true};
const integer=Number.isSafeInteger;
function operationValid(op){
 if(!op||![op.x,op.y,op.w,op.h,op.thickness].every(integer))return false;
 if(op.w<1||op.w>32||op.h<1||op.h>32||op.thickness<1||op.thickness>2||
    !["vertical","horizontal"].includes(op.axis)||!accents.includes(op.accent))return false;
 if(!integer(op.x+op.w-1)||!integer(op.y+op.h-1))return false;
 return (op.axis==="vertical"?op.w:op.h)>2*op.thickness;
}
function selected(op,u,v){
 const n=op.axis==="vertical"?op.w:op.h;
 const k=op.axis==="vertical"?u:v;
 return k<op.thickness||k>=n-op.thickness;
}
function sampleValid(c,x,y){
 return c&&c.x===x&&c.y===y&&c.material===STEEL&&permitted.has(c.finish)&&
  c.stored===true&&c.stationary===true&&c.owned===true&&c.overlay===false&&c.detached===false;
}
function preview(op,cells,context){
 if(!context.authoring||!context.coherent||!context.sameDomain||
    !operationValid(op)||!Array.isArray(cells)||cells.length!==op.w*op.h)return null;
 const indices=[];
 for(let v=0;v<op.h;v++)for(let u=0;u<op.w;u++){
  const i=v*op.w+u,c=cells[i];
  if(!sampleValid(c,op.x+u,op.y+v))return null;
  if(!selected(op,u,v))continue;
  // An existing identical accent is already correct; a different finish is
  // deliberately protected. Do not silently produce an asymmetric result.
  if(c.finish!==0&&c.finish!==op.accent)return null;
  if(c.finish===0)indices.push(i);
 }
 return {operation:structuredClone(op),snapshot:structuredClone(cells),indices,
  changed:indices.length,bandCells:2*op.thickness*(op.axis==="vertical"?op.h:op.w)};
}
function accept(review,op,cells,context){
 const p=preview(op,cells,context);
 if(!context.accepted||!p||!p.changed||!equal(p,review))
  return {accepted:false,changed:0,picture:cells};
 const picture=cells.map((c,i)=>p.indices.includes(i)?{...c,finish:op.accent}:c);
 // Only a returned abstract picture, not an actual batch transaction.
 return {accepted:true,changed:p.changed,picture};
}
function sample(op){
 return Object.freeze(Array.from({length:op.w*op.h},(_,i)=>Object.freeze({
  x:op.x+i%op.w,y:op.y+Math.floor(i/op.w), material:STEEL,finish:0,
  stored:true,owned:true,stationary:true,overlay:false,detached:false,
  revision:17,token:"unchanged-"+i
 })));
}
let checks=0,matrix=0;
function eq(a,b,why){++checks;assert.deepEqual(a,b,why);}
for(let w=1;w<=16;w++)for(let h=1;h<=16;h++)
for(const axis of ["vertical","horizontal"])for(const thickness of [1,2])for(const accent of accents){
 const op={x:-23,y:31,w,h,axis,thickness,accent};
 const src=sample(op),r=preview(op,src,good);++matrix;
 const span=axis==="vertical"?w:h,other=axis==="vertical"?h:w;
 if(span<=2*thickness){eq(r,null,"bands cannot overlap or consume interior");continue;}
 eq(r.bandCells,2*thickness*other,"exact twin band size");
 eq(r.changed,r.bandCells,"all undecorated band cells counted");
 const out=accept(r,op,src,good);
 eq(out.accepted,true,"exact reviewed bounded picture");
 eq(out.changed,r.changed,"exact change count");
 for(let i=0;i<src.length;i++){
  const k=axis==="vertical"?i%w:Math.floor(i/w);
  const dist=Math.min(k,span-1-k);
  const expected=dist<thickness?{...src[i],finish:accent}:src[i];
  eq(out.picture[i],expected,"independent symmetric distance oracle; only finish changes");
 }
 eq(src.every(c=>c.finish===0),true,"original frozen picture unchanged");
 eq(preview(op,out.picture,good).changed,0,"idempotent already-styled bands");
 eq(accept(preview(op,out.picture,good),op,out.picture,good).accepted,false,"no-op does not authorize edit");
}
const op={x:10,y:17,w:32,h:32,axis:"vertical",thickness:2,accent:PLUM};
const clean=sample(op),rev=preview(op,clean,good);eq(rev.changed,128,"maximum 32-square bounded selection");
const changed=(i,patch)=>clean.map((c,k)=>k===i?{...c,...patch}:c);
let mixed=changed(0,{finish:PLUM});mixed=mixed.map((c,i)=>i===3?{...c,finish:BONE}:c);
const accepted=accept(preview(op,mixed,good),op,mixed,good);
eq(accepted.changed,127,"same existing accent retained, no extra write");
eq(accepted.picture[3],mixed[3],"interior authored look still intact");
eq(accepted.picture[0],mixed[0],"existing matching band retained");
for(const patch of [{finish:BONE},{material:57},{owned:false},{stored:false},
 {stationary:false},{overlay:true},{detached:true},{x:11},{finish:255}]){
 eq(preview(op,changed(0,patch),good),null,"wrong or protected border tuple refuses whole edit");
}
for(const patch of [{material:57},{owned:false},{stored:false},{finish:255},{overlay:true}]){
 eq(preview(op,changed(3,patch),good),null,"invalid interior refuses whole selection");
}
for(const patch of [{w:33},{h:0},{w:4},{thickness:0},{thickness:3},{accent:10},
 {axis:"diagonal"},{x:Number.MAX_SAFE_INTEGER},{x:1.5}]){
 eq(preview({...op,...patch},clean,good),null,"invalid submitted extent or option");
}
for(const key of ["authoring","coherent","sameDomain","accepted"]){
 eq(accept(rev,op,clean,{...good,[key]:false}),
  {accepted:false,changed:0,picture:clean},"declined or incoherent review preserves all");
}
eq(accept(rev,op,changed(3,{revision:18}),good).accepted,false,"stale interior revision");
eq(accept(rev,op,changed(0,{revision:18}),good).accepted,false,"stale band revision");
eq(accept({...rev,indices:[0]},op,clean,good).accepted,false,"forged selection");
eq(accept({...rev,changed:1},op,clean,good).accepted,false,"forged count");
eq(accept(rev,{...op,accent:BONE},clean,good).accepted,false,"changed accent refuses old review");
eq(clean.every(c=>c.finish===0),true,"all negatives leave source intact");
console.log("Twin Trim PASS:",matrix,"geometry/palette combinations,",checks,"assertions; exact symmetric band, protected styling, review and idempotence.");
