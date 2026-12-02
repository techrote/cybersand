#!/usr/bin/env python3
"""Replay exact M0 runtime bytes using additional physical and profiling oracles."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import time

HERE = Path(__file__).resolve().parent
M0 = HERE.parent / "rapier-0361-migration-lab-001"
sys.path.insert(0, str(M0))
from build import LOCK, PLATFORM, ROOT, acquire_godot, blob, digest, require, save
from compare import stage
import donor_cases

PINS = json.loads((HERE / "pins.json").read_text())
DIAGNOSTICS = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:|WARNING:)|panicked at", re.M)

def bind(artifact, profile):
    expected = PINS["platforms"][PLATFORM][profile]
    build = json.loads((artifact / "runtime/build-receipt.json").read_text())
    comparison = json.loads((artifact / "comparison/comparison.json").read_text())
    require(build["source"] == PINS["build_source"] and comparison["source"] == PINS["build_source"], "Foreign artifact source")
    require(build["profile"] == profile and build["platform"] == PLATFORM and build["join_tests_exit"] == 0, "Wrong build envelope")
    require(build["status"] == "built-not-qualified" and comparison["status"] == "observed", "Original build/comparison incomplete")
    binary = artifact / "runtime" / build["binary"]
    require(digest(binary) == expected["binary_sha256"] == build["binary_sha256"] == comparison["candidate_sha256"], "Candidate runtime bytes mismatch")
    require(digest(artifact / "runtime/Cargo.lock") == build["resolved_lock_sha256"] == PINS["lock_sha256"], "Lock identity mismatch")
    require(comparison["control_sha256"] == LOCK["control"][PLATFORM]["sha256"], "Control identity mismatch")
    for name, h in comparison["fixture_sha256"].items():
        require(digest(M0 / name) == h, "Fixture source drift: " + name)
    return binary, build, comparison

def raw(godot, project, name, flags, workers, marker, out, bodies=None):
    env = dict(os.environ)
    env.pop("GODOT_RAPIER_NUM_THREADS", None)
    env.pop("BENCH_BODIES", None)
    if workers:
        env["GODOT_RAPIER_NUM_THREADS"] = str(workers)
    if bodies is not None:
        env["BENCH_BODIES"] = str(bodies)
    command = [str(godot), "--headless", "--path", str(project)] + flags
    log = out / (name + ".log")
    row = {"id":name,"workers_requested":workers,"body_count":bodies,"command":command,"timeout":False,"exit":None}
    started = time.monotonic()
    with log.open("wb") as stream:
        try:
            p = subprocess.Popen(command,cwd=out,env=env,stdout=stream,stderr=subprocess.STDOUT)
            try:
                row["exit"] = p.wait(timeout=120)
            except subprocess.TimeoutExpired:
                row["timeout"] = True
                if PLATFORM == "windows":
                    subprocess.run(["taskkill","/PID",str(p.pid),"/T","/F"], stdout=stream, stderr=stream,timeout=20)
                else:
                    p.kill()
                row["exit"] = p.wait(timeout=20)
        except OSError as error:
            row["start_error"] = repr(error)
    text = log.read_text(encoding="utf-8",errors="replace")
    lines = [l[len(marker):] for l in text.splitlines() if l.startswith(marker)]
    try:
        report = json.loads(lines[0]) if len(lines) == 1 else None
    except (ValueError, TypeError):
        report = None
    row.update(report=report,log_sha256=digest(log),seconds=time.monotonic()-started,
               diagnostics=DIAGNOSTICS.findall(text),
               configured_workers=sorted({int(n) for n in re.findall(r"\bthreads=(\d+)", text)}))
    row["execution_ok"] = row["exit"] == 0 and not row["timeout"] and not row["diagnostics"] and isinstance(report,dict)
    return row

def main():
    p=argparse.ArgumentParser()
    for name in ("ordinary","profiling","work","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    out, work = a.output.resolve(), a.work.resolve()
    out.mkdir(parents=True,exist_ok=False)
    work.mkdir(parents=True,exist_ok=False)
    receipt={"schema":1,"build_source":PINS["build_source"],"qualification_source":subprocess.check_output(
        ["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),"platform":PLATFORM,"status":"incomplete",
        "source_artifacts":PINS["platforms"][PLATFORM],"compound":[],"lifetime":[],"scaling":[]}
    def persist():
        save(out/"qualification.json",receipt)
    persist()
    ordinary, bo, co = bind(a.ordinary.resolve(),"ordinary")
    profiling, bp, cp = bind(a.profiling.resolve(),"profiling")
    control=ROOT/LOCK["control"][PLATFORM]["path"]
    require(digest(control)==LOCK["control"][PLATFORM]["sha256"],"Wrong retained control")
    require(blob((HERE/"donor_probe.gd").read_text(encoding="utf-8")) == PINS["donor"]["probe_blob"],"Donor probe drift")
    require(blob((HERE/"donor_cases.py").read_text(encoding="utf-8")) == PINS["donor"]["runner_blob"],"Donor oracle drift")
    godot=acquire_godot(work)
    receipt["runtime_sha256"]={k:digest(v) for k,v in {"control":control,"ordinary":ordinary,"profiling":profiling}.items()}
    projects={}
    for arm,binary in {"control":control,"ordinary":ordinary,"profiling":profiling}.items():
        project=stage(work/arm,binary,arm)
        shutil.copy2(HERE/"donor_probe.gd",project/"donor_probe.gd")
        shutil.copy2(HERE/"lifetime.gd",project/"lifetime.gd")
        projects[arm]=project
    # Donor cases and topology oracle unchanged. Baseline is observational.
    for arm,workers_list,repeats in [("control",[0],1),("ordinary",[1,4],3)]:
        project=projects[arm]
        for workers in workers_list:
            for case,config,scope in donor_cases.cases():
                params=project/"parameters.json"
                save(params,config)
                for repeat in range(repeats):
                    key=f"compound-{arm}-{workers}-{case}-{repeat}"
                    row=raw(godot,project,key,["--script","res://donor_probe.gd","--",str(params)],workers,donor_cases.MARKER,out)
                    row.update(arm=arm,case=case,scope=scope,repeat=repeat,parameters=config,oracle_ok=False)
                    if row["execution_ok"]:
                        try:
                            row["oracle_ok"]=(row["report"]["parameters"] == config and not row["report"]["failures"]
                                and donor_cases.product_oracle(config,row["report"]))
                        except (ValueError,KeyError,TypeError,IndexError) as error:
                            row["oracle_error"]=repr(error)
                    receipt["compound"].append(row);persist()
                    print(key,row["execution_ok"],row["oracle_ok"],flush=True)
    for workers in (1,2,4,6):
        for repeat in range(3):
            key=f"lifetime-{workers}-{repeat}"
            row=raw(godot,projects["ordinary"],key,["--script","res://lifetime.gd"],workers,"MIGRATION_LIFETIME_RESULT ",out)
            report=row["report"] or {}
            rows=report.get("rows",[])
            row["oracle_ok"]=bool(row["execution_ok"] and report.get("ok") and report.get("version")=="0.36.1"
                and len(rows)==12 and all(r["leaves"]==1024 and r["zero_steps"]==8 and r["zero_query_checks"]==72 for r in rows))
            receipt["lifetime"].append(row);persist()
            print(key,row["oracle_ok"],flush=True)
    # Repeated same-host, same-workload matched ordinary/profile arms.
    for bodies in (512,1024):
        for repeat in range(3):
            for workers in (1,2,4,6):
                order=("ordinary","profiling") if repeat%2==0 else ("profiling","ordinary")
                for arm in order:
                    key=f"scale-{bodies}-{workers}-{repeat}-{arm}"
                    row=raw(godot,projects[arm],key,["--fixed-fps","60","--","--bench"],workers,"MIGRATION_WORKSHOP_RESULT ",out,bodies)
                    report=row["report"] or {}
                    samples=report.get("samples",[])
                    row.update(arm=arm,repeat=repeat)
                    row["oracle_ok"]=bool(row["execution_ok"] and report.get("ok") and report.get("ticks")==600
                         and report.get("bodies")==bodies and len(samples)==10
                         and all(s["finite"] and s["inside"]==bodies for s in samples)
                         and (arm!="profiling" or row["configured_workers"]==[workers]))
                    receipt["scaling"].append(row);persist()
                    print(key,row["oracle_ok"],flush=True)
    summaries=[]
    for bodies in (512,1024):
        for workers in (1,2,4,6):
            group=[r for r in receipt["scaling"] if r["body_count"]==bodies and r["workers_requested"]==workers]
            med={a:statistics.median(r["report"]["elapsed_usec"] for r in group if r["arm"]==a)
                 for a in ("ordinary","profiling")} if len(group)==6 and all(r["oracle_ok"] for r in group) else {}
            summaries.append({"bodies":bodies,"workers":workers,"median_elapsed_usec":med,
                              "profiling_overhead_ratio":med["profiling"]/med["ordinary"] if med else None})
    candidate=[r for r in receipt["compound"] if r["arm"]=="ordinary"]
    receipt["summary"]={"candidate_compound_passes":sum(r["oracle_ok"] for r in candidate),
        "candidate_compound_total":len(candidate),"control_compound_observations":len(receipt["compound"])-len(candidate),
        "lifetime_passes":sum(r["oracle_ok"] for r in receipt["lifetime"]),"lifetime_total":len(receipt["lifetime"]),
        "scaling_passes":sum(r["oracle_ok"] for r in receipt["scaling"]),"scaling_total":len(receipt["scaling"]),
        "scaling_medians":summaries}
    receipt["status"]="pass" if (len(candidate)==90 and all(r["oracle_ok"] for r in candidate)
          and len(receipt["lifetime"])==12 and all(r["oracle_ok"] for r in receipt["lifetime"])
          and len(receipt["scaling"])==48 and all(r["oracle_ok"] for r in receipt["scaling"])) else "fail"
    persist()
    print(json.dumps(receipt["summary"]),flush=True)
    return int(receipt["status"]!="pass")

if __name__=="__main__":
    raise SystemExit(main())
