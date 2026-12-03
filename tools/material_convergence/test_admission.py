"""Adversarial source, attempt and execution-boundary tests for admission."""
from copy import deepcopy
from pathlib import Path
import re
import unittest
import admission
SOURCE = 'a' * 40


def snapshot(gate=None, source=SOURCE, attempt=1):
    gate = gate or admission.GATES[0]
    artifacts = [{'id': 100+i, 'name': f'{admission.PREFIX}{name}-{source}-7-{attempt}',
                  'size_in_bytes': 99, 'expired': False, 'digest': 'sha256:'+'c'*64,
                  'workflow_run': {'id': 7, 'head_sha': source}}
                 for i, name in enumerate(gate.artifacts)]
    job = {'id': 9, 'name': gate.job, 'run_id': 7, 'run_attempt': attempt,
           'head_sha': source, 'status': 'completed', 'conclusion': 'success',
           'steps': [{'name': n, 'status': 'completed', 'conclusion': 'success'} for n in gate.steps]}
    return {'observed_at': '2026-12-02T22:35:35Z',
            'run': {'id': 7, 'run_attempt': attempt, 'head_sha': source},
            'jobs_endpoint': f'/repos/techrote/cybersand/actions/runs/7/attempts/{attempt}/jobs',
            'jobs': {'total_count': 1, 'jobs': [job]},
            'artifacts': {'total_count': len(artifacts), 'artifacts': artifacts}}


