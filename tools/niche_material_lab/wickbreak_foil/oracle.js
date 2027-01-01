// 005 Wickbreak Foil — isolated transition oracle, not the native kernel.
// Run: node tools/niche_material_lab/wickbreak_foil/oracle.js
const foil = (a=0,b=0) => ({kind:'Foil',a,b});
const rust = () => ({kind:'Rust',a:0,b:0});
function sourceLive(left) {
  return left.kind==='Spark' ||
    (left.kind==='Metal' && left.b>0) ||
    (left.kind==='CableCore' && left.a>0) ||
    (left.kind==='Foil' && left.a===1 && Number.isInteger(left.b) && left.b>=0 && left.b<96);
}
// Due is the existing position-staggered thermal lane, not wall time.
// contacts are visible Moore-neighbour identities; vent is an alive DrainCord.
function step(s,left,contacts=[],vent=false,due=true) {
  if (s.kind!=='Foil') return {...s};
  if (!Number.isInteger(s.b) || s.b<0 || s.b>=96) return rust();
  const gain = contacts.includes('Brine') ? 24 :
    contacts.includes('Water') ? 16 : contacts.includes('Steam') ? 8 : 0;
  let b=s.b;
  if(due) b=gain ? b+gain : Math.max(0,b-(vent?16:4));
  if(b>=96) return rust();
  return foil(sourceLive(left)?1:0,b);
}
function run() {
  const eq=(a,b,msg)=>{if(JSON.stringify(a)!==JSON.stringify(b))throw Error(msg+': '+JSON.stringify(a)+' != '+JSON.stringify(b))};
  const p={kind:'Metal',a:0,b:12}, off={kind:'Metal',a:0,b:0};
  let cases=0;
  // Exact phase offsets and four-tick cadence; one sample per due phase.
  for(const [wet,n] of [['Steam',12],['Water',6],['Brine',4]]) {
    for(let phase=0;phase<4;phase++) {
      for(const power of [p,off]) {
        let s=foil(); let updateCount=0;
        for(let t=0;t<100;t++) {
          const due=t%4===phase;
          if(due)updateCount++;
          const before=updateCount<n;
          s=step(s,power,[wet],false,due);
          eq(s,before?foil(power.b?1:0,(wet==='Steam'?8:wet==='Water'?16:24)*updateCount):rust(),wet+' exposure threshold at phase '+phase+' tick '+t);
        }
        cases++;
      }
    }
  }
  // Brief exposure, natural drying, and a vented repair interval, not mass exchange.
  let s=foil(); for(let i=0;i<3;i++)s=step(s,p,['Water']);
  eq(s,foil(1,48),'3 wet samples'); 
  for(let i=0;i<12;i++)s=step(s,p,[]);
  eq(s,foil(1,0),'dry recovery 12 samples'); cases++;
  s=foil(1,48);for(let i=0;i<3;i++)s=step(s,p,[],true);
  eq(s,foil(1,0),'vent recovery 3 samples');cases++;
  eq(step(foil(1,72),p,['Steam','Water','Brine'],true),rust(),'priority strongest; vent cannot cancel wet');cases++;
  eq(step(foil(1,88),p,['Brine'],false,false),foil(1,88),'non-due contact no counter mutation');cases++;
  eq(step(foil(1,80),off,['Water']),rust(),'unpowered exposure still irreversible');cases++;
  eq(step(foil(1,0),{kind:'SignalLamp',a:100,b:0}),foil(),'reject receiver backfeed');cases++;
  eq(step(foil(1,0),{kind:'ConductiveGranules',a:0,b:255}),foil(),'reject unsupported source');cases++;
  eq(step(foil(),{kind:'CableCore',a:9,b:0}),foil(1,0),'actual powered core input kind');cases++;
  eq(step(foil(),{kind:'Spark',a:0,b:0}),foil(1,0),'spark input');cases++;
  eq(step(foil(),{kind:'Foil',a:1,b:96}),foil(),'malformed upstream fails closed');cases++;
  eq(step(foil(1,99),p,[],false,false),rust(),'invalid exposure fail closed');cases++;
  // Snapshot chain: reject self-sustaining return signal and dry opening.
  let chain=Array.from({length:9},()=>foil());
  const tick=(source,contactAt=-1)=>{chain=chain.map((cell,i)=>step(cell,i?chain[i-1]:source,i===contactAt?['Brine']:[],false,true));};
  for(let i=0;i<9;i++)tick(p);
  eq(chain.map(x=>x.a),Array(9).fill(1),'dry propagated from left input');cases++;
  for(let i=0;i<12;i++)tick(p,4);
  eq(chain.map(x=>x.kind),['Foil','Foil','Foil','Foil','Rust','Foil','Foil','Foil','Foil'],'one broken cell only'); 
  eq(chain.map(x=>x.a),[1,1,1,1,0,0,0,0,0],'downstream clears');cases++;
  for(let i=0;i<20;i++)tick(off);
  eq(chain.map(x=>x.a),Array(9).fill(0),'no self-sustaining return');cases++;
  // Exhaustive valid A/B, contacts, phase and power combinations: only one cell changes,
  // irreversible result, exposure bounds, and no dry/removed input phantom signal.
  let transitions=0;
  for(let b=0;b<96;b++)for(const a of [0,1])for(const left of [p,off,{kind:'Spark',a:0,b:0},{kind:'CableCore',a:9,b:0},{kind:'SignalLamp',a:100,b:0}])
    for(const contacts of [[],['Smoke'],['Steam'],['Water'],['Brine'],['Steam','Brine']])
      for(const vent of [false,true])for(const due of [false,true]) {
        const before=foil(a,b), c=JSON.stringify(contacts), l=JSON.stringify(left), f=JSON.stringify(before);
        const after=step(before,left,contacts,vent,due);
        if(after.kind==='Foil') {
          if(after.b<0||after.b>=96||after.a!==(sourceLive(left)?1:0))throw Error('state bound');
          if(!due)eq(after.b,b,'non-due');
        } else eq(step(after,p,['Water'],true),rust(),'never resurrect');
        eq(JSON.stringify(contacts),c,'contacts unchanged');eq(JSON.stringify(left),l,'source unchanged');eq(JSON.stringify(before),f,'prior cell unchanged');
        transitions++;
      }
  return {cases,transitions,phaseCadenceTicks:4,continuousExposureSamples:{Steam:12,Water:6,Brine:4},dryRecoverySamples:12,ventRecoverySamples:3,chainCells:9,claim:'isolated model only; no native walltime, map, solver or visual qualification'};
}
if(typeof module!=='undefined' && require.main===module)console.log(JSON.stringify(run(),null,2));
