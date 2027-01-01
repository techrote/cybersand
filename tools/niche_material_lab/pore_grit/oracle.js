// Pore Grit transport contract -- standalone integer model, not native code.
// Run with node oracle.js. No physics, rendering, or real chemistry.
"use strict";
const WATER_MAX=4096, PORE_MAX=1024, RATE=512;
const make=(k,q=0,owned=true)=>({k,q,owned});
const W=q=>make("water",q), G=q=>make("grit",q), E=()=>make("empty"), H=()=>make("hard");
function clone(g){return g.map(row=>row.map(c=>({...c})));}
function total(g){return g.flat().reduce((s,c)=>s+((c.k==="water"||c.k==="grit")?c.q:0),0);}
function grainCount(g){return g.flat().filter(c=>c.k==="grit").length;}
function valid(c){
  return Number.isInteger(c.q)&&c.q>=0&&(
    (c.k==="water"&&c.q>0&&c.q<=WATER_MAX) ||
    (c.k==="grit"&&c.q<=PORE_MAX) ||
    (c.k!=="water"&&c.k!=="grit"&&c.q===0));
}
function pair(a,b,vertical,backed){
  if(!a.owned||!b.owned||!valid(a)||!valid(b))return [a,b];
  const acceptIn=vertical&&(a.k==="water"||a.k==="grit")&&b.k==="grit";
  const acceptOut=a.k==="grit"&&(b.k==="water"||b.k==="empty")&&(vertical||backed);
  if(!acceptIn&&!acceptOut)return [a,b];
  const capacity=acceptIn?PORE_MAX:WATER_MAX;
  const qty=Math.min(RATE,a.q,capacity-b.q);
  if(qty<=0)return [a,b];
  const na={...a,q:a.q-qty},nb={...b,q:b.q+qty};
  if(na.k==="water"&&na.q===0)na.k="empty";
  if(nb.k==="empty")nb.k="water";
  return [na,nb];
}
function backed(g,x,y){const c=g[y+1]?.[x];return !!c&&c.k==="hard"&&c.owned;}
function tick(g,sample){
  const nxt=clone(g), phase=sample%4, vertical=phase%2===0, parity=phase>>1;
  const h=g.length,w=g[0].length;
  if(vertical){
    for(let y=parity;y+1<h;y+=2)for(let x=0;x<w;x++){
      [nxt[y][x],nxt[y+1][x]]=pair(g[y][x],g[y+1][x],true,false);
    }
  }else{
    for(let y=0;y<h;y++)for(let x=parity;x+1<w;x+=2){
      const a=g[y][x],b=g[y][x+1];
      if(a.k==="grit") [nxt[y][x],nxt[y][x+1]]=pair(a,b,false,backed(g,x,y));
      else if(b.k==="grit") [nxt[y][x+1],nxt[y][x]]=pair(b,a,false,backed(g,x+1,y));
    }
  }
  return nxt;
}
let checks=0,transitions=0;
function verify(ok,msg){if(!ok)throw new Error(msg);checks++;}
function grid(seed,blocked=false){
  return [[H(),W(seed),H()],[H(),G(0),H()],[H(),G(0),H()],
    [blocked?H():E(),G(0),blocked?H():E()],[H(),H(),H()]];
}
function run(g,n){
  const m=total(g),c=grainCount(g);
  for(let i=0;i<n;i++){g=tick(g,i);verify(total(g)===m&&grainCount(g)===c&&g.flat().every(valid),"invariant");}
  return g;
}
let g=run(grid(4096),128);
verify(g[0][1].k==="empty","finite source exhausted");
verify(g[1][1].q+g[2][1].q+g[3][1].q===0,"all pores drained");
verify(g[3][0].q+g[3][2].q===4096,"same dose reaches collector");
g=run(grid(4096,true),128);
verify(g[0][1].q===1024,"blocked backlog");
verify(g[1][1].q+g[2][1].q+g[3][1].q===3072,"blocked capacity");
g=clone(g);g[3][2]=E();g=run(g,128);
verify(g[3][2].q===4096,"reopened outlet drains all");
g=run([[H(),make("brine"),H()],[E(),G(0),E()],[H(),H(),H()]],16);
verify(g[1][1].q===0&&g[0][1].k==="brine","Brine excluded");
g=run([[W(4096)],[make("grit",0,false)],[E()]],16);
verify(g[0][0].q===4096&&g[1][0].q===0,"foreign pore excluded");
g=run([[G(1024),E()],[E(),H()]],1);
verify(g[0][0].q===512&&g[1][0].q===512,"downward outlet");
g=run([[G(1024),E()]],8);
verify(g[0][0].q===1024&&g[0][1].k==="empty","no side discharge without backing");
g=run([[G(1024),W(4096)],[H(),H()]],32);
verify(g[0][0].q===1024&&g[0][1].q===4096,"full receiver refuses overflow");
g=run([[G(0),W(2048)],[H(),H()]],32);
verify(g[0][0].q===0&&g[0][1].q===2048,"no side intake");
g=run([[G(0),G(1024)],[H(),H()]],32);
verify(g[0][0].q===0&&g[0][1].q===1024,"no sideways peer transfer");
const domain=[E(),H(),make("brine"),make("water",1),W(512),W(2048),W(4096),G(0),G(1),G(512),G(1024),make("grit",512,false)];
for(const a of domain)for(const b of domain)for(const vertical of [false,true])for(const backed of [false,true]){
  const [na,nb]=pair(a,b,vertical,backed);
  verify(valid(na)&&valid(nb)&&total([[a,b]])===total([[na,nb]])&&grainCount([[a,b]])===grainCount([[na,nb]]),"pair invariant");
  if(!a.owned||!b.owned)verify(na===a&&nb===b,"foreign pair atomic refusal");
  if(!vertical&&!backed)verify(na===a&&nb===b,"unbacked side refusal");
  transitions++;
}
// Exercise simultaneous contention and snapshot ownership on deterministic grids.
for(let seed=0;seed<64;seed++){
  let state=(seed+1)>>>0;
  const next=()=>{state=(Math.imul(1664525,state)+1013904223)>>>0;return domain[(state>>>16)%domain.length];};
  const rows=Array.from({length:6},()=>Array.from({length:7},()=>({...next()})));
  run(rows,40);
}
console.log(JSON.stringify({checks,transitions,fixtures:10,seededGrids:64,model:"integer-only fixed geometry"}));
