"""Negative admission tests; synthetic values never enter campaign evidence."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import performance


class PerformanceAdmissionTests(unittest.TestCase):
    def ordinary(self, workload='playing', rendered=False):
        return {'schema':'objectshard-mainline-ordinary-throughput-v1','source_commit':'c'*40,
                'workload':workload,'failures':[],'checks':12,'process_fps_cap':60,'canvas_extent':[512,512],
                'actor_members':1,'elapsed_usec':6_000_000,'native_ticks':24 if workload=='playing' else 0,
                'actor_steps':22 if workload=='playing' else 0,'solver_steps':22 if workload=='playing' else 0,
                'native_ticks_per_second':4 if workload=='playing' else 0,'renderer_callbacks':30 if rendered else 0,
                'display_driver':'x11' if rendered else 'headless',
                'engine_version':'4.7-stable (official)',
                'observer_sha256':performance.common.digest(performance.HERE/'profile_ordinary.gd')}

    def test_real_clock_requirements_separate_pause_from_play(self):
        for workload in ('playing','paused'):
            value=self.ordinary(workload)
            performance.assert_ordinary(value,'c'*40,workload,False)
            for clock in ('native_ticks','actor_steps','solver_steps'):
                bad=copy.deepcopy(value);bad[clock]=0 if workload=='playing' else 1
                with self.assertRaises(ValueError):
                    performance.assert_ordinary(bad,'c'*40,workload,False)

    def test_source_engine_workload_observer_failure_and_rate_cannot_be_relabelled(self):
        for key,value in [('source_commit','d'*40),('workload','paused'),('engine_version','4.6'),
                          ('observer_sha256','0'*64),('failures',['native failure']),('checks',0),
                          ('native_ticks_per_second',float('nan')),('native_ticks_per_second',5)]:
            bad=self.ordinary();bad[key]=value
            with self.assertRaises(ValueError):
                performance.assert_ordinary(bad,'c'*40,'playing',False)

    def test_headless_receipt_cannot_claim_a_renderer_window(self):
        performance.assert_ordinary(self.ordinary(rendered=True),'c'*40,'playing',True)
        with self.assertRaises(ValueError):
            performance.assert_ordinary(self.ordinary(),'c'*40,'playing',True)
        bad=self.ordinary();bad['renderer_callbacks']=1
        with self.assertRaises(ValueError):
            performance.assert_ordinary(bad,'c'*40,'playing',False)

    def test_original_failure_keeps_remaining_scheduled_participants_censored(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            row={'name':'tower-on-1-baseline','label':'baseline','passed':False,'returncode':1}
            (folder/'summary.json').write_text(json.dumps({'runs':[row]}))
            actual=performance.m4_participants(folder,'tower','on',2)
            self.assertEqual([r['label'] for r in actual],['baseline','candidate','candidate','baseline'])
            self.assertEqual([r['status'] for r in actual],['failed','censored','censored','censored'])
            self.assertTrue(all(r['reason'] for r in actual[1:]))
            with self.assertRaisesRegex(ValueError,'Incomplete or reordered'):
                performance.matched_m4(folder,{},'tower','on',2)

    def test_no_original_summary_censors_the_entire_registered_group(self):
        with tempfile.TemporaryDirectory() as tmp:
            actual=performance.m4_participants(Path(tmp),'sleeping','off',2)
            self.assertEqual(len(actual),4)
            self.assertTrue(all(r['status']=='censored' for r in actual))

    def test_interrupted_original_json_survives_as_explicit_censorship(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp)
            original=b'{"runs":['
            (folder/'summary.json').write_bytes(original)
            actual=performance.m4_participants(folder,'tower','on',2)
            self.assertEqual((folder/'summary.json').read_bytes(),original)
            self.assertEqual(len(actual),4)
            self.assertTrue(all(r['status']=='censored' and 'JSONDecodeError' in r['reason'] for r in actual))
            with self.assertRaises(json.JSONDecodeError):
                performance.matched_m4(folder,{},'tower','on',2)


if __name__=='__main__':
    unittest.main()
