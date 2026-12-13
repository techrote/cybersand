"""Compare matched native ABI and rendered Workbench A/B; no owner acceptance."""
import json
import pathlib
import statistics
import sys

ROOT = pathlib.Path(sys.argv[1])
ORDER = [0,1,1,0,1,0,0,1]
SIZES = {"16k":16384,"65k":65536,"262k":262144}

def receipt(name, marker):
    lines = (ROOT/name).read_text(errors="replace").splitlines()
    assert not any("SCRIPT ERROR:" in x for x in lines), name
    rows = [json.loads(x[len(marker):]) for x in lines if x.startswith(marker)]
    assert len(rows)==1, (name,len(rows))
    return rows[0]

def stats(a,b):
    x,y = statistics.median(a),statistics.median(b)
    return {"control_median_usec":x,"span_median_usec":y,"candidate_over_control":y/x if x else None,
            "control_samples_usec":a,"span_samples_usec":b}

def abi():
    rows={n:{0:[],1:[]} for n in SIZES.values()}
    for i,mode in enumerate(ORDER,1):
        r=receipt(f"abi-{i}.log","HOTPATH_ABI ")
        assert r["hotpath"]==bool(mode) and r["failures"]==[] and r["checks"]>=50,r
        assert {x["cells"] for x in r["rows"]}==set(SIZES.values()),r
        for row in r["rows"]:
            rows[row["cells"]][mode].append(row)
    result={}
    for n,arms in rows.items():
        canonical=arms[0][0]["witness"]
        assert all(r["witness"]==canonical for group in arms.values() for r in group), (n,arms)
        result[str(n)]={"witness":canonical,"phases":{
            phase:stats([r["phases"][phase]["total_usec"] for r in arms[0]],
                        [r["phases"][phase]["total_usec"] for r in arms[1]])
            for phase in ("capture","preflight","apply")},"raw":arms}
    (ROOT/"abi-summary.json").write_text(json.dumps(result,indent=2)+"\n")
    print("HOTPATH_ABI_SUMMARY",json.dumps({n:r["phases"] for n,r in result.items()}))

def application():
    result={}
    for case,n in SIZES.items():
        arms={0:[],1:[]}
        for i,mode in enumerate(ORDER,1):
            log=f"fill-{case}-{i}.log"
            r=receipt(log,"NATIVE_CREATIVE_VISIBLE ")
            assert r["schema"]=="native-creative-authoring-visible-v1" and r["mode"]=="native-burst",r
            assert r["scenario"]==case and r["requested_cells"]==n and r["applied"]==n,r
            assert r["status"]=="passed" and r["failures"]==[] and r["rendered"] and r["image_pixel_changed"],r
            assert r["changed_world_screen_samples"]>=32 and r["native_slice_calls"]==r["edit_slice_count"],r
            assert r["maximum_steps_per_cycle"]<=4 and r["worker_budget_usec"]==6000,r
            assert 0<r["frame_gap_p95_usec"]<=r["frame_gap_p99_usec"]<=r["frame_gap_max_usec"],r
            assert f"HOTPATH_EXACT_ARM {mode}" in (ROOT/log).read_text(errors="replace").splitlines(),log
            arms[mode].append(r)
        result[case]={key:stats([r[key] for r in arms[0]],[r[key] for r in arms[1]])
            for key in ("request_to_draw_usec","edit_native_executor_usec","frame_gap_p95_usec",
                        "frame_gap_p99_usec","frame_gap_max_usec")}
        result[case]["worker_cycles"]={str(m):[r["edit_worker_cycles"] for r in group] for m,group in arms.items()}
        result[case]["raw"]=arms
    (ROOT/"application-summary.json").write_text(json.dumps(result,indent=2)+"\n")
    print("HOTPATH_APPLICATION_SUMMARY",json.dumps({n:{k:v for k,v in r.items() if k!="raw"} for n,r in result.items()}))

if sys.argv[2]=="abi":
    abi()
elif sys.argv[2]=="application":
    application()
else:
    raise SystemExit("unknown measurement stage")
