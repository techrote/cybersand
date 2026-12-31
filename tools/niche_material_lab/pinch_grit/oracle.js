/* Pinch Grit 022: pure symbolic classifier; not a native motion solver. */
const assert = (v,m='assertion') => {checks++; if(!v)throw Error(m);};
let checks=0, rows=0, captures=0, releases=0, moves=0;
const grain=(m,a=0,b=0,t=37,owned=true,stationary=true,external=false)=>({m,a,b,t,owned,stationary,external});
const valid=c=>c.owned&&c.stationary&&!c.external;
const side=c=>valid(c)&&(c.m==='Wall'||c.m==='Firebrick');
const open=c=>valid(c)&&c.m==='Empty'&&c.a===0&&c.b===0;
const eq=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
const classify=s=>{
 const {self,left,right,below}=s;
 if(!valid(self)||self.m!=='PinchGrit'||self.b!==0||!(self.a===0||self.a===1))return 'none';
 const sides=side(left)&&side(right);
 if(self.a===1)return sides?'none':'release';
 return sides&&open(below)?'capture':'move';
};
const transact=(observed,current,accept)=>{
 const action=classify(observed);
 if(!accept||!eq(observed,current))return {action:'none',next:current};
 const next={...current};
 if(action==='capture')next.self={...current.self,a:1};
 if(action==='release')next.self={...current.self,m:'Sand',a:0,b:0};
 return {action,next};
};
const opts=[grain('Wall'),grain('Firebrick'),grain('Sand'),grain('PinchGrit',1),grain('Empty'),grain('Wall',0,0,20,false),grain('Wall',0,0,20,true,false),grain('Firebrick',0,0,20,true,true,true)];
const floors=[grain('Empty'),grain('Empty',1),grain('Water'),grain('Sand'),grain('Empty',0,0,20,true,true,true)];
for(const m of ['PinchGrit','Sand'])for(const a of [0,1,2])for(const b of [0,1])for(const owned of [false,true])for(const ext of [false,true])for(const l of opts)for(const r of opts)for(const floor of floors)for(const accept of [false,true])for(const stale of [false,true]){
 rows++;const s={self:grain(m,a,b,42,owned,true,ext),left:l,right:r,below:floor};
 const actual=stale?{...s,left:{...l,t:l.t+1}}:s;
 const out=transact(s,actual,accept);
 const candidate=owned&&!ext&&m==='PinchGrit'&&b===0&&(a===0||a===1);
 const sides=(opts.indexOf(l)<2&&opts.indexOf(r)<2);
 const expected=!accept||stale||!candidate?'none':a===1?(sides?'none':'release'):(sides&&floor===floors[0]?'capture':'move');
 assert(out.action===expected,'classification');
 assert(eq(out.next.left,actual.left)&&eq(out.next.right,actual.right)&&eq(out.next.below,actual.below),'neighbors immutable');
 if(expected==='capture'){captures++;assert(eq(out.next.self,{...actual.self,a:1}));}
 else if(expected==='release'){releases++;assert(eq(out.next.self,{...actual.self,m:'Sand',a:0,b:0}));}
 else{assert(eq(out.next,actual)); if(expected==='move')moves++;}
}
let s={self:grain('PinchGrit'),left:grain('Wall'),right:grain('Firebrick'),below:grain('Empty')};
let captured=transact(s,s,true);assert(captured.action==='capture');s=captured.next;
for(let i=0;i<100;i++){const z=transact(s,s,true);assert(z.action==='none'&&eq(z.next,s));}
s={...s,below:grain('Sand')};assert(transact(s,s,true).action==='none');
s={...s,right:grain('Empty')};assert(transact(s,s,false).action==='none');
let stale={...s,left:grain('Empty')};assert(transact(s,stale,true).action==='none');
const spent=transact(s,s,true);assert(spent.action==='release'&&spent.next.self.m==='Sand');
s={...spent.next,right:grain('Firebrick'),below:grain('Empty')};
for(let i=0;i<100;i++)assert(transact(s,s,true).action==='none','spent never re-catches');
console.log(JSON.stringify({rows,checks,captures,releases,motionDispatches:moves,sequence:'capture,100 held,blocked-below held,declined/stale release unchanged,one released Sand,100 spent unchanged'}));
