import copy
import json
from pathlib import Path
import tempfile
import unittest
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


if __name__ == '__main__':unittest.main()
