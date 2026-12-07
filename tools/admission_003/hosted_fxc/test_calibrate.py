"""Synthetic files and fake child handles only: no compiler/network/engine."""
import contextlib
import datetime as dt
import gzip
import io
import json
import os
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch, Mock
import subprocess
import zipfile
import calibrate as c


def inputs():
    hlsl = b'@@ PIXEL OUTPUT @@'+b' '* (205071-18)
    pixel = b'DXBC'+b'X'*(589072-4)
    expanded = bytearray(818942)
    expanded[17035:17035+205071] = hlsl
    expanded[227854:227854+589072] = pixel
    compressed = gzip.compress(expanded)
    compressed += b'\0'*(124961-len(compressed))
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, 'w', zipfile.ZIP_DEFLATED) as z:z.writestr(c.PREFIX+'synthetic.cache', compressed)
    archive = stream.getvalue()
    metadata = {'id': c.ARTIFACT, 'name': 'rapier-production-independent-archive-review-47787045760-1',
                'size_in_bytes': len(archive), 'digest': 'sha256:'+c.digest(archive),
                'workflow_run': {'id': c.PRODUCER, 'head_sha': c.SOURCE}}
    pins = dict(ARCHIVE_BYTES=len(archive), ARCHIVE_SHA=c.digest(archive), CACHE_SHA=c.digest(compressed),
                EXPANDED_SHA=c.digest(expanded), HLSL_SHA=c.digest(hlsl), PIXEL_SHA=c.digest(pixel))
    return metadata, archive, hlsl, pixel, pins


def trial(compiler, pixel):
    rows = [dict(event='compiler_configuration', module=compiler, flags1_pinned_angle_default=49152, flags2=0,
                 entry='main', target='ps_5_0', loop_flatten_macro='1', template_bytes=205071),
            dict(event='phase_end', phase='D3DCompile', hresult=0, wall_seconds=1.2,
                 own_user_seconds=1.1, own_kernel_seconds=0.01),
            dict(event='binary_result', bytes=len(pixel), actual_retained_dxbc_byte_equal=True)]
    return rows


def valid_signature():
    return {'status':'Valid','subject':'CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, C=US',
            'thumbprint':'A'*40,'signature_type':'Authenticode'}


