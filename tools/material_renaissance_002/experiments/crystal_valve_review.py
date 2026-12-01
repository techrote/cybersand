#!/usr/bin/env python3
"""Retained isolated composition experiment; no production gate or promotion."""
from __future__ import annotations
import argparse,collections,hashlib,json,pathlib,struct,subprocess,time,zlib
FROZEN="76d8433f4cb49c8ea0702c97638c51df51d185d1"
ARMS=("narrow-unseeded","narrow-seeded","wide-unseeded","wide-seeded","narrow-presealed")
CAPTURES=(0,16,32,64,128,256,512,768,1024)
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def dump(path,value): path.write_text(json.dumps(value,indent=2,sort_keys=True)+"\n",encoding="utf-8")
def git(*args): return subprocess.check_output(["git",*args],text=True).strip()
def png_from_ppm(path):
    data=path.read_bytes();header=b"P6\n512 512\n255\n"
    assert data.startswith(header) and len(data)==len(header)+512*512*3
    pixels=data[len(header):]
    def chunk(kind,body):
        return struct.pack(">I",len(body))+kind+body+struct.pack(">I",zlib.crc32(kind+body))
    scan=b"".join(b"\0"+pixels[y*1536:(y+1)*1536] for y in range(512))
    png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">2I5B",512,512,8,2,0,0,0))
    png+=chunk(b"IDAT",zlib.compress(scan,9))+chunk(b"IEND",b"")
    path.with_suffix(".png").write_bytes(png)
def plane_open(data,nx,width):
    queue=collections.deque((x,162) for x in range(nx,nx+width) if data[162*512+x] in (0,161))
    seen=set(queue)
    while queue:
        x,y=queue.popleft()
        if y==285: return True
        for dy in (-1,0,1):
            for dx in (-1,0,1):
                tx,ty=x+dx,y+dy
                if nx<=tx<nx+width and 162<=ty<=285 and (tx,ty) not in seen and data[ty*512+tx] in (0,161):
                    seen.add((tx,ty));queue.append((tx,ty))
    return False
