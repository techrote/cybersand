#!/usr/bin/env python3
"""Source-bound convergence witnesses and matched adv2 boundary observations.
Requires the existing run_probes cold-import and native installation first.
This does not equate whole-space stepping with isolated fluid kernel time.
"""
import argparse, json, os, re, subprocess
from pathlib import Path
from run_probes import ROOT, PLATFORM, head, sha, source, identity, prepare_engine, run, terminal
from run_profiles import execute

BLOB = "d110d929791429817e41068fdcdb7d59779314ef"
CANVAS = ROOT / "native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--engine-archive", type=Path, required=True)
    p.add_argument("--native-manifest", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--graphical", action="store_true")
    args = p.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    engine, info = prepare_engine(args.engine_archive.resolve())
    manifest = args.native_manifest.resolve()
    runtime, custody = identity(engine, info, manifest), source()
    actual = subprocess.check_output(["git", "hash-object", str(CANVAS)], cwd=ROOT, text=True).strip()
    if actual != BLOB:
        raise ValueError("Authentic adv2 export required")
    report = {"head": head(), "platform": PLATFORM, "graphical":args.graphical,
              "runtime":runtime, "engine":info, "source":custody,
              "canvas_git_blob":actual, "canvas_sha256":sha(CANVAS),
              "owner_physical_acceptance":False, "witnesses":[], "cases":[],
              "status":"FAIL", "held_domains":["arbitrary native liquid absorption", "external settled deposit",
              "Oil transfer", "thermal/chemical exchange"], "scope":"actual engine observations; not complete admission"}
    def save():
        (out/"receipt.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    save()
    base = [engine,"--audio-driver","Dummy","--path",ROOT/"godot"]
    flags = ["--rendering-method","gl_compatibility","--resolution","1920x1080"] if args.graphical else ["--headless"]
    witnesses = [
        ("packet-replacement","test_workbench_salva_boundary_packets.gd","SALVA_BOUNDARY_PACKETS failures=0",[]),
        ("field-presentation","test_workbench_salva_presentation_frontier.gd","SALVA_PRESENTATION failures=0",[]),
        ("oil-layering","test_workbench_salva_oil.gd","SALVA_OIL: 0 failures",[]),
    ]
    for boundary in (0,1,4):
        witnesses.append((f"contact-{boundary}","test_workbench_salva_contact_convergence.gd",
                          "SALVA_CONVERGENCE_CONTACT ",[f"--boundary={boundary}"]))
    for label,script,marker,user_args in witnesses:
        folder = out/label
        folder.mkdir()
        row = {"name":label,"status":"FAIL"}
        report["witnesses"].append(row)
        try:
            process, log = run(base+flags+["--script","res://tests/"+script,"--",*user_args],
                               folder/"process.log",timeout=420,
                               env=dict(os.environ,CYBERSAND_TEST_ARTIFACT_DIR=str(folder),GITHUB_SHA=head()))
            row["process"]=process
            if process["exit"] or re.search(r"^\s*(ERROR:|SCRIPT ERROR:|FATAL:)",log,re.M):
                raise ValueError("engine witness refused")
            if marker.endswith(" "):
                row["terminal"]=terminal(log,marker)
            elif sum(line.strip()==marker for line in log.splitlines()) != 1:
                raise ValueError("unique success receipt unavailable")
            row["status"]="PASS"
        except Exception as exc:
            row["error"]=str(exc)
        save()
    # Source-independent seed roster and fixed owner horizon; no mixed population
    # or reduced physical interval comparisons. Two repetitions on owner machine
    # are still required before deriving operating recommendations.
    for radius,segments in [(5,2),(8,1),(16,1)]:
        for boundary in (0,1,4):
            label=f"adv2-r{radius}-b{boundary}"
            config={"radius":radius,"boundary":boundary,"segments":segments,
                    "particles":65536//(4*radius*radius),"extent":1024,"basin":1024,
                    "canvas":str(CANVAS),"intervals":120,"horizon":"fixed_intervals",
                    "mode":"salva","workers":0}
            row={"name":label,"status":"FAIL","config":config}
            try:
                row.update(execute(engine,out/label,config,args.graphical,rayon=1,
                                   script="measure_workbench_salva_renaissance.gd",
                                   extra_args=["--salva-no-coupling","--salva-no-calm-steps"]))
                result=row.get("result",{})
                centres=out/label/"initial-particle-centres.json"
                if result.get("canvas_git_blob")!=BLOB or not centres.is_file():
                    row["status"]="FAIL"
                    row["error"]="authenticated initial-condition witness missing"
                elif not result.get("operating_recommendations_eligible",False):
                    row["status"]="FAIL"
                    row["error"]="population, presentation or interval predicate refused"
                else:
                    row["initial_centres_sha256"]=sha(centres)
            except Exception as exc:
                row["error"]=str(exc)
            report["cases"].append(row)
            save()
    for radius in (5,8,16):
        matched=[row for row in report["cases"] if row["config"]["radius"]==radius]
        if len({row.get("initial_centres_sha256") for row in matched})!=1 or any(not row.get("initial_centres_sha256") for row in matched):
            for row in matched:
                row["status"]="FAIL"
                row["match_error"]="seed identities do not match across all three boundary modes"
    if source()!=custody or identity(engine,info,manifest)!=runtime or sha(CANVAS)!=report["canvas_sha256"]:
        raise ValueError("Source/runtime/fixture changed")
    report["status"]="PASS" if all(x["status"]=="PASS" for x in report["cases"]+report["witnesses"]) else "PARTIAL"
    save()
    print(json.dumps({"head":head(),"status":report["status"],"witnesses":len(report["witnesses"]),"cases":len(report["cases"])}))
    return 0 if report["status"]=="PASS" else 1

if __name__=="__main__":
    raise SystemExit(main())
