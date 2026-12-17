// Exact-equivalence arm receipt check, refined from independent Terra draft.
// Does not attest source, workload, provenance, full owner identity or published speedup.
// Pass an already authenticated fixed-window trace. A mismatch is not a timing sample.
import assert from "node:assert/strict";
export function cyberSandBenchmark(control, candidate, controlMeta, candidateMeta, range) {
  const fail = reason => ({
    ok: false, reason, matchedCompletion: false, sameHost: false, ratios: null
  });
  if (!Array.isArray(range) || range.length !== 2 ||
      !Number.isSafeInteger(range[0]) || !Number.isSafeInteger(range[1]) ||
      range[0] > range[1]) return fail("invalid expected tick range");

  const fields = ["host", "scene", "workers", "segments", "sleep"];
  if (!controlMeta || typeof controlMeta !== "object" || !candidateMeta || typeof candidateMeta !== "object" ||
      typeof controlMeta.source !== "string" || !controlMeta.source.trim() ||
      typeof candidateMeta.source !== "string" || !candidateMeta.source.trim()) {
    return fail("missing source");
  }
  for (const field of fields) {
    const v=controlMeta[field];
    const valid=field==="sleep" ? typeof v==="boolean" :
      field==="workers"||field==="segments" ? Number.isSafeInteger(v)&&v>0 :
      typeof v==="string"&&v.trim().length>0;
    if (!Object.hasOwn(controlMeta,field) || !Object.hasOwn(candidateMeta,field) ||
        !valid || v !== candidateMeta[field]) {
      return fail("metadata mismatch: " + field);
    }
  }

  const count = range[1] - range[0] + 1;
  if (!Number.isSafeInteger(count)) return fail("invalid interval count");
  const validArm = samples => {
    if (!Array.isArray(samples) || samples.length !== count) return false;
    for(let i=0;i<count;i++){
      const s=samples[i];
      if(!Object.hasOwn(samples,i)||!s||!Number.isSafeInteger(s.tick)||
         s.tick!==range[0]+i||!Number.isFinite(s.ms)||s.ms<0||
         typeof s.hash!=="string"||!s.hash.trim()||
         !Number.isSafeInteger(s.ownerCalls)||s.ownerCalls<0)return false;
    }
    return true;
  };
  if (!validArm(control) || !validArm(candidate)) return fail("missing or invalid interval");

  for (let i = 0; i < count; i++) {
    if (control[i].hash !== candidate[i].hash ||
        control[i].ownerCalls !== candidate[i].ownerCalls) {
      return fail("result mismatch at tick " + control[i].tick);
    }
  }

  const stats = samples => {
    const values = samples.map(s => s.ms).sort((a, b) => a - b);
    const middle = Math.floor(values.length / 2);
    const median = values.length % 2 ? values[middle] :
      values[middle - 1] + (values[middle] - values[middle - 1]) / 2;
    return { median, p95: values[Math.ceil(values.length * 0.95) - 1] };
  };
  const controlStats = stats(control), candidateStats = stats(candidate);
  const ratio=(a,b)=>b>0 && Number.isFinite(a/b) ? a/b : null;
  return {
    ok: true,
    matchedCompletion: true,
    sameHost: true,
    control: controlStats,
    candidate: candidateStats,
    ratios: {
      median: ratio(controlStats.median,candidateStats.median),
      p95: ratio(controlStats.p95,candidateStats.p95)
    }
  };
}


const m={source:"sourceA",host:"host1",scene:"shelf",workers:1,segments:4,sleep:false};
const alt={...m,source:"sourceB"};
const a=[{tick:8,ms:20,hash:"8",ownerCalls:2},{tick:9,ms:28,hash:"9",ownerCalls:3}];
const b=a.map(x=>({...x,ms:x.ms/2}));
function go(v=b,mm=alt,rr=[8,9]){return cyberSandBenchmark(a,v,m,mm,rr)}
assert.deepEqual(go().ratios,{median:2,p95:2});
assert.deepEqual(go().control,{median:24,p95:28});
assert.deepEqual(go(b.map(x=>({...x,ms:0}))).ratios,{median:null,p95:null});
assert(!go([b[0]]).ok);
assert(!go([b[1],b[0]]).ok);
assert(!go([b[0],b[0]]).ok);
assert(!go(Array(2)).ok);
assert(!go(b,{...alt,host:"host2"}).ok);
assert(!go(b,{...alt,sleep:true}).ok);
assert(!go(b,{...alt,workers:0}).ok);
assert(!go(b,alt,[8,10]).ok);
assert(!go([b[0],{...b[1],ms:NaN}]).ok);
assert(!go([b[0],{...b[1],hash:"different"}]).ok);
assert(!go([b[0],{...b[1],ownerCalls:0}]).ok);
assert.deepEqual(go(b.map(x=>({...x,ms:Number.MIN_VALUE}))).ratios,{median:null,p95:null});
console.log("PASS 15 synthetic timing and adverse checks, no live speedup");
