import copy
import tempfile
import unittest
from pathlib import Path
import numpy as np
import emission_fixedwork_readback_v2 as reader

SOURCE="c"*40
SCRIPT="a"*64
FIXTURE="b"*64

def population():
    rows=[]
    for phase_no,phase in enumerate(reader.PHASES):
        for index in range(257):
            tick=100+phase_no*1000+index
            arm=index//64 in (1,2)
            state={"tick":tick,"native_tick":tick,"generation":3,"simulation_revision":7,
                "render_revision":7,"uploaded_revision":7,"uploaded_generation":3,"step_pending":False,
                "visited_cells":0,"scheduled_jobs":0,"eligible_cores":0,"moves":0,"native_ms":.02,
                "process_frame":tick,"rendered_frame":tick,"domain_active":True,"absent_families":7,
                "owner_supported":True,"requested":arm,"target_mode":0 if arm else 4,
                "reuse":{"active":arm,"pending_draw":False,"guarded_reuses":index}}
            after=copy.deepcopy(state)
            for key in ("tick","native_tick","process_frame","rendered_frame"):after[key]+=1
            after["reuse"]["guarded_reuses"]+=1
            rows.append({"schema":"cybersand.completion005.emission-fixedwork-step.v1","source":SOURCE,
                "observer_sha256":SCRIPT,"original_fixture_sha256":FIXTURE,"index":len(rows),
                "phase_index":index,"phase":phase,"reuse_arm":arm,"block":index//64,
                "before":state,"after":after,"requested_usec":tick*1000,"observed_usec":tick*1000+700,
                "arm_transition_usec":0,"original_step_ok":True,"original_acceptance":False,"physical_acceptance":False})
    return rows

def captures(directory,steps):
    result=[]
    raw=np.asarray([.1,.2,.3,1,.4,.5,.6,1],dtype="<f2").tobytes()
    pixels=b'\x00\x01\x02\x03';(directory/'input.bin').write_bytes(pixels)
    input_info={"file":"input.bin","sha256":reader.digest(pixels),"bytes":4,"size":[2,1],"format":3}
    program=bytes(8192);(directory/'program.bin').write_bytes(program)
    program_info={"file":"program.bin","sha256":reader.digest(program),"bytes":8192,"size":[4,256],"format":15,"instance":3,"rid":4}
    uniforms=dict.fromkeys(reader.UNIFORMS,None)
    uniforms["world_texture"]={**input_info,"instance":1,"rid":2}
    uniforms["material_program_lut"]=program_info
    for phase in reader.PHASES:
        for index in (0,64,128,192,256,257):
            step=next(s for s in steps if s["phase"]==phase and s["phase_index"]==(index-1 if index else 0))
            name=phase+str(index)+".rgba";(directory/name).write_bytes(raw)
            result.append({"schema":"cybersand.completion005.emission-fixedwork-capture.v1","phase":phase,"boundary":index,
                "source":SOURCE,"observer_sha256":SCRIPT,"raw":name,"bytes":len(raw),"raw_sha256":reader.digest(raw),
                "format":15,"size":[2,1],"current_sha256":input_info["sha256"],"previous_sha256":input_info["sha256"],
                "current_input":copy.deepcopy(input_info),"previous_input":copy.deepcopy(input_info),
                "palette_shader_sha256":"f"*64,"emission_shader_sha256":"35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d",
                "uniforms":copy.deepcopy(uniforms),"viewport_id":1,"viewport_rid":2,
                "state":copy.deepcopy(step["after" if index else "before"]),"capture_usec":1,
                "original_acceptance":False,"physical_acceptance":False})
    return result

