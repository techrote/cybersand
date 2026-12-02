function extendedLab(){
  "use strict";
  const S=1024,out={schema:"thermal-extended-v1",scope:"isolated experimental laws, not native",checks:[],benchmarks:[],negative:[]};
  const check=(name,pass,metrics={})=>out.checks.push({name,pass:!!pass,...metrics});
  const sum=a=>{let s=0;for(const x of a)s+=x;return s;};
  const rmse=(a,b)=>Math.sqrt(a.reduce((v,x,i)=>v+(x-b[i])**2,0)/a.length);
  function dense(e,w,alpha,phase=-1){
    const d=new Float64Array(e.length),h=e.length/w;let faces=0;
    function edge(i,j){const q=Math.trunc(alpha*(e[i]-e[j]));d[i]-=q;d[j]+=q;++faces;}
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){const i=y*w+x;
      if(x+1<w&&(phase<0||phase===x%2))edge(i,i+1);
      if(y+1<h&&(phase<0||phase===2+y%2))edge(i,i+w);
    }for(let i=0;i<e.length;i++)e[i]+=d[i];return faces;
  }
  // One face owns its numerical sub-quantum integration debt, NOT energy.
  // Single-pair only: graph-wide capacity limiting still required.
  let a=101,b=99,rem=0,plainA=a,plainB=b;
  for(let i=0;i<64;i++){
    const diff=a-b;
    if(Math.abs(diff)<2){rem=0;}else{
      if(rem&&Math.sign(rem)!==Math.sign(diff))rem=0;
      const n=diff+rem,raw=Math.trunc(n/16);
      const q=Math.sign(diff)*Math.min(Math.abs(raw),Math.floor(Math.abs(diff)/2));
      rem=n-q*16;if(Math.abs(rem)>=16)rem=0;a-=q;b+=q;
    }
    const q=Math.trunc((plainA-plainB)/16);plainA-=q;plainB+=q;
  }
  check("remainder custody resolves two-quantum stall",a===100&&b===100&&plainA===101&&plainB===99,{with_remainder:[a,b],without_remainder:[plainA,plainB],residual:a+b-200});
  out.negative.push({name:"truncation can permanently pin small gradients",difference:plainA-plainB,scope:"single-face demonstration; no graph-wide rounding qualification"});
  const convergence=[];
  for(const n of [16,32,64,128]){
    const alpha=.125,dt=alpha/(n*n),steps=Math.round(.02/dt);
    let v=Float64Array.from({length:n},(_,i)=>200+100*Math.cos(Math.PI*(i+.5)/n));const orig=v.slice();
    for(let t=0;t<steps;t++){const d=new Float64Array(n);for(let i=0;i<n-1;i++){const q=alpha*(v[i]-v[i+1]);d[i]-=q;d[i+1]+=q;}for(let i=0;i<n;i++)v[i]+=d[i];}
    const analytic=Float64Array.from(orig,t=>200+(t-200)*Math.exp(-(Math.PI**2)*dt*steps));
    convergence.push({n,steps,time:dt*steps,rmse:rmse(v,analytic)});
  }
  check("rod continuum convergence",convergence.every((v,i)=>!i||v.rmse<convergence[i-1].rmse/3.8),{convergence});
  const w=41,full=new Float64Array(w*w);full[20*w+20]=800*S;
  const stagger=full.slice(),tot=sum(full);let ff=0,sf=0;
  for(let t=0;t<64;t++){ff+=dense(full,w,.04);sf+=dense(stagger,w,.16,t%4);}
  let reflection=0;for(let y=0;y<w;y++)for(let x=0;x<w;x++)reflection=Math.max(reflection,Math.abs(stagger[y*w+x]-stagger[y*w+w-1-x])/S);
  check("staggered disjoint edges conserve",sum(full)===tot&&sum(stagger)===tot,{face_ratio:sf/ff,rmse:rmse(full.map(x=>x/S),stagger.map(x=>x/S)),max_x_reflection_error:reflection});
  out.negative.push({name:"staggered split introduces orientation/phase error",max_reflection_error:reflection});
  // Sparse 16x16 tile fields; include faces into absent neighbors, allocate
  // on nonzero resulting energy and evict only exact-zero tiles.
  const T=16,area=T*T;
  class TileGrid{
    constructor(w,h){if(w%T||h%T)throw Error("tile alignment required");this.w=w;this.h=h;this.tw=w/T;this.tiles=new Map();}
    key(x,y){return Math.floor(y/T)*this.tw+Math.floor(x/T);}
    index(x,y){return (y%T)*T+x%T;}
    read(x,y){const a=this.tiles.get(this.key(x,y));return a?a[this.index(x,y)]:0;}
    put(x,y,v){const k=this.key(x,y);let a=this.tiles.get(k);if(!a){if(!v)return;a=new Float64Array(area);this.tiles.set(k,a);}a[this.index(x,y)]=v;}
    step(alpha){
      const d=new Map();let faces=0;
      const add=(x,y,q)=>{const k=this.key(x,y);let a=d.get(k);if(!a){a=new Float64Array(area);d.set(k,a);}a[this.index(x,y)]+=q;};
      const edge=(x,y,xx,yy)=>{faces++;const q=Math.trunc(alpha*(this.read(x,y)-this.read(xx,yy)));if(q){add(x,y,-q);add(xx,yy,q);}};
      const existing=Array.from(this.tiles.keys()).sort((a,b)=>a-b);
      for(const key of existing){const tx=key%this.tw,ty=Math.floor(key/this.tw),x0=tx*T,y0=ty*T;
        for(let y=y0;y<y0+T;y++)for(let x=x0;x<x0+T;x++){
          if(x+1<this.w)edge(x,y,x+1,y);
          if(y+1<this.h)edge(x,y,x,y+1);
          if(x===x0&&x>0&&!this.tiles.has(key-1))edge(x-1,y,x,y);
          if(y===y0&&y>0&&!this.tiles.has(key-this.tw))edge(x,y-1,x,y);
        }
      }
      for(const [k,dv] of d){let v=this.tiles.get(k);if(!v){v=new Float64Array(area);this.tiles.set(k,v);}for(let i=0;i<area;i++)v[i]+=dv[i];}
      for(const [k,v] of this.tiles)if(v.every(x=>x===0))this.tiles.delete(k);
      return faces;
    }
    total(){return sum(Array.from(this.tiles.values(),sum));}
    equals(v){for(let y=0;y<this.h;y++)for(let x=0;x<this.w;x++)if(this.read(x,y)!==v[y*this.w+x])return false;return true;}
  }
  const tile=new TileGrid(128,128),ref=new Float64Array(128*128);
  tile.put(63,63,800*S);ref[63*128+63]=800*S;
  let visited=0;for(let t=0;t<64;t++){dense(ref,128,.125);visited+=tile.step(.125);}
  check("tile sparse exact halo and dense parity",tile.equals(ref)&&tile.total()===tot,{tiles:tile.tiles.size,faces:visited,payload_bytes:tile.tiles.size*area*8});
  for(const fraction of [0.01,.10,.50,1]){
    const w=256,h=w,tile=new TileGrid(w,h),ref=new Float64Array(w*h),side=Math.max(1,Math.floor(w*Math.sqrt(fraction)));
    for(let y=0;y<side;y++)for(let x=0;x<side;x++){const v=((x+y)%2?800:100)*S;tile.put(x,y,v);ref[y*w+x]=v;}
    const n=3,t0=Date.now();let facesD=0;for(let t=0;t<n;t++)facesD+=dense(ref,w,.125);const dt=Date.now()-t0;
    const t1=Date.now();let facesT=0;for(let t=0;t<n;t++)facesT+=tile.step(.125);const tt=Date.now()-t1;
    check("sparse tile crossover parity "+fraction,tile.equals(ref),{actual_initial_active:side*side});
    out.benchmarks.push({fraction,initial_active:side*side,dense_ms:dt,tile_ms:tt,dense_faces:facesD,tile_faces:facesT,allocated_tiles_after:tile.tiles.size,tile_value_payload_bytes:tile.tiles.size*area*8});
  }
  const cells=new Float64Array(24).fill(200*S),h0=sum(cells),melt=400*S,latent=300*S;
  const temperature=e=>e<melt?e/S:e<=melt+latent?400:400+(e-melt-latent)/S;
  const liquid=e=>Math.max(0,Math.min(1,(e-melt)/latent));
  let external=0;const phase=[];
  for(let cycle=0;cycle<3;cycle++)for(const bath of [800,100])for(let t=0;t<800;t++){
    const d=new Float64Array(cells.length);
    for(let i=0;i<cells.length-1;i++){const q=Math.trunc(.125*S*(temperature(cells[i])-temperature(cells[i+1])));d[i]-=q;d[i+1]+=q;}
    const q=Math.trunc(.125*S*(bath-temperature(cells[0])));d[0]+=q;external+=q;
    for(let i=0;i<cells.length;i++)cells[i]+=d[i];
    if(t===799)phase.push({cycle,bath,liquid_equiv:sum(cells.map(liquid)),temperature:temperature(cells[0]),ledger_residual:sum(cells)-h0-external});
  }
  check("conductive latent heat repeated cycling exact ledger",phase.every(v=>v.ledger_residual===0)&&phase.every((v,i)=>i%2===0?v.liquid_equiv>0:v.liquid_equiv<phase[i-1].liquid_equiv),{phase});
  out.totals={checks:out.checks.length,failures:out.checks.filter(c=>!c.pass).length};return out;
}
if(typeof module!=="undefined"){module.exports={extendedLab};if(require.main===module){const r=extendedLab();console.log(JSON.stringify(r,null,2));if(r.totals.failures)process.exitCode=1;}}
