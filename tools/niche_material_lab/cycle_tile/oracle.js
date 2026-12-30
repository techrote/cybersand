// Cycle Tile: symbolic reference only, not a native material.
function step(a,b,c){
 if(!Number.isInteger(a)||a<0||a>2||![0,1].includes(b))throw Error("bad state");
 const same={mat:"tile",a,b};
 if(!c.owned||!c.due||!c.accept||c.hot===c.wet)return same;
 if(c.hot)return {mat:"tile",a,b:1};
 if(!b)return same;
 return a===2?{mat:"cullet",a:0,b:0}:{mat:"tile",a:a+1,b:0};
}
function check(v,m){if(!v)throw Error(m)}
let rows=0,cures=0;
for(let a=0;a<=2;a++)for(let b=0;b<=1;b++)for(let mask=0;mask<32;mask++){
 let [owned,due,accept,hot,wet]=Array.from({length:5},(_,i)=>Boolean(mask&(1<<i)));
 let c={owned,due,accept,hot,wet},r=step(a,b,c);
 let cut=owned&&due&&accept&&!hot&&wet&&b===1&&a===2;
 check((r.mat==="cullet")===cut,"fracture iff third accepted quench");
 check(r.a>=0&&r.a<=2&&[0,1].includes(r.b),"state range");
 if(!owned||!due||!accept||hot===wet)check(r.mat==="tile"&&r.a===a&&r.b===b,"inert or refused");
 if(cut)cures++;rows++;
}
let s={mat:"tile",a:0,b:0};
const good={owned:true,due:true,accept:true};
const hot={...good,hot:true,wet:false},wet={...good,hot:false,wet:true},both={...good,hot:true,wet:true},idle={...good,hot:false,wet:false};
for(let cyc=0;cyc<3;cyc++){
 for(let i=0;i<20;i++)s=step(s.a,s.b,hot);
 check(s.a===cyc&&s.b===1&&s.mat==="tile","steady heat no extra count");
 for(let i=0;i<20;i++)s=step(s.a,s.b,both);
 check(s.a===cyc&&s.b===1,"mixed no count");
 for(let i=0;i<20;i++)s=step(s.a,s.b,idle);
 check(s.a===cyc&&s.b===1,"idle preserves memory");
 s=step(s.a,s.b,wet);
 if(cyc<2){
  for(let i=0;i<20;i++)s=step(s.a,s.b,wet);
  check(s.a===cyc+1&&s.b===0&&s.mat==="tile","steady wet no extra count");
 }else check(s.mat==="cullet"&&s.a===0&&s.b===0,"third quench fracture");
}
console.log("PASS: "+rows+" transition rows; "+cures+" fracture row; 3 staged cycles with 220 steady/mixed/idle updates.");
