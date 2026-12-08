"""Synthetic pure-reader controls, not runtime observations."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import readback as r

OVERLAY = "1" * 64


def fixture():
    env = dict(display="Windows",platform="Windows",driver="opengl3_angle",adapter="synthetic",window_size=[1600,900],max_fps=0,physics_ticks=60,vsync_mode=0,native_workers=1,profiles={k:"C:/owned/"+k for k in r.PROFILES})
    mat = dict(cache_requested=True,cache_active=True,cache_contract=0,shader_code_sha256=r.PALETTE,palette_source_sha256=r.PALETTE,material_lut_matches=True,material_program_matches=True,view_size=[640,360],world_extent=[2048,1024],render_channels=2)
    data = dict(schema="cybersand.vapour.elision-abba.v1",source=r.SOURCE,tree=r.TREE,native_sha256=r.NATIVE,observer_sha256=OVERLAY,source_identity=dict(source_sha=r.SOURCE,native_sha256=r.NATIVE,performance_app_sha256="329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40",performance_fixture_sha256="3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864"),complete=True,ok=True,phase="complete",failures=[],checks=50,original_mature_qualified=False,admission=False,order=["A","B","B","A"],environment=env,cohorts=[])
    for ci, arm in enumerate(data["order"]):
        c = dict(index=ci,arm=arm,host_id=ci+10,worker_id=-(1<<63)+ci+20,generation=3,complete=True,natural_host_retirement=True,controller_references_released=True,pending={},environment_before=copy.deepcopy(env),environment_after=copy.deepcopy(env),material_before=copy.deepcopy(mat),material_after=copy.deepcopy(mat),initial=[],windows=[],steps=[])
        frame, timestamp = 1000*(ci+1), 1000000*(ci+1)
        def row(tick=0,armed=False,serial=1):
            nonlocal frame
            frame += 1
            v = {k:True for k in ("context_valid","processing","can_process","world_visible","paused","certified","sources_absent","texture_matches","plane_matches","palette_accepted","palette_matches","palette_code_matches","enabled")}
            v.update({k:False for k in ("actual_submission","simulation_failed","worker_failed","poisoned")})
            v.update({k:3 for k in ("expected_installed_generation","last_uploaded_world_generation","snapshot_render_world_generation","native_generation","uploaded_generation")})
            v.update(tick=tick,snapshot_tick=tick,uploaded_tick=tick,upload_record_serial=serial,uploaded_render_serial=serial,upload_completed_usec=serial*100,upload_record_event="texture_upload",extent=[2048,1024],image_extent=[2048,1024],format=3,channels=2,mode="full",active=0,viewport_count=2,material_count=2,process_frame=frame,rendered_frame=frame,host_id=c["host_id"],worker_id=c["worker_id"],armed=armed,force_false=armed and arm=="A",decision_calls=int(armed),super_true=int(armed),super_false=0,forced_false=int(armed and arm=="A"),cache_requested=True,cache_active=True,cache_contract=0,eligible=not(armed and arm=="A"),history_possible=armed and arm=="A",latest=0 if armed and arm=="A" else -1,vapour_frame=frame if armed and arm=="A" else -1,actual_strength=int(armed and arm=="A"),classification="INELIGIBLE_RAW_STATE" if armed and arm=="A" else "ELIGIBLE_RAW_STATE",trails=[dict(viewport_id=100+n,material_id=-(1<<63)+200+n,world_texture_matches=True,update_mode=0) for n in range(2)])
            v.update({k:-(1<<63)+100+ci for k in ("proof_id","texture_id","previous_texture_id","plane_id","texture_rid","previous_texture_rid")})
            return v
        c["initial"] = [row() for _ in range(3)]
        for wi,(phase,count,measured) in enumerate((("warmup",8,False),("paused",32,True),("post_step_1",8,True),("post_step_2",8,True))):
            tick = max(0,wi-1)
            if wi>=2:
                c["steps"].append(dict(index=wi-1,before=copy.deepcopy(c["windows"][-1]["rows"][-1]),acknowledged=True,after_ack=row(tick,True,tick+1),original_sample=dict(tick=tick),new_upload_observed=True))
            w = dict(phase=phase,requested=count,measured=measured,complete=True,anchor=row(tick,True,tick+1),rows=[])
            for ri in range(count):
                item = row(tick,True,tick+1)
                item["index"] = ri
                if measured:
                    item.update(interval_usec=20000,previous_time_usec=timestamp,time_usec=timestamp+20000)
                    timestamp += 20000
                w["rows"].append(item)
            c["windows"].append(w)
        data["cohorts"].append(c)
    return data


def retained(data,**changes):
    log = (r.FOOTER+json.dumps(data,separators=(",",":"))+"\n").encode()
    process = dict(status="passed",natural_completion=True,returncode=0,timeout_seconds=1200,requires_display=True,timeout_kind=None,diagnostic_error=None,launch_error=None,capture_error=None,skip_messages=[],log_sha256=hashlib.sha256(log).hexdigest(),command=["godot-console.exe","--path","project","--rendering-driver","opengl3_angle","--script","res://tests/test_vapour_elision_abba_render.gd"])
    process.update(changes)
    return process,log


class ReaderControls(unittest.TestCase):
    def test_signed_identity_boundaries_and_valid_negative_fixture(self):
        for value in (-(1<<63),-9223371929111492737,-1,1,(1<<63)-1):
            self.assertEqual(r.identity64(value,"valid signed identity"),value)
        d=fixture(); p,l=retained(d)
        self.assertLess(d["cohorts"][0]["worker_id"],0)
        sample=d["cohorts"][0]["windows"][1]["rows"][0]
        self.assertTrue(all(sample[k]<0 for k in ("proof_id","texture_id","previous_texture_id","plane_id","texture_rid","previous_texture_rid")))
        self.assertLess(sample["trails"][0]["material_id"],0)
        self.assertTrue(r.validate(d,p,l,OVERLAY)["diagnostic_complete"])

    def test_invalid_identity_zero_bool_and_overflow(self):
        targets={
            "cohort host":lambda d,v:d["cohorts"][0].update(host_id=v),
            "cohort worker":lambda d,v:d["cohorts"][0].update(worker_id=v),
            "proof":lambda d,v:d["cohorts"][0]["initial"][0].update(proof_id=v),
            "texture":lambda d,v:d["cohorts"][0]["initial"][0].update(texture_id=v),
            "RID":lambda d,v:d["cohorts"][0]["initial"][0].update(texture_rid=v),
            "trail material":lambda d,v:d["cohorts"][0]["initial"][0]["trails"][0].update(material_id=v)}
        for name,mutate in targets.items():
            for value in (0,True,False,1<<63,-(1<<63)-1):
                with self.subTest(target=name,value=value):
                    d=fixture(); mutate(d,value); p,l=retained(d)
                    with self.assertRaises(r.Invalid): r.validate(d,p,l,OVERLAY)

    def test_complete_synthetic_population(self):
        d=fixture(); p,l=retained(d); result=r.validate(d,p,l,OVERLAY)
        self.assertTrue(result["diagnostic_complete"])
        self.assertEqual([result["arms"][a]["intervals"] for a in ("A","B")],[96,96])
        self.assertFalse(result["admission"])

    def test_population_identity_and_control_negatives(self):
        def sample(d): return d["cohorts"][0]["windows"][1]["rows"][0]
        mutations = {
            "missing cohort":lambda d:d["cohorts"].pop(),
            "wrong order":lambda d:d["order"].__setitem__(0,"B"),
            "reused host":lambda d:d["cohorts"][1].update(host_id=10),
            "reused worker":lambda d:d["cohorts"][1].update(worker_id=d["cohorts"][0]["worker_id"]),
            "missing window":lambda d:d["cohorts"][0]["windows"].pop(),
            "missing measured row":lambda d:d["cohorts"][0]["windows"][1]["rows"].pop(),
            "early A forcing":lambda d:d["cohorts"][0]["initial"][0].update(force_false=True),
            "A never forced":lambda d:sample(d).update(forced_false=0),
            "actual super false":lambda d:sample(d).update(super_false=1),
            "B history":lambda d:d["cohorts"][1]["windows"][1]["rows"][0].update(history_possible=True),
            "unknown context":lambda d:sample(d).update(classification="UNKNOWN"),
            "missing upload":lambda d:sample(d).pop("uploaded_tick"),
            "foreign generation":lambda d:sample(d).update(native_generation=4),
            "poisoned proof":lambda d:sample(d).update(poisoned=True),
            "foreign consumer":lambda d:sample(d)["trails"][0].update(world_texture_matches=False),
            "wrong strength":lambda d:sample(d).update(actual_strength=0),
            "unexpected tick":lambda d:sample(d).update(tick=20,snapshot_tick=20),
            "nonadvancing frame":lambda d:sample(d).update(rendered_frame=d["cohorts"][0]["windows"][1]["anchor"]["rendered_frame"]),
            "forged interval":lambda d:sample(d).update(interval_usec=1),
            "two-tick ACK":lambda d:d["cohorts"][0]["steps"][0]["after_ack"].update(tick=2,snapshot_tick=2),
            "no new publication":lambda d:d["cohorts"][0]["steps"][0]["before"].update(uploaded_render_serial=2,upload_record_serial=2),
            "cache changed":lambda d:sample(d).update(cache_active=False),
            "VSync changed":lambda d:d["cohorts"][0]["environment_after"].update(vsync_mode=1),
            "profile changed":lambda d:d["cohorts"][0]["environment_after"]["profiles"].update(TEMP="other"),
            "foreign shader":lambda d:d["cohorts"][0]["material_before"].update(shader_code_sha256="f"*64),
            "foreign native":lambda d:d.update(native_sha256="f"*64),
            "foreign source":lambda d:d.update(source="f"*40),
            "wrong overlay":lambda d:d.update(observer_sha256="f"*64),
            "no retirement":lambda d:d["cohorts"][0].update(natural_host_retirement=False),
            "partial window":lambda d:d["cohorts"][0].update(pending={"phase":"paused"}),
            "Mature credit":lambda d:d.update(original_mature_qualified=True)}
        for name,mutate in mutations.items():
            with self.subTest(name=name):
                d=fixture(); mutate(d); p,l=retained(d)
                with self.assertRaises((r.Invalid,KeyError,TypeError)): r.validate(d,p,l,OVERLAY)

    def test_original_process_cannot_be_replaced_by_footer(self):
        d=fixture()
        for changes in (dict(status="timeout"),dict(natural_completion=False),dict(returncode=1),dict(returncode=3221225477),dict(timeout_seconds=60),dict(timeout_kind="wall"),dict(diagnostic_error="lost"),dict(launch_error="lost"),dict(capture_error="lost"),dict(skip_messages=["skip"]),dict(requires_display=False)):
            with self.subTest(changes=changes):
                p,l=retained(d,**changes)
                with self.assertRaises(r.Invalid): r.validate(d,p,l,OVERLAY)

    def test_log_custody_and_terminal_footer_controls(self):
        d=fixture(); p,l=retained(d)
        with self.assertRaises(r.Invalid): r.validate(d,p,l+b"changed",OVERLAY)
        for changed in (l+l,b"no footer\n",l+b"MEGAFLORA_PERFORMANCE_APP_RESULT {}\n"):
            p["log_sha256"]=hashlib.sha256(changed).hexdigest()
            with self.assertRaises(r.Invalid): r.validate(d,p,changed,OVERLAY)
        altered=copy.deepcopy(d); altered["checks"]+=1; p,l=retained(altered)
        with self.assertRaises(r.Invalid): r.validate(d,p,l,OVERLAY)

    def test_strict_json_and_bounded_inputs(self):
        for raw in (b'{"x":1,"x":2}',b'{"x":NaN}',b'{"x":Infinity}',b'{"x":1e999}',b" "*(r.LIMIT+1)):
            with self.subTest(prefix=raw[:30]):
                with self.assertRaises((r.Invalid,ValueError)): r.strict_json(raw)

    def test_path_interface_retains_independent_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory); d=fixture(); p,l=retained(d)
            (root/"result.json").write_text(json.dumps(d),encoding="utf-8")
            (root/"process.json").write_text(json.dumps(p),encoding="utf-8")
            (root/"log.txt").write_bytes(l)
            self.assertTrue(r.analyze(root/"result.json",root/"process.json",root/"log.txt",OVERLAY)["diagnostic_complete"])
            (root/"result.json").unlink()
            result=r.analyze(root/"result.json",root/"process.json",root/"log.txt",OVERLAY)
            self.assertFalse(result["diagnostic_complete"]); self.assertTrue(result["issues"])
            self.assertEqual(p["status"],"passed")


if __name__=="__main__": unittest.main()
