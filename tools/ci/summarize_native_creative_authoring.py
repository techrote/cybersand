"""Balanced source-matched four-arm authoring qualification; no physical acceptance."""
import json
import pathlib
import statistics
import sys

MODES = ("scalar", "native-single", "native-burst", "native-span-burst")
SIZES = {"16k":16384,"65k":65536,"262k":262144}
ORDER = [0,1,2,3,3,2,1,0,1,0,3,2,2,3,0,1]

def load(path,marker):
    lines=path.read_text(errors="replace").splitlines()
    assert not any("SCRIPT ERROR:" in x for x in lines),path
    rows=[json.loads(x[len(marker):]) for x in lines if x.startswith(marker)]
    assert len(rows)==1,(path,len(rows))
    return rows[0]

def percentile(samples,fraction):
    import math
    return sorted(samples)[max(0,math.ceil(len(samples)*fraction)-1)]

def summarize(samples):
    return {"median":statistics.median(samples),"p95":percentile(samples,.95),
            "p99":percentile(samples,.99),"max":max(samples),"samples":samples}

def main(root):
    result={}
    for case,n in SIZES.items():
        groups={mode:[] for mode in MODES}
        for i,idx in enumerate(ORDER,1):
            r=load(root/f"fill-{case}-{i}.log","NATIVE_CREATIVE_VISIBLE ")
            mode=MODES[idx]
            assert r["schema"]=="native-creative-authoring-visible-v1" and r["mode"]==mode and r["scenario"]==case,r
            assert r["status"]=="passed" and not r["failures"] and r["requested_cells"]==r["applied"]==n,r
            assert r["rendered"] and r["image_pixel_changed"] and r["changed_world_screen_samples"]>=32,r
            assert r["active_graphics_adapter"] and r["rendering_driver"] and r["display_server"],r
            assert r["native_slice_enabled"]==(idx!=0) and r["row_span_enabled"]==(idx==3),r
            assert r["native_slice_calls"]==(0 if idx==0 else r["edit_slice_count"]),r
            assert r["edit_slice_count"]==2*((n+4095)//4096),r
            assert 1<=r["maximum_apply_steps_per_cycle"]<=r["maximum_steps_per_cycle"]<=(4 if idx>=2 else 1),r
            assert 0<r["frame_gap_p95_usec"]<=r["frame_gap_p99_usec"]<=r["frame_gap_max_usec"],r
            assert r["request_to_draw_usec"]>0,r
            ep,cp=r["executor_phase_profile"],r["creative_phase_profile"]
            assert ep["inside_step_wall_usec"]>0 and ep["validation_wall_usec"]>0 and ep["application_wall_usec"]>0,r
            assert cp["capture_attempts"]>=1 and cp["capture_elapsed_usec"]>0 and cp["history_prepare_wall_usec"]>=0,r
            groups[mode].append(r)
        fields=("request_to_draw_usec","request_to_receipt_usec","receipt_to_upload_observed_usec",
                "edit_native_executor_usec","frame_gap_p95_usec","frame_gap_p99_usec",
                "frame_gap_max_usec","edit_worker_cycles","engine_static_memory_peak_bytes")
        stats={}
        for mode,rows in groups.items():
            assert len(rows)==4,(mode,rows)
            m={key:summarize([r[key] for r in rows]) for key in fields}
            for scope in ("executor_phase_profile","creative_phase_profile"):
                m[scope]={k:summarize([r[scope][k] for r in rows]) for k in rows[0][scope]}
            stats[mode]=m
        scalar=stats["scalar"]["request_to_draw_usec"]["median"]
        burst=stats["native-burst"]["request_to_draw_usec"]["median"]
        span=stats["native-span-burst"]["request_to_draw_usec"]["median"]
        result[case]={"statistics":stats,"burst_reduction_vs_scalar":1-burst/scalar,
                      "span_reduction_vs_burst":1-span/burst,
                      "same_cycle_production_observed":any(r["maximum_apply_steps_per_cycle"]>=2 for r in groups["native-burst"]),
                      "raw_trials":groups}
    out={"scope":"hosted software-rendered source-matched A/B; no physical owner acceptance",
         "phase_note":"Step wall time is not OS CPU time. Outside-step elapsed includes scheduling and other work. Capture expansion geometry attempts are not separately accumulated.",
         "sizes":result}
    (root/"summary.json").write_text(json.dumps(out,indent=2)+"\n")
    print("NATIVE_CREATIVE_FOUR_ARM_SUMMARY",json.dumps({k:{
        "medians_usec":{m:v["request_to_draw_usec"]["median"] for m,v in r["statistics"].items()},
        "burst_reduction_vs_scalar":r["burst_reduction_vs_scalar"],"span_reduction_vs_burst":r["span_reduction_vs_burst"],
        "same_cycle_production_observed":r["same_cycle_production_observed"]} for k,r in result.items()}))

if __name__=="__main__":
    main(pathlib.Path(sys.argv[1]))
