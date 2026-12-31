'use strict';
const assert = require('node:assert/strict');
let assertions=0;
const eq=(a,b)=>{assert.deepEqual(a,b); assertions++};
const bead=(a=0,b=0,t=19)=>({id:'RollOffBead',a,b,t});
const cell=(id,t=20)=>({id,a:0,b:0,t});
const empty=cell('Empty'), tile=cell('CeramicTile'), wall=cell('Wall'), water=cell('Water');
const dirOf=b=>b===1?-1:b===2?1:0;
// Model accepted local transactions, not simulated World movement.
// Native full-tuple move+state update must be indivisible before adoption.
function offer({self,down,leftDown,rightDown,left,right,
                authoritative,eligible,accepted,fresh,choice}) {
  const valid=self.id==='RollOffBead'&&self.a>=0&&self.a<=4&&
    (self.a===0?self.b===0:dirOf(self.b)!==0);
  if(!valid||!authoritative||!eligible)return {kind:'refuse',self};
  // Fixed fall order uses a sampled deterministic choice only to break ties.
  // Diagonal vacancy requires an open side, not a squeeze through a wall.
  const d=choice===1?-1:1;
  const openDiag=v=>v===-1?left.id==='Empty'&&leftDown.id==='Empty':
    right.id==='Empty'&&rightDown.id==='Empty';
  let direction=0,kind='hold';
  if(down.id==='Empty'){kind='fall'; direction=self.a?dirOf(self.b):d;}
  else if(openDiag(d)||openDiag(-d)){kind='diagonal'; direction=openDiag(d)?d:-d;}
  else if(self.a>0&&down.id==='CeramicTile'&&
    (self.b===1?left.id==='Empty'&&leftDown.id==='CeramicTile':
      right.id==='Empty'&&rightDown.id==='CeramicTile')){
    kind='roll'; direction=dirOf(self.b);
  }
  // Blocked allowance simply dissipates, not a delayed spring.
  else if(self.a>0)kind='settle';
  if(kind==='hold'||!accepted||!fresh)return {kind:kind==='hold'?'hold':'refuse',self};
  if(kind==='settle')return {kind,self:bead(0,0,self.t)};
  const a=kind==='roll'?self.a-1:Math.min(4,self.a+1);
  return {kind,source:cell('Empty',self.t),dest:bead(a,a===0?0:direction===-1?1:2,self.t),direction};
}
const states=[bead(),bead(1,1),bead(2,2),bead(4,1),bead(4,2),bead(0,2),bead(5,1),cell('Sand')];
let tested=0;const kinds={};
for(const self of states)for(const down of [empty,tile,wall,water])
for(const leftDown of [empty,tile,wall])for(const rightDown of [empty,tile,wall])
for(const left of [empty,wall])for(const right of [empty,wall])
for(let flags=0;flags<32;flags++){
 const [authoritative,eligible,accepted,fresh]=[1,2,4,8].map(n=>Boolean(flags&n));
 const choice=flags&16?1:2, args={self,down,leftDown,rightDown,left,right,authoritative,eligible,accepted,fresh,choice};
 const result=offer(args);tested++;kinds[result.kind]=(kinds[result.kind]||0)+1;
 if(!authoritative||!eligible||!accepted||!fresh||self.id!=='RollOffBead'||self.a>4||(!self.a&&self.b)){
   eq(result.self,self);continue;
 }
 const expectedDiagonal=left.id==='Empty'&&leftDown.id==='Empty'||right.id==='Empty'&&rightDown.id==='Empty';
 const expectedRoll=self.a>0&&down.id==='CeramicTile'&&
   (self.b===1?left.id==='Empty'&&leftDown.id==='CeramicTile':right.id==='Empty'&&rightDown.id==='CeramicTile');
 eq(result.kind,down.id==='Empty'?'fall':expectedDiagonal?'diagonal':expectedRoll?'roll':self.a>0?'settle':'hold');
 if(result.dest){
   eq(result.source.id,'Empty'); eq(result.dest.id,self.id); eq(result.dest.t,self.t);
   eq(result.dest.a, result.kind==='roll'?self.a-1:Math.min(4,self.a+1));
   eq(result.dest.b,result.dest.a===0?0:result.direction===-1?1:2);
   if(down.id==='Empty')eq(result.kind,'fall');
   if(result.kind==='roll'){
     eq(down,tile);eq(result.direction,dirOf(self.b));
     eq(result.direction===-1?left:right,empty);
     eq(result.direction===-1?leftDown:rightDown,tile);
   }
   if(result.kind==='diagonal'){
     eq(result.direction===-1?left:right,empty);eq(result.direction===-1?leftDown:rightDown,empty);
   }
 } else if(result.kind==='settle')eq(result.self,bead(0,0,self.t));
 else eq(result.self,self);
}
const common={leftDown:tile,rightDown:tile,left:empty,right:empty,authoritative:true,eligible:true,accepted:true,fresh:true,choice:2};
let b=bead();
for(let i=0;i<12;i++) b=offer({...common,self:b,down:empty}).dest;
eq(b,bead(4,2));
for(let i=4;i>0;i--){const r=offer({...common,self:b,down:tile});eq(r.kind,'roll');b=r.dest;eq(b.a,i-1);}
eq(offer({...common,self:b,down:tile}).kind,'hold');
eq(offer({...common,self:bead(4,2),down:tile,right:wall}).self,bead());
eq(offer({...common,self:bead(4,2),down:tile,right:wall,accepted:false}).self,bead(4,2));
eq(offer({...common,self:bead(4,2),down:empty}).kind,'fall');
console.log(tested+' combinations; '+assertions+' assertions; '+JSON.stringify(kinds)+'; symbolic only');
