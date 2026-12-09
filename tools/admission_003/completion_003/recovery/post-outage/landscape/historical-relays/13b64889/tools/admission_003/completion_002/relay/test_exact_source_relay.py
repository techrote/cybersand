import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from types import SimpleNamespace
from unittest.mock import patch
import exact_source_relay as relay


def request(phase='stage-lfs'):
    value = dict(schema='cybersand.admission003.exact-source-request.v1', repository=relay.REPOSITORY,
        branch=relay.BRANCH, source='a'*40, tree='b'*40, phase=phase)
    if phase == 'stage-lfs':
        value.update(qualification_run=101, qualification_attempt=1, fresh_run=102, fresh_attempt=2)
    return value


def population(fresh=True):
    run = dict(id=102, run_attempt=2, head_sha='a'*40, head_branch=relay.BRANCH,
        path=relay.WORKFLOW, status='completed', conclusion='success',
        event='push' if fresh else 'workflow_dispatch')
    names = relay.REQUIRED_JOBS | (relay.NATIVE_JOBS if fresh else {'native-build'})
    jobs = [dict(id=i+1, run_id=102, name=name, status='completed',
        conclusion='skipped' if name == 'native-build' else 'success') for i,name in enumerate(sorted(names))]
    return run,jobs


class Guards(unittest.TestCase):
    def test_requests_and_closed_field_set(self):
        for phase in sorted(relay.PHASES): relay.validate_request(request(phase))
        for key,value in [('source','a'*39),('tree','latest'),('repository','other/repo'),
                          ('branch','main'),('phase','merge'),('qualification_run',True),
                          ('fresh_run',101),('fresh_attempt',0)]:
            with self.subTest(key=key):
                bad=request();bad[key]=value
                with self.assertRaises(ValueError):relay.validate_request(bad)
        for phase in relay.PHASES - {'stage-lfs'}:
            for field in ('command', 'workflow'):
                bad=request(phase);bad[field]='arbitrary'
                with self.subTest(phase=phase,field=field),self.assertRaises(ValueError):
                    relay.validate_request(bad)

    def test_json_duplicates_and_nonfinite_refused(self):
        with tempfile.TemporaryDirectory() as temporary:
            path=Path(temporary)/'r.json'
            for raw in ('{"phase":"selection","phase":"published"}','{"x":NaN}','{"x":Infinity}'):
                path.write_text(raw)
                with self.assertRaises(ValueError):relay.strict_json(path)

    def test_original_fresh_and_selection_population(self):
        for fresh in (True,False):
            run,jobs=population(fresh)
            relay.validate_run(run,jobs,'a'*40,102,2,fresh)

    def test_selected_sole_portable_failure_requires_narrow_artifact_proof(self):
        run,jobs=population(False)
        run['conclusion']='failure'
        portable=next(row for row in jobs if row['name']==relay.PORTABLE_JOB)
        portable['conclusion']='failure'
        before=copy.deepcopy((run,jobs))
        scope=relay.validate_run(run,jobs,'a'*40,102,2,False)
        self.assertFalse(scope['overall_preflight_success'])
        self.assertEqual(scope['literal_run_conclusion'],'failure')
        self.assertTrue(scope['selection_portable_prelaunch_receipt_required'])
        self.assertEqual((run,jobs),before)
        for row in jobs:
            if row is portable:continue
            bad=copy.deepcopy(jobs)
            next(item for item in bad if item['name']==row['name'])['conclusion']='failure'
            with self.subTest(job=row['name']),self.assertRaises(ValueError):
                relay.validate_run(run,bad,'a'*40,102,2,False)
        for conclusion in ('cancelled','skipped','timed_out','success',None):
            bad=copy.deepcopy(jobs)
            next(row for row in bad if row['name']==relay.PORTABLE_JOB)['conclusion']=conclusion
            with self.subTest(portable=conclusion),self.assertRaises(ValueError):
                relay.validate_run(run,bad,'a'*40,102,2,False)

    def test_fresh_failure_blocks_before_any_selected_rejection_download(self):
        artifacts=[]
        scope={'selection_portable_prelaunch_receipt_required':True}
        with tempfile.TemporaryDirectory() as temporary,patch.object(relay,'lease',return_value={}), \
             patch.object(relay,'complete_run',side_effect=[(artifacts,scope),ValueError('fresh failed')]), \
             patch.object(relay,'download') as download,patch.object(relay,'call') as command:
            with self.assertRaisesRegex(ValueError,'fresh failed'):
                relay.stage(request(),Path(temporary),Path(temporary))
            download.assert_not_called();command.assert_not_called()

    def test_every_required_failure_blocks_staging(self):
        run,jobs=population()
        for index in range(len(jobs)):
            for failure in ('failure','cancelled','skipped',None):
                bad=copy.deepcopy(jobs);bad[index]['conclusion']=failure
                with self.subTest(name=bad[index]['name'],failure=failure):
                    with self.assertRaises(ValueError):relay.validate_run(run,bad,'a'*40,102,2,True)
        for key,value in [('status','in_progress'),('conclusion','failure'),('head_sha','c'*40),
                          ('head_branch','main'),('run_attempt',1),('id',103),('path','foreign.yml')]:
            bad=dict(run);bad[key]=value
            with self.assertRaises(ValueError):relay.validate_run(bad,jobs,'a'*40,102,2,True)

    def test_missing_duplicate_foreign_and_literally_contradictory_jobs(self):
        run,jobs=population()
        for bad in (jobs[1:],jobs+[jobs[0]],jobs+[dict(id=99,run_id=102,name='extra',status='completed',conclusion='success')]):
            with self.assertRaises(ValueError):relay.validate_run(run,bad,'a'*40,102,2,True)
        for key,value in [('status','in_progress'),('run_id',103)]:
            bad=copy.deepcopy(jobs);bad[0][key]=value
            with self.assertRaises(ValueError):relay.validate_run(run,bad,'a'*40,102,2,True)
        run,jobs=population(False);run['event']='push'
        with self.assertRaises(ValueError):relay.validate_run(run,jobs,'a'*40,102,2,False)

    def test_selection_requires_whole_skipped_native_alias_population(self):
        run,jobs=population(False)
        required=[row for row in jobs if row['name'] in relay.REQUIRED_JOBS]
        for names in ({'native-build'},relay.NATIVE_JOBS):
            complete=required+[dict(id=100+i,run_id=102,name=name,status='completed',conclusion='skipped')
                               for i,name in enumerate(sorted(names))]
            relay.validate_run(run,complete,'a'*40,102,2,False)
        for names in (set(),{'native-build (linux)'},{'native-build (windows)'},
                      {'native-build','native-build (linux)'},relay.NATIVE_JOBS|{'native-build'}):
            incomplete=required+[dict(id=100+i,run_id=102,name=name,status='completed',conclusion='skipped')
                                 for i,name in enumerate(sorted(names))]
            with self.subTest(names=names),self.assertRaises(ValueError):
                relay.validate_run(run,incomplete,'a'*40,102,2,False)

    def test_rejected_run_and_job_responses_remain_literal_evidence(self):
        for failing_run in (True,False):
            run,jobs=population(False)
            run.update(id=101,run_attempt=1)
            for row in jobs:row['run_id']=101
            if failing_run:run['conclusion']='failure'
            else:jobs[0]['status']='in_progress'  # retain contradictory success, never normalize
            with self.subTest(failing_run=failing_run),tempfile.TemporaryDirectory() as temporary:
                output=Path(temporary)
                with patch.object(relay,'api',return_value=run),patch.object(relay,'pages',return_value=jobs) as pages:
                    with self.assertRaises(ValueError):relay.complete_run(request(),'qualification',False,output)
                self.assertEqual(json.loads((output/'qualification-run.json').read_text()),run)
                self.assertEqual(json.loads((output/'qualification-jobs.json').read_text()),
                                 dict(total_count=len(jobs),jobs=jobs))
                self.assertFalse((output/'qualification-artifacts.json').exists())
                self.assertEqual(pages.call_count,1)

    def test_incomplete_or_moving_api_population_refused(self):
        full=[dict(id=i) for i in range(100)]
        scenarios=[[
            dict(total_count=101,jobs=full),dict(total_count=102,jobs=[dict(id=100)])],
            [dict(total_count=2,jobs=[dict(id=1)])],
            [dict(total_count=2,jobs=[dict(id=1),dict(id=1)])]]
        for rows in scenarios:
            with patch.object(relay,'api',side_effect=rows):
                with self.assertRaises(ValueError):relay.pages('example','jobs')

    def test_changed_pr_or_ref_stops_before_write(self):
        pr=dict(number=966,state='open',draft=True,merged=False,head=dict(sha='a'*40,ref=relay.BRANCH))
        ref=dict(ref='refs/heads/'+relay.BRANCH,object=dict(sha='a'*40))
        with patch.object(relay,'api',side_effect=[pr,ref]):relay.lease(request())
        for key,value in [('draft',False),('merged',True),('state','closed')]:
            bad=copy.deepcopy(pr);bad[key]=value
            with patch.object(relay,'api',side_effect=[bad,ref]):
                with self.assertRaises(ValueError):relay.lease(request())
        bad=copy.deepcopy(ref);bad['object']['sha']='c'*40
        with patch.object(relay,'api',side_effect=[pr,bad]):
            with self.assertRaises(ValueError):relay.lease(request())

    def test_terminal_failed_preflight_never_downloads_or_stages(self):
        run,jobs=population();run['conclusion']='failure'
        with tempfile.TemporaryDirectory() as temporary, patch.object(relay,'lease',return_value={}), \
             patch.object(relay,'api',return_value=run),patch.object(relay,'pages',return_value=jobs), \
             patch.object(relay,'download') as download,patch.object(relay,'call') as command:
            with self.assertRaises(ValueError):relay.stage(request(),Path(temporary),Path(temporary))
            download.assert_not_called();command.assert_not_called()

    def test_artifact_custody_binds_source_run_digest_and_uniqueness(self):
        good=dict(id=1,name='application',expired=False,size_in_bytes=20,digest='sha256:'+'c'*64,
                  workflow_run=dict(id=101,head_sha='a'*40))
        self.assertEqual(relay.choose([good],'application',request(),101),good)
        for key,value in [('expired',True),('size_in_bytes',0),('digest','unknown'),
                          ('workflow_run',dict(id=102,head_sha='a'*40)),
                          ('workflow_run',dict(id=101,head_sha='d'*40))]:
            bad=copy.deepcopy(good);bad[key]=value
            with self.assertRaises(ValueError):relay.choose([bad],'application',request(),101)
        for rows in ([],[good,good]):
            with self.assertRaises(ValueError):relay.choose(rows,'application',request(),101)


