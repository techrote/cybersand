"""The package retains physical FAIL while refusing stale or incomplete evidence."""
import copy
import hashlib
import json
from pathlib import Path
import unittest

from package_windows import (verify_scientific_evidence, verify_compact_rest_evidence,
                             verify_current_compact_rest_contract)


class ScientificPackageEvidence(unittest.TestCase):
    def setUp(self):
        self.identity={'commit':'a'*40,'tree':'b'*40}
        self.qualification={'native_runtime_sha256':'c'*64,'rapier_runtime_sha256':'d'*64}
        self.reports={}
        for name,count in [('original-motion',60),('original-native',65)]:
            self.reports[name]={
                'schema':'cybersand.m5.'+name+'-campaign.v1',
                'execution_complete':True,'evidence_reduction':'PASS','platform':'windows',
                'source':self.identity['commit'],'tree':self.identity['tree'],
                **self.qualification,'partial_original_ids':count,
                'accepted':False,'owner_physical_acceptance':False,
                'original_405_fully_matched':'NOT_RUN','representation_equivalence':'INCONCLUSIVE',
                'disposition':'EXPERIMENTAL_DRAFT_HOLD','physical_execution_disposition':'FAIL'}
        self.reports['original-native'].update(actual_trajectories=130,actual_native_intervals=15600,
            material_custody='PASS',occupancy_qualification='FAIL',
            physical_predicate_failures=[{'case_id':'original protected overlap retained'}])
        self.reports['original-motion']['physical_failures']=[{'case_id':'original motion refusal retained'}]

    def test_physical_failures_survive_complete_evidence(self):
        result=verify_scientific_evidence(self.identity,self.qualification,self.reports)
        self.assertEqual(result['original-motion']['physical_execution_disposition'],'FAIL')
        self.assertEqual(result['original-native']['occupancy_qualification'],'FAIL')
        self.assertEqual(result['original-native']['physical_predicate_failures'],
                         self.reports['original-native']['physical_predicate_failures'])

    def test_stale_incomplete_or_promoted_evidence_is_refused(self):
        mutations={'source':'e'*40,'tree':'e'*40,'platform':'linux',
            'native_runtime_sha256':'e'*64,'rapier_runtime_sha256':'e'*64,
            'partial_original_ids':1,'execution_complete':False,'evidence_reduction':'FAIL',
            'accepted':True,'owner_physical_acceptance':True,'original_405_fully_matched':'PASS',
            'representation_equivalence':'PASS','disposition':'READY'}
        for name in self.reports:
            for key,value in mutations.items():
                with self.subTest(report=name,field=key):
                    changed=copy.deepcopy(self.reports);changed[name][key]=value
                    with self.assertRaises(ValueError):
                        verify_scientific_evidence(self.identity,self.qualification,changed)
        for key,value in [('actual_trajectories',129),('actual_native_intervals',15599),('material_custody','FAIL')]:
            with self.subTest(field=key):
                changed=copy.deepcopy(self.reports);changed['original-native'][key]=value
                with self.assertRaises(ValueError):
                    verify_scientific_evidence(self.identity,self.qualification,changed)

    def test_missing_report_is_refused(self):
        del self.reports['original-native']
        with self.assertRaises(ValueError):
            verify_scientific_evidence(self.identity,self.qualification,self.reports)


class RecoveredRestPackageEvidence(unittest.TestCase):
    def setUp(self):
        fixtures=Path(__file__).with_name('fixtures')
        self.raw=(fixtures/'r2-windows-original-compact-rest.json').read_bytes()
        self.report=json.loads(self.raw)
        self.provenance=json.loads((fixtures/'r2-windows-original-compact-rest-provenance.json').read_text())
        self.identity=self.provenance['identity']
        self.qualification=self.provenance['qualification']

    def test_actual_completed_rest_evidence_retains_hold(self):
        # This is the actual R2 producer report that the former package guard
        # refused. Normalise only repository checkout line endings for hashing.
        self.assertEqual(hashlib.sha256(self.raw.replace(b'\r\n',b'\n')).hexdigest(),
                         self.provenance['report_normalized_sha256'])
        result=verify_compact_rest_evidence(self.identity,self.qualification,self.report)
        self.assertEqual(result['physical_execution_disposition'],'COMPLETED')
        self.assertEqual(result['refusal_reasons'],self.report['refusal_reasons'])
        self.assertEqual(result['original405_matched_executions'],0)
        self.assertEqual(result['representation_equivalence'],'INCONCLUSIVE_NO_TOLERANCE')
        self.assertIs(self.report['accepted'],False)
        self.assertIs(self.report['owner_physical_acceptance'],False)

    def test_execution_completion_cannot_be_replaced_by_acceptance_enum(self):
        for invalid in ('PASS','FAIL',None):
            with self.subTest(invalid=invalid):
                changed=copy.deepcopy(self.report)
                changed['physical_execution_disposition']=invalid
                with self.assertRaises(ValueError):
                    verify_compact_rest_evidence(self.identity,self.qualification,changed)

    def test_current_assembly_requires_its_exact_admission_contract(self):
        # Contract-only controls, without inventing a Windows execution report.
        from original_compact_rest_inputs import inputs
        current={'admission_contract':inputs()['admission_contract']}
        verify_current_compact_rest_contract(current)
        wrong_case=copy.deepcopy(current)
        wrong_case['admission_contract']['additional_prepare_cancel_cases'][0]['case_id']='M5-v1-0006-1-single-43-rest'
        promoted=copy.deepcopy(current)
        promoted['admission_contract']['physical_acceptance']=True
        for invalid in ({},wrong_case,promoted):
            with self.subTest(invalid=invalid):
                with self.assertRaises(ValueError):
                    verify_current_compact_rest_contract(invalid)

    def test_stale_population_and_promotion_are_refused(self):
        mutations={'schema':'other','execution_complete':False,'evidence_reduction':'FAIL',
            'platform':'linux','source':'e'*40,'tree':'e'*40,'native_runtime_sha256':'e'*64,
            'rapier_runtime_sha256':'e'*64,'admission_count':64,'paired_case_count':14,
            'accepted':True,'owner_physical_acceptance':True,'original405_matched_executions':15,
            'original_405_fully_matched':'PASS','representation_equivalence':'PASS',
            'disposition':'READY','physical_execution_disposition':'NOT_RUN'}
        for key,value in mutations.items():
            with self.subTest(field=key):
                changed=copy.deepcopy(self.report);changed[key]=value
                with self.assertRaises(ValueError):
                    verify_compact_rest_evidence(self.identity,self.qualification,changed)


if __name__=='__main__':
    unittest.main()
