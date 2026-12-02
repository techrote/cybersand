#!/usr/bin/env python3
"""Adverse controls for the external cold owner-command evidence reader."""
from __future__ import annotations
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import types
import unittest
from unittest import mock
import zipfile
import strata3_cold_launcher as cold
import strata_process_metrics as process_metrics


def request():
    value=json.loads((cold.ROOT/cold.REQUEST).read_text())
    value.update(armed=True,package_run_id=45721790366,package_artifact_id=123456,
        package_artifact_name='strata3-workbench-windows-evaluator-'+cold.APPLICATION+'-1',
        package_sha256='a'*64,package_bytes=100,manifest_sha256='b'*64)
    return value


def execution():
    cwd=r'D:\a\cybersand\build\Fresh owner extraction fd0830ab'
    comspec=r'C:\Windows\System32\cmd.exe'
    unix=1800000000.0;base=int((unix+11644473600)*10_000_000)
    def row(pid,parent,name,start,end):
        return {'pid':pid,'parent_pid':parent,'start_id':base+int(start*10_000_000),'image_path':name,
            'creation_filetime_100ns':base+int(start*10_000_000),'exit_filetime_100ns':base+int(end*10_000_000),
            'exited':True,'exit_code':0,'lifetime_seconds':end-start,'final_cpu_seconds':1.0}
    rows=[row(10,1,comspec,0,100),row(11,10,cold.ntpath.join(cwd,cold.CONSOLE),1,10),
          row(12,11,cold.ntpath.join(cwd,cold.GUI),2,9),
          row(13,10,cold.ntpath.join(cwd,cold.CONSOLE),11,99),row(14,13,cold.ntpath.join(cwd,cold.GUI),12,98)]
    samples=[];latest={}
    for at,selected in [(5,rows[:3]),(50,[rows[0],*rows[3:]])]:
        processes=[]
        for r in selected:
            p={k:r[k] for k in ('pid','parent_pid','start_id','image_path')}
            p.update(cpu_seconds=0.1 if at==5 else 0.2,rss_bytes=1024,os_peak_rss_bytes=1024)
            latest[(r['pid'],r['start_id'])]=p['cpu_seconds'];processes.append(p)
        samples.append({'elapsed_seconds':at,'processes':processes,'tree_rss_bytes':3072,'tree_cpu_seconds_observed':sum(latest.values())})
    resources={'schema':'strata-process-resources-v1','available':True,'scope':'observed_process_and_descendants',
        'root_pid':10,'root_start_id':base,'sample_interval_seconds':0.5,'sample_count':2,'samples':samples,
        'process_identities':[list(x) for x in sorted(latest)],'observed_cpu_seconds':sum(latest.values()),
        'peak_observed_tree_rss_bytes':3072,'observation_errors':[]}
    process={'schema':'strata3-cold-process-v1','label':'launcher','platform':'win32','pid':10,
        'executable':comspec,'cwd':cwd,'command':cold.command_line(comspec,cwd),'exit_code':0,'timed_out':False,
        'failure':None,'cleanup_errors':[],'timeout_seconds':180,'wall_seconds':100.1,'started_unix_seconds':unix,
        'resources':{k:v for k,v in resources.items() if k!='samples'}}
    admission={'source_revision':cold.APPLICATION,'workbench_script':'res://scripts/shared_workbench.gd',
        'world_generation':1,'worker_id':'-9223372036854775807','extent':[2048,2048],'strata_enabled':False}
    header='Godot Engine v4.7.stable.official.5b4e0cb0f - https://godotengine.org\n'
    log=header+'Import completed\n'+header+'OpenGL API OpenGL ES 3.0 (ANGLE) - Compatibility - Using Device: Microsoft Basic Render Driver\n'
    log+='STRATA_WORKBENCH_LAUNCH_ADMITTED '+json.dumps(admission)+'\n'
    return process,{'schema':'strata3-cold-process-lifetimes-v1','rows':rows},resources,log


