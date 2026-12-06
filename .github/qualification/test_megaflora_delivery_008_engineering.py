#!/usr/bin/env python3
"""Guards against stale, partial and silently green engineering input joins."""
import copy
import importlib.util
import json
from pathlib import Path
import unittest

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('engineering',HERE/'megaflora_delivery_008_engineering.py')
engineering=importlib.util.module_from_spec(spec);spec.loader.exec_module(engineering)

class InputJoin(unittest.TestCase):
    def setUp(self):
        self.request=json.loads((HERE/'megaflora_delivery_008_engineering_request.json').read_text())
        self.run={'head_sha':self.request['source_commit'],'head_branch':self.request['branch'],'path':self.request['workflow']}
        names=list(self.request['required_jobs'].values())+[self.request['performance_job']]
        self.jobs=[{'name':n,'id':i+1,'status':'completed','conclusion':'success','html_url':f'https://github.com/techrote/cybersand/actions/runs/1/job/{i+1}'} for i,n in enumerate(names)]
        self.artifacts=[{'name':v['name'],'id':i+1,'expired':False,'digest':'sha256:'+'0'*64,'size_in_bytes':1,'workflow_run':{'id':self.request['run_id'],'head_sha':self.request['source_commit']}} for i,v in enumerate(self.request['artifacts'].values())]
    def select(self):return engineering.select(self.request,self.run,self.jobs,self.artifacts)
    def test_complete_inputs_preserve_exact_source_and_artifacts(self):
        result=self.select();self.assertEqual(result['source_commit'],self.request['source_commit']);self.assertEqual(len(result['artifacts']),5)
    def test_in_progress_required_job_waits(self):
        self.jobs[0]['status']='in_progress';self.jobs[0]['conclusion']=None;self.assertIsNone(self.select())
    def test_failed_required_gate_refuses(self):
        self.jobs[0]['conclusion']='failure'
        with self.assertRaisesRegex(ValueError,'producer failed'):self.select()
    def test_performance_failure_is_retained_without_blocking_draft_assembly(self):
        self.jobs[-1]['conclusion']='failure';result=self.select();self.assertEqual(result['performance_job']['conclusion'],'failure');self.assertFalse(result['runtime_publication_eligible'])
    def test_missing_required_artifact_waits(self):
        self.artifacts.pop(0);self.assertIsNone(self.select())
    def test_unavailable_performance_artifact_stays_explicit(self):
        self.artifacts.pop();self.jobs[-1]['conclusion']='failure';self.assertIsNone(self.select()['artifacts']['performance'])
    def test_wrong_source_run_refuses(self):
        self.run['head_sha']='f'*40
        with self.assertRaisesRegex(ValueError,'another source'):self.select()
    def test_duplicate_artifact_refuses(self):
        self.artifacts.append(copy.deepcopy(self.artifacts[0]))
        with self.assertRaisesRegex(ValueError,'Ambiguous immutable'):self.select()
    def test_artifact_from_another_run_refuses(self):
        self.artifacts[0]['workflow_run']['id']+=1
        with self.assertRaisesRegex(ValueError,'run/source differs'):self.select()

class CompactInputJoin(unittest.TestCase):
    def setUp(self):
        self.request=json.loads((HERE/'megaflora_delivery_008_compact_request.json').read_text())
        self.run={'head_sha':self.request['source_commit'],'head_branch':self.request['branch'],'path':self.request['workflow']}
        self.jobs=[{'name':n,'id':i+1,'status':'completed','conclusion':'success','html_url':f'https://github.com/techrote/cybersand/actions/runs/1/job/{i+1}'} for i,n in enumerate(self.request['required_jobs'].values())]
        self.artifacts=[{'name':v['name'],'id':i+1,'expired':False,'digest':'sha256:'+'0'*64,'size_in_bytes':1,'workflow_run':{'id':self.request['run_id'],'head_sha':self.request['source_commit']}} for i,v in enumerate(self.request['artifacts'].values())]
    def select(self):return engineering.select(self.request,self.run,self.jobs,self.artifacts)
    def test_compact_waits_only_for_its_two_exact_producers(self):
        result=self.select();self.assertEqual(set(result['artifacts']),{'build','science'});self.assertIsNone(result['performance_job']);self.assertFalse(result['runtime_publication_eligible'])
        self.assertEqual(result['schema'],'cybersand.megaflora008.compact-inputs.v1')
    def test_incomplete_science_waits_and_failed_science_refuses(self):
        self.jobs[-1]['status']='in_progress';self.jobs[-1]['conclusion']=None;self.assertIsNone(self.select())
        self.jobs[-1]['status']='completed';self.jobs[-1]['conclusion']='failure'
        with self.assertRaisesRegex(ValueError,'producer failed'):self.select()
    def test_compact_scope_cannot_make_science_optional(self):
        self.request['artifacts']['science']['optional']=True
        with self.assertRaisesRegex(ValueError,'complete runtime and science'):self.select()
    def test_compact_rejects_old_source_artifact(self):
        self.artifacts[0]['workflow_run']['head_sha']='0'*40
        with self.assertRaisesRegex(ValueError,'run/source differs'):self.select()

if __name__=='__main__':unittest.main()
