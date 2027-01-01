// Standalone transition oracle, not CyberSand native runtime.
const assert = (v, m) => { if (!v) throw new Error(m); };
const gate = (s, quantum=255) => {
  const n = {...s};
  // A tongue owns its own liquid; loss of anchor cannot duplicate it.
  if (s.tongue === "plug" && (!s.root || s.heat || s.vent)) {
    n.tongue = "water"; n.tongueWater = quantum;
    return n;
  }
  if (s.root && s.tongue === "empty" && !s.heat && !s.vent && s.inlet === quantum) {
    n.tongue = "plug"; n.tongueWater = quantum; n.inlet = 0;
  }
  return n;
};
const total = s => s.inlet+s.tongueWater;
const start = {root:true, tongue:"empty", tongueWater:0, inlet:255, heat:false, vent:false};
let closed = gate(start);
assert(closed.tongue==="plug" && closed.inlet===0 && total(closed)===255,"close/custody");
assert(JSON.stringify(gate(closed))===JSON.stringify(closed),"stable no free growth");
for (const overrides of [{tongue:"wall"},{inlet:254},{inlet:256},{heat:true},{vent:true},{root:false}]) {
  const before = {...start,...overrides};
  const after = gate(before);
  assert(JSON.stringify(before)===JSON.stringify(after),"negative/blocked");
}
for (const overrides of [{heat:true},{vent:true},{root:false}]) {
  const before = {...closed,...overrides};
  const after = gate(before);
  assert(after.tongue==="water" && after.tongueWater===255 && total(after)===total(before),"release");
}
for (const q of [255,1023,65535]) {
  let open={...start,inlet:q};
  for (let cycle=0;cycle<1000;cycle++) {
    let wet=gate(open,q);
    assert(wet.tongue==="plug" && total(wet)===q,"cycle shut");
    let dry=gate({...wet,vent:true},q);
    assert(dry.tongue==="water" && total(dry)===q,"cycle release");
    open={...dry,tongue:"empty",tongueWater:0,inlet:q,vent:false};
  }
}
console.log("PASS 3,000 synthetic closed/open cycles, 6 negative controls, 3 release controls; no native simulation.");
