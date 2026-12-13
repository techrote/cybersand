#!/usr/bin/env python3
"""Independently reduce the five original ZIPs, without extracting untrusted paths."""
import argparse
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import statistics
from zipfile import ZipFile

SOURCE = "f9c8c7efc1a0a17f0d01b30fcadb90cfb31efc03"
TREE = "5e0560d483f95b13dc3b1a771695a4dbf5d199ae"
ARTIFACTS = {
    15928997370: "b6efbbefb68ba3a0f5c928e66b8b9d98db3e5ddfb5ee150850d07afe441f4969",
    15928758029: "cac51566d42207dccfbc2e1b6e04894d3fee799bc85861cf2a57353f6b664087",
    15929073263: "4b112aeac39fe1f75b63c922d3b73e7b5e08d1a6713970b9dacc6fcaf3eb7535",
    15928539656: "95ce1734c26dc3bb8ea7c65b350978806d07bfdd7ebb49f3fe7bff445fac0c96",
    15928484134: "e7f73a878fa50ed9e4a21ad6cfda43ed5a074591e386589c91d8cb3fe8a305ae",
}
EXPECTED = {
    15928997370: ("lip-006-canvas",1,0),
    15928758029: ("lip-006-canvas",4,0),
    15929073263: ("gorge-006-canvas",4,0),
    15928539656: ("gorge-006-canvas",4,1),
    15928484134: ("canal-006-canvas",4,0),
}
PROFILES = ("fm","pf","pf_bulk","pf_pour","pf_inertia","wave","wave_fast",
            "pf_heavy","pf_industrial","pf_high","wave_balanced")

def records(s, kind):
    return [dict(t.split("=",1) for t in line.split()[1:])
            for line in s.splitlines() if line.startswith(kind+" ")]

def require(ok, detail):
    if not ok:
        raise ValueError(detail)

def reduce(directory, out):
    output, custody = [], []
    tick_count = sample_count = 0
    for artifact, digest in ARTIFACTS.items():
        path = directory / f"github-actions-artifact-{artifact}.zip"
        require(hashlib.sha256(path.read_bytes()).hexdigest() == digest, "archive digest")
        with ZipFile(path) as z:
            require(z.testzip() is None and len(z.namelist()) == len(set(z.namelist())), "archive integrity")
            require(z.read("source.txt").decode().splitlines() == [SOURCE,TREE], "source/tree")
            identity = json.loads(z.read("comparison/identity.json"))
            require(identity["source"] == SOURCE, "identity")
            require(json.loads(z.read("provider.json"))["status"] == "passed", "provider")
            require(z.read("gallery.txt").decode().splitlines()[-1] == "WATER_DYNAMICS_GALLERY 11/11 exact material planes", "gallery")
            rows = [json.loads(l) for l in z.read("comparison/register.jsonl").splitlines()]
            require(len(rows)==22 and {(r["profile"],r["lane"]) for r in rows} == {
                (p,l) for p in PROFILES for l in ("performance","behavior")}, "row inventory")
            for r in rows:
                require((r["scene"],r["workers"],r["fine"]) == EXPECTED[artifact], "workload")
                require(r["status"]=="EXECUTED" and r["exit_code"]==0 and r["repeat"]==0,"execution")
                prefix = "comparison/" + r["key"]
                raw = z.read(prefix+".stdout").decode()
                for key,kind in (("result","RESULT"),("config","CONFIG"),("hydro","HYDRO")):
                    require(records(raw,kind)==r[key],"raw/register mismatch")
                ticks=list(csv.DictReader(io.StringIO(z.read(prefix+".csv").decode())))
                require([int(t["tick"]) for t in ticks]==list(range(1,121)),"tick coverage")
                tick_count += len(ticks)
                ns=sorted(int(t["ns"]) for t in ticks)
                for q in (50,95,99):
                    require(abs(float(r["result"][0][f"p{q}_ms"])-ns[math.ceil(q*1.2)-1]/1e6)<=.00051,"percentile")
                r["active_median"]=statistics.median(int(t["active_chunks"]) for t in ticks)
                h=r["hydro"]
                require([int(t["tick"]) for t in h]==([0,30,60,90,120] if r["lane"]=="behavior" else []),"checkpoint coverage")
                for t in h:
                    require(sum(int(t[k]) for k in ("visible","overfill","ballistic"))==int(t["produced"])-int(t["consumed"]),"quantity")
                    sample_count+=1
            for profile in PROFILES:
                p,b=[next(r for r in rows if r["profile"]==profile and r["lane"]==l) for l in ("performance","behavior")]
                require(p["result"][0]["final_hash"]==b["result"][0]["final_hash"],"lane state mismatch")
                initial, *_, final=b["hydro"]
                qty=lambda t:sum(int(t[k]) for k in ("visible","overfill","ballistic"))
                require(qty(initial)==qty(final),"inert workload lost Water")
                v=p["result"][0]
                output.append(dict(artifact_id=artifact,scene=p["scene"],workers=p["workers"],fine=p["fine"],profile=profile,
                    p50_ms=float(v["p50_ms"]),p99_ms=float(v["p99_ms"]),
                    probe_initial=int(initial["probe_mass"]),probe_final=int(final["probe_mass"]),
                    drawdown_pct=100*(int(initial["probe_mass"])-int(final["probe_mass"]))/int(initial["probe_mass"]),
                    cx_delta=float(final["cx"])-float(initial["cx"]),cy_delta=float(final["cy"])-float(initial["cy"]),
                    width_initial=int(initial["width"]),width_final=int(final["width"]),
                    sampled_vx=max(float(t["max_abs_vx"]) for t in b["hydro"]),
                    sampled_parcels=max(int(t["parcels"]) for t in b["hydro"]),
                    quantity_initial=qty(initial),quantity_final=qty(final),
                    active_median=p["active_median"],final_hash=v["final_hash"]))
            custody.append(dict(artifact_id=artifact,sha256=digest,identity=identity))
    require(len(output)==55 and tick_count==13200 and sample_count==275,"incomplete register")
    for profile in PROFILES:
        lip=[r for r in output if r["profile"]==profile and r["scene"]=="lip-006-canvas"]
        require(len(lip)==2 and lip[0]["final_hash"]==lip[1]["final_hash"],"worker mismatch")
    out.mkdir(parents=True,exist_ok=False)
    with (out/"reduction.csv").open("w",newline="",encoding="utf-8") as stream:
        w=csv.DictWriter(stream,fieldnames=list(output[0]));w.writeheader();w.writerows(output)
    (out/"receipt.json").write_text(json.dumps(dict(source=SOURCE,tree=TREE,processes=110,ticks=tick_count,
        behavior_samples=sample_count,custody=custody),indent=2)+"\n",encoding="utf-8")
    print("WATER_DYNAMICS_ORIGINAL_REDUCTION 110 processes, 13200 ticks, 275 ledgers")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("zip_directory",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args();reduce(a.zip_directory,a.output)
