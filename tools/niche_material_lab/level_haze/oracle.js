'use strict';
const assert=require('node:assert/strict');
let checks=0, cases=0;
function eq(a,b,msg){checks++;assert.deepStrictEqual(a,b,msg);}
const H='LevelHaze';
const empty={material:'Empty',a:0,b:0,temperature:0,other:0};
const realVacant='empty';
function resolve(c, env){
  const unchanged=()=>({source:{...c},destination:null,dx:0,accepted:false});
  if(c.material!==H||!env.owned||!env.coherent||!env.commit||!Number.isInteger(c.a)||c.a<0||c.a>64||![0,1,2].includes(c.b))return unchanged();
  if(c.a<=1)return {source:{...empty},destination:null,dx:0,accepted:true};
  const L=env.left===realVacant,R=env.right===realVacant;
  let d=c.b;
  if(!d&& (L||R))d=L&&R?(env.tieRight?2:1):L?1:2;
  if((d===1&&L)||(d===2&&R)){
    if(!env.moveAccepted)return unchanged();
    return {source:{...empty},destination:{...c,a:c.a-1,b:d},dx:d===1?-1:1,accepted:true};
  }
  return {source:{...c,a:c.a-1},destination:null,dx:0,accepted:true};
}
const classes=['empty','occupied','foreign','masked','unloaded'];
const c0={material:H,a:64,b:0,temperature:123,other:7};
const open={left:'occupied',right:'empty',owned:true,coherent:true,commit:true,moveAccepted:true,tieRight:false};
for(const material of [H,'Smoke','Water'])for(const a of [0,1,2,32,64,65])for(const b of [0,1,2,3])
for(const left of classes)for(const right of classes)for(const bits of [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31]){
  const c={...c0,material,a,b};
  const env={left,right,owned:!!(bits&1),coherent:!!(bits&2),commit:!!(bits&4),moveAccepted:!!(bits&8),tieRight:!!(bits&16)};
  const snapshot=JSON.stringify([c,env]);const result=resolve(c,env);cases++;
  eq(JSON.stringify([c,env]),snapshot,'read-only inputs');
  const valid=material===H&&a<=64&&b<=2&&env.owned&&env.coherent&&env.commit;
  if(!valid){eq(result,{source:c,destination:null,dx:0,accepted:false});continue;}
  if(a<=1){eq(result,{source:empty,destination:null,dx:0,accepted:true});continue;}
  const mayL=left==='empty'&&(b===1||(b===0&&(right!=='empty'||!env.tieRight)));
  const mayR=right==='empty'&&(b===2||(b===0&&(left!=='empty'||env.tieRight)));
  if(mayL||mayR){
    if(!env.moveAccepted){eq(result,{source:c,destination:null,dx:0,accepted:false});continue;}
    const dx=mayL?-1:1;
    eq(result,{source:empty,destination:{...c,a:a-1,b:mayL?1:2},dx,accepted:true});
  }else eq(result,{source:{...c,a:a-1},destination:null,dx:0,accepted:true});
}
// Symbolic passage, not native geometry. Vertical opening never participates.
function passage(sign,wallAt,reopenAt){
  let x=0, c={...c0}, firstStop=null, max=0, moved=0;
  for(let t=1;t<=64;t++){
    const wall=(t<reopenAt&&x+sign===wallAt);
    const env={...open,left:sign<0&&!wall?'empty':'occupied',right:sign>0&&!wall?'empty':'occupied',up:'empty',down:'empty'};
    const r=resolve(c,env);eq(r.accepted,true);
    if(r.destination){x+=r.dx;c=r.destination;moved++;max=Math.max(max,Math.abs(x));}
    else {c=r.source;if(c.material===H&&firstStop===null)firstStop=t;}
    eq(c.material===H?c.a:0,64-t);
  }
  eq(c,empty);return {x,firstStop,max,moved};
}
eq(passage(1,10,100),{x:9,firstStop:10,max:9,moved:9});
eq(passage(-1,-10,100),{x:-9,firstStop:10,max:9,moved:9});
eq(passage(1,10,20),{x:53,firstStop:10,max:53,moved:53});
eq(passage(1,999,100),{x:63,firstStop:null,max:63,moved:63});
const right=resolve(c0,open).destination;
eq(resolve(right,{...open,right:'occupied',left:'empty'}).source,{...right,a:62},'cannot reverse');
eq(resolve(right,{...open,coherent:false}).source,right,'rejected unchanged');
eq(resolve(right,{...open,moveAccepted:false}).source,right,'atomic move refused unchanged');
eq(resolve(c0,{...open,left:'empty',tieRight:false}).dx,-1);
eq(resolve(c0,{...open,left:'empty',tieRight:true}).dx,1);
console.log('Level Haze symbolic contract PASS: '+cases+' matrix rows, '+checks+' assertions; mirrored blocked stops at 9, reopened reaches 53, unblocked reaches 63 and all expire; no native execution.');
