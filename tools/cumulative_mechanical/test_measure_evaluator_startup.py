#!/usr/bin/env python3
"""Synthetic custody controls; these do not claim Windows execution."""
import copy
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
import measure_evaluator_startup as subject

class StartupCustody(unittest.TestCase):
    def setUp(self):
        self.request={'schema':subject.SCHEMA,'source':'a'*40,'tree':'b'*40,
            'run_id':1,'run_attempt':1,'artifact_id':2,'outer_sha256':'c'*64,
            'inner_sha256':'d'*64,'disposition':'Draft/HOLD','owner_physical_acceptance':False}

    def test_exact_identity_and_scope(self):
        self.assertEqual(subject.validate_request(self.request),self.request)
        for key,value in [('run_id',True),('run_attempt',0),('artifact_id',-1),
                          ('source','main'),('tree','b'*39),('inner_sha256','D'*64),
                          ('disposition','PASS'),('owner_physical_acceptance',True)]:
            changed=copy.deepcopy(self.request);changed[key]=value
            with self.subTest(key=key),self.assertRaises(ValueError): subject.validate_request(changed)
        changed=dict(self.request,latest=True)
        with self.assertRaises(ValueError): subject.validate_request(changed)

    def test_immutable_custody_and_generated_imports(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);(root/'physics-package.json').write_bytes(b'sealed')
            metadata={'physics-package.json':subject.sha(root/'physics-package.json')}
            baseline={'godot/main.tscn':'a'*64,'Godot.exe':'b'*64}
            observed={**baseline,'godot/main.tscn.uid':'c'*64}
            self.assertTrue(subject.verify_immutable(root,baseline,metadata,observed)['unchanged'])
            for changed in ({**observed,'godot/main.tscn':'d'*64},
                            {k:v for k,v in observed.items() if k!='Godot.exe'},
                            {**observed,'godot/foreign.gd':'e'*64},
                            {**observed,'unexpected.uid':'e'*64}):
                with self.assertRaises(ValueError): subject.verify_immutable(root,baseline,metadata,changed)
            (root/'physics-package.json').write_bytes(b'changed')
            with self.assertRaises(ValueError): subject.verify_immutable(root,baseline,metadata,observed)

    def test_cache_observation_retains_contents(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);path=root/'godot/.godot/shader_cache/entry'
            self.assertEqual(subject.cache_state(root)['files'],0)
            path.parent.mkdir(parents=True);path.write_bytes(b'original cache bytes')
            before=subject.sha(path);observed=subject.cache_state(root)
            self.assertEqual(observed['files'],1);self.assertEqual(observed['bytes'],20)
            self.assertEqual(subject.sha(path),before);self.assertFalse(observed['contents_read'])
            self.assertFalse(observed['os_file_cache_reset']);self.assertFalse(observed['driver_cache_reset'])

    def test_private_profile_cache_and_persistent_state_are_distinct(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            cache=root/'Roaming/Godot/app_userdata/CyberSand/shader_cache/entry'
            cache.parent.mkdir(parents=True);cache.write_bytes(b'shader')
            state=root/'Roaming/Godot/app_userdata/CyberSand/preferences.json';state.write_bytes(b'{}')
            result=subject.profile_state(root)
            self.assertEqual(len(result['shader_cache_files']),1)
            self.assertEqual(len(result['other_profile_files']),1)
            self.assertFalse(result['contents_read'])

    def test_later_main_cycle_cannot_complete_first_startup(self):
        event=lambda phase,t:'WORKBENCH_LAUNCH_PROGRESS '+json.dumps({'phase':phase,'elapsed_msec':t})
        ready='WORKBENCH_LAUNCH_READY '+json.dumps({'ok':True,'world_generation':2})
        lines=[event('main_ready_begin',1),event('main_ready_begin',500),
               event('first_render_submission',510),event('first_render_return',520),ready]
        sampled=[{'phase':'first_render_submission','engine_elapsed_msec':510}]
        ready_sample={'line_sha256':hashlib.sha256(ready.encode()).hexdigest(),'observed_launch_seconds':0.53}
        result=subject.first_main_cycle('\n'.join(lines),sampled,[ready_sample])
        self.assertFalse(result['complete']);self.assertIsNone(result['first_ready'])
        self.assertEqual(result['sampled_phases'],[])

    def test_first_ready_is_live_and_survives_later_overwrite(self):
        event=lambda phase,t:'WORKBENCH_LAUNCH_PROGRESS '+json.dumps({'phase':phase,'elapsed_msec':t})
        ready='WORKBENCH_LAUNCH_READY '+json.dumps({'ok':True,'world_generation':1})
        lines=[event('main_ready_begin',1),event('first_render_submission',10),
               event('first_render_return',20),ready,event('main_ready_begin',500),
               'WORKBENCH_LAUNCH_READY '+json.dumps({'ok':True,'world_generation':2})]
        sample={'line_sha256':hashlib.sha256(ready.encode()).hexdigest(),'observed_launch_seconds':0.021}
        phases=[{'phase':name,'engine_elapsed_msec':stamp} for name,stamp in
                [('main_ready_begin',1),('first_render_submission',10),('first_render_return',20)]]
        result=subject.first_main_cycle('\n'.join(lines),phases,[sample])
        self.assertTrue(result['complete']);self.assertEqual(result['first_ready']['payload']['world_generation'],1)
        self.assertEqual(result['first_ready_sample']['observed_launch_seconds'],0.021)
        self.assertFalse(subject.first_main_cycle('\n'.join(lines),[],[])['complete'])
        self.assertFalse(subject.first_main_cycle('\n'.join(lines),[],[sample])['complete'])

if __name__=='__main__': unittest.main()
