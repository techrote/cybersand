// Cling Mastic 009, isolated transition oracle; no CyberSand runtime.
// Run: node oracle.js (or evaluate with console.log supplied).
(() => {
  let checks=0,cases=0;
  function check(ok,label){ ++checks; if(!ok)throw Error(label); }
  const C={empty:0,mastic:1,grip:2,slick:3,foreign:4,mask:5};
  // An x-only signed modulo phase never accelerates as a cell moves in y.
  function phase(x){return ((x%8)+8)%8;}
  function decision({x,t,left,lowerLeft,right,lowerRight,below,sourceOwned=true,
                     destinationOwned=true,commitAllowed=true}){
    if(!sourceOwned)return "refuse";
    const continuous=(left===C.grip&&lowerLeft===C.grip)||
                     (right===C.grip&&lowerRight===C.grip);
    if(!continuous)return "ordinary";
    if(below===C.mastic&&destinationOwned)return "queued";
    if(below!==C.empty||!destinationOwned)return "ordinary";
    if(t%8!==phase(x))return "wait";
    return commitAllowed?"creep":"retry";
  }
  const base={x:0,t:0,left:C.grip,lowerLeft:C.grip,right:C.empty,lowerRight:C.empty,below:C.empty};
  const d=(changes={})=>decision({...base,...changes});
  check(d()==="creep","left continuous");
  check(d({left:C.empty,lowerLeft:C.empty,right:C.grip,lowerRight:C.grip})==="creep","right continuous");
  check(d({t:1})==="wait","stagger");
  check(d({x:-1,t:7})==="creep","signed column phase");
  check(d({lowerLeft:C.empty})==="ordinary","broken backing");
  check(d({left:C.grip,lowerLeft:C.empty,right:C.empty,lowerRight:C.grip})==="ordinary","crossed faces");
  check(d({left:C.slick,lowerLeft:C.slick})==="ordinary","slick backing");
  check(d({below:C.mastic})==="queued","queue behind film");
  check(d({below:C.foreign})==="ordinary","spill on obstructed toe");
  check(d({below:C.mask,destinationOwned:false})==="ordinary","stock handles mask");
  check(d({sourceOwned:false})==="refuse","unowned source");
  check(d({destinationOwned:false})==="ordinary","stock handles non-owned receiver");
  check(d({commitAllowed:false})==="retry","no fallback on contested reserved move");
  for(let x=-8;x<8;++x)for(let t=0;t<16;++t)
  for(const left of [C.empty,C.grip,C.slick])for(const lowerLeft of [C.empty,C.grip,C.slick])
  for(const right of [C.empty,C.grip,C.slick])for(const lowerRight of [C.empty,C.grip,C.slick])
  for(const below of Object.values(C))for(const mask of [0,1,2,3,4,5,6,7]){
    ++cases;
    const sourceOwned=!!(mask&1),destinationOwned=!!(mask&2),commitAllowed=!!(mask&4);
    const o={x,t,left,lowerLeft,right,lowerRight,below,sourceOwned,destinationOwned,commitAllowed},r=decision(o);
    const support=(left===C.grip&&lowerLeft===C.grip)||(right===C.grip&&lowerRight===C.grip);
    check(sourceOwned||r==="refuse","owner");
    if(sourceOwned&&!support)check(r==="ordinary","no detached pin");
    if(r==="creep")check(sourceOwned&&destinationOwned&&commitAllowed&&support&&below===C.empty&&t%8===phase(x),"all gates");
    if(r==="wait")check(sourceOwned&&destinationOwned&&support&&below===C.empty&&t%8!==phase(x),"wait only for supported vacancy");
    if(r==="queued")check(sourceOwned&&destinationOwned&&support&&below===C.mastic,"queue only own stock");
    if(r==="retry")check(sourceOwned&&destinationOwned&&!commitAllowed&&support&&below===C.empty&&t%8===phase(x),"contested due");
  }
  // Down-only fixture approximates ordinary gravity, not stock lateral or density motion.
  // Values are immutable snapshots in each step; no double-updates or new material.
  function fixture({n=1,wall=y=>true,release=-1,total=64,x=0,ordinary=false}={}){
    let cells=new Set(Array.from({length:n},(_,i)=>i));
    let history=[];
    for(let t=0;t<total;t++){
      const face=y=>(release<0||t<release)&&wall(y)?C.grip:C.empty;
      const next=new Set();let moves=0;
      for(const y of cells){
        const below=cells.has(y+1)?C.mastic:C.empty;
        const action=ordinary?"ordinary":decision({x,t,left:face(y),lowerLeft:face(y+1),right:C.empty,lowerRight:C.empty,below});
        const move=below===C.empty&&(action==="creep"||action==="ordinary");
        next.add(y+(move?1:0));if(move)++moves;
      }
      check(next.size===cells.size,"whole-cell inventory");
      cells=next;history.push({t,bottom:Math.max(...cells),moves});
    }
    return history;
  }
  const cling=fixture(),stock=fixture({ordinary:true}),gap=fixture({wall:y=>y<5}),
    cut=fixture({release:16}),train=fixture({n:9}),offset=fixture({x:3,total:16});
  check(cling.at(-1).bottom===8,"eight creep opportunities");
  check(stock.at(-1).bottom===64,"free fall control");
  check(gap[24].bottom===4 && gap[25].bottom===5,"losing next edge immediately releases");
  check(cut[15].bottom===2 && cut[16].bottom===3,"remove backing instant release");
  check(train.every((s)=>s.t%8===0||s.moves===0),"staggered train");
  check(offset[2].bottom===0&&offset[3].bottom===1&&offset[11].bottom===2,"different column phase");
  console.log(JSON.stringify({checks,cases,cling:cling.at(-1),stock:stock.at(-1),gap:gap.at(-1),cut:cut.at(-1),train:train.at(-1)}));
})();
