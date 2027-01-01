"use strict";
// Pure presentation/editing contract for a fictional game. No native writes.
const assert=require("node:assert/strict");
const {isDeepStrictEqual:equal}=require("node:util");
const BRICK=57, EMPTY=0, GLAZED_GREEN=10;
const labels=["N","E","S","W"];
const pairs=[[0,1],[1,2],[2,3],[3,0]];
const good={authoring:true,sameDomain:true,current:true,accepted:true};
const c=(material,finish=0,more={})=>Object.freeze({
  material,finish,a:0,b:0,temp:20,stored:true,stationary:true,
  owned:true,overlay:false,epoch:7,...more
});
function usable(v){
  return !!v && v.stored===true && v.stationary===true &&
    v.owned===true && v.overlay===false && v.a===0 && v.b===0;
}
function preview(target,neighbors,ctx){
  if(!ctx.authoring || !ctx.sameDomain || !ctx.current ||
     !usable(target) || target.material!==BRICK || target.finish!==0 ||
     !Array.isArray(neighbors) || neighbors.length!==4 ||
     !neighbors.every(usable))return null;
  const walls=neighbors.map((v,i)=>v.material===BRICK?i:-1).filter(i=>i>=0);
  if(walls.length!==2 || !pairs.some(p=>p.every(i=>walls.includes(i))))return null;
  if(!neighbors.every(v=>v.material===BRICK ||
     (v.material===EMPTY&&v.finish===0)))return null;
  // Explicitly review the exact five read-only tuples, not a live mutator.
  return {source:target,neighbors:[...neighbors],corner:walls.map(i=>labels[i]).join("+"),
    proposed:{...target,finish:GLAZED_GREEN}};
}
function commit(review,target,neighbors,ctx){
  const current=preview(target,neighbors,ctx);
  if(!ctx.accepted || !current || !equal(review,current))
    return {accepted:false,changed:0,target,neighbors};
  // Model exactly one accepted authored finish write; no occupancy edits.
  return {accepted:true,changed:1,target:current.proposed,neighbors};
}
const n=(indices)=>labels.map((_,i)=>indices.includes(i)?c(BRICK,8,{temp:31+i}):c(EMPTY,0,{temp:17+i}));
let checks=0;
function eq(a,b,message){++checks;assert.deepEqual(a,b,message);}
const source=c(BRICK,0,{temp:72,token:"preserved"});
for(const corner of pairs){
  const ns=n(corner), review=preview(source,ns,good);
  eq(review.corner,corner.slice().sort((a,b)=>a-b).map(i=>labels[i]).join("+"),"all four convex corners");
  const result=commit(review,source,ns,good);
  eq(result.accepted,true,"eligible explicit selection");
  eq(result.changed,1,"one finish write");
  eq(result.target,{...source,finish:GLAZED_GREEN},"only finish byte changes");
  eq(result.neighbors,ns,"neighbor tuples and vacant pixels untouched");
  eq(preview(result.target,ns,good),null,"no reapply to existing authored finish");
}
for(const pattern of [[],[0],[0,2],[1,3],[0,1,2],[0,1,2,3]]){
  eq(preview(source,n(pattern),good),null,"nonconvex / no open space");
}
const ns=n([0,1]);
const review=preview(source,ns,good);
for(const target of [c(EMPTY),c(1),c(BRICK,8),c(BRICK,GLAZED_GREEN),
  c(BRICK,0,{a:1}),c(BRICK,0,{b:1}),c(BRICK,0,{owned:false})]){
  eq(preview(target,ns,good),null,"wrong own tuple or protected existing style");
}
for(const bad of [c(1),c(3),c(EMPTY,1),c(EMPTY,0,{owned:false}),
  c(EMPTY,0,{stored:false}),c(EMPTY,0,{overlay:true}),c(EMPTY,0,{stationary:false}),
  c(EMPTY,0,{a:1}),null]){
  const copy=[...ns];copy[2]=bad;
  eq(preview(source,copy,good),null,"blocked or ambiguous opening");
}
for(const key of ["authoring","sameDomain","current","accepted"]){
  const ctx={...good,[key]:false};
  eq(commit(review,source,ns,ctx),
    {accepted:false,changed:0,target:source,neighbors:ns},"no accepted mutation on "+key);
}
const stale=[...ns];stale[0]=c(BRICK,8,{temp:35,epoch:8});
eq(commit(review,source,stale,good).accepted,false,"changed read slot invalidates review");
eq(commit(review,c(BRICK,0,{temp:72,token:"changed"}),ns,good).accepted,false,"changed own tuple invalidates review");
eq(commit({...review,proposed:{...review.proposed,finish:8}},source,ns,good).accepted,false,"forged finish denied");
// A user deliberately removes one corner neighbor; subsequent fresh review
// does not replay the previously selected finish or recolor its neighbor.
const edited=n([1]);
eq(commit(review,source,edited,good).accepted,false,"changed geometry refused");
eq(preview(source,edited,good),null,"new review requires real convex corner");
eq(source.finish,0,"source reference never mutated");
eq(ns.map(v=>v.material),[BRICK,BRICK,EMPTY,EMPTY],"open space retained");
console.log("Corner Glaze PASS:",checks,"focused checks; four rotations, one authored finish byte, protected style, true vacancies and stale review controls.");
