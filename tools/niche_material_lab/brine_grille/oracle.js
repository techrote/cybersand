// Isolated abstract full-tuple port contract, not native mutation/solver code.
const Empty={id:0,a:0,b:0,temp:200};
const move=(above,below,p)=>p.due&&p.screenOwn&&p.inOwn&&p.outOwn&&p.currentPolicy&&p.commit&&above.id===24&&below.id===0?[{...Empty},{...above}]:[above,below];
let n=0,asserts=0;
let ck=x=>{asserts++;if(!x)throw Error('failed')};
for(let inId=0;inId<=328;inId++)for(let outId of [0,1,2,3,16,24,32,133,328])for(let due of [false,true])for(let screenOwn of [false,true])for(let inOwn of [false,true])for(let outOwn of [false,true])for(let currentPolicy of [false,true])for(let commit of [false,true]){
  let above={id:inId,a:17,b:4,temp:91},below={id:outId,a:6,b:0,temp:12};
  let p={due,screenOwn,inOwn,outOwn,currentPolicy,commit};let [a,b]=move(above,below,p);
  let yes=inId===24&&outId===0&&Object.values(p).every(Boolean);
  ck(yes?a.id===0&&JSON.stringify(b)===JSON.stringify(above):a===above&&b===below);
  ck((a.id===24)+(b.id===24)===(above.id===24)+(below.id===24));n++;
}
let charges=Array.from({length:64},(_,i)=>({id:24,a:i%17,b:i%8,temp:200+i})),received=[];
let p={due:true,screenOwn:true,inOwn:true,outOwn:true,currentPolicy:true,commit:true};
for(let i=0;i<64;i++){let [a,b]=move(charges[i],Empty,p);ck(a.id===0&&JSON.stringify(b)===JSON.stringify(charges[i]));received.push(b)}
ck(received.length===64);console.log(JSON.stringify({n,asserts,transferred:received.length}));
