#!/usr/bin/env python3
"""Check the one-variable Wave continuation intervention against retained runs."""
from __future__ import annotations
import argparse, hashlib, json, pathlib


def sha(data): return hashlib.sha256(data).hexdigest()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--evidence-root",type=pathlib.Path,required=True);p.add_argument("--output",type=pathlib.Path,required=True)
    a=p.parse_args();names=["native-common-suffix-01","native-phase-control-02","native-phase-zero-01","native-phase-480-01"]
    data={};identities={};checks=[]
    for name in names:
        root=a.evidence_root/name;raw=(root/"native-results.jsonl").read_bytes();meta=json.loads((root/"native-metadata.json").read_text())
        assert meta["passed"]
        entries=[json.loads(line) for line in raw.splitlines()];assert all("result" in e for e in entries)
        data[name]={(e["result"]["mask"],e["result"]["workers"],e["repeat"]):e["result"] for e in entries}
        identities[name]={"raw_sha256":sha(raw),"metadata_sha256":sha((root/"native-metadata.json").read_bytes()),
            "source":meta["baseline_source"],"probe_sha256":meta["probe_sha256"],"runner_sha256":meta["runner_sha256"],
            "binary_sha256":meta["binary_sha256"],"classification":meta["classification"],"runs":len(entries)}
        for key,r in data[name].items():
            assert r["ledger_closed"] and r["independent_census_passed"] and r["contacts"]==0
            assert r["peak_ballistic_quantity"]==0 and r["wave"]["launched_parcels"]==0
            assert r["final_water_visible"]==5_819_100 and r["final_water_ballistic"]==0
    baseline=data[names[0]]
    fields=["content_hash","physical_hash","quiescent_hash","cell_changes_from_initial","nonzero_final_flux", "content_hash_per_tick","water_per_tick","contacts_per_tick"]
    for key,r in data[names[1]].items():
        assert all(r[field]==baseline[key][field] for field in fields)
        assert r["actual_phase_before"]==r["actual_phase_after"]==r["prefix_rounds"]
        checks.append({"kind":"instrumentation-only parity","mask":key[0],"workers":key[1],"repeat":key[2],"passed":True})
    for name,phase in [(names[2],0),(names[3],480)]:
        anchor=next(iter(data[name].values()))
        for key,r in data[name].items():
            assert r["actual_phase_after"]==phase and r["actual_phase_final"]==phase+240
            assert all(r[f]==anchor[f] for f in ["content_hash","cell_changes_from_initial","nonzero_final_flux","content_hash_per_tick"])
            same_suffix="static" if key[0] in ["static","retained_to_static"] else "static_retained"
            comparison=data[name][same_suffix,key[1],key[2]]
            assert r["physical_hash"]==comparison["physical_hash"]
            if phase==480:
                expected="static" if same_suffix=="static" else "static_to_retained"
                original=baseline[expected,key[1],key[2]]
                assert all(r[f]==original[f] for f in fields)
            checks.append({"kind":"aligned phase and common suffix","variant":name,"mask":key[0],"workers":key[1],"repeat":key[2],"phase":phase,"passed":True})
    ordinary=json.loads((a.evidence_root/names[0]/"continuation-analysis.json").read_text())
    details=[{k:v for k,v in c.items() if k not in ["cell_differences","flux_differences"]}
             for c in ordinary["comparisons"] if c["workers"]==1 and c["repeat"]==0]
    result={"schema":"rr002.wave-phase-intervention-verification.v1","classification":"measured causal source-rebuilt diagnostic; explicit variant, not production qualification",
        "apparatus_sha256":sha(pathlib.Path(__file__).read_bytes()),"identities":identities,"checks":checks,"passed":True,
        "ordinary_control_comparisons":details,"common_final_water_quantity":5_819_100,
        "observations":"Aligning only Wave round removes the observed material/flux difference. Common suffixes also agree in the recorded full physical hash. Phase480 recovers the original repeated-prefix trajectory.",
        "limitations":["No live rigid bodies, Godot, Rapier, rendering or owner hardware",
            "Same cells/flux with different suffix protocols need not have the same full continuation state",
            "Two selected phases and one four-cell reactivation event do not qualify a general retention policy",
            "Per-tick hashes perturb cache state; root artifact publication can add shared CPU/I/O noise during the coordinated block; no timing improvement claim uses these runs",
            "The initial phase-control-01 build failed before execution because the research method was inserted inside an anonymous namespace; retained separately"]}
    a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"checks":len(checks),"runs":sum(len(r) for r in data.values()),"passed":True,"identities":identities}))


if __name__=="__main__": main()
