"""Run from an extracted, pinned Windows P1 package, sequentially, in fresh profiles."""
import datetime,hashlib,json,os,subprocess,sys
from pathlib import Path
from score_lift_strict import score_lift
from check_column import audit,require
from check_tilt import evaluate
from check_admission import assess

ACTIVE=('COLUMN','SEAT','DILATE')

here=Path(__file__).resolve().parent
ev=here.parent
def read(p):
    return json.loads(p.read_bytes())
pin=read(here/"pin.json")
source=pin["source"]
def verify():
    for p,expected in pin["files"].items():
        require(hashlib.sha256((ev/p).read_bytes()).hexdigest()==expected,"modified file "+p)

def run(label,plan,probe="p1_stack_receipts",flags=ACTIVE):
    env={k:v for k,v in os.environ.items() if not k.startswith("CYBERSAND_P1_")}
    for flag in flags:
        env["CYBERSAND_P1_"+flag]="1"
    dest=out/label
    subprocess.run([sys.executable,"-B",here/"run_arms.py",ev,dest,
                    ev/"godot/tests"/(probe+".gd"),here/(plan+".json"),source,pin["native"],"160"],
                   check=True,env=env)
    (dest/"enabled.flags").write_text(json.dumps(flags))
    return dest

def load(label):
    d=out/label
    r=read(d/"run-summary.json")
    require(r["native"]==pin["native"] and r["source"]==source,"wrong run")
    arms={}
    for name,a in r["arms"].items():
        v=read(d/(name+".json"))
        require(a["exit"]==(1 if label=="unset" else 0) and v["source"]==source and v["native_sha"]==pin["native"] and
                v["rapier_sha"]==pin["rapier"] and v["config"]==a["options"],"identity "+name)
        arms[name]=v
    return arms

def judge(script,*paths):
    p=subprocess.run([sys.executable,"-B",here/(script+".py"),*(out/x for x in paths)],
                     text=True,capture_output=True)
    if p.stderr: print(p.stderr)
    if p.returncode and not p.stdout.strip():raise ValueError(script+' failed to produce a verdict')
    return json.loads(p.stdout)

