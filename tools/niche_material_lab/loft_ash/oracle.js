// Loft Ash 010: isolated state/motion/cell-inventory contract. No native dependencies.
(() => {
 let checks=0,cases=0;
 function ok(c,l){++checks;if(!c)throw Error(l);}
 const C={empty:0,loft:1,ash:2,cold:3,hot:4,wall:5,water:6,mask:7};
 const init=128;
 // One source update. Contacts have already been reduced from real fixed Play
 // cardinal neighbours. Conversion and ageing are checked in-place writes.
 function evolve({A=init,B=0,neighbours=[],owned=true,write=true}){
   if(!owned||!write)return {mat:C.loft,A,B,reason:"refuse",move:false};
   const malformed=!Number.isInteger(A)||A<1||A>init||B!==0;
   if(malformed||A===1)return {mat:C.ash,A:0,B:0,reason:malformed?"malformed":"age",move:false};
   if(neighbours.includes(C.cold)&&!neighbours.includes(C.hot))
     return {mat:C.ash,A:0,B:0,reason:"capture",move:false};
   return {mat:C.loft,A:A-1,B:0,reason:"ageing",move:true};
 }
 // An already aged source may move into only a legal Empty destination.
 // The list is the stock-style preferred order; no density exchange.
 function move({targets,allowed}){for(let i=0;i<targets.length;i++)if(targets[i]===C.empty&&allowed[i])return i;return -1;}
 const e=(n,A=128)=>evolve({neighbours:n,A});
 ok(e([C.cold]).reason==="capture","cold collector");
 ok(e([C.cold,C.hot]).reason==="ageing","hot veto");
 ok(e([C.hot],1).reason==="age","finite even hot");
 ok(e([C.wall,C.water,C.mask]).mat===C.loft,"no false capture");
 ok(e([],1).mat===C.ash,"terminal conversion");
 ok(evolve({A:128,B:1}).mat===C.ash,"bad metadata harmless");
 ok(evolve({A:128,neighbours:[C.cold],write:false}).reason==="refuse","refused conversion");
 ok(evolve({A:128,neighbours:[C.cold],owned:false}).reason==="refuse","foreign source");
 const types=[C.empty,C.cold,C.hot,C.wall,C.water,C.mask,C.loft,C.ash];
 for(const a of types)for(const b of types)for(const c of types)for(const d of types)
 for(const A of [0,1,2,127,128,129])for(const B of [0,1])
 for(const owned of [false,true])for(const write of [false,true]){
   ++cases;const r=evolve({A,B,neighbours:[a,b,c,d],owned,write});
   if(!owned||!write)ok(r.mat===C.loft&&r.A===A&&r.B===B&&!r.move,"refused state unchanged");
   else if(A===0||A===129||A===1||B!==0)ok(r.mat===C.ash&&r.A===0&&r.B===0&&!r.move,"bounded terminal");
   else if([a,b,c,d].includes(C.cold)&&![a,b,c,d].includes(C.hot))ok(r.mat===C.ash&&r.reason==="capture"&&!r.move,"cold nonhot conversion");
   else ok(r.mat===C.loft&&r.A===A-1&&r.move,"no spontaneous conversion before age");
 }
 for(const a of types)for(const b of types)for(const c of types)for(const d of types)
 for(let bits=0;bits<16;bits++){
   ++cases;const targets=[a,b,c,d],allowed=targets.map((_,i)=>Boolean(bits&(1<<i)));
   const i=move({targets,allowed});
   ok(i===targets.findIndex((v,j)=>v===C.empty&&allowed[j]),"checked destination only");
   if(i>=0)ok(targets[i]===C.empty&&allowed[i],"never swaps");
 }
 // Fixtures use isolated one-column chambers, immutable fixed walls and cold/hot
 // markers. Gas motion uses checked cardinal up; powder moves cardinal down.
 // No native sideways flow or thermal reactions are implied.
 function column({roof=C.wall,hot=false,blocked=false,steps=160}){
   let y=14,mat=C.loft,A=init,B=0,firstAsh=null,firstReason=null,firstY=null;
   const floor=15,roofY=0;
   const get=(q)=>q===roofY?roof:q===floor?C.wall:blocked&&q===7?C.water:C.empty;
   for(let t=0;t<steps;t++){
     if(mat===C.ash){if(get(y+1)===C.empty)y++;continue;}
     const neighbours=[get(y-1),get(y+1),hot?C.hot:C.wall,C.wall];
     const r=evolve({A,B,neighbours});
     mat=r.mat;A=r.A;B=r.B;
     if(mat===C.ash){firstAsh=t+1;firstReason=r.reason;firstY=y;continue;}
     if(r.move&&get(y-1)===C.empty)y--;
     ok(mat===C.loft||mat===C.ash,"one payload cell");
   }
   return {firstAsh,firstReason,firstY,y,mat,A};
 }
 const cool=column({roof:C.cold}),warm=column({roof:C.wall}),
 veto=column({roof:C.cold,hot:true}),wet=column({roof:C.cold,blocked:true});
 ok(cool.firstAsh===14&&cool.firstY===1&&cool.firstReason==="capture","cold roof early capture");
 ok(warm.firstAsh===128&&warm.firstReason==="age","ordinary roof delay");
 ok(veto.firstAsh===128&&veto.firstReason==="age","hot cold roof veto");
 ok(wet.firstAsh===128&&wet.firstY===8,"water blocks rise, no swap");
 for(const v of [cool,warm,veto,wet])ok(v.mat===C.ash&&v.y===14&&v.A===0,"one ash delivered");
 // A seeded bag of 64 independent source cells with varying contacts and refused
 // writes. Each must deliver exactly one ash on its first terminal accepted update.
 let seed=0x38caf19b; const rand=()=>{seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed;};
 let delivered=0;
 for(let j=0;j<64;j++){
   let A=init,gas=true,accepted=0,ash=0;
   for(let t=0;t<300&&gas;t++){
     const write=(rand()&7)!==0;
     const n=Array.from({length:4},()=>types[(rand()>>>16)&7]);
     const r=evolve({A,neighbours:n,write});
     if(write)accepted++;
     if(r.mat===C.ash){gas=false;ash++;}
     A=r.A;
     ok(Number(gas)+ash===1,"each payload conserved");
     ok(accepted<=init,"bounded accepted age");
   }
   ok(ash===1,"terminal delivery");delivered+=ash;
 }
 console.log(JSON.stringify({checks,cases,delivered,cool,warm,veto,wet}));
})();
