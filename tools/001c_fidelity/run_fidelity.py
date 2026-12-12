#!/usr/bin/env python3
"""Run original and corrected Workbench with the exact same witness on one host."""
import hashlib,json,os,shutil,subprocess,sys,time
from pathlib import Path
root,ref,godot,out=map(lambda p:Path(p).resolve(),sys.argv[1:5])
out.mkdir(parents=True,exist_ok=False)
fixture_rel="native/bench/data/pf_renaissance/water-silly-adv2-canvas.txt"
probe=root/"tools/water_dynamics/claude_fidelity_probe.gd"
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
expected="10124fe9a7fac8e483554e2b7d1afc35e0466a10d121ca0014c08948a723f276"
def run(label,checkout,mode,flags,script=None):
    work=out/label
    work.mkdir()
    env=os.environ.copy()
    for key in ("APPDATA","LOCALAPPDATA"):
        (work/key).mkdir()
        env[key]=str(work/key)
    env["CLAUDE_PARITY_MODE"]=mode
    env["CLAUDE_PARITY_FIXTURE"]=str(exact_fixture)
    env["CLAUDE_PARITY_SETUP_EXPORT"]=str(work/"setup-claude-water-silly-adv2.json")
    args=[str(godot),"--headless","--path",str(checkout/"godot")]
    args+=["--script",script,"--",*flags] if script else ["--editor","--quit"]
    before=time.monotonic()
    with (work/"stdout.log").open("w",encoding="utf8") as log:
        p=subprocess.run(args,stdout=log,stderr=subprocess.STDOUT,env=env,timeout=900)
    log=(work/"stdout.log").read_text(encoding="utf8",errors="replace")
    if p.returncode:
        print(log[-10000:])
        raise RuntimeError(f"{label} failed: {p.returncode}")
    def get(marker):
        rows=[json.loads(x[len(marker):]) for x in log.splitlines() if x.startswith(marker)]
        if len(rows)!=1: raise RuntimeError(f"{label}: marker {marker} count {len(rows)}")
        return rows[0]
    if script=="res://tests/claude_fidelity_probe.gd":
        final=get("CLAUDE_FIDELITY_RESULT ")
        if final["failures"] or final["mode"]!=mode: raise RuntimeError(str(final))
        result={"label":label,"mode":mode,"elapsed_seconds":time.monotonic()-before}
        if mode=="pf-default": result["config"]=get("CLAUDE_FIDELITY_PF_DEFAULT ")
        else:
            result.update(launch=get("CLAUDE_FIDELITY_LAUNCH "),config=get("CLAUDE_FIDELITY_CANVAS_CONFIG "),trajectory=get("CLAUDE_FIDELITY_TRAJECTORY "))
            if [p["tick"] for p in result["trajectory"]]!=[0,60,120,300]: raise RuntimeError("incomplete trajectory")
        (work/"result.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf8")
        print(label,"PASS",result["elapsed_seconds"],flush=True)
        return result
    if script and "WAVE_FAST_LIP: 0 failures" not in log: raise RuntimeError(f"{label}: missing original apply terminal marker")
    return None
# Windows text checkout may translate LF to CRLF. Authenticate the actual
# committed blob on each frozen source and supply those exact bytes to Godot.
exact_fixture=out/"exact-owner-canvas.txt"
custody={}
for name,checkout in (("reference",ref),("corrected",root)):
    raw=subprocess.check_output(["git","-C",str(checkout),"show","HEAD:"+fixture_rel])
    if hashlib.sha256(raw).hexdigest()!=expected: raise RuntimeError("committed original canvas bytes differ")
    worktree=(checkout/fixture_rel).read_bytes()
    if worktree.replace(b"\r\n",b"\n")!=raw:
        raise RuntimeError("worktree differs beyond newline translation")
    custody[name]={"blob_sha256":hashlib.sha256(raw).hexdigest(),"worktree_sha256":hashlib.sha256(worktree).hexdigest(),"newline_translation":worktree!=raw}
    if exact_fixture.exists() and exact_fixture.read_bytes()!=raw: raise RuntimeError("cross-source fixture mismatch")
    exact_fixture.write_bytes(raw)
    destination=checkout/"godot/tests/claude_fidelity_probe.gd"
    if destination.exists(): raise RuntimeError("external witness already exists")
    shutil.copyfile(probe,destination)
    if sha(destination)!=sha(probe): raise RuntimeError("harness byte identity mismatch")
    run(name+"-import",checkout,"",[],None)
(out/"fixture-custody.json").write_text(json.dumps(custody,indent=2)+"\n",encoding="utf8")
run("reference-original-apply",ref,"",[],"res://tests/test_wave_fast_lip_workbench_apply.gd")
records={}
for mode,order in (("launch",("reference","corrected")),("pf-return",("corrected","reference"))):
    for name in order:
        checkout=ref if name=="reference" else root
        flags=["--workbench"]+(["--claude-fast-lip"] if name=="corrected" else [])
        records[name,mode]=run(name+"-"+mode,checkout,mode,flags,"res://tests/claude_fidelity_probe.gd")
pf=run("corrected-pf-default",root,"pf-default",["--workbench"],"res://tests/claude_fidelity_probe.gd")
report={"schema":"001c-claude-fidelity-v1","reference":os.environ["REFERENCE_SHA"],"candidate":os.environ["SOURCE_SHA"],"fixture_sha256":expected,"probe_sha256":sha(probe),"modes":{},"pf_default":pf,"pass":True}
for mode in ("launch","pf-return"):
    a,b=records["reference",mode],records["corrected",mode]
    fields={key:a[key]==b[key] for key in ("launch","config","trajectory")}
    report["modes"][mode]={"equality":fields,"reference":a,"corrected":b}
    report["pass"] &= all(fields.values())
(out/"parity.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf8")
print("CLAUDE_FIDELITY_PAIRED_RESULT",json.dumps({"pass":report["pass"],"modes":{k:v["equality"] for k,v in report["modes"].items()}}),flush=True)
if not report["pass"]: raise SystemExit(1)
