// Standalone transition contract only, not native simulation.
const supported = new Set([1,28,31,43,57,58,62,63,64,66,68,70,104,210,239,303,311,322]);
const update = (s,p) => {
  if (s !== 'CrownGrit' || !p.owned || !p.due || !p.accept) return s;
  if (p.aboveOwned && supported.has(p.above) && p.aboveStable) return s;
  return 'Cullet';
};
let assertions=0, combos=0;
function ck(x) { assertions++; if(!x) throw Error('contract failed'); }
for(let above=0;above<=328;above++)for(let ao of [false,true])for(let stable of [false,true])for(let owned of [false,true])for(let due of [false,true])for(let accept of [false,true])for(let material of ['CrownGrit','Cullet','Water','Wall']) {
  let p={above,aboveOwned:ao,aboveStable:stable,owned,due,accept};
  let s=update(material,p); combos++;
  let expected=material==='CrownGrit'&&owned&&due&&accept&&!(ao&&stable&&supported.has(above));
  ck(s===(expected?'Cullet':material)); ck(update(s,p)===s); ck(s===material||s==='Cullet');
}
let strip=Array(16).fill('CrownGrit');
for(let t=0;t<64;t++) {
  strip=strip.map((s,x)=>update(s,{above:t>=16&&x>=4&&x<12?0:62,aboveOwned:true,aboveStable:true,owned:true,due:t%4===x%4,accept:true}));
  if(t<16)ck(strip.every(x=>x==='CrownGrit'));
  if(t>=19){ck(strip.filter(x=>x==='Cullet').length===8);ck(strip.filter(x=>x==='CrownGrit').length===8);}
}
console.log(JSON.stringify({assertions,combos,strip}));