class HeldQueryHarness:
    """Fake Win32 queries with the real lifetime reader and ProcessTree gates.

    No child, native runtime or Windows API is executed by these unit controls.
    Handles retain their opened identity even when the inventory PID is reused.
    """
    def __init__(self, rows):
        self.rows={row['pid']:dict(row) for row in rows}
        self.handles={};self.closed=[];self.terminated=[];self.bad_queries=set()
        self.maximum_open=0
        self.kernel=types.SimpleNamespace(
            OpenProcess=mock.Mock(side_effect=self.open),
            CloseHandle=mock.Mock(side_effect=self.close),
            QueryFullProcessImageNameW=mock.Mock(side_effect=self.image),
            GetExitCodeProcess=mock.Mock(side_effect=self.exit_code),
            TerminateProcess=mock.Mock(side_effect=self.terminate))
        harness=self
        class WindowsReader:
            def __init__(self):self.kernel=harness.kernel
            def inventory(self):return {pid:dict(row) for pid,row in harness.rows.items()}
            def observe(self,row):return dict(row,cpu_seconds=0.125,rss_bytes=1024,os_peak_rss_bytes=1024)
        self.reader=cold.lifetime_reader(types.SimpleNamespace(WindowsReader=WindowsReader))
        self.reader.times=self.times
        with mock.patch.object(process_metrics,'WindowsReader',return_value=self.reader),\
             mock.patch.object(process_metrics,'LinuxReader',return_value=self.reader):
            self.tree=process_metrics.ProcessTree(rows[0]['pid'],cold.time.monotonic())

    @staticmethod
    def row(pid,parent,start,*,code=259,name=None):
        return {'pid':pid,'parent_pid':parent,'start_id':start,
                'image_path':name or 'process-'+str(pid)+'.exe','exit_code':code}

    def open(self,access,inherit,pid):
        handle=len(self.handles)+1
        self.handles[handle]=dict(self.rows[pid])
        self.maximum_open=max(self.maximum_open,len(self.handles)-len(self.closed))
        return handle

    def close(self,handle):
        if handle in self.closed:raise AssertionError('Handle closed twice')
        self.closed.append(handle)
        return True

    def image(self,handle,flags,buffer,size):
        buffer.value=self.handles[handle]['image_path']
        return True

    def exit_code(self,handle,code):
        code._obj.value=self.handles[handle]['exit_code']
        return True

    def times(self,handle):
        row=self.handles[handle]
        if (row['pid'],row['start_id']) in self.bad_queries:
            raise OSError('Unadmitted query handle is no longer readable')
        return [row['start_id'],0 if row['exit_code']==259 else row['start_id']+100,0,1250000]

    def terminate(self,handle,code):
        row=self.handles[handle]
        self.terminated.append((row['pid'],row['start_id'],code))
        return True

    def sample(self,tree=None):
        # The fallback permits the same controls to challenge the unmodified
        # predecessor, whose execute_launcher called tree.sample directly.
        target=self.tree if tree is None else tree
        if hasattr(cold,'sample_lifetimes'):cold.sample_lifetimes(target,self.reader)
        else:target.sample()

    def finish(self):
        self.reader.close()
        if set(self.handles)!=set(self.closed):raise AssertionError('Query handle leaked')


