#!/usr/bin/env python3
"""Negative controls for diagnostic phase evidence admission."""
import copy
import unittest

import run_phase_cost as phase


class PhaseEvidenceControls(unittest.TestCase):
    def setUp(self):
        self.result = {'phase_cost_schema':'cybersand.rapier-production.phase-cost.v1',
            'config':{'steps':2,'warmup':60,'observe_every':1},'phase_cost_samples':[
                {'tick':61+i,'instrumented':True,'names':phase.PHASES,
                 'usec':[24,16,0,30,10,40,2,15,12,20],'calls':[2,1,0,1,1,1,1,1,1,1]} for i in range(2)]}

    def test_complete_nested_evidence_is_not_an_additive_total(self):
        result=phase.inspect_phases(self.result,True)
        self.assertFalse(result['additive_phase_total_valid'])
        self.assertEqual(result['phase_calls']['membership'],4)

    def test_missing_completed_sample_is_refused(self):
        self.result['phase_cost_samples'].pop()
        with self.assertRaisesRegex(ValueError,'Incomplete phase-cost'):
            phase.inspect_phases(self.result,True)

    def test_bypassed_membership_wrapper_is_refused(self):
        self.result['phase_cost_samples'][0]['calls'][0]=1
        with self.assertRaisesRegex(ValueError,'phase invocation'):
            phase.inspect_phases(self.result,True)

    def test_uninstrumented_result_cannot_claim_internal_costs(self):
        result=copy.deepcopy(self.result)
        for row in result['phase_cost_samples']:row['instrumented']=False
        with self.assertRaisesRegex(ValueError,'Uninstrumented phase claim'):
            phase.inspect_phases(result,False)

    def test_unobserved_step_cannot_claim_materialization(self):
        self.result['config']['observe_every']=0
        with self.assertRaisesRegex(ValueError,'phase invocation'):
            phase.inspect_phases(self.result,True)


if __name__=='__main__':unittest.main()