class FixedWork(unittest.TestCase):
    def validate(self,rows):return reader.validate_observations(rows,SCRIPT,FIXTURE,True,SOURCE)

    def test_original514_rows_and_eight_balanced_blocks(self):
        result=self.validate(population());self.assertEqual(len(result["blocks"]),8)
        self.assertFalse(result["original_acceptance"])

    def test_missing_duplicate_phase_source_and_scope(self):
        for key,value in (("phase","mature-after-cut"),("index",1),("source","foreign"),
                          ("original_fixture_sha256","foreign"),("physical_acceptance",True),("reuse_arm",True)):
            rows=population();rows[0][key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):self.validate(rows)
        with self.assertRaises(ValueError):self.validate(population()[:-1])

    def test_hidden_native_tick_gap_rejected(self):
        rows=population()
        for row in rows[20:257]:
            for state in (row["before"],row["after"]):
                state["tick"]+=1;state["native_tick"]+=1
        with self.assertRaises(ValueError):self.validate(rows)

    def test_premature_or_foreign_image_ack_and_reduced_work_rejected(self):
        for key,value in (("tick",102),("native_tick",100),("uploaded_revision",6),("generation",4),
                          ("step_pending",True),("scheduled_jobs",1),("rendered_frame",100)):
            rows=population();rows[0]["after"][key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):self.validate(rows)

    def test_omitted_literal_draw_or_missing_reuse_hit_rejected(self):
        rows=population();rows[0]["after"]["target_mode"]=0
        with self.assertRaises(ValueError):self.validate(rows)
        rows=population();rows[65]["after"]["reuse"]["guarded_reuses"]=65
        with self.assertRaises(ValueError):self.validate(rows)

    def test_nonfinite_or_negative_native_time_rejected(self):
        for value in (float("nan"),float("inf"),-.01,True):
            rows=population();rows[0]["after"]["native_ms"]=value
            with self.subTest(value=value),self.assertRaises(ValueError):self.validate(rows)

    def test_raw_exact_captures_and_identity_mutations(self):
        steps=population()
        with tempfile.TemporaryDirectory() as tmp:
            directory=Path(tmp);rows=captures(directory,steps)
            def validate(x):return reader.validate_captures(x,directory,SCRIPT,SOURCE,True,steps)
            self.assertEqual(validate(rows)["captures"],12)
            for key,value in (("current_sha256","foreign"),("previous_sha256","foreign"),
                              ("uniforms",{}),("raw_sha256","f"*64),("format",0),("size","(2,1)")):
                changed=copy.deepcopy(rows);changed[1][key]=value
                with self.subTest(key=key),self.assertRaises(ValueError):validate(changed)
            stale=copy.deepcopy(rows)
            for row in stale:row["state"]["tick"]+=1;row["state"]["native_tick"]+=1
            with self.assertRaises(ValueError):validate(stale)
            with self.assertRaises(ValueError):validate(rows[:-1])
            for missing in ("current_sha256","previous_sha256","uniforms","palette_shader_sha256","viewport_id","viewport_rid"):
                absent=copy.deepcopy(rows)
                for row in absent:del row[missing]
                with self.subTest(missing=missing),self.assertRaises(ValueError):validate(absent)

    def test_finite_hdr_is_required_even_with_matching_hashes(self):
        steps=population()
        with tempfile.TemporaryDirectory() as tmp:
            directory=Path(tmp);rows=captures(directory,steps)
            raw=np.asarray([float("nan")]*8,dtype="<f2").tobytes()
            for row in rows:
                (directory/row["raw"]).write_bytes(raw);row["raw_sha256"]=reader.digest(raw)
            with self.assertRaises(ValueError):reader.validate_captures(rows,directory,SCRIPT,SOURCE,True,steps)

    def test_zero_capture_population_never_claims_equivalence(self):
        with tempfile.TemporaryDirectory() as tmp:
            value=reader.validate_captures([],Path(tmp),SCRIPT,SOURCE,False,population())
            self.assertEqual(value["status"],"NOT_ESTABLISHED")
            self.assertEqual(value["captures"],0)
            self.assertEqual(value["required_captures"],12)
            self.assertEqual(value["missing_capture_count"],12)
            self.assertEqual(len(value["missing_captures"]),12)
            self.assertFalse(value["byte_exact_hdr"])
            self.assertFalse(value["complete_inputs_equal_within_each_rest"])
            with self.assertRaises(ValueError):
                reader.validate_captures([],Path(tmp),SCRIPT,SOURCE,True,population())

    def test_every_partial_capture_population_is_not_established(self):
        steps=population()
        with tempfile.TemporaryDirectory() as tmp:
            directory=Path(tmp);rows=captures(directory,steps)
            for count in range(1,12):
                for subset in (rows[:count],rows[-count:]):
                    with self.subTest(count=count,first=subset[0]["phase"]):
                        value=reader.validate_captures(subset,directory,SCRIPT,SOURCE,False,steps)
                        self.assertEqual(value["status"],"NOT_ESTABLISHED")
                        self.assertEqual(value["missing_capture_count"],12-count)
                        self.assertEqual(len(value["missing_captures"]),12-count)
                        self.assertFalse(value["byte_exact_hdr"])
                        self.assertFalse(value["complete_inputs_equal_within_each_rest"])
                        with self.assertRaises(ValueError):
                            reader.validate_captures(subset,directory,SCRIPT,SOURCE,True,steps)
            for complete in (False,True):
                value=reader.validate_captures(rows,directory,SCRIPT,SOURCE,complete,steps)
                self.assertEqual(value["status"],"PASS")
                self.assertEqual(value["missing_capture_count"],0)
                self.assertTrue(value["byte_exact_hdr"])
                self.assertTrue(value["complete_inputs_equal_within_each_rest"])

if __name__=="__main__":unittest.main()