class LifetimeAdmissionControls(unittest.TestCase):
    def harness(self,rows):
        value=HeldQueryHarness(rows);self.addCleanup(value.finish);return value

    def test_actual_older_parent_chronology_retires_before_foreign_readback(self):
        root=HeldQueryHarness.row(1988,1,134404518191759526,code=0)
        parent=HeldQueryHarness.row(6296,1988,134404518347728309,code=0)
        foreign=HeldQueryHarness.row(6356,6296,134404505875929079)
        value=self.harness([root,parent,foreign]);value.sample()
        self.assertIn('older_process_cannot_be_descendant:6356',value.tree.errors)
        value.bad_queries.add((foreign['pid'],foreign['start_id']))
        # An excluded query must not be touched before the ownership filter.
        rows=cold.admitted_lifetime_rows(value.reader,value.tree)
        self.assertEqual({(row['pid'],row['start_id']) for row in rows},set(value.tree.latest))
        self.assertNotIn((foreign['pid'],foreign['start_id']),value.reader.held)
        process=mock.Mock();process.poll.return_value=0
        cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertFalse(value.terminated)

    def test_rejected_queries_do_not_accumulate_across_bounded_samples(self):
        root=HeldQueryHarness.row(10,1,2000)
        child=HeldQueryHarness.row(11,10,2100)
        value=self.harness([root,child]);value.sample()
        for batch in range(5):
            value.rows={10:root,11:child}
            value.rows.update({1000+128*batch+i:HeldQueryHarness.row(1000+128*batch+i,11,1000)
                               for i in range(128)})
            value.sample()
        self.assertEqual(set(value.reader.held),{(10,2000),(11,2100)})
        self.assertLessEqual(value.maximum_open,130)
        self.assertEqual(value.reader.rejected_query_count,640)
        self.assertEqual(len(value.reader.rejected_queries),32)

    def test_pid_reuse_keeps_old_admitted_handle_and_refuses_new_target(self):
        root=HeldQueryHarness.row(10,1,2000,code=0)
        child=HeldQueryHarness.row(11,10,2100)
        value=self.harness([root,child]);value.sample()
        value.rows[11]=HeldQueryHarness.row(11,10,3000)
        value.sample()
        self.assertIn('pid_reuse_rejected:11',value.tree.errors)
        self.assertEqual(set(value.reader.held),{(10,2000),(11,2100)})
        process=mock.Mock();process.poll.return_value=0
        cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertFalse(value.terminated)
        self.assertTrue(any(call.args==(0x1001,False,11) for call in value.kernel.OpenProcess.call_args_list))

    def test_sample_exception_retires_only_queries_not_admitted_before_exception(self):
        root=HeldQueryHarness.row(10,1,2000)
        value=self.harness([root]);value.sample()
        foreign=HeldQueryHarness.row(20,10,1000);value.rows[20]=foreign
        def interrupted_sample():
            value.reader.observe(foreign)
            raise LookupError('after query, before admission')
        interrupted=types.SimpleNamespace(latest=value.tree.latest,sample=interrupted_sample)
        with self.assertRaisesRegex(LookupError,'before admission'):value.sample(interrupted)
        self.assertEqual(set(value.reader.held),{(10,2000)})

    def test_live_root_cleanup_uses_owned_handle_and_only_current_admitted_children(self):
        root=HeldQueryHarness.row(10,1,2000,code=0)
        child=HeldQueryHarness.row(11,10,2100)
        foreign=HeldQueryHarness.row(20,11,1000)
        value=self.harness([root,child,foreign]);value.sample()
        process=mock.Mock(pid=10);process.poll.return_value=None
        process.kill.side_effect=lambda:setattr(process.poll,'return_value',0)
        with mock.patch.object(cold.subprocess,'run') as numeric_tree_kill:
            cold.kill_owned_tree(process,value.reader,value.tree)
        process.kill.assert_called_once_with()
        numeric_tree_kill.assert_not_called()
        self.assertEqual(value.terminated,[(11,2100,124)])

    def test_unreadable_admitted_child_does_not_strand_later_children(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),
              HeldQueryHarness.row(11,10,2100),HeldQueryHarness.row(12,10,2200)]
        value=self.harness(rows);value.sample()
        value.bad_queries.add((11,2100))
        process=mock.Mock();process.poll.return_value=0
        with self.assertRaisesRegex(RuntimeError,'pid=11, start=2100'):
            cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertEqual(value.terminated,[(12,2200,124)])
        # Independent cleanup is not permission to omit a failed lifetime row.
        with self.assertRaises(OSError):value.reader.final_rows()

    def test_multiple_readback_failures_are_aggregated_after_other_children(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),
              *[HeldQueryHarness.row(pid,10,1000+pid*100) for pid in (11,12,13)]]
        value=self.harness(rows);value.sample()
        value.bad_queries.update({(11,2100),(12,2200)})
        process=mock.Mock();process.poll.return_value=0
        with self.assertRaises(RuntimeError) as caught:
            cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertIn('pid=11, start=2100',str(caught.exception))
        self.assertIn('pid=12, start=2200',str(caught.exception))
        self.assertEqual(value.terminated,[(13,2300,124)])

    def test_root_termination_and_join_failures_do_not_skip_admitted_children(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),HeldQueryHarness.row(11,10,2100)]
        value=self.harness(rows);value.sample()
        process=mock.Mock();process.poll.return_value=None
        process.kill.side_effect=OSError('root kill failure')
        process.wait.side_effect=TimeoutError('root join failure')
        with self.assertRaises(RuntimeError) as caught:
            cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertIn('root termination: OSError: root kill failure',str(caught.exception))
        self.assertIn('root join: TimeoutError: root join failure',str(caught.exception))
        self.assertEqual(value.terminated,[(11,2100,124)])
        process.wait.assert_called_once_with(timeout=10)

    def test_termination_and_closure_failures_do_not_skip_remaining_children(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),
              HeldQueryHarness.row(11,10,2100),HeldQueryHarness.row(12,10,2200)]
        value=self.harness(rows);value.sample()
        held_first=value.reader.held[(11,2100)][0]
        def terminate(handle,code):
            return False if value.handles[handle]['pid']==11 else value.terminate(handle,code)
        def close(handle):
            result=value.close(handle)
            return False if value.handles[handle]['pid']==11 and handle!=held_first else result
        value.kernel.TerminateProcess.side_effect=terminate
        value.kernel.CloseHandle.side_effect=close
        process=mock.Mock();process.poll.return_value=0
        with self.assertRaises(RuntimeError) as caught:
            cold.kill_owned_tree(process,value.reader,value.tree)
        self.assertIn('Owned process termination failed',str(caught.exception))
        self.assertIn('Termination handle closure failed',str(caught.exception))
        self.assertEqual(value.terminated,[(12,2200,124)])

    def test_live_open_failure_is_reported_but_observed_exit_race_is_allowed(self):
        for exited in (False,True):
            with self.subTest(exited=exited):
                rows=[HeldQueryHarness.row(10,1,2000,code=0),
                      HeldQueryHarness.row(11,10,2100),HeldQueryHarness.row(12,10,2200)]
                value=self.harness(rows);value.sample()
                held_first=value.reader.held[(11,2100)][0]
                def open_process(access,inherit,pid):
                    if access==0x1001 and pid==11:
                        if exited:value.handles[held_first]['exit_code']=0
                        return 0
                    return value.open(access,inherit,pid)
                value.kernel.OpenProcess.side_effect=open_process
                process=mock.Mock();process.poll.return_value=0
                if exited:
                    cold.kill_owned_tree(process,value.reader,value.tree)
                else:
                    with self.assertRaisesRegex(RuntimeError,'Live admitted process could not be opened'):
                        cold.kill_owned_tree(process,value.reader,value.tree)
                self.assertEqual(value.terminated,[(12,2200,124)])

    def test_failed_query_handle_closures_retain_exact_owners_and_aggregate(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),
              HeldQueryHarness.row(11,10,2100),HeldQueryHarness.row(12,10,2200)]
        value=self.harness(rows);value.sample()
        failed={(10,2000),(11,2100)}
        failed_handles={value.reader.held[key][0] for key in failed}
        value.kernel.CloseHandle.side_effect=lambda handle:False if handle in failed_handles else value.close(handle)
        with self.assertRaises(RuntimeError) as caught:value.reader.close()
        self.assertIn('pid=10, start=2000',str(caught.exception))
        self.assertIn('pid=11, start=2100',str(caught.exception))
        self.assertEqual(set(value.reader.held),failed)
        value.kernel.CloseHandle.side_effect=value.close
        value.reader.close()
        self.assertFalse(value.reader.held)

    def test_rejected_query_closure_failures_retain_no_process_authority(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),HeldQueryHarness.row(11,10,2100),
              *[HeldQueryHarness.row(pid,11,1000+pid) for pid in (20,21,22)]]
        value=self.harness(rows)
        value.kernel.CloseHandle.side_effect=lambda handle:False if value.handles[handle]['pid'] in (20,21) else value.close(handle)
        try:
            with self.assertRaises(RuntimeError) as caught:value.sample()
            self.assertIn('pid=20, start=1020',str(caught.exception))
            self.assertIn('pid=21, start=1021',str(caught.exception))
            self.assertEqual(set(value.reader.held),{(10,2000),(11,2100)})
            self.assertEqual(set(value.reader.pending_query_closures.values()),{(20,1020),(21,1021)})
            self.assertEqual(value.reader.rejected_query_receipt()['unretired_query_handle_count'],2)
            self.assertEqual({row['pid'] for row in value.reader.final_rows()},{10,11})
            self.assertTrue(any(value.handles[handle]['pid']==22 for handle in value.closed))
            process=mock.Mock();process.poll.return_value=0
            cold.kill_owned_tree(process,value.reader,value.tree)
            self.assertEqual(value.terminated,[(11,2100,124)])
            with self.assertRaises(RuntimeError):value.reader.retire_unadmitted(value.tree.latest)
            self.assertEqual(value.reader.rejected_query_count,3)
        finally:
            value.kernel.CloseHandle.side_effect=value.close
        value.reader.close()
        self.assertFalse(value.reader.pending_query_closures)
        self.assertEqual(value.reader.rejected_query_receipt()['unretired_query_handle_count'],0)

    def test_rejected_and_admitted_closure_failures_are_independently_aggregated(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0),HeldQueryHarness.row(11,10,2100),
              HeldQueryHarness.row(20,11,1000)]
        value=self.harness(rows)
        value.kernel.CloseHandle.side_effect=lambda handle:False if value.handles[handle]['pid']==20 else value.close(handle)
        try:
            with self.assertRaises(RuntimeError):value.sample()
            value.kernel.CloseHandle.side_effect=lambda handle:False if value.handles[handle]['pid'] in (10,20) else value.close(handle)
            with self.assertRaises(RuntimeError) as caught:value.reader.close()
            self.assertIn('pid=10, start=2000',str(caught.exception))
            self.assertIn('pid=20, start=1000',str(caught.exception))
            self.assertEqual(set(value.reader.held),{(10,2000)})
            self.assertEqual(set(value.reader.pending_query_closures.values()),{(20,1000)})
            self.assertTrue(any(value.handles[handle]['pid']==11 for handle in value.closed))
        finally:
            value.kernel.CloseHandle.side_effect=value.close
        value.reader.close()
        self.assertFalse(value.reader.held)
        self.assertFalse(value.reader.pending_query_closures)

    def test_failed_partial_observation_retains_failed_handle_closure(self):
        rows=[HeldQueryHarness.row(10,1,2000,code=0)]
        value=self.harness(rows);value.sample()
        foreign=HeldQueryHarness.row(20,10,1000);value.rows[20]=foreign
        value.kernel.QueryFullProcessImageNameW.side_effect=OSError('image observation failed')
        value.kernel.CloseHandle.side_effect=lambda handle:False if value.handles[handle]['pid']==20 else value.close(handle)
        try:
            with self.assertRaises(RuntimeError) as caught:value.reader.observe(foreign)
            self.assertIn('image observation failed',str(caught.exception))
            self.assertIn('pid=20, start=1000',str(caught.exception))
            self.assertEqual(set(value.reader.held),{(10,2000)})
            self.assertEqual(set(value.reader.pending_query_closures.values()),{(20,1000)})
        finally:
            value.kernel.CloseHandle.side_effect=value.close
        value.reader.close()
        self.assertFalse(value.reader.pending_query_closures)

    def test_admitted_live_or_failed_children_remain_visible_and_strictly_refused(self):
        for field,value in [('exited',False),('exit_code',1)]:
            with self.subTest(field=field):
                process,lifetimes,resources,log=execution()
                lifetimes['rows'][-1][field]=value
                reader=types.SimpleNamespace(final_rows=lambda:lifetimes['rows'])
                tree=types.SimpleNamespace(latest={(row['pid'],row['start_id']):row for row in lifetimes['rows']})
                self.assertEqual(cold.admitted_lifetime_rows(reader,tree),lifetimes['rows'])
                with self.assertRaisesRegex(RuntimeError,'still live, failed'):
                    cold.validate_execution(process,lifetimes,resources,log)


