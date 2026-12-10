"""Adverse controls for fixed-work, history, source and raw-byte custody."""
import copy
import hashlib
from pathlib import Path
import tempfile
import unittest

import read_fixed_steps as reader


def state(tick, time=0):
    return {"image_sha256":"a"*64,"current_sha256":"a"*64,"previous_sha256":"a"*64,
            "step_pending":False,"generation":3,"uploaded_generation":3,
            "simulation_revision":tick,"render_revision":tick,"uploaded_revision":tick,
            "tick":tick,"step_serial":tick,"render_serial":tick,"uploaded_serial":tick,"time_usec":time}


def tape():
    block = {"first":state(0),"last":state(32),"steps":32,"recipe_sha256":"b"*64}
    for position,tick in (("first",0),("last",32)):
        block[position+"_boundary"] = {"tick":tick,"generation":3,"revision":tick}
        block[position+"_physical"] = {"completed_tick":tick,"world_generation":3,"mutation_generation":tick,
                                       "physical_hash":("c" if tick == 0 else "d")*16}
    rows = []
    for index in range(32):
        requested = 1000+index*10000
        before = {"tick":index,"generation":3,"image_current":True,"time_usec":requested-5,"process_frame":index}
        after = {"tick":index+1,"generation":3,"image_current":True,"time_usec":requested+105,"process_frame":index+1,
                 "uploaded_serial":index+1,"render_serial":index+1,"revision":index+1,
                 "native_started_usec":requested+10,"native_completed_usec":requested+20,"worker_handoff_usec":requested+30,
                 "memory_static_bytes":1000, "publication":{}, **dict.fromkeys(reader.WORK,0), **dict.fromkeys(reader.TIMERS,0.01)}
        rows.append({"index":index,"before":before,"after":after,"requested_usec":requested,"observed_usec":requested+100,
                     "elapsed_usec":100,"acknowledged_images":state(index+1,requested+106),
                     "frames":[{"time_usec":requested+80,"interval_usec":80,"last_main_process_usec":2,
                                "last_material_consume_usec":1,"last_shader_update_usec":1}]})
    return block, rows


