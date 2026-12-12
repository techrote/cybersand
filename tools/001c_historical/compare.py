import csv,hashlib,json,re,subprocess
from pathlib import Path
out=Path("evidence")
roots={"accepted":Path("accepted-claude"),"fast-lip":Path("fast-lip-claude")}
scenes=("flat_surge","uphill_surge","reservoir","falls","tank")
profiles={"gameplay":(2,32,256,128,4096),"fast-lip":(3,256,512,1024,32768)}
rows={}
for profile,points in profiles.items():
    rounds,coast,speed,budget,capacity=points
    common=["ticks=600","every=60","workers=6","wave=1","gain=32","deep_gain=32","floor_gain=1024","flux_smoothing=16","empty_pour_shift=2","damp_shift=16","calm_damp_shift=8","calm=128","stick=128","sleep_after=90","spill=1","fall=3","draw=127","draw_head=255","deep_draw=64","sheet_rate=64","coyote_ticks=4","full_face=1","ballistic=1",f"substeps={rounds}",f"coast={coast}",f"launch_speed={speed}",f"launch_budget={budget}",f"capacity={capacity}"]
    for n,scene in enumerate(scenes):
        for lane in (("accepted","fast-lip") if n%2==0 else ("fast-lip","accepted")):
            key=f"{profile}-{scene}-{lane}"
            folder=out/key
            folder.mkdir()
            args=[str((roots[lane]/"build/wave_waterwall").resolve()),scene,*common,f"frames={folder/'frame'}"]
            (folder/"command.json").write_text(json.dumps(args,indent=2))
            p=subprocess.run(args,capture_output=True,text=True,timeout=180)
            (folder/"stdout.txt").write_text(p.stdout)
            (folder/"stderr.txt").write_text(p.stderr)
            if p.returncode: raise RuntimeError(key+" nonzero exit")
            lines=p.stdout.splitlines()
            header=next(l for l in lines if l.startswith("tick,total_drift,"))
            physical=[{k:v for k,v in x.items() if k not in ("window_median_us","window_p95_us","solved_chunks")} for x in csv.DictReader([header,*[l for l in lines if re.match(r"^\d+,",l)]])]
            assert [int(x["tick"]) for x in physical]==list(range(0,601,60))
            assert all(int(x["total_drift"])==0 for x in physical)
            stats=next(l for l in lines if l.startswith("overall_median_us="))
            stats=dict(t.split("=",1) for t in stats.split())
            release=next(l for l in lines if l.startswith("launched_parcels="))
            release={k:v for k,v in (t.split("=",1) for t in release.split()) if k not in ("launch_ns_per_tick","advance_last_ns")}
            frames={f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted(folder.glob("frame-*.ppm"))}
            assert len(frames)==11
            for f in folder.glob("frame-*.ppm"):
                if not f.name.endswith("t000600.ppm"): f.unlink()
            rows[profile,scene,lane]={"physical":physical,"release":release,"frames":frames,"stats":stats}
            print(key,"PASS","hash",stats["hash"],"p50_us",stats["overall_median_us"],flush=True)
summary={}
for profile in profiles:
    for scene in scenes:
        a,b=rows[profile,scene,"accepted"],rows[profile,scene,"fast-lip"]
        summary[profile+"-"+scene]={"physical_equal":a["physical"]==b["physical"],"release_equal":a["release"]==b["release"],"frame_hashes_equal":a["frames"]==b["frames"],"final_state_hash_equal":a["stats"]["hash"]==b["stats"]["hash"],"accepted":a,"fast-lip":b}
(out/"comparison.json").write_text(json.dumps(summary,indent=2)+"\n")
print("HISTORICAL_WAVE_COMPARISON",json.dumps({k:{n:v[n] for n in ("physical_equal","release_equal","frame_hashes_equal","final_state_hash_equal")} for k,v in summary.items()}))
# A difference is the diagnostic result, not an error or a waived gate.