class ColdControls(unittest.TestCase):
    def reject(self,call):
        with self.assertRaises((RuntimeError,ValueError,KeyError)):call()

    def test_unarmed_cannot_execute(self):
        value=request();value.update(armed=False)
        for k in ('package_run_id','package_artifact_id','package_artifact_name','package_sha256','package_bytes','manifest_sha256'):value[k]=None
        self.assertEqual(cold.validate_request(value,armed=False),value)
        self.reject(lambda:cold.validate_request(value))

    def test_exact_request_source_and_watchdog(self):
        cold.validate_request(request())
        for key,value in [('application_source','0'*40),('timeout_seconds',600),('package_sha256','0'*64),('package_bytes',True),('package_filename','other.zip')]:
            item=request();item[key]=value;self.reject(lambda:cold.validate_request(item))

    def test_artifact_run_and_source(self):
        req=request();meta={'id':req['package_artifact_id'],'name':req['package_artifact_name'],'expired':False,
                            'workflow_run':{'id':req['package_run_id'],'head_sha':cold.APPLICATION}}
        cold.validate_metadata(meta,req)
        wrong=copy.deepcopy(meta);wrong['workflow_run']['head_sha']='0'*40
        self.reject(lambda:cold.validate_metadata(wrong,req))
        wrong=copy.deepcopy(meta);wrong['expired']=True
        self.reject(lambda:cold.validate_metadata(wrong,req))

    def test_portable_paths(self):
        self.assertEqual(str(cold.relative('safe/file.png')),str(Path('safe/file.png')))
        for name in ('/outside.png','C:/outside','safe\\outside','../outside','x/../y','x//y','x/CON.txt','x/file.','x/evil\x00name'):
            with self.subTest(name=name):self.reject(lambda:cold.relative(name))

    def test_symlink_ancestor_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'root';root.mkdir();outside=Path(tmp)/'outside';outside.mkdir();(outside/'x').write_text('x')
            try:(root/'link').symlink_to(outside,target_is_directory=True)
            except OSError:self.skipTest('Host does not permit unprivileged symlink creation')
            self.reject(lambda:cold.path_in(root,'link/x'))

    def test_nested_record_basename_is_not_ignored(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'cold-launch.json').write_text('{}')
            before=cold.evidence_inventory(root)
            (root/'nested').mkdir();(root/'nested/cold-launch.json').write_text('unregistered')
            after=cold.evidence_inventory(root)
            self.assertIn('nested/cold-launch.json',after)
            self.reject(lambda:cold.require(before==after,'Unregistered nested record'))

    def archive(self,folder,extra='extra/safe.txt'):
        path=folder/'package.zip'
        files={cold.LAUNCHER:b'command',cold.CONSOLE:b'console',cold.GUI:b'engine','godot/project.godot':b'project',extra:b'extra'}
        manifest={'schema':'strata3-workbench-evaluation-v1','source_commit':cold.APPLICATION,'source_tree':cold.TREE,
            'draft_hold':True,'files_sha256':{k:hashlib.sha256(v).hexdigest() for k,v in files.items()}}
        raw=json.dumps(manifest).encode();files[cold.MANIFEST]=raw
        with zipfile.ZipFile(path,'w') as archive:
            for name,data in files.items():archive.writestr(name,data)
        req=request();req.update(package_sha256=cold.sha(path),package_bytes=path.stat().st_size,manifest_sha256=hashlib.sha256(raw).hexdigest())
        return path,req

    def test_archive_and_exact_fresh_extraction(self):
        with tempfile.TemporaryDirectory() as tmp:
            path,req=self.archive(Path(tmp));manifest,files=cold.inspect_archive(path,req)
            destination=Path(tmp)/'fresh spaced folder';cold.extract_archive(path,destination,files)
            self.assertEqual(cold.snapshot(destination),files)
            self.reject(lambda:cold.extract_archive(path,destination,files))
            req['package_sha256']='0'*64;self.reject(lambda:cold.inspect_archive(path,req))

    def test_raw_zip_nul_rejected_before_truncation(self):
        with tempfile.TemporaryDirectory() as tmp:
            path,req=self.archive(Path(tmp),'extra/safe.txt')
            data=path.read_bytes().replace(b'extra/safe.txt',b'extra\x00safe.txt')
            path.write_bytes(data);req.update(package_sha256=cold.sha(path),package_bytes=len(data))
            with zipfile.ZipFile(path) as z:
                item=[x for x in z.infolist() if '\x00' in x.orig_filename][0]
                self.assertNotEqual(item.orig_filename,item.filename)
            self.reject(lambda:cold.inspect_archive(path,req))

    def test_raw_zip_backslash_rejected_on_all_hosts(self):
        with tempfile.TemporaryDirectory() as tmp:
            path,req=self.archive(Path(tmp),'extra/safe.txt')
            data=path.read_bytes().replace(b'extra/safe.txt',b'extra\\safe.txt')
            path.write_bytes(data);req.update(package_sha256=cold.sha(path),package_bytes=len(data))
            self.reject(lambda:cold.inspect_archive(path,req))

    def test_prepopulated_cache_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path,req=self.archive(Path(tmp),'godot/.godot/imported.bin')
            self.reject(lambda:cold.inspect_archive(path,req))

    def test_actual_ordered_tree_positive_and_cross_host_command(self):
        values=execution();result=cold.validate_execution(*values)
        self.assertEqual(result['cold_import_command_seconds'],9)
        self.assertEqual(result['ordinary_workbench_command_seconds'],88)
        self.assertIn(' /d /s /c ""D:\\a\\',values[0]['command'])

    def test_false_admission_or_error_rejected(self):
        values=execution()
        for old,new in [('[2048, 2048]','[320, 240]'),('"strata_enabled": false','"strata_enabled": true'),
                        ('"worker_id": "-9223372036854775807"','"worker_id": "0"')]:
            altered=list(copy.deepcopy(values));altered[3]=altered[3].replace(old,new)
            self.reject(lambda:cold.validate_execution(*altered))
        altered=list(values);altered[3]+='SCRIPT ERROR: hidden failure\n';self.reject(lambda:cold.validate_execution(*altered))

    def test_missing_or_live_engine_rejected(self):
        values=list(execution());values[1]['rows'].pop()
        self.reject(lambda:cold.validate_execution(*values))
        values=list(execution());values[1]['rows'][-1]['exited']=False
        self.reject(lambda:cold.validate_execution(*values))

    def test_other_runtime_or_wrong_parent_rejected(self):
        for key,value in [('image_path',r'C:\other\Godot_v4.7-stable_win64.exe'),('parent_pid',999)]:
            values=list(execution());values[1]['rows'][-1][key]=value
            self.reject(lambda:cold.validate_execution(*values))

    def test_changed_lifetime_or_overlapping_stages_rejected(self):
        values=list(execution());values[1]['rows'][1]['lifetime_seconds']+=1
        self.reject(lambda:cold.validate_execution(*values))
        values=list(execution());row=values[1]['rows'][1];row['exit_filetime_100ns']+=100000000;row['lifetime_seconds']+=10
        self.reject(lambda:cold.validate_execution(*values))

    def test_wrong_process_clock_rejected(self):
        values=list(execution());values[0]['started_unix_seconds']+=60
        self.reject(lambda:cold.validate_execution(*values))

    def test_unbounded_real_lifetime_cannot_hide_behind_short_wall(self):
        values=list(execution());root=values[1]['rows'][0]
        root['exit_filetime_100ns']+=2000000000;root['lifetime_seconds']+=200
        self.reject(lambda:cold.validate_execution(*values))

    def test_changed_resource_aggregate_rejected(self):
        values=list(execution());values[2]['samples'][0]['tree_cpu_seconds_observed']+=1
        self.reject(lambda:cold.validate_execution(*values))

    def test_wrong_command_or_timeout_rejected(self):
        for key,value in [('command','fake.exe --workbench'),('timed_out',True),('exit_code',1),('timeout_seconds',600)]:
            values=list(execution());values[0][key]=value;self.reject(lambda:cold.validate_execution(*values))

    def test_query_constructor_failure_precedes_process_creation(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp);exe=folder/'cmd.exe';exe.write_bytes(b'placeholder')
            with mock.patch.object(cold.sys,'platform','win32'),mock.patch.dict(cold.os.environ,{'ComSpec':str(exe)}),\
                 mock.patch.object(cold,'lifetime_reader',side_effect=RuntimeError('query constructor failed')),\
                 mock.patch.object(cold.subprocess,'Popen') as popen:
                self.reject(lambda:cold.execute_launcher(folder,folder/'evidence',mock.Mock()))
                popen.assert_not_called()
            receipt=json.loads((folder/'evidence/process.json').read_text())
            self.assertIn('query constructor failed',receipt['failure'])

    def test_tree_constructor_failure_cleans_owned_process_and_retains_cleanup_error(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder=Path(tmp);exe=folder/'cmd.exe';exe.write_bytes(b'placeholder')
            reader=mock.Mock();reader.final_rows.return_value=[]
            reader.rejected_query_receipt.return_value={'count':0,'observations':[]}
            process=mock.Mock(pid=123,returncode=None)
            metrics=mock.Mock();metrics.ProcessTree.side_effect=RuntimeError('tree constructor failed')
            with mock.patch.object(cold.sys,'platform','win32'),mock.patch.dict(cold.os.environ,{'ComSpec':str(exe)}),\
                 mock.patch.object(cold,'lifetime_reader',return_value=reader),\
                 mock.patch.object(cold.subprocess,'Popen',return_value=process),\
                 mock.patch.object(cold,'kill_owned_tree',side_effect=RuntimeError('cleanup failed')) as cleanup:
                self.reject(lambda:cold.execute_launcher(folder,folder/'evidence',metrics))
                cleanup.assert_called_once_with(process,reader,None);reader.close.assert_called_once()
            receipt=json.loads((folder/'evidence/process.json').read_text())
            self.assertIn('tree constructor failed',receipt['failure'])
            self.assertEqual(receipt['cleanup_errors'],['RuntimeError: cleanup failed'])
            self.assertTrue((folder/'evidence/resources.json').is_file())


    def test_rejected_pid_reuse_handle_is_not_owned_or_cleaned_up(self):
        admitted={'pid':6296,'parent_pid':2032,'start_id':2000,'image_path':'git.exe',
                  'exited':True,'exit_code':0,'creation_filetime_100ns':2000,
                  'exit_filetime_100ns':2100,'lifetime_seconds':0.00001,'final_cpu_seconds':0.01}
        # This mirrors the retained sequence-14 refusal: the system process was
        # older than the later git.exe whose numeric PID appeared as its parent.
        rejected={'pid':6356,'parent_pid':6296,'start_id':1000,'image_path':r'C:\\Windows\\System32\\winlogon.exe',
                  'exited':False,'exit_code':259,'creation_filetime_100ns':1000,
                  'exit_filetime_100ns':None,'lifetime_seconds':None,'final_cpu_seconds':0.125}
        reader=mock.Mock();reader.final_rows.return_value=[admitted,rejected];reader.kernel=mock.Mock()
        reader.held={(admitted['pid'],admitted['start_id']):(1,dict(admitted)),
                     (rejected['pid'],rejected['start_id']):(2,dict(rejected))}
        reader.times.side_effect=lambda handle:[2000,2100,0,0] if handle==1 else (_ for _ in ()).throw(
            AssertionError('Unadmitted handle must not be read for cleanup'))
        def read_exit(handle,code):
            self.assertEqual(handle,1);code._obj.value=0;return True
        reader.kernel.GetExitCodeProcess.side_effect=read_exit
        tree=types.SimpleNamespace(latest={(admitted['pid'],admitted['start_id']):dict(admitted)})
        self.assertEqual(cold.admitted_lifetime_rows(reader,tree),[admitted])
        self.assertEqual(cold.admitted_lifetime_rows(reader,None),[])
        process=mock.Mock();process.poll.return_value=0
        cold.kill_owned_tree(process,reader,tree)
        reader.kernel.OpenProcess.assert_not_called()

    def test_dynamic_package_load_enters_required_source_inventory(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp).resolve()
            (root/'tools/ci').mkdir(parents=True)
            package=root/'tools/package_strata3_workbench.py'
            package.write_bytes(('\n'.join([
                'from pathlib import Path',
                'from types import SimpleNamespace',
                'ROOT=Path(__file__).resolve().parents[1]',
                'optics=SimpleNamespace(ROOT=ROOT,identity=lambda:dict(source_commit='+repr(cold.APPLICATION)+'))',
                'compatibility=SimpleNamespace(ROOT=ROOT)',
                '',
            ])).encode('utf-8'))
            metric_path=root/'tools/ci/strata_process_metrics.py'
            metric_path.write_bytes(b'# Source-inventory fixture; never runs a child process.\n')
            metric_module=types.ModuleType('strata003_cold_test_metrics')
            metric_module.__file__=str(metric_path)
            def git_read(checkout,*args):
                self.assertEqual(Path(checkout),root)
                if args==('rev-parse','HEAD'):return cold.APPLICATION.encode()
                if args==('rev-parse','HEAD^{tree}'):return cold.TREE.encode()
                if args==('show',cold.APPLICATION+':tools/package_strata3_workbench.py'):return package.read_bytes()
                if args==('show',cold.APPLICATION+':tools/ci/strata_process_metrics.py'):return metric_path.read_bytes()
                raise AssertionError('Unexpected frozen-source query: '+repr(args))
            old_path=list(cold.sys.path)
            try:
                with mock.patch.object(cold,'git',side_effect=git_read),\
                     mock.patch.dict(cold.sys.modules,{'strata003_cold_test_metrics':metric_module}):
                    loaded=cold.application_tools(root)
                    self.assertIs(cold.sys.modules['strata003_frozen_package_verifier'],loaded)
                    self.assertEqual(cold.verifier_inputs(root),{
                        'tools/package_strata3_workbench.py':cold.sha(package),
                        'tools/ci/strata_process_metrics.py':cold.sha(metric_path),
                    })
            finally:
                cold.sys.path[:]=old_path

    def test_failed_dynamic_package_load_removes_incomplete_registration(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp).resolve()
            (root/'tools').mkdir()
            (root/'tools/package_strata3_workbench.py').write_bytes(
                b"raise RuntimeError('deliberate package load failure')\n")
            def git_read(checkout,*args):
                self.assertEqual(Path(checkout),root)
                if args==('rev-parse','HEAD'):return cold.APPLICATION.encode()
                if args==('rev-parse','HEAD^{tree}'):return cold.TREE.encode()
                raise AssertionError('Unexpected frozen-source query: '+repr(args))
            old_path=list(cold.sys.path)
            try:
                with mock.patch.object(cold,'git',side_effect=git_read),mock.patch.dict(cold.sys.modules):
                    cold.sys.modules.pop('strata003_frozen_package_verifier',None)
                    with self.assertRaisesRegex(RuntimeError,'deliberate package load failure'):
                        cold.application_tools(root)
                    self.assertNotIn('strata003_frozen_package_verifier',cold.sys.modules)
            finally:
                cold.sys.path[:]=old_path


if __name__=='__main__':unittest.main()