class Tests(unittest.TestCase):
    def test_inert_default_and_missing_execution_parameters(self):
        with patch.object(c, 'execute', side_effect=AssertionError('No execution')), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(c.main([]), 0)
            with self.assertRaises(ValueError):c.main(['--execute'])

    def test_exact_payload_authentication_and_bounds(self):
        metadata, archive, hlsl, pixel, pins = inputs()
        with patch.multiple(c, **pins):
            actual_hlsl, actual_pixel, proof = c.authenticate(metadata, archive)
            self.assertEqual((actual_hlsl, actual_pixel), (hlsl, pixel));self.assertTrue(proof['zip_crc_checked'])
            with self.assertRaises(ValueError):c.authenticate(metadata, archive+b'changed')
            with patch.object(c, 'HLSL_SHA', '0'*64):
                with self.assertRaises(ValueError):c.authenticate(metadata, archive)

    def test_api_refusals_precede_any_zip_parse(self):
        metadata, archive, _h, _p, pins = inputs()
        for scope in ('source', 'run', 'id'):
            bad = json.loads(json.dumps(metadata))
            if scope=='source':bad['workflow_run']['head_sha']='0'*40
            elif scope=='run':bad['workflow_run']['id']+=1
            else:bad['id']+=1
            with patch.multiple(c, **pins), patch.object(c.zipfile, 'ZipFile', side_effect=AssertionError('No unauthenticated parse')):
                with self.assertRaises(ValueError):c.authenticate(bad, archive)

    def test_crc_failure_precedes_any_cache_payload_read(self):
        metadata,archive,_h,_p,pins=inputs()
        with patch.multiple(c,**pins),patch.object(c.zipfile,'ZipFile') as factory:
            bundle=factory.return_value.__enter__.return_value
            bundle.infolist.return_value=[SimpleNamespace(filename=c.PREFIX+'synthetic.cache',file_size=124961)]
            bundle.testzip.return_value='synthetic-corrupt-member'
            with self.assertRaisesRegex(ValueError,'CRC'):c.authenticate(metadata,archive)
            bundle.read.assert_not_called()

    def test_seven_profiles_unique_no_git_flags_or_auth_leak(self):
        with tempfile.TemporaryDirectory() as d:
            base = {'PATH':'retained','GIT_INDEX_FILE':'owner','CL':'override','GH_TOKEN':'secret'}
            a=c.clean_environment(base,Path(d)/'a');b=c.clean_environment(base,Path(d)/'b')
            self.assertEqual(len({a[k] for k in c.PROFILE_KEYS}),7)
            self.assertFalse({a[k] for k in c.PROFILE_KEYS}&{b[k] for k in c.PROFILE_KEYS})
            self.assertNotIn('GH_TOKEN',a);self.assertNotIn('GIT_INDEX_FILE',a);self.assertNotIn('CL',a)
            self.assertEqual(base['GH_TOKEN'],'secret')
            with self.assertRaises(ValueError):c.clean_environment(base,Path(d)/'a')

    def test_actual_path_flags_phase_and_byte_identity(self):
        pixel=b'DXBC'+b'x'*(589072-4);compiler=str(Path('system32/compiler.dll').absolute())
        with patch.object(c,'PIXEL_SHA',c.digest(pixel)):
            rows=trial(compiler,pixel)
            self.assertTrue(c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in rows),pixel,compiler)['byte_identity'])
            for change in ('module','flags','phase','hresult','nan','bytes'):
                altered=trial(compiler,pixel)
                if change=='module':altered[0]['module']='another.dll'
                elif change=='flags':altered[0]['flags1_pinned_angle_default']=0
                elif change=='phase':altered[1]['phase']='WARP'
                elif change=='hresult':altered[1]['hresult']=-1
                elif change=='nan':altered[1]['wall_seconds']=float('nan')
                else:altered[2]['actual_retained_dxbc_byte_equal']=False
                with self.assertRaises(ValueError):c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in altered),pixel,compiler)
            with self.assertRaises(ValueError):c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in rows),pixel[:-1]+b'z',compiler)

    def test_two_children_literal_ceiling_and_identity_failure_stops(self):
        _m,_a,hlsl,pixel,pins=inputs()
        with tempfile.TemporaryDirectory() as d:
            public=Path(d);(public/'input.hlsl').write_bytes(hlsl);(public/'expected.dxbc').write_bytes(pixel)
            exe=public/'synthetic.exe';exe.write_bytes(b'not executable');compiler=str(public/'system32.dll');calls=[]
            def fake(command,*,timeout,output):
                calls.append((command,timeout));Path(command[4]).write_bytes(pixel)
                output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(compiler,pixel)))
            deadline=dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=10)
            with patch.multiple(c,**{k:v for k,v in pins.items() if k in ('HLSL_SHA','PIXEL_SHA')}):
                results=[];c.compile_trials(SimpleNamespace(run=fake),exe,public,compiler,c.sha(exe),deadline,results)
                self.assertEqual(len(results),2);self.assertEqual([t for _,t in calls],[180,180])
                calls.clear()
                def fail(*args,**kw):calls.append(1);raise ValueError('Synthetic first-child failure')
                with self.assertRaises(ValueError):c.compile_trials(SimpleNamespace(run=fail),exe,public,compiler,c.sha(exe),deadline,[])
                self.assertEqual(len(calls),1)
                with self.assertRaises(ValueError):c.compile_trials(SimpleNamespace(run=fail),exe,public,compiler,c.sha(exe),dt.datetime.now(dt.timezone.utc)+dt.timedelta(seconds=300),[])

    def test_preserved_compile_body_and_no_device_entrypoint(self):
        code=(c.HERE/'probe.cpp').read_bytes()
        self.assertEqual(c.digest(code),c.PROBE_SHA)
        self.assertNotIn(b'D3D11CreateDevice',code);self.assertNotIn(b'int warp(',code)
        self.assertIn(b'D3DCOMPILE_OPTIMIZATION_LEVEL2',code)
        self.assertIn(b'ANGLE_ENABLE_LOOP_FLATTEN',code)

    def test_duplicate_and_nonfinite_json_are_refused(self):
        for raw in (b'{"a":1,"a":2}',b'{"a":NaN}'):
            with self.assertRaises(ValueError):c.decode(raw)

    def test_build_binds_chosen_link_and_sdk_path_without_global_changes(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);vs=root/'VS';vc=vs/'VC/Tools/MSVC/14.1.2';vc_bin=vc/'bin/Hostx64/x64'
            vc_bin.mkdir(parents=True)
            for name in ('cl.exe','link.exe'):(vc_bin/name).write_bytes(b'not executable '+name.encode())
            setting=vs/'VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt';setting.parent.mkdir(parents=True);setting.write_text('14.1.2')
            sdk=root/'Windows Kits/10';include=sdk/'Include/10.0.1.0';sdk_bin=sdk/'bin/10.0.1.0/x64'
            for name in ('ucrt','um','shared'):(include/name).mkdir(parents=True)
            sdk_bin.mkdir(parents=True);(sdk_bin/'mt.exe').write_bytes(b'not executable mt')
            output=root/'output';(output/'public').mkdir(parents=True);calls=[]
            def fake(command,**kwargs):
                calls.append((command,kwargs))
                if len(calls)==1:return SimpleNamespace(returncode=0,stdout=str(vs).encode(),stderr=b'')
                (output/'probe.exe').write_bytes(b'not executable generated probe')
                return SimpleNamespace(returncode=0,stdout=b'synthetic build',stderr=b'')
            with patch.dict(os.environ,{'ProgramFiles(x86)':str(root),'PATH':'inherited-path'}):
                _exe,proof=c.build_probe(SimpleNamespace(run=fake),output)
                self.assertEqual(os.environ['PATH'],'inherited-path')
            self.assertEqual(calls[1][1]['additions']['PATH'].split(';')[:2],[str(vc_bin),str(sdk_bin)])
            self.assertEqual(proof['link_sha256'],c.sha(vc_bin/'link.exe'))
            self.assertEqual(proof['mt_sha256'],c.sha(sdk_bin/'mt.exe'))

    def test_timeout_stops_only_held_owned_tree_and_preserves_primary_timeout(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);timeout=subprocess.TimeoutExpired(['synthetic-cl'],180)
            process=SimpleNamespace(pid=123,wait=Mock(side_effect=[timeout,0]),poll=Mock(return_value=None),kill=Mock())
            killer=SimpleNamespace(wait=Mock(return_value=0),kill=Mock())
            children=c.Children(root)
            with patch.object(c,'system_directory',return_value=root/'System32'), \
                    patch.object(c.subprocess,'Popen',side_effect=[process,killer]) as start:
                with self.assertRaises(subprocess.TimeoutExpired) as caught:children.run(['synthetic-cl'],timeout=180)
            self.assertIs(caught.exception,timeout)
            command=start.call_args_list[1].args[0]
            self.assertEqual(command,[str(root/'System32/taskkill.exe'),'/PID','123','/T','/F'])
            self.assertEqual(start.call_count,2)  # Primary plus cleanup, no second trial.
            a=start.call_args_list[0].kwargs['env'];b=start.call_args_list[1].kwargs['env']
            self.assertFalse({a[k] for k in c.PROFILE_KEYS}&{b[k] for k in c.PROFILE_KEYS})
            row=next(r for r in children.rows if r.get('timed_out'))
            self.assertEqual(row['timeout_seconds'],180);self.assertTrue(row['cleanup']['root_joined'])

    def test_timeout_already_exited_root_never_targets_released_pid(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);timeout=subprocess.TimeoutExpired(['synthetic-cl'],180)
            process=SimpleNamespace(pid=123,wait=Mock(side_effect=[timeout,0]),poll=Mock(return_value=0),kill=Mock())
            children=c.Children(root)
            with patch.object(c,'system_directory') as system, \
                    patch.object(c.subprocess,'Popen',return_value=process) as start:
                with self.assertRaises(subprocess.TimeoutExpired) as caught:children.run(['synthetic-cl'],timeout=180)
            self.assertIs(caught.exception,timeout)
            self.assertEqual(start.call_count,1)  # No taskkill or successor trial.
            system.assert_not_called();process.kill.assert_not_called()
            process.wait.assert_called_with(timeout=0)
            cleanup=next(r for r in children.rows if r.get('timed_out'))['cleanup']
            self.assertFalse(cleanup['tree_requested']);self.assertTrue(cleanup['root_joined'])
            self.assertTrue(cleanup['root_exited_before_tree_request'])
            self.assertTrue(cleanup['descendant_cleanup_unresolved'])
            self.assertFalse(cleanup['tree_cleanup_confirmed'])

    def test_failed_second_trial_keeps_first_and_final_provenance(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);expected={}
            for name in ('helper','probe','hlsl','pixel','executable'):
                path=root/name;path.write_bytes(name.encode());expected[name]=(path,c.sha(path))
            original={'byte_identity':True,'pixel_sha256':'retained-first-trial'}
            before={'path':'System32/d3dcompiler_47.dll','sha256':'before','file_version':'1.2.3.4'}
            report={'status':'failed','errors':['TimeoutExpired: second child'],'trials':[dict(original)],'compiler_before':before}
            with patch.object(c,'compiler_metadata',return_value=dict(before)):c.retain_afterchecks(report,expected)
            self.assertEqual(report['status'],'failed');self.assertEqual(report['errors'][0],'TimeoutExpired: second child')
            self.assertEqual(report['trials'],[original]);self.assertTrue(all(r['matched'] for r in report['provenance_after'].values()))
            self.assertEqual(report['compiler_after'],before)
            expected['executable'][0].write_bytes(b'changed executable')
            with patch.object(c,'compiler_metadata',return_value={**before,'sha256':'changed'}):c.retain_afterchecks(report,expected)
            self.assertFalse(report['provenance_after']['executable']['matched'])
            self.assertEqual(report['errors'][0],'TimeoutExpired: second child');self.assertEqual(report['trials'],[original])

    def test_missing_aftercheck_cannot_make_failed_run_green(self):
        with tempfile.TemporaryDirectory() as d:
            report={'status':'failed','errors':['retained original failure'],'trials':[]}
            c.retain_afterchecks(report,{'hlsl':(Path(d)/'absent','0'*64)})
            self.assertEqual(report['status'],'failed');self.assertIsNone(report['provenance_after']['hlsl']['after_sha256'])
            self.assertEqual(report['errors'][0],'retained original failure')

    def test_execute_second_timeout_retains_first_trial_and_all_afterchecks(self):
        _metadata,_archive,hlsl,pixel,pins=inputs()
        with tempfile.TemporaryDirectory() as d:
            root=Path(d).resolve();output=root/'new-output';compiler=str(root/'System32/d3dcompiler_47.dll')
            calls=[]
            class FakeChildren:
                rows=[]
                def __init__(self,_root):self.compiles=0
                def run(self,command,*,output=None,**kwargs):
                    if command[0]=='gh':output.write_bytes(b'{}');return
                    self.compiles+=1;calls.append(kwargs['timeout'])
                    if self.compiles==2:
                        output.write_bytes(b'{"event":"phase_start","phase":"D3DCompile"}\n')
                        raise subprocess.TimeoutExpired(command,180)
                    Path(command[4]).write_bytes(pixel)
                    output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(compiler,pixel)))
            def build(_children,folder):
                exe=folder/'probe.exe';exe.write_bytes(b'not executable test fixture')
                return exe,{'probe_sha256':c.sha(exe)}
            compiler_info={'path':compiler,'sha256':'retained-system-compiler','file_version':'1.2.3.4'}
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'GITHUB_ACTIONS':'true','GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}), \
                    patch.object(c.sys,'platform','win32'),patch.object(c,'Children',FakeChildren), \
                    patch.object(c,'authenticate',return_value=(hlsl,pixel,{})),patch.object(c,'build_probe',side_effect=build), \
                    patch.object(c,'compiler_metadata',return_value=dict(compiler_info)), \
                    patch.multiple(c,**{k:v for k,v in pins.items() if k in ('HLSL_SHA','PIXEL_SHA')}):
                result=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=15))
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(result,1);self.assertEqual(calls,[180,180]);self.assertEqual(len(report['trials']),1)
            self.assertTrue(report['trials'][0]['byte_identity']);self.assertIn('TimeoutExpired',report['errors'][0])
            self.assertEqual(set(report['provenance_after']),{'helper','probe','hlsl','pixel','executable'})
            self.assertTrue(all(v['matched'] for v in report['provenance_after'].values()))
            self.assertEqual(report['compiler_after'],report['compiler_before'])
            self.assertTrue((output/'public/compile-2.jsonl').exists())


