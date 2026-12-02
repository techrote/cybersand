function thermalLab(){
  "use strict";
  const S=1024, report={schema:"thermal-archaeology-lab-v1",scope:"isolated numerical experiments; not CyberSand runtime",energy_quantum:"1/1024 effective-energy unit",checks:[],negative:[],benchmarks:[],plots:{}};
  const sum=a=>{let s=0;for(const x of a)s+=x;return s;};
  const check=(name,condition,metrics={})=>{report.checks.push({name,pass:!!condition,...metrics});};
  const trunc=Math.trunc;
  const rmse=(a,b)=>Math.sqrt(a.reduce((s,x,i)=>s+(x-b[i])**2,0)/a.length);
  const range=a=>{let lo=Infinity,hi=-Infinity;for(const x of a){lo=Math.min(lo,x);hi=Math.max(hi,x);}return [lo,hi];};
  // Cell-centred, closed four-face mesh. A face is enumerated exactly once.
  function denseStep(e,w,h,alpha,c=null,k=null,integer=true,reverse=false){
    const d=new Float64Array(e.length);
    const edge=(i,j)=>{const ci=c?c[i]:1,cj=c?c[j]:1;
      const g=k?(k[i]+k[j]===0?0:2*k[i]*k[j]/(k[i]+k[j])):1;
      const f=alpha*g*(e[i]/ci-e[j]/cj);const q=integer?trunc(f):f;
      d[i]-=q;d[j]+=q;};
    if(reverse){for(let i=e.length-1;i>=0;--i){if(i+w<e.length)edge(i,i+w);if(i%w!==w-1)edge(i,i+1);}}
    else for(let i=0;i<e.length;++i){if(i%w!==w-1)edge(i,i+1);if(i+w<e.length)edge(i,i+w);}
    for(let i=0;i<e.length;++i)e[i]+=d[i];
  }
  // Sparse ambient-relative energy, not a cropped Dirichlet solve. Include
  // every incident face, including edges into currently absent ambient cells.
  function sparseStep(m,w,h,alpha){
    const edges=new Set(), delta=new Map();
    for(const i of m.keys()){
      if(i%w!==0)edges.add((i-1)*2);
      if(i%w!==w-1)edges.add(i*2);
      if(i>=w)edges.add((i-w)*2+1);
      if(i<(h-1)*w)edges.add(i*2+1);
    }
    for(const key of edges){const i=Math.floor(key/2),j=i+(key%2?w:1);
      const q=trunc(alpha*((m.get(i)||0)-(m.get(j)||0)));
      if(q){delta.set(i,(delta.get(i)||0)-q);delta.set(j,(delta.get(j)||0)+q);}
    }
    for(const [i,d] of delta){const e=(m.get(i)||0)+d;if(e)m.set(i,e);else m.delete(i);}
    return edges.size;
  }
  function impulse(w,h){const e=new Float64Array(w*h);e[Math.floor(h/2)*w+Math.floor(w/2)]=800*S;return e;}
  const n=64,alpha=.125,steps=128;
  const a=Float64Array.from({length:n},(_,i)=>200+100*Math.cos(Math.PI*(i+.5)/n));
  const f=a.slice(), q=Float64Array.from(a,t=>Math.round(t*S));
  for(let t=0;t<steps;t++){denseStep(f,n,1,alpha,null,null,false);denseStep(q,n,1,alpha);}
  const exact=Array.from(a,(v,i)=>200+(v-200)*Math.pow(1-4*alpha*Math.sin(Math.PI/(2*n))**2,steps));
  const ef=rmse(Array.from(f),exact),ei=rmse(Array.from(q,x=>x/S),exact);
  check("rod analytical discrete Neumann mode",ef<1e-9&&ei<.1,{float_rmse:ef,integer_rmse:ei,steps});
  report.plots.rod={initial:Array.from(a),analytic:exact,integer:Array.from(q,x=>x/S)};
  const equilibrium=Float64Array.of(900*S,200*4*S),c=Float64Array.of(1,4);
  const eq0=sum(equilibrium),expected=eq0/(5*S);
  for(let i=0;i<400;i++)denseStep(equilibrium,2,1,.125,c);
  const ts=Array.from(equilibrium,(v,i)=>v/c[i]/S);
  check("heterogeneous heat capacity equilibrium",sum(equilibrium)===eq0&&Math.abs(ts[0]-ts[1])<.01,{expected,temperatures:ts,residual:sum(equilibrium)-eq0});
  const same=Float64Array.of(200*S,400*S,600*S);denseStep(same,3,1,.125,Float64Array.of(1,2,3));
  check("equal-temperature equilibrium",same.every((x,i)=>x===200*S*(i+1)));
  const iso=Float64Array.of(900*S,200*S,200*S),conduct=Float64Array.of(1,0,1);
  for(let i=0;i<30;i++)denseStep(iso,3,1,.125,null,conduct);
  check("insulating middle cell",iso[0]===900*S&&iso[2]===200*S,{temperatures:Array.from(iso,x=>x/S)});
  const w=41,h=41,initial=impulse(w,h),en=sum(initial),b=initial.slice(),rev=initial.slice(),m=new Map([[20*w+20,800*S]]);
  let edges=0,trace=[];
  for(let t=0;t<60;t++){denseStep(b,w,h,.125);denseStep(rev,w,h,.125,null,null,true,true);edges=sparseStep(m,w,h,.125);if(t%10===9)trace.push({tick:t+1,energy:sum(b),active:m.size,edges});}
  const sparseEqual=b.every((v,i)=>v===(m.get(i)||0)),sym=b.every((v,i)=>v===b[(h-1-Math.floor(i/w))*w+i%w]&&v===b[Math.floor(i/w)*w+w-1-i%w]);
  check("closed impulse exact conservation and stability",sum(b)===en&&range(b)[0]>=0&&range(b)[1]<=800*S,{residual:sum(b)-en,range:range(b).map(x=>x/S)});
  check("sparse frontier equals dense, including absent cells",sparseEqual,{active:m.size,visited_faces:edges});
  check("reversed face order exact parity",b.every((v,i)=>v===rev[i]),{scope:"serial reversed order, not actual workers"});
  check("axis reflection symmetry",sym,{radial_lattice_anisotropy:Math.abs(b[20*w+25]-b[23*w+24])/S});
  report.plots.impulse={w,h,temperature_excess:Array.from(b,x=>x/S),trace};
  const unstable=impulse(9,9);denseStep(unstable,9,9,.30,null,null,false);
  report.negative.push({name:"unstable explicit 2-D step",alpha:.30,min:range(unstable)[0]/S,expected:"negative centre; four-face bound alpha <= 0.25 for homogeneous capacity"});
  check("unstable negative control detected",range(unstable)[0]<0);
  const fine=impulse(33,33),coarse=fine.slice();
  for(let i=0;i<64;i++)denseStep(fine,33,33,.04);
  for(let i=0;i<16;i++)denseStep(coarse,33,33,.16);
  check("multirate four-tick comparison conserves",sum(fine)===sum(coarse)&&sum(coarse)===en&&range(coarse)[0]>=0,
    {fine_steps:64,coarse_steps:16,rmse:rmse(Array.from(fine,x=>x/S),Array.from(coarse,x=>x/S)),max_difference:Math.max(...fine.map((v,i)=>Math.abs(v-coarse[i])/S))});
  // Open cooling reservoir. Explicit boundary flux is a ledger entry.
  const cool=Float64Array.from({length:32},()=>700*S),initialCool=sum(cool);let bath=0,series=[];
  for(let t=0;t<128;t++){denseStep(cool,32,1,.125);for(const i of [0,31]){const f=trunc(.125*(cool[i]-200*S));cool[i]-=f;bath+=f;}if(t%8===7)series.push([t+1,sum(cool)/32/S,bath]);}
  check("ambient reservoir cooling ledger",sum(cool)+bath===initialCool&&bath>0,{residual:sum(cool)+bath-initialCool,mean_final:sum(cool)/32/S});
  report.plots.cooling=series;
  // Enthalpy lookup, fixed capacity and an explicit latent interval.
  // E in effective units relative to a chosen zero, not SI material data.
  const melt=400*S,latent=300*S;
  const decode=e=>({T:e<melt?e/S:e<=melt+latent?400:400+(e-melt-latent)/S,
    liquid:Math.max(0,Math.min(1,(e-melt)/latent))});
  let phase=200*S,added=0,phaseSeries=[];
  for(let i=0;i<80;i++){phase+=10*S;added+=10*S;phaseSeries.push([i+1,phase/S,decode(phase).T,decode(phase).liquid]);}
  for(let i=0;i<80;i++){phase-=10*S;added-=10*S;phaseSeries.push([81+i,phase/S,decode(phase).T,decode(phase).liquid]);}
  check("phase change plateau and reversible cycling",phase===200*S&&added===0&&phaseSeries.filter(v=>v[2]===400).length>=60,{residual:phase-200*S,plateau_samples:phaseSeries.filter(v=>v[2]===400).length});
  report.plots.phase=phaseSeries;
  // Stable owner graph: IDs are owner-local cells, not projected raster cells.
  // Duplicate physical samples collapse by epoch + canonical face + sample ID.
  const owner=new Map([["world:0",200*S],["world:1",200*S],["bodyA:0",900*S],["bodyA:1",900*S],["bodyB:0",200*S]]);
  const own0=sum(owner.values());let duplicate=0,ownerTrace=[];
  function contactStep(samples){
    const faces=new Map(),seen=new Set(),delta=new Map();
    for(const [a,b,id,weight] of samples){if(a===b||!owner.has(a)||!owner.has(b))throw Error("invalid owner edge");
      const key=[a,b].sort().join("|"),token=key+"|"+id;if(seen.has(token)){duplicate++;continue;}seen.add(token);
      faces.set(key,Math.min(1,(faces.get(key)||0)+weight));}
    for(const [key,area] of faces){const [a,b]=key.split("|"),q=trunc(.125*area*(owner.get(a)-owner.get(b)));delta.set(a,(delta.get(a)||0)-q);delta.set(b,(delta.get(b)||0)+q);}
    for(const [k,d] of delta)owner.set(k,owner.get(k)+d);
  }
  for(let t=0;t<24;t++){let world=t<12?"world:0":"world:1";contactStep([["bodyA:0","bodyA:1","internal",1],["bodyA:0",world,"face0",.5],["bodyA:0",world,"face0",.5],["bodyA:1","bodyB:0","face1",.5]]);ownerTrace.push([t+1,...owner.values()]);}
  const beforeFragment=owner.get("bodyA:1");owner.delete("bodyA:1");owner.set("fragment:1",beforeFragment);
  const fragment=sum(owner.values());
  const beforeReabsorb=owner.get("fragment:1");owner.delete("fragment:1");owner.set("world:2",beforeReabsorb);
  check("owner contact movement, duplicate sample, fragmentation and reabsorption",sum(owner.values())===own0&&fragment===own0&&duplicate===24&&owner.get("world:0")>200*S&&owner.get("world:1")>200*S&&owner.get("bodyB:0")>200*S,
    {residual:sum(owner.values())-own0,duplicates_ignored:duplicate,fragment_energy:beforeFragment,final:Array.from(owner)});
  report.plots.owner=ownerTrace;
  // Negative control: free-mass transfer with coordinate-retained T cannot
  // automatically conserve effective energy under a mass-based interpretation.
  const before=255*900+0*200,after=127*900+128*200;
  report.negative.push({name:"hypothetical coordinate-retained Water temperature energy",before,after,residual:after-before,scope:"arithmetic example; not an executed native Water transfer"});
  // Warm-up then bounded timing. Date.now has millisecond resolution; no
  // native/SIMD/parallel/RSS claim. Dense arrays have two live Float64 buffers.
  denseStep(impulse(128,128),128,128,.125);
  for(const w of [512,1024,2048]){
    const x=impulse(w,w),reps=4,start=Date.now();
    for(let i=0;i<reps;i++)denseStep(x,w,w,.125);
    const ms=Date.now()-start;
    check("dense scale "+w,sum(x)===en,{residual:sum(x)-en});
    report.benchmarks.push({candidate:"dense integer energy",width:w,resident_cells:w*w,steps:reps,elapsed_ms:ms,ns_per_visited_cell:ms*1e6/(w*w*reps),live_typed_array_bytes:w*w*16});
  }
  for(const w of [512,1024,2048,8192,65536]){
    const x=new Map([[Math.floor(w/2)*w+Math.floor(w/2),800*S]]),reps=64,start=Date.now();let visited=0;
    for(let i=0;i<reps;i++)visited+=sparseStep(x,w,w,.125);
    const ms=Date.now()-start;
    check("sparse scale "+w,sum(x.values())===en,{residual:sum(x.values())-en});
    report.benchmarks.push({candidate:"sparse ambient-elided map",width:w,logical_cells:w*w,steps:reps,elapsed_ms:ms,visited_faces:visited,active_cells:x.size,ns_per_visited_face:ms*1e6/visited,entry_payload_lower_bound_bytes:x.size*16});
  }
  report.totals={checks:report.checks.length,failures:report.checks.filter(v=>!v.pass).length};
  return report;
}

if (typeof module !== "undefined") {
  module.exports={thermalLab};
  if (require.main===module) {
    const fs=require("node:fs"), path=require("node:path");
    const out=process.argv[2]||"build/thermal-archaeology";
    fs.mkdirSync(out,{recursive:true});
    const report=thermalLab();
    fs.writeFileSync(path.join(out,"results.json"),JSON.stringify(report,null,2)+"\n");
    const p=report.plots.impulse, max=Math.max(...p.temperature_excess);
    const rgb=p.temperature_excess.map(t=>{const x=Math.sqrt(t/max);return [Math.round(x*255),Math.round(x*x*210),Math.round(80*(1-x))].join(" ");});
    fs.writeFileSync(path.join(out,"impulse.ppm"),"P3\n"+p.w+" "+p.h+"\n255\n"+rgb.join("\n")+"\n");
    for(const name of ["cooling","phase","owner"])fs.writeFileSync(path.join(out,name+".csv"),report.plots[name].map(v=>v.join(",")).join("\n")+"\n");
    console.log(JSON.stringify(report.totals));
    if(report.totals.failures)process.exitCode=1;
  }
}
