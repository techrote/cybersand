// Standalone symbolic contract; no native runtime, IDs or solver changes.
function runWearGrilleOracle() {
  const EMPTY="Empty", GRILLE="WearGrille", SAND="Sand", CULLET="Cullet";
  const cell=(m,a=0,b=0,t=200)=>({m,a,b,t});
  const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
  let assertions=0;
  const check=(ok, label)=>{++assertions;if(!ok)throw Error(label);};
  // The proposal is a single three-cell transaction. This is not a native helper.
  function step(s,flags) {
    const {port,top,bottom}=s;
    if (!flags.due || flags.owned!==7 || !flags.exact || !flags.accept ||
        port.m!==GRILLE || !Number.isInteger(port.a) || port.a<1 || port.a>12 || port.b!==0 ||
        top.m!==SAND || top.a!==0 || top.b!==0 ||
        bottom.m!==EMPTY || bottom.a!==0 || bottom.b!==0) return s;
    return {
      port:port.a===1?cell(CULLET,0,0,port.t):cell(GRILLE,port.a-1,0,port.t),
      top:cell(EMPTY,0,0,bottom.t),
      bottom:{...top}
    };
  }
  let combinations=0, successful=0, terminal=0;
  const tops=[cell(SAND,0,0,311),cell(SAND,255,0,311),cell(SAND,0,1,311),cell("Cullet",0,0,311),cell("Water",255,0,311),cell(EMPTY,0,0,311)];
  const bottoms=[cell(EMPTY,0,0,123),cell(SAND,0,0,123),cell("Water",255,0,123),cell(EMPTY,1,0,123)];
  for(let a=0;a<=13;a++)for(let b=0;b<=1;b++)for(const top of tops)
  for(const bottom of bottoms)for(let due=0;due<=1;due++)for(let owned=0;owned<8;owned++)
  for(let exact=0;exact<=1;exact++)for(let accept=0;accept<=1;accept++) {
    ++combinations;
    const s={port:cell(GRILLE,a,b,244),top,bottom};
    const frozen=JSON.stringify(s);
    const t=step(s,{due,owned,exact,accept});
    const valid=a>=1&&a<=12&&b===0&&top===tops[0]&&bottom===bottoms[0]&&due&&owned===7&&exact&&accept;
    check(JSON.stringify(s)===frozen,"input mutation");
    if(!valid){check(t===s && same(t,s),"rejected proposal changed state");continue;}
    ++successful;
    check(t.top.m===EMPTY&&t.top.a===0&&t.top.b===0&&t.top.t===bottom.t,"vacancy custody");
    check(same(t.bottom,top),"payload exact tuple custody");
    check(t.port.t===s.port.t&&t.port.b===0,"port temperature/tag");
    check(t.port.m===(a===1?CULLET:GRILLE)&&t.port.a===a-1,"finite debit and terminal product");
    check([t.top,t.bottom,t.port].filter(c=>c.m!==EMPTY).length===2,"occupied stock balance");
    if(a===1)++terminal;
  }
  const full={due:true,owned:7,exact:true,accept:true};
  let port=cell(GRILLE,12,0,244), deliveries=0;
  for(let i=0;i<40;i++){
    const blocked=i%4===0, refused=i%4===1;
    const s={port,top:cell(SAND,0,0,311+i),bottom:blocked?cell("Wall"):cell(EMPTY,0,0,123)};
    const t=step(s,{...full,accept:!refused});
    if(t!==s) {
      ++deliveries;
      check(!blocked&&!refused,"invalid flow");
      check(t.bottom.t===311+i,"exact payload temperature");
    }
    if(blocked||refused||port.m!==GRILLE)check(t===s,"no-flow consumed wear");
    port=t.port;
  }
  check(deliveries===12&&port.m===CULLET&&port.a===0,"exact stock exhaustion");
  const spent={port,top:cell(SAND),bottom:cell(EMPTY)};
  for(let i=0;i<100;i++)check(step(spent,full)===spent,"spent grille cannot transport");
  return {combinations,assertions,successful,terminal,sequentialDeliveries:deliveries,spentCalls:100};
}
if(typeof console!=="undefined")console.log(JSON.stringify(runWearGrilleOracle()));
