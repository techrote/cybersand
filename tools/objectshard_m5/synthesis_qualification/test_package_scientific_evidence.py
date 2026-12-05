"""The package retains physical FAIL while refusing stale or incomplete evidence."""
import copy
import unittest

from package_windows import verify_scientific_evidence, verify_compact_rest_evidence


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
        self.identity={'commit':'a'*40,'tree':'b'*40}
        self.qualification={'native_runtime_sha256':'c'*64,'rapier_runtime_sha256':'d'*64}
        self.report={
            'schema':'cybersand.m5.original-compact-rest-campaign.v1',
            'execution_complete':True,'evidence_reduction':'PASS','platform':'windows',
            'source':self.identity['commit'],'tree':self.identity['tree'],**self.qualification,
            'admission_count':65,'paired_case_count':15,'accepted':False,
            'owner_physical_acceptance':False,'original405_matched_executions':0,
            'original_405_fully_matched':'NOT_RUN','representation_equivalence':'INCONCLUSIVE_NO_TOLERANCE',
            'disposition':'EXPERIMENTAL_DRAFT_HOLD','physical_execution_disposition':'FAIL',
            'admission_dispositions':{'Prepared':15,'Refused':50},
            'refusal_reasons':{'unsupported original conditions':50}}

    def test_complete_failed_rest_evidence_is_preserved(self):
        result=verify_compact_rest_evidence(self.identity,self.qualification,self.report)
        self.assertEqual(result['physical_execution_disposition'],'FAIL')
        self.assertEqual(result['refusal_reasons'],self.report['refusal_reasons'])
        self.assertEqual(result['original405_matched_executions'],0)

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
