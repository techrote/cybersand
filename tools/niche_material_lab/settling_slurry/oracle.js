// Settling Slurry: symbolic post-motion policy; no native solver.
function step(a,c){
 if(!Number.isInteger(a)||a<0||a>5)throw Error("bad dose");
 if(!c.owned)return {mat:"slurry",a,moved:false};
 if(c.motion==="moved")return c.accept?{mat:"slurry",a:0,moved:true}:{mat:"slurry",a,moved:false};
 if(!c.accept)return {mat:"slurry",a,moved:false};
 if(!c.stone||c.motion!=="blocked")return {mat:"slurry",a:0,moved:false};
 if(!c.due)return {mat:"slurry",a,moved:false};
 return a===5?{mat:"sand",a:0,moved:false}:{mat:"slurry",a:a+1,moved:false};
}
function check(b,m){if(!b)throw Error(m)}
let rows=0,settles=0;
for(let a=0;a<6;a++)for(let motion of ["moved","blocked","unknown"])for(let i=0;i<16;i++){
 const [owned,accept,stone,due]=Array.from({length:4},(_,n)=>Boolean(i&(1<<n)));
 let r=step(a,{owned,accept,stone,due,motion});
 const set=owned&&accept&&stone&&due&&motion==="blocked"&&a===5;
 check((r.mat==="sand")===set,"settle iff six accepted blocked samples");
 check(r.a>=0&&r.a<=5,"bound");
 check(r.moved===(owned&&accept&&motion==="moved"),"movement acceptance");
 if(r.moved)check(r.a===0&&r.mat==="slurry","atomic moving reset");
 if(!owned||!accept)check(r.mat==="slurry"&&r.a===a&&!r.moved,"refusal");
 if(set)settles++;
 rows++;
}
const good={owned:true,accept:true,stone:true,due:true,motion:"blocked"};
let s={mat:"slurry",a:0};
for(let i=0;i<5;i++){s=step(s.a,good);check(s.mat==="slurry"&&s.a===i+1,"dose progress")}
check(step(s.a,good).mat==="sand","sixth settles");
for(let patch of [{motion:"moved"},{motion:"unknown"},{stone:false}]){
 let r=step(5,{...good,...patch});check(r.mat==="slurry"&&r.a===0,"interruption reset");
}
check(step(5,{...good,accept:false}).a===5,"refusal");
check(step(5,{...good,due:false}).a===5,"not due");
console.log("PASS: "+rows+" transition rows; "+settles+" sediment row; six-step sequence and five interruption controls.");
