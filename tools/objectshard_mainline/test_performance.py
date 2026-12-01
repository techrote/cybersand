"""Negative admission tests; synthetic values never enter campaign evidence."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

import performance


class PerformanceAdmissionTests(unittest.TestCase):
    def test_fresh_baseline_cannot_alias_candidate_foreign_tree_or_drift(self):
        source={'source_commit':performance.common.QUALIFIED_M4,'source_tree':'a'*40}
        record={**source,'toolchain_drift_allowed':False,'production_runtime_promotion':False}
        performance.original_baseline_identity(source,record,'c'*40)
        cases=[({**source,'source_commit':'d'*40},record,'c'*40),
               (source,{**record,'source_commit':performance.common.ACCEPTED_MAIN},'c'*40),
               (source,{**record,'source_tree':'b'*40},'c'*40),
               (source,{**record,'toolchain_drift_allowed':True},'c'*40),
               (source,{**record,'production_runtime_promotion':True},'c'*40),
               (source,record,'')]
        for observed,receipt,producer in cases:
            with self.assertRaises(ValueError):
                performance.original_baseline_identity(observed,receipt,producer)

    def test_original_application_and_producer_have_distinct_committed_byte_owners(self):
        with tempfile.TemporaryDirectory() as tmp:
            application=Path(tmp)/'application';producer_root=Path(tmp)/'producer'
            source={'source_commit':performance.common.QUALIFIED_M4,'source_tree':'a'*40}
            producer='c'*40
            contents={'native/src/example.cpp':b'original native\n',
                      'tools/build_native_extension.sh':b'original native builder\n',
                      'tools/pubpres_playability_build/build_runtime.py':b'producer orchestration\n'}
            owners={name:producer_root if 'pubpres_playability_build' in name else application for name in contents}
            commits={}
            for name,raw in contents.items():
                p=owners[name]/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(raw)
                commits[(str(owners[name]),(producer if owners[name]==producer_root else source['source_commit'])+':'+name)]=raw
            record={'source_inputs_sha256':{'native/src/example.cpp':hashlib.sha256(contents['native/src/example.cpp']).hexdigest()},
                    'build_script':'tools/build_native_extension.sh',
                    'build_script_sha256':hashlib.sha256(contents['tools/build_native_extension.sh']).hexdigest(),
                    'driver_inputs_sha256':{'build_runtime.py':hashlib.sha256(contents['tools/pubpres_playability_build/build_runtime.py']).hexdigest()}}
            def committed(root,*arguments):
                self.assertEqual(arguments[0],'show')
                return commits.get((str(root),arguments[1]),b'foreign committed bytes')
            with mock.patch.object(performance,'ROOT',producer_root),mock.patch.object(performance.common,'git',side_effect=committed):
                bound=performance.original_baseline_inputs(application,source,record,producer)
                self.assertEqual(set(bound['application_inputs_sha256']),{'native/src/example.cpp','tools/build_native_extension.sh'})
                self.assertEqual(set(bound['producer_inputs_sha256']),{'tools/pubpres_playability_build/build_runtime.py'})
                for name,raw in contents.items():
                    p=owners[name]/name;p.write_bytes(b'changed working bytes')
                    with self.assertRaisesRegex(ValueError,'input differs'):
                        performance.original_baseline_inputs(application,source,record,producer)
                    p.write_bytes(raw)
                    key=(str(owners[name]),(producer if owners[name]==producer_root else source['source_commit'])+':'+name)
                    commits[key]=b'changed committed bytes'
                    with self.assertRaisesRegex(ValueError,'input differs'):
                        performance.original_baseline_inputs(application,source,record,producer)
                    commits[key]=raw
                with self.assertRaisesRegex(ValueError,'input differs'):
                    performance.original_baseline_inputs(application,source,record,'d'*40)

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
