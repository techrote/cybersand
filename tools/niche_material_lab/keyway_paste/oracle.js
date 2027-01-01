'use strict';
const assert=require('node:assert/strict');
let rows=0,checks=0,eligible=0;
const check=(a,b)=>{assert.deepStrictEqual(a,b);checks++};
const kinds=['Wall','Empty','Concrete','SteelPlate','Water','Paste','KeywayPaste'];
const vis=['stored','masked','foreign','detached','missing'];
const slot=(id,domain='stored')=>({id,domain,a:0,b:0,temp:19,epoch:7});
function propose(o) {
  const {s,l,r,d,u,due,fresh,accepted}=o;
  if(s.id!=='KeywayPaste'||s.domain!=='stored'||s.a!==0||s.b!==0)
    return {out:s,dispatch:'delegate'};
  if(!fresh) return {out:s,dispatch:'defer'};
  const trap=l.id==='Wall'&&r.id==='Wall'&&d.id==='Wall'&&u.id==='Empty'
    &&[l,r,d,u].every(c=>c.domain==='stored');
  if(!trap||!due) return {out:s,dispatch:'ordinary-flow'};
  if(!accepted) return {out:s,dispatch:'defer'};
  return {out:{...s,id:'Concrete'},dispatch:'cured'};
}
for(const l of kinds)for(const r of kinds)for(const d of kinds)for(const u of kinds)
for(const domain of vis)for(const where of ['s','l','r','d','u'])
for(const due of [false,true])for(const fresh of [false,true])for(const accepted of [false,true]){
  const o={s:slot('KeywayPaste'),l:slot(l),r:slot(r),d:slot(d),u:slot(u),due,fresh,accepted};
  o[where].domain=domain;
  const copy=JSON.parse(JSON.stringify(o));
  const got=propose(o);
  const is=domain==='stored'&&l==='Wall'&&r==='Wall'&&d==='Wall'&&u==='Empty'&&due&&fresh&&accepted;
  rows++;if(is)eligible++;
  check(got.out.id,is?'Concrete':'KeywayPaste');
  check({...got.out,id:o.s.id},o.s);
  check(o,copy);
}
const trap={s:slot('KeywayPaste'),l:slot('Wall'),r:slot('Wall'),d:slot('Wall'),u:slot('Empty'),due:true,fresh:true,accepted:true};
check(propose(trap).dispatch,'cured');
check(propose({...trap,s:propose(trap).out}).dispatch,'delegate');
check(propose({...trap,l:slot('Empty')}).dispatch,'ordinary-flow');
check(propose({...trap,d:slot('Empty')}).dispatch,'ordinary-flow');
check(propose({...trap,u:slot('Water')}).dispatch,'ordinary-flow');
check(propose({...trap,accepted:false}).dispatch,'defer');
check(propose({...trap,fresh:false}).dispatch,'defer');
check(propose({...trap,s:{...trap.s,b:1}}).dispatch,'delegate');
console.log(JSON.stringify({rows,checks,eligible}));