class SelectedPrelaunchRejection(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.archive=Path(self.temporary.name)/'original.zip'
        self.receipt={'schema':'cybersand.foundation.qualified-portable-cold-readback.v1',
            'ok':False,'complete':False,'paths':[],'expected_source':'a'*40,
            'owner_physical_acceptance':False,'disposition':'Draft/HOLD','cold_deadline_seconds':90,
            'scope':'Synthetic custody control, no engine execution', 'error':relay.PORTABLE_SOURCE_REJECTION}
        self.delivery={'schema':'cybersand.rapier-production.evaluator-delivery.v1',
            'source':'a'*40,'tree':'b'*40,'ok':True,'owner_physical_acceptance':False,
            'disposition':'Draft/HOLD','bytes':10000,'sha256':'d'*64,
            'zip':'CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-'+'a'*40+'.zip'}
        self.metadata={'id':1001,'name':'foundation-cold-portable-101-1','expired':False,
            'workflow_run':{'id':101,'head_sha':'a'*40},
            'url':'https://api.github.com/repos/'+relay.REPOSITORY+'/actions/artifacts/1001',
            'archive_download_url':'https://api.github.com/repos/'+relay.REPOSITORY+'/actions/artifacts/1001/zip'}

    def seal(self, receipt=None, delivery=None, extra=False, raw_receipt=None):
        with zipfile.ZipFile(self.archive,'w') as archive:
            archive.writestr('review/portable-readback.json',raw_receipt if raw_receipt is not None else json.dumps(self.receipt if receipt is None else receipt))
            archive.writestr('download/CyberSand-Cumulative-Production-Admission-Recovery-002-Windows-'+'a'*40+'.json',
                json.dumps(self.delivery if delivery is None else delivery))
            if extra:archive.writestr('review/actual-launch.log','Unaccepted extra execution population')
        raw=self.archive.read_bytes()
        self.metadata.update(size_in_bytes=len(raw),digest='sha256:'+hashlib.sha256(raw).hexdigest())

    def test_original_rejection_is_retained_as_failure_with_zero_samples(self):
        self.seal()
        before=self.archive.read_bytes()
        result=relay.verify_selection_rejection(self.archive,self.metadata,request())
        self.assertEqual(result['literal_status'],'failure')
        self.assertEqual(result['portable_samples'],0)
        self.assertEqual(result['receipt'],self.receipt)
        self.assertEqual(self.archive.read_bytes(),before)

    def test_actual_launch_or_other_failure_cannot_use_this_scope(self):
        for key,value in [('paths',[{'ok':False,'process':{'seconds':90.1}}]),('ok',True),
            ('complete',True),('error','TimeoutError: launch90'),('error','ValueError: another source failure'),
            ('cold_deadline_seconds',120),('cold_deadline_seconds',90.0),('expected_source','c'*40),
            ('disposition','Ready'),('owner_physical_acceptance',True),('extra','field')]:
            changed=copy.deepcopy(self.receipt);changed[key]=value
            self.seal(receipt=changed)
            with self.subTest(field=key,value=value),self.assertRaises(ValueError):
                relay.verify_selection_rejection(self.archive,self.metadata,request())

    def test_wrong_delivery_or_api_source_and_tampered_bytes_refuse(self):
        for key,value in [('source','c'*40),('tree','d'*40),('ok',False),('bytes',0),
            ('zip','foreign.zip'),('sha256','unknown'),('owner_physical_acceptance',True)]:
            changed=copy.deepcopy(self.delivery);changed[key]=value
            self.seal(delivery=changed)
            with self.subTest(delivery=key),self.assertRaises(ValueError):
                relay.verify_selection_rejection(self.archive,self.metadata,request())
        self.seal()
        for key,value in [('name','foundation-cold-portable-102-1'),('expired',True),
            ('workflow_run',{'id':102,'head_sha':'a'*40}),('url','https://api.github.com/foreign'),
            ('size_in_bytes',relay.MAX_REJECTION_ARCHIVE+1),('digest','sha256:'+'f'*64)]:
            metadata=dict(self.metadata);metadata[key]=value
            with self.subTest(api=key),self.assertRaises(ValueError):
                relay.verify_selection_rejection(self.archive,metadata,request())

    def test_unexpected_members_duplicate_keys_and_nonfinite_are_refused(self):
        self.seal(extra=True)
        with self.assertRaises(ValueError):relay.verify_selection_rejection(self.archive,self.metadata,request())
        for raw in ('{"ok":false,"ok":true}','{"x":NaN}'):
            self.seal(raw_receipt=raw)
            with self.subTest(raw=raw),self.assertRaises(ValueError):
                relay.verify_selection_rejection(self.archive,self.metadata,request())

    def test_other_portable_failure_blocks_before_original_prepare_or_lfs(self):
        receipt=copy.deepcopy(self.receipt)
        receipt['paths']=[{'label':'short-workbench','ok':False}]
        self.seal(receipt=receipt)
        publication=SimpleNamespace(publication_frontier=lambda root,source:{'tree':'b'*40})
        q_scope={'selection_portable_prelaunch_receipt_required':True}
        with tempfile.TemporaryDirectory() as temporary,patch.object(relay,'lease',return_value={}), \
             patch.object(relay,'complete_run',side_effect=[([self.metadata],q_scope),([],{'overall_preflight_success':True})]), \
             patch.object(relay.importlib,'import_module',return_value=publication), \
             patch.object(relay,'download',return_value=self.archive),patch.object(relay,'call') as command:
            with self.assertRaisesRegex(ValueError,'exact retained prelaunch'):
                relay.stage(request(),Path(temporary),Path(temporary))
            command.assert_not_called()

    def test_actual_fresh_native_identity_and_byte_size_join_cannot_be_substituted(self):
        fresh={'manifest':{'source_commit':'a'*40,'source_tree':'b'*40},'runtime_sha256':'d'*64,'runtime_size':1234}
        selected={'source_commit':'c'*40,'source_tree':'e'*40,'sha256':'d'*64,'size':1234}
        rejection={'literal_status':'failure','portable_samples':0}
        relay.verify_native_join(fresh,selected,request(),'windows',rejection)
        self.assertEqual(rejection['literal_status'],'failure')
        self.assertEqual(rejection['selected_native_source'],'c'*40)
        for key,value in [('source_commit','f'*40),('source_tree','f'*40)]:
            bad=copy.deepcopy(fresh);bad['manifest'][key]=value
            with self.subTest(fresh=key),self.assertRaises(ValueError):
                relay.verify_native_join(bad,selected,request(),'windows',{})
        for key,value in [('sha256','f'*64),('size',1235)]:
            bad=dict(selected);bad[key]=value
            with self.subTest(selected=key),self.assertRaises(ValueError):
                relay.verify_native_join(fresh,bad,request(),'windows',{})
        bad=dict(selected,source_commit='a'*40,source_tree='b'*40)
        with self.assertRaisesRegex(ValueError,'inconsistent'):
            relay.verify_native_join(fresh,bad,request(),'windows',{})


if __name__ == '__main__':unittest.main()