class SdkComparisonTests(unittest.TestCase):
    def test_exact_sdk_metadata_only_no_version_or_path_fallback(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'Redist/D3D/x64/d3dcompiler_47.dll'
            info={'path':str(path),'sha256':c.SDK_SHA,'bytes':c.SDK_BYTES,'file_version':c.SDK_VERSION}
            with patch.object(c,'sdk_compiler_path',return_value=path):
                c.validate_sdk_compiler(info)
                for key,value in [('sha256','0'*64),('bytes',1),('file_version','10.0.26100.0'),('path',str(Path(folder)/'bin/compiler.dll'))]:
                    with self.assertRaises(ValueError):c.validate_sdk_compiler({**info,key:value})

    def test_four_calls_use_actual_selected_paths_and_stop_on_second_mismatch(self):
        _m,_a,hlsl,pixel,pins=inputs()
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);sdk=root/'sdk.dll';sdk.write_bytes(b'not executable SDK fixture')
            exe=root/'probe.exe';exe.write_bytes(b'not executable probe');system=str(root/'system.dll')
            def prepare(name):
                public=root/name;public.mkdir();(public/'input.hlsl').write_bytes(hlsl);(public/'expected.dxbc').write_bytes(pixel)
                return public
            calls=[]
            def fake(command,*,timeout,output):
                calls.append((command[-1],timeout));Path(command[4]).write_bytes(pixel)
                output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(command[-1],pixel)))
            with patch.multiple(c,HLSL_SHA=pins['HLSL_SHA'],PIXEL_SHA=pins['PIXEL_SHA'],SDK_SHA=c.sha(sdk)):
                results=[];deadline=dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17)
                c.compile_trials(SimpleNamespace(run=fake),exe,prepare('good'),system,c.sha(exe),deadline,results,str(sdk))
                self.assertEqual(calls,[(system,180),(str(sdk),180),(str(sdk),180),(system,180)])
                self.assertEqual([r['compiler_arm'] for r in results],list(c.COMPARISON_ORDER))
                calls.clear();results=[]
                def wrong(command,*,timeout,output):
                    fake(command,timeout=timeout,output=output)
                    if len(calls)==2:
                        output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(system,pixel)))
                bad=prepare('bad')
                with self.assertRaisesRegex(ValueError,'Actual compiler path'):
                    c.compile_trials(SimpleNamespace(run=wrong),exe,bad,system,c.sha(exe),deadline,results,str(sdk))
                self.assertEqual(len(calls),2);self.assertEqual(len(results),1)
                self.assertTrue((bad/'compile-2.jsonl').exists())
                with self.assertRaisesRegex(ValueError,'All literal180s'):
                    c.compile_trials(SimpleNamespace(run=wrong),exe,bad,system,c.sha(exe),
                        dt.datetime.now(dt.timezone.utc)+dt.timedelta(seconds=700),[],str(sdk))
                self.assertEqual(len(calls),2)

    def test_sdk_mismatch_is_retained_before_network_build_or_api(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder).resolve();output=root/'output';fake=SimpleNamespace(rows=[],run=Mock())
            path=root/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll'
            observed={'path':str(path),'sha256':'0'*64,'bytes':123,'file_version':'unselected'}
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'ProgramFiles(x86)':str(root),
                    'GITHUB_ACTIONS':'true','GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}), \
                    patch.object(c.sys,'platform','win32'),patch.object(c,'Children',return_value=fake), \
                    patch.object(c,'compiler_metadata',return_value=observed),patch.object(c,'build_probe') as build:
                code=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17),compare_sdk=True)
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(code,1);fake.run.assert_not_called();build.assert_not_called()
            self.assertEqual(report['sdk_compiler_before'],observed);self.assertEqual(report['trials'],[])
            self.assertIn('absent/different',report['errors'][0])
            self.assertEqual(report['comparison_order'],list(c.COMPARISON_ORDER))

    def test_sdk_aftercheck_drift_cannot_erase_earlier_failure(self):
        before={'path':'SDK/compiler.dll','sha256':c.SDK_SHA,'bytes':c.SDK_BYTES,'file_version':c.SDK_VERSION}
        for after in [dict(before),{**before,'sha256':'0'*64},PermissionError('synthetic metadata refusal')]:
            report={'status':'failed','errors':['retained earlier failure'],'trials':[{'retained':True}],
                    'sdk_compiler_before':before}
            with patch.object(c,'compiler_metadata',**({'side_effect':after} if isinstance(after,Exception) else {'return_value':after})):
                c.retain_afterchecks(report,{})
            self.assertEqual(report['status'],'failed');self.assertEqual(report['errors'][0],'retained earlier failure')
            self.assertEqual(report['trials'],[{'retained':True}])

    def test_sdk_cli_is_explicit_and_default_remains_inert(self):
        with patch.object(c,'execute',return_value=0) as execute, contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(c.main(['--compare-sdk']),0);execute.assert_not_called()
            self.assertEqual(c.main(['--execute','--compare-sdk','--output','owned-output','--deadline-utc','2026-12-07T15:00:00Z']),0)
            self.assertTrue(execute.call_args.kwargs['compare_sdk'])

    def test_preflight_write_failure_prevents_network_build_and_api(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder).resolve();output=root/'output'
            sdk=root/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll';sdk.parent.mkdir(parents=True)
            sdk.write_bytes(b'not executable SDK fixture')
            sdk_info={'path':str(sdk),'sha256':c.sha(sdk),'bytes':sdk.stat().st_size,'file_version':c.SDK_VERSION}
            system_info={'path':str(root/'System32/compiler.dll'),'sha256':'system','file_version':'1.2.3.4'}
            fake=SimpleNamespace(rows=[],run=Mock());real_save=c.save
            def metadata(path=None):return dict(system_info if path is None else sdk_info)
            def save(path,data):
                if Path(path).name=='preflight.json':raise PermissionError('synthetic preflight persistence refusal')
                return real_save(path,data)
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'ProgramFiles(x86)':str(root),
                    'GITHUB_ACTIONS':'true','GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}), \
                    patch.object(c.sys,'platform','win32'),patch.object(c,'Children',return_value=fake), \
                    patch.object(c,'compiler_metadata',side_effect=metadata),patch.object(c,'build_probe') as build, \
                    patch.object(c,'observe_sdk_signature',return_value=valid_signature()), \
                    patch.object(c,'save',side_effect=save),patch.multiple(c,SDK_SHA=c.sha(sdk),SDK_BYTES=sdk.stat().st_size):
                code=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17),compare_sdk=True)
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(code,1);fake.run.assert_not_called();build.assert_not_called()
            self.assertIn('PermissionError',report['errors'][0]);self.assertEqual(report['trials'],[])

    def test_execute_second_sdk_timeout_preserves_first_and_both_libraries(self):
        _metadata,_archive,hlsl,pixel,pins=inputs()
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder).resolve();output=root/'output'
            sdk=root/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll';sdk.parent.mkdir(parents=True)
            sdk.write_bytes(b'not executable SDK fixture')
            system=str(root/'System32/d3dcompiler_47.dll');calls=[];preflights=[]
            sdk_info={'path':str(sdk),'sha256':c.sha(sdk),'bytes':sdk.stat().st_size,'file_version':c.SDK_VERSION}
            system_info={'path':system,'sha256':'retained system metadata','file_version':'1.2.3.4'}
            class FakeChildren:
                rows=[]
                def __init__(self,_root):pass
                def run(self,command,*,output=None,**kwargs):
                    if command[0]=='gh':
                        # The first service call must observe the durable,
                        # failed-by-default SDK/System identity receipt.
                        pre=json.loads((output.parent/'public/preflight.json').read_text())
                        assert pre['status']=='failed' and pre['sdk_preflight_authenticated'] is True
                        assert pre['sdk_compiler_before']==sdk_info and pre['compiler_before']==system_info
                        preflights.append(pre)
                        output.write_bytes(b'{}');return
                    calls.append((command[-1],kwargs['timeout']))
                    if len(calls)==2:
                        output.write_bytes(b'{"event":"phase_start","phase":"D3DCompile"}\n')
                        raise subprocess.TimeoutExpired(command,180)
                    Path(command[4]).write_bytes(pixel)
                    output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(command[-1],pixel)))
            def build(_children,owned):
                exe=owned/'probe.exe';exe.write_bytes(b'not executable fixture');return exe,{'probe_sha256':c.sha(exe)}
            def metadata(path=None):return dict(system_info if path is None else sdk_info)
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'ProgramFiles(x86)':str(root),'GITHUB_ACTIONS':'true',
                    'GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}),patch.object(c.sys,'platform','win32'), \
                    patch.object(c,'Children',FakeChildren),patch.object(c,'compiler_metadata',side_effect=metadata), \
                    patch.object(c,'observe_sdk_signature',return_value=valid_signature()), \
                    patch.object(c,'authenticate',return_value=(hlsl,pixel,{})),patch.object(c,'build_probe',side_effect=build), \
                    patch.multiple(c,HLSL_SHA=pins['HLSL_SHA'],PIXEL_SHA=pins['PIXEL_SHA'],SDK_SHA=c.sha(sdk),SDK_BYTES=sdk.stat().st_size):
                code=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17),compare_sdk=True)
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(code,1);self.assertEqual(calls,[(system,180),(str(sdk),180)])
            self.assertEqual(len(preflights),2)
            self.assertEqual(len(report['trials']),1);self.assertEqual(report['trials'][0]['compiler_arm'],'system')
            self.assertIn('TimeoutExpired',report['errors'][0]);self.assertTrue((output/'public/compile-2.jsonl').exists())
            self.assertEqual(report['compiler_before'],report['compiler_after'])
            self.assertEqual(report['sdk_compiler_before'],report['sdk_compiler_after'])
            self.assertEqual(set(report['provenance_after']),{'helper','probe','hlsl','pixel','executable','sdk_compiler'})
            self.assertTrue(all(x['matched'] for x in report['provenance_after'].values()))

    def test_signature_query_is_literal_scoped_bounded_and_fails_before_unpinned_child(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder);sdk=root/"SDK's [x]"/'compiler.dll';sdk.parent.mkdir();sdk.write_bytes(b'not executable fixture')
            (root/'System32/WindowsPowerShell/v1.0/Modules').mkdir(parents=True)
            calls=[]
            def fake(command,**kwargs):
                calls.append((command,kwargs));return SimpleNamespace(returncode=0,stderr=b'',stdout=json.dumps(valid_signature()).encode())
            with patch.object(c,'sdk_compiler_path',return_value=sdk),patch.object(c,'system_directory',return_value=root/'System32'), \
                    patch.object(c,'SDK_SHA',c.sha(sdk)):
                info=c.observe_sdk_signature(SimpleNamespace(run=fake),sdk);c.validate_sdk_signature(info)
                command,kwargs=calls[0]
                self.assertEqual(command[0],str(root/'System32/WindowsPowerShell/v1.0/powershell.exe'))
                self.assertEqual(command[1:5],['-NoLogo','-NoProfile','-NonInteractive','-Command'])
                self.assertIn('Microsoft.PowerShell.Security\\Get-AuthenticodeSignature -LiteralPath',command[5])
                self.assertNotIn(str(sdk),command[5]);self.assertEqual(kwargs['timeout'],30)
                self.assertEqual(kwargs['additions'],{'ADMISSION003_SDK_COMPILER_PATH':str(sdk),
                    'PSModulePath':str(root/'System32/WindowsPowerShell/v1.0/Modules')})
                self.assertFalse(kwargs.get('auth',False))
                self.assertFalse(kwargs['check'])
                with patch.object(c,'SDK_SHA','0'*64):
                    with self.assertRaises(ValueError):c.observe_sdk_signature(SimpleNamespace(run=fake),sdk)
                self.assertEqual(len(calls),1)
                with self.assertRaises(ValueError):c.observe_sdk_signature(SimpleNamespace(run=fake),root/'other.dll')
                self.assertEqual(len(calls),1)

    def test_signature_requires_valid_actual_microsoft_identity_and_records_catalog_type(self):
        c.validate_sdk_signature(valid_signature())
        c.validate_sdk_signature({**valid_signature(),'signature_type':'Catalog'})
        for change in [{'status':'NotSigned'},{'subject':'CN=Evil, O=Microsoft Corporation'},
                       {'subject':'CN=Microsoft Windows, O=Microsoft Corporation Evil'},
                       {'subject':'CN=Microsoft Windows, O=Microsoft Corporation, O=Evil'},
                       {'thumbprint':''},{'thumbprint':'not-hex'},{'signature_type':'Unknown'}]:
            with self.assertRaises(ValueError):c.validate_sdk_signature({**valid_signature(),**change})

    def test_signature_query_failure_retains_only_bounded_error_identifiers(self):
        with tempfile.TemporaryDirectory() as folder:
            sdk=Path(folder)/'compiler.dll';sdk.write_bytes(b'not executable fixture')
            (Path(folder)/'WindowsPowerShell/v1.0/Modules').mkdir(parents=True)
            selected={'exception_type':'System.Management.Automation.CommandNotFoundException',
                      'fully_qualified_error_id':'CouldNotAutoloadMatchingModule','hresult':-2146233087}
            private=b'private path or service text must not be exported'
            reply=SimpleNamespace(returncode=1,stdout=json.dumps({'query_error':selected}).encode(),stderr=private)
            with patch.object(c,'sdk_compiler_path',return_value=sdk),patch.object(c,'SDK_SHA',c.sha(sdk)), \
                    patch.object(c,'system_directory',return_value=Path(folder)):
                info=c.observe_sdk_signature(SimpleNamespace(run=Mock(return_value=reply)),sdk)
            self.assertEqual(info['error'],selected);self.assertEqual(info['stderr_sha256'],c.digest(private))
            self.assertNotIn(private.decode(),json.dumps(info))
            with self.assertRaisesRegex(ValueError,'trust verdict unknown'):c.validate_sdk_signature(info)

    def test_signature_failure_does_not_export_malformed_or_private_error_payload(self):
        with tempfile.TemporaryDirectory() as folder:
            sdk=Path(folder)/'compiler.dll';sdk.write_bytes(b'not executable fixture')
            (Path(folder)/'WindowsPowerShell/v1.0/Modules').mkdir(parents=True)
            invalid=[b'not JSON',json.dumps({'query_error':{'exception_type':'C:/private/name',
                'fully_qualified_error_id':'Secret','hresult':1}}).encode(),
                json.dumps({'query_error':{'exception_type':'Safe','fully_qualified_error_id':'Safe','hresult':True}}).encode(),
                b'x'*16385]
            with patch.object(c,'sdk_compiler_path',return_value=sdk),patch.object(c,'SDK_SHA',c.sha(sdk)), \
                    patch.object(c,'system_directory',return_value=Path(folder)):
                for stdout in invalid:
                    reply=SimpleNamespace(returncode=1,stdout=stdout,stderr=b'private')
                    info=c.observe_sdk_signature(SimpleNamespace(run=Mock(return_value=reply)),sdk)
                    self.assertTrue(info['structured_error_unavailable']);self.assertNotIn('error',info)
                    self.assertNotIn('private',json.dumps(info));self.assertEqual(info['stdout_bytes'],len(stdout))

    def test_actual_query_failure_receipt_precedes_refusal_and_all_later_calls(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder).resolve();output=root/'output'
            (root/'System32/WindowsPowerShell/v1.0/Modules').mkdir(parents=True)
            sdk=root/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll';sdk.parent.mkdir(parents=True)
            sdk.write_bytes(b'not executable SDK fixture')
            sdk_info={'path':str(sdk),'sha256':c.sha(sdk),'bytes':sdk.stat().st_size,'file_version':c.SDK_VERSION}
            reply=SimpleNamespace(returncode=1,stdout=b'{"query_error":{"exception_type":"System.Exception","fully_qualified_error_id":"Refused","hresult":-1}}',stderr=b'private')
            fake=SimpleNamespace(rows=[],run=Mock(return_value=reply))
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'ProgramFiles(x86)':str(root),
                    'GITHUB_ACTIONS':'true','GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}), \
                    patch.object(c.sys,'platform','win32'),patch.object(c,'Children',return_value=fake), \
                    patch.object(c,'compiler_metadata',return_value=sdk_info),patch.object(c,'build_probe') as build, \
                    patch.object(c,'system_directory',return_value=root/'System32'), \
                    patch.multiple(c,SDK_SHA=c.sha(sdk),SDK_BYTES=sdk.stat().st_size):
                code=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17),compare_sdk=True)
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(code,1);self.assertEqual(fake.run.call_count,1);build.assert_not_called()
            self.assertEqual(report['trials'],[]);self.assertIn('trust verdict unknown',report['errors'][0])
            self.assertEqual(json.loads((output/'public/sdk-signature.json').read_text()),report['sdk_signature'])
            self.assertEqual(report['sdk_compiler_before'],report['sdk_compiler_after'])
            self.assertFalse((output/'public/preflight.json').exists())

    def test_untrusted_signature_is_retained_and_stops_before_service_build_or_compile(self):
        with tempfile.TemporaryDirectory() as folder:
            root=Path(folder).resolve();output=root/'output'
            sdk=root/'Windows Kits/10/Redist/D3D/x64/d3dcompiler_47.dll';sdk.parent.mkdir(parents=True)
            sdk.write_bytes(b'not executable SDK fixture')
            sdk_info={'path':str(sdk),'sha256':c.sha(sdk),'bytes':sdk.stat().st_size,'file_version':c.SDK_VERSION}
            refused={**valid_signature(),'status':'NotTrusted'};fake=SimpleNamespace(rows=[],run=Mock())
            with patch.dict(os.environ,{'RUNNER_TEMP':str(root),'ProgramFiles(x86)':str(root),
                    'GITHUB_ACTIONS':'true','GITHUB_RUN_ID':'123','GITHUB_SHA':'f'*40}), \
                    patch.object(c.sys,'platform','win32'),patch.object(c,'Children',return_value=fake), \
                    patch.object(c,'compiler_metadata',return_value=sdk_info),patch.object(c,'build_probe') as build, \
                    patch.object(c,'observe_sdk_signature',return_value=refused), \
                    patch.multiple(c,SDK_SHA=c.sha(sdk),SDK_BYTES=sdk.stat().st_size):
                code=c.execute(output,dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=17),compare_sdk=True)
            report=json.loads((output/'public/result.json').read_text())
            self.assertEqual(code,1);fake.run.assert_not_called();build.assert_not_called()
            self.assertEqual(report['trials'],[]);self.assertEqual(report['sdk_signature'],refused)
            self.assertEqual(json.loads((output/'public/sdk-signature.json').read_text()),refused)
            self.assertIn('valid Microsoft',report['errors'][0]);self.assertFalse((output/'public/preflight.json').exists())


if __name__=='__main__':unittest.main()