class FixedStepTests(unittest.TestCase):
    def test_complete_native_and_both_history_tape(self):
        block, rows = tape(); record = reader.block_record(block,rows,2)
        self.assertEqual(len(record["images"]),34)
        self.assertEqual(len(record["work"]),32)
        self.assertEqual(reader.compare_population([record,copy.deepcopy(record)],True),[])
        for row in record["timers"]:
            self.assertAlmostEqual(row["request_to_native_start_ms"]+row["native_call_wall_ms"]+row["native_end_to_observation_ms"],row["acknowledgement_ms"])
            self.assertAlmostEqual(row["native_end_to_worker_handoff_ms"]+row["worker_handoff_to_observation_ms"],row["native_end_to_observation_ms"])
            self.assertAlmostEqual(row["native_call_wall_ms"]+row["outside_native_bracket_ms"],row["acknowledgement_ms"])

    def test_unchanged_image_does_not_excuse_wrong_previous_history(self):
        block, rows = tape(); a = reader.block_record(block,rows,2); b = copy.deepcopy(a)
        for position in (0,9,-1):
            changed = copy.deepcopy(b); changed["images"][position][2] = "f"*64
            with self.subTest(position=position):
                self.assertEqual(reader.compare_population([a,changed],True),["UNMATCHED_HISTORY"])
        self.assertIn("MISSING_PER_STEP_IMAGE_TAPE",reader.compare_population([a,a],False))

    def test_each_native_counter_and_physical_endpoint_matters(self):
        block,rows=tape(); original=reader.block_record(block,rows,2)
        for counter in reader.WORK:
            changed=copy.deepcopy(original);changed["work"][17][counter]+=1
            with self.subTest(counter=counter):
                self.assertIn("UNMATCHED_NATIVE_WORK",reader.compare_population([original,changed],True))
        for key in ("first_physical_hash","last_physical_hash","recipe_sha256"):
            changed=copy.deepcopy(original);changed[key]="e"*len(changed[key])
            with self.subTest(key=key): self.assertTrue(reader.compare_population([original,changed],True))

    def test_missing_duplicate_or_reordered_step_fails(self):
        for change in ("missing","duplicate","reordered"):
            block,rows=tape()
            if change == "missing": rows.pop(17)
            elif change == "duplicate": rows[17]=copy.deepcopy(rows[16])
            else: rows[16],rows[17]=rows[17],rows[16]
            with self.subTest(change=change),self.assertRaises(ValueError): reader.block_record(block,rows,2)

    def test_generation_tick_and_acknowledgement_authority_fails_closed(self):
        for change in ("tick","generation","pending","revision","uploaded_serial","witness_serial","time","fence","image"):
            block,rows=tape();r=rows[17]
            if change == "tick": r["after"]["tick"]+=1
            elif change == "generation": r["after"]["generation"]+=1
            elif change == "pending": r["acknowledged_images"]["step_pending"]=True
            elif change == "revision": r["acknowledged_images"]["uploaded_revision"]-=1
            elif change == "uploaded_serial": r["after"]["uploaded_serial"]-=1
            elif change == "witness_serial": r["acknowledged_images"]["uploaded_serial"]-=1
            elif change == "time": r["after"]["worker_handoff_usec"]=r["observed_usec"]+1
            elif change == "fence": block["last_physical"]["completed_tick"]-=1
            else: r["acknowledged_images"]["current_sha256"]="f"*64
            with self.subTest(change=change),self.assertRaises(ValueError): reader.block_record(block,rows,2)

    def test_frame_population_and_unrecorded_image_fail(self):
        for change in ("frame","interval","missing_images"):
            block,rows=tape()
            if change == "frame": rows[0]["frames"]=[]
            elif change == "interval": rows[0]["frames"][0]["interval_usec"]+=1
            else: rows[0].pop("acknowledged_images")
            with self.subTest(change=change),self.assertRaises(ValueError): reader.block_record(block,rows,2)

    def test_raw_history_bytes_paths_and_unique_identity(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);raw=bytes(512*512);digest=hashlib.sha256(raw).hexdigest();path=root/"frame.bin";path.write_bytes(raw)
            entry={"file":"frame.bin","size":[512,512],"logical_format":2,"bytes":len(raw),"sha256":digest}
            seen=set();reader.readback(root,entry,digest,"sparse",seen)
            with self.assertRaises(ValueError):reader.readback(root,entry,digest,"sparse",seen)
            for name in ("../frame.bin","/frame.bin","C:frame.bin"):
                changed=dict(entry,file=name)
                with self.subTest(name=name),self.assertRaises(ValueError):reader.readback(root,changed,digest,"sparse",set())
            path.write_bytes(raw[:-1]+b"\x01")
            with self.assertRaises(ValueError):reader.readback(root,entry,digest,"sparse",set())

    def test_nonfinite_or_boolean_measurements_refused(self):
        for value in (float("nan"),float("inf"),True,-1):
            with self.subTest(value=value),self.assertRaises(ValueError):reader.stats([value])

    def test_procfs_counter_rollback_not_negative_cost(self):
        before={"user_cpu_ticks":20,"system_cpu_ticks":5,"resident_pages":1,"virtual_bytes":4096}
        after=dict(before,user_cpu_ticks=19)
        with self.assertRaises(ValueError):reader.resources(before,after,{"CLK_TCK":100,"PAGE_SIZE":4096})

    def test_source_comparison_requires_four_complete_ordered_raw_arms(self):
        for reports in ([],[{"source_arm":"B","status":"SOURCE_ARM_ONLY"}]*4):
            with self.subTest(reports=reports),self.assertRaises(ValueError):reader.source_comparison(reports,"same session")


if __name__ == "__main__":
    unittest.main()
