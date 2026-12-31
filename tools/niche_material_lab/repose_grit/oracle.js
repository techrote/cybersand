'use strict';
// 024 Repose Grit: abstract step/occupancy witness, not the native World.
const assert=(condition,label)=>{++checks;if(!condition) throw Error(label)};
let checks=0;
const OPEN='open', BLOCK='dry-block', OTHER='other', UNSEEN='unseen';
const validCell=c=>[OPEN,BLOCK,OTHER,UNSEEN].includes(c);
function propose({down,l1,l2,l3,r1,r2,r3,dir,source,authority}) {
  if(!source||!authority||down===UNSEEN) return 0; // no stale fallback
  if(down===OPEN) return 1; // straight down is unconditional
  if(down!==BLOCK) return 0; // no liquid exchange or foreign support
  const ok=(a,b,c)=>a===OPEN&&b===OPEN&&c===OPEN;
  const left=ok(l1,l2,l3), right=ok(r1,r2,r3);
  if(dir===-1) return left?2:right?3:0;
  return right?3:left?2:0;
}
const cells=[OPEN,BLOCK,OTHER,UNSEEN];
let rows=0, counts=[0,0,0,0];
for(let mask=0;mask<4**7;mask++){
 let t=mask;const c=[];for(let i=0;i<7;i++){c.push(cells[t%4]);t=Math.floor(t/4)}
 for(const dir of [-1,1])for(const source of [false,true])for(const authority of [false,true]){
   ++rows;const [down,l1,l2,l3,r1,r2,r3]=c;
   let res=propose({down,l1,l2,l3,r1,r2,r3,dir,source,authority});counts[res]++;
   assert([0,1,2,3].includes(res),'bounded result');
   if(!source||!authority||down===UNSEEN) assert(res===0,'source/authority/unobserved refusal');
   else if(down===OPEN) assert(res===1,'down always wins');
   else if(down!==BLOCK) assert(res===0,'non-dry-block refusal');
   else {
      const l=[l1,l2,l3].every(x=>x===OPEN),r=[r1,r2,r3].every(x=>x===OPEN);
      assert((res===2)=== (l&&(!r||dir===-1)),'left iff');
      assert((res===3)=== (r&&(!l||dir===1)),'right iff');
      assert((res===0)===(!l&&!r),'blocked iff');
   }
 }
}
// A minimal accepted move transfers whole tuple; denial or stale snapshots preserve source/target.
function commit(s,d,observed,admit){
 if(!admit||s!==observed.source||d!==observed.dest||d!==null) return [s,d];
 return [null,s];
}
const payload=Object.freeze({identity:'ReposeGrit',a:0,b:0,temp:37});
for(const admit of [false,true])for(const stale of [false,true])for(const blocked of [false,true]){
 const d=blocked?Object.freeze({identity:'wall'}):null, s=stale?Object.freeze({...payload}):payload;
 const [a,b]=commit(s,d,{source:payload,dest:d},admit);
 const accepted=admit&&!stale&&!blocked;
 assert(accepted?(a===null&&b===payload):(a===s&&b===d),'atomic full tuple');
}
// A deliberately simplified two-dimensional pile, deterministic bottom-up order.
// It proves this rule's difference in an abstract grid, not native motion parity.
function model(steep){
 const W=25,H=24; const grid=Array.from({length:H},()=>Array(W).fill(0));
 for(let x=0;x<W;x++)grid[H-1][x]=2;
 const input=96; for(let t=0;t<input;t++){
  assert(grid[0][12]===0,'input port clear');
  grid[0][12]=1;
  advance();
 }
 let moved=0;for(let i=0;i<500;i++){moved=advance();if(!moved)break}
 assert(moved===0,'finite settling');
 const heights=Array.from({length:W},(_,x)=>grid.reduce((n,row)=>n+(row[x]===1?1:0),0));
 assert(heights.reduce((a,b)=>a+b,0)===input,'stock retained');
 const maxStep=Math.max(...heights.slice(1).map((v,i)=>Math.abs(v-heights[i])));
 const height=Math.max(...heights),width=heights.filter(Boolean).length;
 // Remove one supporting floor cell under peak: no magic suspended hold.
 grid[H-1][12]=0;const pre=grid[H-2][12];advance();
 assert(pre===1&&grid[H-1][12]===1,'loss of underside admits downward motion');
 return {height,width,maxStep,heights};
 function advance(){
  let moves=0;
  function empty(x,y){return y>=0&&y<H&&x>=0&&x<W&&grid[y][x]===0}
  for(let y=H-2;y>=0;y--)for(let x=0;x<W;x++){
   if(grid[y][x]!==1)continue;
   let dx=null;
   if(empty(x,y+1))dx=0;
   else for(const d of (x%2?[-1,1]:[1,-1])){
      if(empty(x+d,y+1)&&(!steep||(empty(x+d,y)&&empty(x+d,y+2)))){dx=d;break}
   }
   if(dx!==null){grid[y][x]=0;grid[y+1][x+dx]=1;moves++}
  }
  return moves;
 }
}
const stock=model(false),repose=model(true);
assert(stock.maxStep<=1,'stock toy slope');
assert(repose.maxStep<=2,'repose toy slope');
assert(repose.height>stock.height&&repose.width<stock.width,'steeper narrower toy heap');
console.log(JSON.stringify({rows,checks,counts,stock,repose}));