def score():
    result={"source":source,"native":pin["native"]}
    plans={"lift":"lift","fixture":"apparatus-check-arms","torque":"torque-arms",
           "separated":"separated","tilt":"tilt-validation","straight":"epic-q-s8",
           "straight_original":"epic-q-s8","admission":"admission","reference":"reference",
           "K":"arms","S":"slide-arms","original_off":"kick-off-arms","kick":"on-arms",
           "off":"explicit-off","unset":"on-arms"}
    expected_flags={"tilt":[],"unset":[],"straight_original":["COLUMN"],"reference":["COLUMN"],
                    "original_off":["TRIAL_STATIC_WALL_TANGENT"],
                    **{k:[*ACTIVE,"TRIAL_STATIC_WALL_TANGENT"] for k in ("kick","off")}}
    for k,v in plans.items():
        args=read(here/(v+".json"))
        got=read(out/k/"run-summary.json")["arms"]
        require(args=={a:r["options"] for a,r in got.items()} and
                read(out/k/"enabled.flags")==expected_flags.get(k,list(ACTIVE)),"wrong population "+k)
    for folder in out.iterdir():
        if (folder/"run-summary.json").exists(): load(folder.name)
    a=load("lift")
    result["lift"]=score_lift(a["lift_p1"])
    result["lift_proof"]=audit(a["lift_p1"],17,True)
    result["lift_control"]=score_lift(a["lift_off"])["result"]
    result["mirrored"]=judge("check_mirror_fixture","fixture")["P0/M0"]["mirrored_fork"]
    result["torque"]=judge("readout_torque","torque")
    result["angular_proof"]={k:audit(d,10,not k.endswith("_0"))
                             for k,d in load("torque").items() if k.startswith("rub_")}
    require(len(result["angular_proof"])==6,"torque population")
    for k,d in load("separated").items():
        require(d["classification"]=="RECORDED_NOT_ADJUDICATED" and
                all(q["a_dv"][2]==q["b_dv"][2]==0 for p in d["post"] for q in p["coupling"]["records"]),
                "unverified free moment "+k)
    result["tilt"]=evaluate(load("tilt")["tilt"])
    result["straight"]=judge("adjudicate_withdraw","straight")
    old=judge("adjudicate_withdraw","straight_original")
    result["old_straight"]=old
    result["trial"]=assess(load("admission"),load("reference"),load("straight")["wd_on"],
                           load("straight_original")["wd_on"])
    result["slide"]=judge("adjudicate_slide","K","S",str(here/"ref"))
    for label in ("kick","off"):
        result[label]=judge("adjudicate_kick",label)
        for k,d in load(label).items():
            require(d["mode_after_config"]==int(label=="kick"),"kick mode")
            for r in [d["pre"]]+d["rows"]:
                c=r["custody_check"]
                require(c["world_brick"]==50 and c["held"]==0 and
                        c["owner_bodies"]==d["pre"]["custody_check"]["owner_bodies"] and
                        sorted(int(v[0]) for v in c["motion"])==list(range(1,50)),"kick custody")
            cells={(x,y):(m,o) for x,y,m,o in d["pre_live_gap"]["nonempty"]}
            if label=="kick":
                require(d["intervention_solver"]==64 and d["pre_live_gap"]["wall_count"]==10 and
                        cells.get((257,169))==(43,"World") and (256,169) not in cells,"seal")
    result["original_off"]=judge("adjudicate_kick","original_off")
    require(result["original_off"]==result["off"],"explicit vs ordinary coupling disabled")
    refusal=load("unset")
    result["opt_out"]=len(refusal)==7 and all(
        d["classification"]=="LANDING_HELD" and
        [d["last"]["interval"][k] for k in ("native_tick_before","physics_step_before","physics_step_after","reason","accepted")]
        ==[8,56,57,"native_commit_native_material_motion_refused",False] for d in refusal.values())
    (out/"verdict.json").write_text(json.dumps(result,indent=2))
    for k,v in result.items():
        if isinstance(v,dict):print(k,v.get("result",v.get("tilt","verified")),v.get("failed",""))
        else: print(k,v)
    require(not result["trial"]["failed"] and set(old["failed"])==
            {"W3_no_load_after_verified_gap","W4_cargo_not_held"},"control or extended gate failed")
    require(result["mirrored"] and result["lift"]["result"]=="PASS_J3" and result["lift_control"]=="FAIL_J3"
            and result["opt_out"] and all(not result[k]["failed"] for k in ("kick","off","slide"))
            and result["torque"]["result"]=="PASS","gate failed")
    if result["straight"]["failed"]:
        print("Straight withdrawal failed. See verdict.json. Tilt assessed separately.")
        sys.exit(3)

if __name__=="__main__":
    verify()
    if len(sys.argv)>1:
        out=Path(sys.argv[1]).resolve()
    else:
        out=Path.home()/"CyberSand-P1-Runs"/datetime.datetime.now().strftime("proof-%Y%m%d-%H%M%S-%f")
        print(out,flush=True)
        out.mkdir(parents=True)
        for label,plan in (("lift","lift"),("fixture","apparatus-check-arms"),("torque","torque-arms"),
                           ("separated","separated")):
            run(label,plan)
        run("tilt","tilt-validation","p1_tilt_workbench",())
        run("straight","epic-q-s8")
        run("straight_original","epic-q-s8",flags=("COLUMN",))
        run("admission","admission")
        run("reference","reference",flags=("COLUMN",))
        for label,plan in (("K","arms"),("S","slide-arms")):
            run(label,plan,"probe_object_shard_p1_rubble")
        run("original_off","kick-off-arms","probe_object_shard_p1_kick",("TRIAL_STATIC_WALL_TANGENT",))
        for label,plan in (("kick","on-arms"),("off","explicit-off"),("unset","on-arms")):
            run(label,plan,"p1_kick_custody",() if label=="unset" else ACTIVE+("TRIAL_STATIC_WALL_TANGENT",))
    score()
