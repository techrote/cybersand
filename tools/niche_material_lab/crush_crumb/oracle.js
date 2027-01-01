// Standalone draft contract model. No native runtime dependencies.
// Run with node oracle.js, or evaluate in a plain JS isolate.
(() => {
  let checks = 0, combinations = 0;
  function check(ok, label) { ++checks; if (!ok) throw Error(label); }
  const CELL = { empty:0, crumb:1, dust:2, floor:3, other:4 };
  // B is the incoming nonnegative integer impact proxy, before local floor transfer.
  // One adjacent, resident loose crumb may become Dust at the owner boundary.
  // Call exactly once for a legitimate probe, not for duplicated event delivery.
  function offer({B, enabled=true, ownerReady=true, freshEvent=true, contact=true,
                  eligibleFloor=true, authored=true, actualCrumb=CELL.crumb, powderOwned=true,
                  transfer=1, thresholdPassed=true, writable=true}) {
    const validB = Number.isSafeInteger(B) && B > 0;
    const floorEligible = enabled && ownerReady && freshEvent && contact &&
      eligibleFloor && validB && thresholdPassed && Number.isFinite(transfer) && transfer > 0;
    if (!floorEligible) return {applied:false, residual:B, debit:0, cell:actualCrumb, floorForce:0};
    const debit = authored && actualCrumb === CELL.crumb && powderOwned && writable && B >= 16
      ? Math.min(20, Math.floor(B / 4)) : 0;
    return {applied:true, residual:B-debit, debit, cell:debit ? CELL.dust : actualCrumb,
            floorForce:(B-debit)*transfer};
  }
  const f=offer({B:100});
  check(f.cell===CELL.dust && f.debit===20 && f.floorForce===80, "cushioned event");
  const next=offer({B:100, actualCrumb:f.cell});
  check(next.debit===0 && next.floorForce===100, "spent cannot absorb again");
  check(f.floorForce<=85 && next.floorForce>85, "illustrative threshold crossing");
  check(offer({B:15}).cell===CELL.crumb, "small probe unchanged");
  check(offer({B:16}).debit===4, "first eligible");
  check(offer({B:60}).debit===15, "fraction cap");
  check(offer({B:800}).debit===20, "absolute cap; large event passes");
  check(offer({B:100,transfer:2}).floorForce===160, "resolve floor factor after debit");
  for (const name of ["enabled","ownerReady","freshEvent","contact","eligibleFloor","thresholdPassed"]) {
    const r=offer({B:100,[name]:false});
    check(!r.applied && r.debit===0 && r.cell===CELL.crumb,name+" rejection unchanged");
  }
  for(const name of ["powderOwned","writable","authored"]){
    const r=offer({B:100,[name]:false});
    check(r.applied && r.debit===0 && r.floorForce===100 && r.cell===CELL.crumb,name+" refusal preserves baseline");
  }
  // Enumerate each gate, control material, amount and transfer factor.
  const flags=["enabled","ownerReady","freshEvent","contact","eligibleFloor","powderOwned","thresholdPassed","writable","authored"];
  for(let mask=0;mask<512;++mask) for(const B of [1,15,16,17,60,79,80,81,100,800])
  for(const actualCrumb of Object.values(CELL)) for(const transfer of [0,0.5,1,2]){
    ++combinations;
    const o={B,actualCrumb,transfer};
    flags.forEach((key,i)=>o[key]=!!(mask&(1<<i)));
    const r=offer(o);
    check(r.debit>=0&&r.debit<=20&&r.debit<=Math.floor(B/4),"bounded debit");
    check(r.residual+r.debit===B,"proxy accounting");
    check(r.cell===actualCrumb || (actualCrumb===CELL.crumb&&r.cell===CELL.dust&&r.debit>0),"one-for-one transition");
    if(!r.applied) check(r.debit===0&&r.cell===actualCrumb&&r.floorForce===0,"rejected");
    else check(r.floorForce===r.residual*transfer,"factor");
    if(r.debit) check(o.authored&&o.powderOwned&&o.writable&&actualCrumb===CELL.crumb&&B>=16,"eligible transaction");
  }
  // Invalid underlying numeric inputs do not produce a material conversion.
  for(const B of [0,-1,NaN,Infinity,1.5,Number.MAX_SAFE_INTEGER+1]) {
    const r=offer({B}); check(!r.applied&&r.debit===0&&r.cell===CELL.crumb,"invalid input");
  }
  console.log(JSON.stringify({checks,combinations,cushioned:f,spent:next}));
})();
