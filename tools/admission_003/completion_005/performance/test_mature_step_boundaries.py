import copy
import unittest

import run_mature_step_boundaries as observer


def sample(index=0, phase="mature-before-cut"):
    row = {"schema":"cybersand.completion005.mature-step-boundary.v1",
            "source":observer.SOURCE,"observer_sha256":"a"*64,"original_fixture_sha256":"b"*64,
            "original_acceptance":False,"physical_acceptance":False,"index":index,"phase":phase,
            "original_step_ok":True,"before":{"tick":100,"simulation_generation":2},
            "after":{"tick":101,"native_tick":101,"simulation_generation":2,"step_pending":False,
                     "uploaded_generation":2,"uploaded_revision":7,"simulation_revision":7,"render_revision":7},
            "requested_usec":1000,"observed_usec":2000,"observer_read_usec":5}
    for offset, key in enumerate(("before", "after")):
        row[key].update({"palette_domain_owner_supported":True,"palette_domain_active":True,
            "palette_domain_absent_families":7,"physics_frame":10+offset,
            "physics_script_loop":{"callbacks":10+offset,"total_script_usec":50+offset,"same_frame":True,
                "started_physics_frame":10+offset,"completed_physics_frame":10+offset},
            "physics_priority_proof":{"supported_at_boundary":True,"separate_process_groups":[],"thread":1,"main_thread":1},
            "material_publication":{"backend":"full","full_image_slots":2,"image_patch_usec":1,
                "content_cache_usec":2,"backend_submit_usec":3,"palette_material_domain":{"active":True,
                "absent_families":7,"classification_usec":1,"classified_bytes":2048,"publication_count":4,
                "retained_publications":2,"region_capture_usec":0}},
            "viewports":[{"last_draw_cpu_ms":0.0,"last_draw_gpu_ms":0.0} for _ in range(2)]})
    return row


class Boundaries(unittest.TestCase):
    def check_rows(self, rows, complete=False):
        return observer.validate_observations(rows,"a"*64,"b"*64,complete)

    def test_partial_observation_does_not_claim_acceptance(self):
        result = self.check_rows([sample()])
        self.assertFalse(result["original_acceptance"])
        self.assertFalse(result["physical_acceptance"])

    def test_complete_original_rest_counts(self):
        rows=[sample(i,"mature-before-cut" if i<257 else "mature-after-cut") for i in range(514)]
        self.assertEqual(self.check_rows(rows,True)["observations"],514)
        with self.assertRaises(ValueError): self.check_rows(rows[:-1],True)

    def test_wrong_identity_and_duplicate_refused(self):
        for key in ("source","observer_sha256","original_fixture_sha256","schema"):
            row=sample();row[key]="foreign"
            with self.subTest(key=key), self.assertRaises(ValueError): self.check_rows([row])
        with self.assertRaises(ValueError): self.check_rows([sample(),sample()])

    def test_wrong_tick_generation_and_pending_refused(self):
        for key,value in (("tick",102),("native_tick",100),("simulation_generation",3),("step_pending",True)):
            row=sample();row["after"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError): self.check_rows([row])

    def test_early_or_foreign_image_ack_refused(self):
        for key,value in (("uploaded_generation",1),("uploaded_revision",6),("render_revision",6)):
            row=sample();row["after"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError): self.check_rows([row])

    def test_clock_scope_phase_and_capacity_refused(self):
        for key,value in (("observed_usec",999),("observer_read_usec",-1),("original_acceptance",True),
                          ("physical_acceptance",True),("phase","invented")):
            row=sample();row[key]=value
            with self.subTest(key=key), self.assertRaises(ValueError): self.check_rows([row])
        with self.assertRaises(ValueError): self.check_rows([sample(i) for i in range(4611)])

    def test_failed_original_step_is_retained_as_adverse(self):
        row=sample();row["original_step_ok"]=False;row["after"]["tick"]=100
        self.assertEqual(self.check_rows([row])["observations"],1)
        self.assertFalse(row["original_step_ok"])

    def test_foreign_domain_and_unsupported_physics_refused(self):
        for key,value in (("palette_domain_owner_supported",False),("palette_domain_active",False),
                          ("palette_domain_absent_families",31)):
            row=sample();row["after"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError):self.check_rows([row])
        for key,value in (("supported_at_boundary",False),("thread",2)):
            row=sample();row["after"]["physics_priority_proof"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError):self.check_rows([row])

    def test_separate_main_or_subthread_process_group_refused(self):
        for group in (1, 2):
            row=sample();row["after"]["physics_priority_proof"]["separate_process_groups"]=[{"path":"/root/separate", "thread_group":group}]
            with self.subTest(group=group), self.assertRaises(ValueError):self.check_rows([row])
        row=sample();del row["after"]["physics_priority_proof"]["separate_process_groups"]
        with self.assertRaises(ValueError):self.check_rows([row])

    def test_physics_population_and_frame_clock_refused(self):
        for key,value in (("callbacks",12),("total_script_usec",49),("same_frame",False),
                          ("completed_physics_frame",99)):
            row=sample();row["after"]["physics_script_loop"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError):self.check_rows([row])

    def test_invalid_engine_timestamps_refused_but_zero_is_retained(self):
        self.check_rows([sample()])
        for value in (-1,float("nan"),float("inf"),True,"0"):
            row=sample();row["after"]["viewports"][0]["last_draw_gpu_ms"]=value
            with self.subTest(value=value), self.assertRaises(ValueError):self.check_rows([row])
        row=sample();row["after"]["viewports"].pop()
        with self.assertRaises(ValueError):self.check_rows([row])

    def test_missing_or_invalid_publication_phase_refused(self):
        for key in ("image_patch_usec", "content_cache_usec", "backend_submit_usec"):
            for value in (None, -1, True, float("nan"), float("inf"), "0"):
                row=sample();row["after"]["material_publication"][key]=value
                with self.subTest(key=key,value=value), self.assertRaises(ValueError):self.check_rows([row])
        for key in ("classification_usec", "classified_bytes", "publication_count", "retained_publications", "region_capture_usec"):
            row=sample();del row["after"]["material_publication"]["palette_material_domain"][key]
            with self.subTest(key=key), self.assertRaises(ValueError):self.check_rows([row])
        for key, value in (("backend", "blit"), ("full_image_slots", 3)):
            row=sample();row["after"]["material_publication"][key]=value
            with self.subTest(key=key), self.assertRaises(ValueError):self.check_rows([row])
        row=sample();del row["after"]["material_publication"]
        with self.assertRaises(ValueError):self.check_rows([row])


if __name__ == "__main__": unittest.main()
