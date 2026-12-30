// Standalone local lifecycle contract, not a native movement test.
const tick=(s,p)=>{
  if(s.id!=='SinkMist'||!p.own||!p.accept)return s;
  if(s.a===0)return {id:'Empty',a:0,b:0};
  let b=(s.b+1)%8;
  if(b!==0)return {...s,b};
  let d=p.heat?4:(p.open>=3?2:1);
  return s.a<=d?{id:'Empty',a:0,b:0}:{id:'SinkMist',a:s.a-d,b:0};
};
let assertions=0,combos=0;
function ck(c){assertions++;if(!c)throw Error('failed')};
for(let a=0;a<=32;a++)for(let b=0;b<8;b++)for(let open=0;open<=8;open++)for(let heat of [false,true])for(let own of [false,true])for(let accept of [false,true])for(let id of ['SinkMist','Smoke','Water','Fire']){
  let s={id,a,b};let p={open,heat,own,accept};let t=tick(s,p);
  let exp=id==='SinkMist'&&own&&accept;let d=heat?4:open>=3?2:1;
  let expired=exp&&(a===0||b===7&&a<=d);
  ck(t.id===(expired?'Empty':id));ck(t.a===(expired?0:exp&&b===7?a-d:a));ck(t.b===(expired?0:exp?(b+1)%8:b));combos++;
}
let arms=[];
for(let [name,open,heat] of [['sealed',0,false],['vented',5,false],['hot',0,true]]){
  let s={id:'SinkMist',a:32,b:0},n=0;
  while(s.id==='SinkMist'){s=tick(s,{open,heat,own:true,accept:true});n++;ck(n<=256)}
  arms.push([name,n]);
}
ck(arms[0][1]===256);ck(arms[1][1]===128);ck(arms[2][1]===64);
console.log(JSON.stringify({assertions,combos,arms}));