def verify_frame(path,row,arm):
    data=path.read_bytes();assert len(data)==512*512
    counts=collections.Counter(data);assert set(counts)<={0,1,122,161},counts
    assert counts[161]==row["solution"] and counts[122]==row["quartz"]
    width=3 if arm.startswith("narrow") else 9;nx=256-width//2
    for label,box in (("receiver",(210,286,92,196)),("neck",(nx,162,width,124))):
        x,y,w,h=box
        local=collections.Counter(data[yy*512+xx] for yy in range(y,y+h) for xx in range(x,x+w))
        assert local[161]==row[label+"_solution"] and local[122]==row[label+"_quartz"]
    assert plane_open(data,nx,width)==row["neck_open"]
    png_from_ppm(path.with_suffix(".ppm"))
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--binary",type=pathlib.Path,required=True)
    parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args();out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    binary=args.binary.resolve()
    subprocess.run(["git","diff","--exit-code",FROZEN,"--","native","godot/native_extension"],check=True)
    native_paths=git("ls-files","native","godot/native_extension").splitlines()
    source_inputs={p:sha(pathlib.Path(p)) for p in native_paths if pathlib.Path(p).is_file()}
    dump(out/"registration.json",{
        "schema":"cybersand.mr002.crystal-valve.registration.v1",
        "frozen_native_source":FROZEN,"experiment_commit":git("rev-parse","HEAD"),
        "experiment_tree":git("rev-parse","HEAD^{tree}"),"native_inputs":source_inputs,
        "binary_sha256":sha(binary),"experiment_sources":{p:sha(pathlib.Path(p)) for p in ("tools/material_renaissance_002/experiments/crystal_valve_probe.cpp","tools/material_renaissance_002/experiments/crystal_valve_review.py",".github/workflows/material-renaissance-002-crystal-valve.yml")},"arms":ARMS,"independent_processes_per_arm":2,
        "ticks":1024,"metric_interval":16,"capture_ticks":CAPTURES,
        "requested_workers":1,"job_threshold":1,
        "semantics":"Closed finite source; Quartz replaces one wall cell beside the throat. Presealed throat is the obstruction control.",
        "selection_rule":"Flow arrest requires seed growth closing an initially open throat, upstream solution remaining, fewer downstream cells than the same-width unseeded control, and unchanged downstream inventory over the final64 ticks.",
        "limits":["Native diagnostic frames, not Workbench framebuffers","Two raw costs per arm; not registered performance","No new native law and no production promotion"]})
    all_rows={}
    for arm in ARMS:
        trials=[]
        for repeat in (1,2):
            trial=out/arm/str(repeat);trial.mkdir(parents=True,exist_ok=True)
            command=[str(binary),arm,str(trial)];started=time.monotonic()
            with (trial/"stdout.jsonl").open("w",encoding="utf-8") as stdout,(trial/"stderr.log").open("w",encoding="utf-8") as stderr:
                process=subprocess.run(command,stdout=stdout,stderr=stderr,timeout=360,check=False)
            dump(trial/"process.json",{"command":command,"exit_code":process.returncode,"seconds":time.monotonic()-started})
            assert process.returncode==0,(arm,repeat,process.returncode)
            rows=[json.loads(line) for line in (trial/"stdout.jsonl").read_text().splitlines()]
            assert [r["tick"] for r in rows]==list(range(0,1025,16))
            assert all(r["arm"]==arm for r in rows)
            assert len({r["solution"]+r["quartz"] for r in rows})==1
            for row in rows:
                if row["tick"] in CAPTURES: verify_frame(trial/f"tick-{row['tick']}.material-u8",row,arm)
            trials.append(rows)
        for first,second in zip(*trials):
            assert {k:v for k,v in first.items() if k!="native_tick_ns"}=={k:v for k,v in second.items() if k!="native_tick_ns"}
        for tick in CAPTURES:
            assert sha(out/arm/"1"/f"tick-{tick}.material-u8")==sha(out/arm/"2"/f"tick-{tick}.material-u8")
        all_rows[arm]=trials
    for size,width in (("narrow",3),("wide",9)):
        first=(out/f"{size}-unseeded"/"1"/"tick-0.material-u8").read_bytes()
        second=(out/f"{size}-seeded"/"1"/"tick-0.material-u8").read_bytes()
        changes=[i for i,(a,b) in enumerate(zip(first,second)) if a!=b]
        assert changes==[238*512+256-width//2-1]
        assert first[changes[0]]==1 and second[changes[0]]==122
    assessments=[]
    for size in ("narrow","wide"):
        unseeded=all_rows[size+"-unseeded"][0];seeded=all_rows[size+"-seeded"][0]
        assert all(r["quartz"]==0 and r["neck_open"] for r in unseeded)
        first_closed=next((r["tick"] for r in seeded if not r["neck_open"]),None)
        receiver=lambda r:r["receiver_solution"]+r["receiver_quartz"]
        arrested=(seeded[0]["neck_open"] and first_closed is not None and seeded[-1]["quartz"]>1
                  and seeded[-1]["reservoir_solution"]>0 and receiver(seeded[-1])<receiver(unseeded[-1])
                  and len({receiver(r) for r in seeded[-5:]})==1)
        assessments.append({"width":3 if size=="narrow" else 9,"first_observed_closed_tick":first_closed,
                            "flow_arrest_observed":arrested,"seeded_final":seeded[-1],"unseeded_final":unseeded[-1]})
    assert all(not r["neck_open"] for r in all_rows["narrow-presealed"][0])
    costs={arm:[rows[-1]["native_tick_ns"]/1024/1e6 for rows in trials] for arm,trials in all_rows.items()}
    dump(out/"assessment.json",{
        "schema":"cybersand.mr002.crystal-valve.assessment.v1","status":"OBSERVED_BOUNDED_EXPERIMENT",
        "deterministic_repeats":5,"independent_material_planes_verified":90,"observations":assessments,
        "suggested_disposition":"GALLERY" if any(r["flow_arrest_observed"] for r in assessments) else "REJECT",
        "review_required":"Visual review and principal curation remain separate; no production promotion.",
        "native_ms_per_tick_raw":costs,"native_cost_excludes":["authoring","census","path witness","capture writes"],
        "production_promotion":False,"runtime_publication_eligible":False})
    assert source_inputs=={p:sha(pathlib.Path(p)) for p in native_paths if pathlib.Path(p).is_file()}
    dump(out/"manifest.json",{p.relative_to(out).as_posix():sha(p) for p in sorted(out.rglob("*")) if p.is_file() and p.name!="manifest.json"})
    print(json.dumps({"experiment":"crystal-valve","arms":5,"processes":10,"observations":assessments}))
if __name__=="__main__": main()
