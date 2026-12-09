import copy
import unittest

import run_mature_step_boundaries as observer


def sample(index=0, phase="mature-before-cut"):
    return {"schema":"cybersand.completion005.mature-step-boundary.v1",
            "source":observer.SOURCE,"observer_sha256":"a"*64,"original_fixture_sha256":"b"*64,
            "original_acceptance":False,"physical_acceptance":False,"index":index,"phase":phase,
            "original_step_ok":True,"before":{"tick":100,"simulation_generation":2},
            "after":{"tick":101,"native_tick":101,"simulation_generation":2,"step_pending":False,
                     "uploaded_generation":2,"uploaded_revision":7,"simulation_revision":7,"render_revision":7},
            "requested_usec":1000,"observed_usec":2000,"observer_read_usec":5}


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


if __name__ == "__main__": unittest.main()
