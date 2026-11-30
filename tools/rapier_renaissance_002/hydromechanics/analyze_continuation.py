#!/usr/bin/env python3
"""Compare exact cell/flux continuation after different dry-mask prefixes."""
from __future__ import annotations
import argparse, gzip, hashlib, json, pathlib


def read(path):
    raw=path.read_bytes();data=gzip.decompress(raw) if path.suffix==".gz" else raw
    return [json.loads(line) for line in data.splitlines() if line],hashlib.sha256(data).hexdigest()


def differences(a,b):
    ca={(r[0],r[1]):r for r in a["cell_changes_from_initial"]}
    cb={(r[0],r[1]):r for r in b["cell_changes_from_initial"]}
    cells=[];quantity_delta=moment_x=moment_y=0
    for xy in sorted(ca.keys()|cb.keys()):
        ra,rb=ca.get(xy),cb.get(xy);initial=(ra or rb)[2:6]
        if ra is not None and rb is not None: assert ra[2:6]==rb[2:6]
        va=ra[6:10] if ra else initial;vb=rb[6:10] if rb else initial
        if va==vb: continue
        wa=va[1] if va[0]==3 else 0;wb=vb[1] if vb[0]==3 else 0
        delta=wa-wb;quantity_delta+=delta;moment_x+=(xy[0]+.5)*delta;moment_y+=(xy[1]+.5)*delta
        cells.append({"xy":xy,"a":va,"b":vb,"water_quantity_delta_a_minus_b":delta})
    fa={(r[0],r[1]):r[2] for r in a["nonzero_final_flux"]}
    fb={(r[0],r[1]):r[2] for r in b["nonzero_final_flux"]}
    flux=[{"xy":xy,"a":fa.get(xy,0),"b":fb.get(xy,0)} for xy in sorted(fa.keys()|fb.keys()) if fa.get(xy,0)!=fb.get(xy,0)]
    first=next((i for i,(x,y) in enumerate(zip(a["content_hash_per_tick"],b["content_hash_per_tick"])) if x!=y),None)
    assert a["warmup"]==b["warmup"] and a["measured"]==b["measured"]
    return {"a_mask":a["mask"],"b_mask":b["mask"],"prefix_rounds":[a["prefix_rounds"],b["prefix_rounds"]],
        "prefix_content_equal":a["prefix_content_hash"]==b["prefix_content_hash"],
        "prefix_physical_equal":a["prefix_physical_hash"]==b["prefix_physical_hash"],
        "first_content_divergence_tick":None if first is None else a["warmup"]+first,
        "final_content_equal":a["content_hash"]==b["content_hash"],"final_physical_equal":a["physical_hash"]==b["physical_hash"],
        "differing_cells":len(cells),"material_differences":sum(r["a"][0]!=r["b"][0] for r in cells),
        "state_a_differences":sum(r["a"][1]!=r["b"][1] for r in cells),"state_b_differences":sum(r["a"][2]!=r["b"][2] for r in cells),
        "temperature_differences":sum(r["a"][3]!=r["b"][3] for r in cells),
        "signed_water_quantity_delta":quantity_delta,"water_quantity_L1_delta":sum(abs(r["water_quantity_delta_a_minus_b"]) for r in cells),
        "water_quantity_max_cell_delta":max((abs(r["water_quantity_delta_a_minus_b"]) for r in cells),default=0),
        "water_COM_delta_a_minus_b":[moment_x/a["final_water_visible"],moment_y/a["final_water_visible"]],
        "differing_flux_faces":len(flux),"flux_L1_delta":sum(abs(r["a"]-r["b"]) for r in flux),
        "cell_differences":cells,"flux_differences":flux}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input",type=pathlib.Path,required=True);parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();rows,digest=read(args.input)
    lookup={(e["result"]["mask"],e["result"]["workers"],e["repeat"]):e["result"] for e in rows if "result" in e}
    comparisons=[]
    pairs=[("static","static_retained","original different-prefix/different-suffix control"),
           ("static","retained_to_static","different prefixes; common repeated suffix"),
           ("static_to_retained","static_retained","different prefixes; common retained suffix"),
           ("static","static_to_retained","common repeated prefix; different suffixes"),
           ("retained_to_static","static_retained","common retained prefix; different suffixes")]
    for a,b,purpose in pairs:
        for workers,repeat in sorted({(k[1],k[2]) for k in lookup}):
            if (a,workers,repeat) not in lookup or (b,workers,repeat) not in lookup: continue
            result=differences(lookup[a,workers,repeat],lookup[b,workers,repeat])
            result.update(workers=workers,repeat=repeat,purpose=purpose)
            comparisons.append(result)
    out={"schema":"rr002.wave-continuation-comparison.v1","classification":"exact reduction of native diagnostic observations",
        "input_uncompressed_sha256":digest,"analysis_source_sha256":hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest(),
        "comparisons":comparisons,"failures":[e for e in rows if "result" not in e]}
    args.output.write_text(json.dumps(out,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"comparisons":len(comparisons),"output":str(args.output)}))


if __name__=="__main__": main()