class Admission(unittest.TestCase):
    def test_required_gates_match_actual_workflow_jobs_steps_and_uploads(self):
        workflow = (Path(__file__).resolve().parents[2] /
                    '.github/workflows/megaflora-performance-001.yml').read_text()
        blocks = re.findall(r'(?ms)^  [\w-]+:\n.*?(?=^  [\w-]+:\n|\Z)', workflow)
        for gate in admission.GATES:
            candidates = blocks
            if gate.key.startswith('matched-'):
                case = gate.key.removeprefix('matched-')
                candidates = [block.replace('${{ matrix.case }}', case) for block in blocks
                              if re.search(r'(?m)^          - ' + re.escape(case) + '$', block)]
            matches = [block for block in candidates
                       if re.search(r'(?m)^    name: ' + re.escape(gate.job) + '$', block)]
            with self.subTest(gate=gate.key):
                self.assertEqual(len(matches), 1, 'Missing or ambiguous actual job: ' + gate.job)
                block = matches[0]
                for name in gate.steps:
                    self.assertEqual(len(re.findall(r'(?m)^      - name: ' + re.escape(name) + '$', block)), 1)
                uploads = [step for step in re.split(r'(?m)(?=^      - )', block)
                           if 'uses: actions/upload-artifact@' in step]
                for kind in gate.artifacts:
                    prefix = '          name: ' + admission.PREFIX + kind + '-${{ github.sha }}-'
                    self.assertEqual(sum(prefix in step for step in uploads), 1,
                                     'Missing or ambiguous producer upload: ' + kind)

    def observe(self, data, gate=None):
        return admission.observation(data, gate or admission.GATES[0], data['jobs']['jobs'][0])

    def test_success_requires_source_steps_and_evidence(self):
        for gate in admission.GATES:
            with self.subTest(gate=gate.key):
                self.assertEqual('passed', self.observe(snapshot(gate), gate)['status'])

    def test_current_thirteen_scenes_cannot_substitute_for_original_ten(self):
        by_key = {gate.key: gate for gate in admission.GATES}
        for platform in ('linux', 'windows'):
            current = by_key[platform + '-application']
            original = by_key[platform + '-legacy-application']
            register = admission.build_register(SOURCE, [snapshot(current)])
            rows = {row['id']: row for row in register['requirements']}
            self.assertEqual('passed', rows[current.key]['status'])
            self.assertEqual('incomplete', rows[original.key]['status'])
            self.assertTrue(rows[original.key]['required_for_hosted_admission'])
            self.assertFalse(register['hosted_execution_gates_passed'])
            substituted = snapshot(original)
            substituted['artifacts']['artifacts'][0]['name'] = snapshot(current)['artifacts']['artifacts'][0]['name']
            self.assertEqual('invalid', self.observe(substituted, original)['status'])

    def test_unsuccessful_work_never_passes(self):
        for conclusion, status in (('failure','failed'),('timed_out','failed'),('skipped','skipped'),
                                   ('cancelled','incomplete'),('neutral','incomplete'),(None,'incomplete')):
            data=snapshot(); data['jobs']['jobs'][0]['conclusion']=conclusion
            self.assertEqual(status,self.observe(data)['status'])
        data=snapshot(); data['jobs']['jobs'][0]['status']='in_progress'
        self.assertEqual('incomplete',self.observe(data)['status'])

    def test_unknown_conclusion_is_invalid(self):
        data=snapshot(); data['jobs']['jobs'][0]['conclusion']='looks-good'
        self.assertEqual('invalid',self.observe(data)['status'])

    def test_green_job_with_skipped_execution_is_invalid(self):
        data=snapshot(); data['jobs']['jobs'][0]['steps'][0]['conclusion']='skipped'
        self.assertEqual('invalid',self.observe(data)['status'])

    def test_missing_and_duplicate_required_steps_are_invalid(self):
        for steps in ([],snapshot()['jobs']['jobs'][0]['steps']*2):
            data=snapshot(); data['jobs']['jobs'][0]['steps']=steps
            self.assertEqual('invalid',self.observe(data)['status'])

    def test_job_source_run_or_attempt_mismatch_is_invalid(self):
        for key,value in (('head_sha','b'*40),('run_id',8),('run_attempt',2)):
            data=snapshot(); data['jobs']['jobs'][0][key]=value
            self.assertEqual('invalid',self.observe(data)['status'])

    def test_latest_endpoint_cannot_claim_exact_attempt(self):
        data=snapshot(); data['jobs_endpoint']='/repos/techrote/cybersand/actions/runs/7/jobs'
        self.assertEqual('invalid',self.observe(data)['status'])

    def test_truncated_pagination_is_invalid(self):
        for kind in ('jobs','artifacts'):
            data=snapshot(); data[kind]['total_count']+=1
            self.assertEqual('invalid',self.observe(data)['status'])

    def test_bad_artifact_custody_is_invalid(self):
        for key,value in (('expired',True),('size_in_bytes',0),
                          ('workflow_run',{'id':7,'head_sha':'b'*40}),
                          ('name','megaflora-performance-001-registration-'+SOURCE+'-7-2')):
            data=snapshot(); data['artifacts']['artifacts'][0][key]=value
            self.assertEqual('invalid',self.observe(data)['status'])
        data=snapshot(); data['artifacts']={'total_count':0,'artifacts':[]}
        self.assertEqual('invalid',self.observe(data)['status'])

    def test_duplicate_artifact_and_job_ids_are_invalid(self):
        for kind in ('jobs','artifacts'):
            data=snapshot(); data[kind][kind]*=2; data[kind]['total_count']=len(data[kind][kind])
            self.assertEqual('invalid',self.observe(data)['status'])

    def test_prior_source_pass_is_retained_never_transferred(self):
        gate=admission.build_register('b'*40,[snapshot()])['requirements'][0]
        self.assertEqual('incomplete',gate['status'])
        self.assertEqual('passed',gate['observations'][0]['status'])
        self.assertIsNone(gate['selected_observation'])

    def test_successful_retry_retains_failed_attempt(self):
        first=snapshot(); first['jobs']['jobs'][0]['conclusion']='failure'
        gate=admission.build_register(SOURCE,[first,snapshot(attempt=2)])['requirements'][0]
        self.assertEqual('passed',gate['status'])
        self.assertEqual(['failed','passed'],[x['status'] for x in gate['observations']])
        self.assertEqual(2,gate['selected_observation']['run_attempt'])

    def test_later_failure_cannot_hide_behind_earlier_success(self):
        second=snapshot(attempt=2); second['jobs']['jobs'][0]['conclusion']='failure'
        gate=admission.build_register(SOURCE,[snapshot(),second])['requirements'][0]
        self.assertEqual('failed',gate['status'])

    def test_skipped_matrix_marks_every_registered_case_skipped(self):
        data=snapshot(); data['jobs']['jobs'][0].update(name='Matched ABBA ${{ matrix.case }}',conclusion='skipped',steps=[])
        matrix=[x for x in admission.build_register(SOURCE,[data])['requirements'] if x['id'].startswith('matched-')]
        self.assertEqual(7,len(matrix)); self.assertTrue(all(x['status']=='skipped' for x in matrix))

    def test_findings_cannot_override_source_or_registered_gate(self):
        finding={'id':'amd-rest','status':'failed','source_commit':SOURCE,'required_for_hosted_admission':True,
                 'reason':'Registered adverse observation','evidence':['exact/raw/receipt.json']}
        self.assertIn('amd-rest',admission.build_register(SOURCE,[],[finding])['blocking_requirements'])
        for key,value in (('source_commit','b'*40),('id','registration'),('status','waived'),
                          ('evidence',[]),('required_for_hosted_admission',None)):
            bad=deepcopy(finding); bad[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError): admission.build_register(SOURCE,[],[bad])

    def test_empty_register_never_authorizes_promotion(self):
        result=admission.build_register(SOURCE,[])
        self.assertFalse(result['hosted_execution_gates_passed'])
        self.assertFalse(result['automatic_promotion_authorized'])
        self.assertEqual('incomplete',result['physical_owner_acceptance'])
        self.assertEqual(len(admission.GATES),len(result['blocking_requirements']))

    def test_retained_execution_uses_original_producer_attempt(self):
        first=snapshot(); original=first['jobs']['jobs'][0]
        original.update(started_at='2026-12-02T20:00:00Z',completed_at='2026-12-02T20:01:00Z',runner_name='host-one')
        retained=deepcopy(first); retained['run']['run_attempt']=2
        retained['jobs_endpoint']=retained['jobs_endpoint'].replace('/attempts/1/','/attempts/2/')
        retained['jobs']['jobs'][0].update(id=29,run_attempt=2)
        gate=admission.build_register(SOURCE,[first,retained])['requirements'][0]
        self.assertEqual('passed',gate['status'])
        selected=gate['selected_observation']
        self.assertEqual(1,selected['run_attempt'])
        self.assertEqual(2,selected['represented_run_attempt'])
        self.assertEqual(9,selected['job_id'])
        self.assertEqual(29,selected['represented_job_id'])
        self.assertTrue(selected['artifacts'][0]['name'].endswith('-7-1'))

    def test_restoring_old_execution_over_new_failure_is_invalid(self):
        first=snapshot(); first['jobs']['jobs'][0].update(
            started_at='2026-12-02T20:00:00Z',completed_at='2026-12-02T20:01:00Z',runner_name='host-one')
        second=snapshot(attempt=2); second['jobs']['jobs'][0].update(id=19,conclusion='failure',
            started_at='2026-12-02T21:00:00Z',completed_at='2026-12-02T21:01:00Z',runner_name='host-two')
        retained=deepcopy(first); retained['run']['run_attempt']=3
        retained['jobs_endpoint']=retained['jobs_endpoint'].replace('/attempts/1/','/attempts/3/')
        retained['jobs']['jobs'][0].update(id=29,run_attempt=3)
        gate=admission.build_register(SOURCE,[first,second,retained])['requirements'][0]
        self.assertEqual('invalid',gate['status'])

    def test_duplicate_named_jobs_with_different_ids_are_ambiguous(self):
        data=snapshot(); second=deepcopy(data['jobs']['jobs'][0]); second['id']=29
        data['jobs']['jobs'].append(second); data['jobs']['total_count']=2
        self.assertEqual('invalid',self.observe(data)['status'])

if __name__=='__main__': unittest.main()
