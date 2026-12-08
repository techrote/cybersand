"""Synthetic controller controls only: no engine/native execution or network."""
import copy
from dataclasses import dataclass
import datetime as dt
import hashlib
import io
import json
import os
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile
import run_diagnostic as c
from isolated_processes import IsolatedPopen, PROFILE_KEYS

@dataclass(frozen=True)
class FakeCase:
    name: str = c.CASE
    flags: tuple = ('--script', 'res://tests/' + c.CASE + '.gd')
    timeout: float = 1200.0
    requires_display: bool = True
    weight: float = 30.0
    sentinel: str = 'preserve-this-unrelated-field'

def request():
    return {'schema': 'cybersand.vapour-elision.controller-input.v1', 'source_commit': c.SOURCE, 'source_tree': c.TREE,
        'producer_run': c.PRODUCER_RUN, 'producer_attempt': 1, 'actual_run_id': '123', 'actual_run_attempt': '1',
        'apparatus_commit': 'c' * 40, 'apparatus_tree': 'd' * 40,
        'apparatus_files': {p: '1' * 64 for p in c.REQUIRED_APPARATUS},
        'source_inputs': {c.SCRIPT: c.FIXTURE, c.RECIPE: c.RECIPE_SHA},
        'artifacts': {kind: {'path': 'synthetic.zip', 'metadata': 'synthetic.json', 'metadata_sha256': '2' * 64} for kind in c.ARTIFACTS},
        'godot_archive': {'path': 'synthetic-official.zip'}, 'execution_seconds': 3300,
        'enclosing_deadline_utc': (dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=50)).isoformat()}



def apparatus(root):
    checkout = root / 'apparatus';here = checkout / 'tools/admission_003/vapour_elision'
    here.mkdir(parents=True);path = here / 'helper.py';raw = b'print("reviewed synthetic helper")\n';path.write_bytes(raw)
    data = request();data['apparatus_files'] = {'helper.py': c.sha(path)}
    state = {'commit': data['apparatus_commit'], 'tree': data['apparatus_tree'], 'blob': raw}
    def fake_git(_root, *args):
        if _root != checkout:raise AssertionError('Unexpected checkout access')
        if args == ('rev-parse', 'HEAD'):return state['commit'].encode()
        if args == ('rev-parse', 'HEAD^{tree}'):return state['tree'].encode()
        if args == ('show', data['apparatus_commit'] + ':tools/admission_003/vapour_elision/helper.py'):return state['blob']
        raise AssertionError('Unexpected apparatus command')
    return checkout, here, path, data, state, fake_git


class ControllerTests(unittest.TestCase):
    def test_literal_observer_is_separate_and_never_replaces_original_sources(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);source=root/'source';output=root/'output';output.mkdir()
            original={c.SCRIPT:b'original inherited fixture\n',c.RECIPE:b'original recipe\n'}
            tracked={}
            for name,raw in original.items():
                path=source/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
                tracked[name]={'sha256':c.sha(path),'bytes':len(raw)}
            observer=root/'observer.gd';observer.write_bytes(b'extends "res://tests/test_megaflora_performance_app.gd"\n')
            with patch.object(c,'FIXTURE',tracked[c.SCRIPT]['sha256']),patch.object(c,'RECIPE_SHA',tracked[c.RECIPE]['sha256']):
                project,copied,proof=c.prepare_project(source,output,tracked,observer)
            self.assertEqual(copied,{k:v['sha256'] for k,v in tracked.items()})
            self.assertEqual((project/c.OVERLAY).read_bytes(),observer.read_bytes())
            self.assertEqual(proof['observer_sha256'],c.sha(observer));self.assertFalse(proof['original_mature_qualified'])
            self.assertEqual(proof['actual_script_uri'],c.URI)
            for name,raw in original.items():self.assertEqual((source/name).read_bytes(),raw);self.assertEqual((project/name).read_bytes(),raw)
            second=root/'second';second.mkdir();existing=source/c.OVERLAY;existing.write_bytes(b'existing original source')
            tracked[c.OVERLAY]={'sha256':c.sha(existing),'bytes':existing.stat().st_size}
            with patch.object(c,'FIXTURE',tracked[c.SCRIPT]['sha256']),patch.object(c,'RECIPE_SHA',tracked[c.RECIPE]['sha256']):
                with self.assertRaisesRegex(ValueError,'exclusive external overlay'):c.prepare_project(source,second,tracked,observer)
            self.assertEqual(existing.read_bytes(),b'existing original source')

    def test_pure_observation_failure_keeps_raw_process_and_refuses_missing_inputs(self):
        with tempfile.TemporaryDirectory() as d:
            case=Path(d);result=case/(c.CASE+'-artifacts')/c.RESULT;result.parent.mkdir()
            result.write_bytes(b'{"own_observation":true}\n');process=case/'original-process.json'
            raw=b'{"status":"passed","returncode":0,"natural_completion":true}\n';process.write_bytes(raw)
            log=case/(c.CASE+'.log');log.write_bytes(b'original raw log\n');calls=[]
            def analyze(*args):calls.append(args);return {'diagnostic_complete':True,'issues':[]}
            reader=SimpleNamespace(analyze=analyze)
            self.assertTrue(c.observe_diagnostic(case,'1'*64,reader)['diagnostic_complete'])
            self.assertEqual(calls,[ (result,process,log,'1'*64) ])
            reader.analyze=lambda *_a: (_ for _ in ()).throw(PermissionError('synthetic observation refusal'))
            refused=c.observe_diagnostic(case,'1'*64,reader)
            self.assertFalse(refused['diagnostic_complete']);self.assertIn('PermissionError',refused['issues'][0])
            self.assertEqual(process.read_bytes(),raw)
            with patch.object(c,'MAX_RESULT',1):self.assertFalse(c.observe_diagnostic(case,'1'*64,reader)['diagnostic_complete'])
            result.unlink();self.assertFalse(c.observe_diagnostic(case,'1'*64,reader)['diagnostic_complete'])
            self.assertEqual(process.read_bytes(),raw)

    def test_concurrent_overlay_creation_is_refused_without_overwrite(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);source=root/'source';output=root/'output';output.mkdir();tracked={}
            originals={c.SCRIPT:b'original fixture\n',c.RECIPE:b'original recipe\n'}
            for name,raw in originals.items():
                path=source/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(raw)
                tracked[name]={'sha256':c.sha(path),'bytes':len(raw)}
            observer=root/'observer.gd';observer.write_bytes(b'reviewed observer\n')
            target=output/'project'/c.OVERLAY;concurrent=b'created after exists check; preserve exactly\n'
            original_open=Path.open;created=[]
            def create_before_exclusive_open(path,mode='r',*args,**kwargs):
                if path==target and mode=='xb':
                    with original_open(path,'wb') as out:out.write(concurrent)
                    created.append(path)
                return original_open(path,mode,*args,**kwargs)
            with patch.object(c,'FIXTURE',tracked[c.SCRIPT]['sha256']),patch.object(c,'RECIPE_SHA',tracked[c.RECIPE]['sha256']), \
                    patch.object(Path,'open',autospec=True,side_effect=create_before_exclusive_open):
                with self.assertRaises(FileExistsError):c.prepare_project(source,output,tracked,observer)
            self.assertEqual(created,[target]);self.assertEqual(target.read_bytes(),concurrent)
            self.assertEqual(observer.read_bytes(),b'reviewed observer\n')
            for name,raw in originals.items():
                self.assertEqual((source/name).read_bytes(),raw);self.assertEqual((output/'project'/name).read_bytes(),raw)

    def test_observation_issues_never_replace_original_process_outcome(self):
        rows=[{'status':'passed'},{'status':'passed'}]
        self.assertEqual(c.outcome(rows,{'diagnostic_complete':True,'issues':['retained control refusal']}),('passed','failed'))
        rows[1]['status']='failed'
        self.assertEqual(c.outcome(rows,{'diagnostic_complete':True,'issues':[]}),('failed','failed'))

    def test_engine_snapshot_binds_owned_archive_and_both_executables(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);binary=root/'Godot_v4.7-stable_win64_console.exe';runtime=root/'Godot_v4.7-stable_win64.exe';archive=root/'official.zip'
            for path in (binary,runtime,archive):path.write_bytes(b'synthetic non-executable control')
            before=c.engine_snapshot(binary,archive);runtime.write_bytes(b'changed synthetic bytes')
            self.assertNotEqual(before,c.engine_snapshot(binary,archive))
            binary.unlink()
            with self.assertRaisesRegex(ValueError,'absent/aliased'):c.engine_snapshot(binary,archive)

    def test_default_plan_has_no_source_payload_or_module_access(self):
        with patch.object(c, 'execute', side_effect=AssertionError('No execution')), patch('sys.stdout', new_callable=io.StringIO) as stream:
            self.assertEqual(c.main([]), 0)
            self.assertEqual(json.loads(stream.getvalue())['engine_calls'], 0)
        with self.assertRaises(ValueError):c.main(['--execute'])
        with self.assertRaises(ValueError):c.main(['--plan', '--execute'])

    def test_actual_input_population_and_deadline_required(self):
        self.assertIsNotNone(c.validate_request(request()).tzinfo)
        mutations = [lambda d:d.update(source_commit='0' * 40), lambda d:d.update(producer_attempt=2),
            lambda d:d.update(apparatus_commit=c.SOURCE), lambda d:d['apparatus_files'].pop('readback.py'),
            lambda d:d['source_inputs'].update({c.RECIPE: '0' * 64}), lambda d:d.update(execution_seconds=3601),
            lambda d:d.update(execution_seconds=float('nan')), lambda d:d.update(actual_run_id=''),
            lambda d:d.update(enclosing_deadline_utc='2026-12-07T00:00:00')]
        for change in mutations:
            bad=request();change(bad)
            with self.assertRaises(ValueError):c.validate_request(bad)

    def test_case_changes_only_script_and_preserves_all_other_fields(self):
        original=FakeCase();derived=c.derive_case(original)
        self.assertEqual(derived.flags, ('--script', c.URI));self.assertEqual(derived.name, original.name)
        self.assertEqual(derived.timeout,1200);self.assertEqual(derived.sentinel,original.sentinel)
        for changed in [FakeCase(timeout=1800), FakeCase(requires_display=False), FakeCase(name='other'), FakeCase(flags=('--script','res://other.gd'))]:
            with self.assertRaises(ValueError):c.derive_case(changed)

    def test_non_windows_and_wrong_actual_run_refuse_before_output_or_engine(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);args=SimpleNamespace(source_root=root/'source',output=root/'must-not-exist',input_sha256='0'*64)
            with patch.object(c.sys,'platform','linux'),patch.object(c,'load_original_modules',side_effect=AssertionError('No modules')):
                with self.assertRaisesRegex(ValueError,'Actual Windows'):c.execute(args,request(),dt.datetime.now(dt.timezone.utc))
            with patch.object(c.sys,'platform','win32'),patch.dict(os.environ,{'GITHUB_RUN_ID':'wrong','GITHUB_RUN_ATTEMPT':'1'}):
                with self.assertRaisesRegex(ValueError,'dispatch identity'):c.execute(args,request(),dt.datetime.now(dt.timezone.utc))
            self.assertFalse(args.output.exists())

    def test_duplicate_json_and_path_escape_refuse(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);p=root/'bad.json';p.write_text('{"a":1,"a":2}')
            with self.assertRaises(ValueError):c.read(p)
            p.write_text('{"a":NaN}')
            with self.assertRaises(ValueError):c.read(p)
            for name in ['../other','C:/private','a\\other']:
                with self.assertRaises(ValueError):c.inside(root,name)

    def test_zip_traversal_collision_and_bound_rejected_without_extraction(self):
        for members,maximum in [([('../outside',b'a')],100),([('A',b'a'),('a',b'b')],100),([('x',b'abc')],2)]:
            with tempfile.TemporaryDirectory() as d:
                root=Path(d);p=root/'fixture.zip'
                with zipfile.ZipFile(p,'w') as z:
                    for name,data in members:z.writestr(name,data)
                with self.assertRaises(ValueError):c.extract_zip(p,root/'not-created',maximum)
                self.assertFalse((root/'not-created').exists())

    def test_artifact_wrong_run_or_bytes_refuse_before_zip_parser(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);p=root/'synthetic.zip';p.write_bytes(b'not-an-artifact')
            aid,size,digest=c.ARTIFACTS['native'];m=root/'metadata.json'
            data={'id':aid,'size_in_bytes':size,'digest':'sha256:'+digest,'name':'native-'+c.PRODUCER_RUN+'-1',
                'workflow_run':{'id':int(c.PRODUCER_RUN),'head_sha':c.SOURCE}}
            for wrong_run in (True,False):
                bad=copy.deepcopy(data)
                if wrong_run:bad['workflow_run']['id']+=1
                c.save(m,bad);item={'path':str(p),'metadata':str(m),'metadata_sha256':c.sha(m)}
                with patch.object(c.zipfile,'ZipFile',side_effect=AssertionError('No ZIP parse')):
                    with self.assertRaises(ValueError):c.verify_artifact('native',item,root/'not-created')
                self.assertFalse((root/'not-created').exists())

    def test_clean_engine_environment_excludes_inherited_selectors(self):
        with patch.dict(os.environ,{'CYBERSAND_DIAG_COMMON_OBSERVER':'1','GODOT_VSYNC':'0','MEGAFLORA_BAD':'1','ARCHITECTURE_BAD':'1','GH_TOKEN':'synthetic-private','ACTIONS_RUNTIME_TOKEN':'synthetic-private'}):
            env=c.clean_child_env()
        self.assertNotIn('CYBERSAND_DIAG_COMMON_OBSERVER',env);self.assertNotIn('GODOT_VSYNC',env)
        self.assertNotIn('MEGAFLORA_BAD',env);self.assertEqual(env['CYBERSAND_CI_WATCHDOG_SCALE'],'1')
        self.assertNotIn('GH_TOKEN',env);self.assertNotIn('ACTIONS_RUNTIME_TOKEN',env)

    def test_tracked_snapshot_rejects_dirty_head_and_unmaterialized_runtime(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);native=root/'native.dll';native.write_bytes(b'synthetic native')
            pointer=root/'rapier.dll';pointer.write_bytes(b'synthetic rapier')
            pins={'native.dll':c.sha(native),'rapier.dll':c.sha(pointer)}
            def frozen_git(_root,*args):
                if args==('rev-parse','HEAD'):return c.SOURCE.encode()
                if args==('rev-parse','HEAD^{tree}'):return c.TREE.encode()
                if args==('status','--porcelain=v1','-z'):return b''
                if args==('ls-files','--stage','-z'):
                    return b'100644 '+b'0'*40+b' 0\tnative.dll\0'+b'100644 '+b'1'*40+b' 0\trapier.dll\0'
                self.fail('Unexpected source read')
            with patch.object(c,'PINS',pins),patch.object(c,'git',side_effect=frozen_git):
                snapshot=c.source_snapshot(root);self.assertEqual(set(snapshot),set(pins))
                pointer.write_bytes(b'version https://git-lfs.github.com/spec/v1\n')
                with self.assertRaisesRegex(ValueError,'not materialized'):c.source_snapshot(root)
            def dirty_git(_root,*args):
                return b' M tracked.gd\0' if args==('status','--porcelain=v1','-z') else frozen_git(_root,*args)
            with patch.object(c,'git',side_effect=dirty_git):
                with self.assertRaisesRegex(ValueError,'not clean'):c.source_snapshot(root)
            with patch.object(c,'git',return_value=b'other-source'):
                with self.assertRaisesRegex(ValueError,'advanced'):c.source_snapshot(root)

    def test_seven_profiles_and_receipt_failure_never_orphan_fake_handle(self):
        with tempfile.TemporaryDirectory() as d:
            calls=[];handle=SimpleNamespace(pid=123)
            def fake(*a,**kw):calls.append(kw);return handle
            adapter=IsolatedPopen(Path(d),fake)
            with patch.object(Path,'write_text',side_effect=PermissionError('synthetic observer refusal')):
                self.assertIs(adapter(['synthetic-no-child']),handle)
            self.assertEqual(len(adapter.diagnostic_errors),1)
            self.assertEqual(len({calls[0]['env'][k] for k in PROFILE_KEYS}),7)
            self.assertTrue(all(Path(calls[0]['env'][k]).is_relative_to(Path(d)) for k in PROFILE_KEYS))





    def test_scientific_failure_cannot_be_replaced_by_green_diagnostic(self):
        failed=[{'status':'passed'},{'status':'failed','timeout_kind':'case_deadline','seconds':1200.030}]
        self.assertEqual(c.outcome(failed,{'diagnostic_complete':True}),('failed','failed'))
        self.assertEqual(failed[-1]['seconds'],1200.030)
        self.assertEqual(c.outcome([{'status':'passed'},{'status':'passed'}],{'diagnostic_complete':False}),('passed','failed'))

    def test_generated_overlay_is_rechecked_separately_after_run(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);path=root/'godot/tests/test_vapour_elision_abba_render.gd';path.parent.mkdir(parents=True)
            path.write_text('synthetic generated overlay');before=c.sha(path)
            self.assertTrue(c.overlay_postcheck(root,before)['matched'])
            path.write_text('changed same-source diagnostic overlay')
            changed=c.overlay_postcheck(root,before)
            self.assertFalse(changed['matched']);self.assertEqual(changed['before_sha256'],before)
            self.assertNotEqual(changed['after_sha256'],before)
            path.unlink();missing=c.overlay_postcheck(root,before)
            self.assertFalse(missing['matched']);self.assertIsNone(missing['after_sha256'])

    def test_apparatus_snapshot_binds_commit_tree_files_and_committed_bytes(self):
        for mutation in ('none', 'commit', 'tree', 'content', 'missing', 'committed-blob'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as d:
                checkout, here, path, data, state, fake_git = apparatus(Path(d))
                if mutation in ('commit', 'tree'):state[mutation] = '0' * 40
                elif mutation == 'content':path.write_bytes(b'changed reviewed helper')
                elif mutation == 'missing':path.unlink()
                elif mutation == 'committed-blob':state['blob'] = b'different committed bytes'
                with patch.object(c, 'APPARATUS', checkout), patch.object(c, 'HERE', here), patch.object(c, 'git', side_effect=fake_git):
                    observed = c.apparatus_snapshot(data)
                self.assertEqual(observed['matched'], mutation == 'none')
                self.assertEqual(observed['expected_commit'], data['apparatus_commit'])
                self.assertEqual(observed['expected_tree'], data['apparatus_tree'])
                self.assertEqual(observed['files']['helper.py']['expected_sha256'], data['apparatus_files']['helper.py'])
                self.assertEqual(bool(observed['errors']), mutation != 'none')

    def test_apparatus_snapshot_refuses_unreadable_and_aliased_members(self):
        with tempfile.TemporaryDirectory() as d:
            checkout, here, path, data, state, fake_git = apparatus(Path(d))
            with patch.object(c, 'APPARATUS', checkout), patch.object(c, 'HERE', here), patch.object(c, 'git', side_effect=fake_git):
                original_read = Path.read_bytes
                def unreadable(p):
                    if p == path:raise PermissionError('synthetic apparatus read refusal')
                    return original_read(p)
                with patch.object(Path, 'read_bytes', autospec=True, side_effect=unreadable):
                    refused = c.apparatus_snapshot(data)
                    self.assertFalse(refused['matched']);self.assertIn('PermissionError', refused['errors'][0])
                original_resolve = Path.resolve
                def alias(p, *a, **kw):return here / 'another-helper.py' if p == path else original_resolve(p, *a, **kw)
                with patch.object(Path, 'resolve', autospec=True, side_effect=alias):
                    refused = c.apparatus_snapshot(data)
                    self.assertFalse(refused['matched']);self.assertIsNone(refused['files']['helper.py']['sha256'])
                    self.assertIn('aliased', refused['errors'][0])

    def test_finally_preserves_failed_source_and_apparatus_before_after_drift(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);checkout, here, path, data, state, fake_git = apparatus(root)
            source = root / 'source';source.mkdir();output = root / 'output'
            args = SimpleNamespace(source_root=source, output=output, input_sha256='0' * 64)
            def fail_source(_root):
                path.write_bytes(b'changed during failed measured-source preparation')
                raise ValueError('synthetic measured source failure')
            with patch.object(c, 'APPARATUS', checkout), patch.object(c, 'HERE', here), patch.object(c, 'git', side_effect=fake_git), \
                    patch.object(c.sys, 'platform', 'win32'), patch.dict(os.environ, GITHUB_RUN_ID='123', GITHUB_RUN_ATTEMPT='1', CYBERSAND_CI_WATCHDOG_SCALE='1'), \
                    patch.object(c, 'source_snapshot', side_effect=fail_source), \
                    patch.object(c, 'load_original_modules', side_effect=AssertionError('No engine modules')):
                self.assertEqual(c.execute(args, data, dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=50)), 1)
            report = c.read(output / 'execution.json')
            self.assertTrue(report['apparatus_before']['matched']);self.assertFalse(report['apparatus_after']['matched'])
            self.assertEqual(report['status'], 'failed');self.assertEqual(report['results'], [])
            self.assertTrue(any('synthetic measured source failure' in error for error in report['errors']))
            self.assertTrue(any('after-check failed' in error for error in report['errors']))
            self.assertNotEqual(report['apparatus_before']['files']['helper.py']['sha256'], report['apparatus_after']['files']['helper.py']['sha256'])

    def test_unreadable_or_aliased_generated_overlay_never_matches(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);path=root/'godot/tests/test_vapour_elision_abba_render.gd';path.parent.mkdir(parents=True)
            path.write_text('synthetic generated overlay');before=c.sha(path)
            with patch.object(c,'sha',side_effect=PermissionError('synthetic read refusal')):
                self.assertFalse(c.overlay_postcheck(root,before)['matched'])
            original=Path.resolve
            def alias(p,*a,**kw):return root/'foreign.gd' if p==path else original(p,*a,**kw)
            with patch.object(Path,'resolve',autospec=True,side_effect=alias):
                result=c.overlay_postcheck(root,before)
                self.assertFalse(result['matched']);self.assertIsNone(result['after_sha256'])

    def test_original_artifact_curation_excludes_profile_and_cache(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);case=root/'case';case.mkdir();(case/(c.CASE+'.log')).write_text('synthetic log')
            profile=case/'profile';profile.mkdir();(profile/'private.json').write_text('must not export')
            cache=case/'cadence';cache.mkdir();(cache/'unlisted.jsonl').write_text('must not export')
            c.curate_original_artifacts(case,root/'upload')
            self.assertTrue((root/'upload/original-case'/(c.CASE+'.log')).exists())
            self.assertFalse((root/'upload/original-case/profile').exists());self.assertFalse((root/'upload/original-case/cadence').exists())

    def test_git_and_default_children_scrub_all_inherited_git_redirection(self):
        inherited = {'GIT_INDEX_FILE': 'owner-index', 'GIT_COMMON_DIR': 'owner-common', 'GIT_OBJECT_DIRECTORY': 'owner-objects',
                     'GIT_CONFIG_COUNT': '1', 'GIT_DIR': 'owner-git', 'GIT_WORK_TREE': 'owner-tree', 'GIT_LFS_SKIP_SMUDGE': '1'}
        with patch.dict(os.environ, inherited), patch.object(c.subprocess, 'check_output', return_value=b'synthetic') as check:
            self.assertEqual(c.git(Path('synthetic-root'), 'rev-parse', 'HEAD'), b'synthetic')
            self.assertFalse(any(k.upper().startswith('GIT_') for k in check.call_args.kwargs['env']))
            self.assertFalse(any(k.upper().startswith('GIT_') for k in c.clean_child_env()))
        original = {**inherited, 'CYBERSAND_MATURE_CADENCE_DIR': 'owned', 'PATH': 'retained'}
        cleaned = c.git_safe_env(original)
        self.assertEqual(cleaned, {'CYBERSAND_MATURE_CADENCE_DIR': 'owned', 'PATH': 'retained'})
        self.assertIn('GIT_INDEX_FILE', original)  # Never mutate a caller's environment.

    def test_execute_forward_scrubs_explicit_and_default_git_environment_without_losing_selectors(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);source = root / 'source';source.mkdir();output = root / 'output';calls = []
            args = SimpleNamespace(source_root=source, output=output, input_sha256='0' * 64)
            class Adapter:
                diagnostic_errors = []
                def __call__(self, *a, **kw):calls.append(kw['env']);return SimpleNamespace(pid=123)
            def snapshot(_data):
                c.subprocess.Popen(['synthetic-no-child-explicit'], env={'GIT_INDEX_FILE': 'owner-index',
                    'GIT_COMMON_DIR': 'owner-common', 'GIT_OBJECT_DIRECTORY': 'owner-objects', 'CYBERSAND_MATURE_CADENCE_DIR': 'owned'})
                c.subprocess.Popen(['synthetic-no-child-default'])
                return {'matched': True}
            with patch.object(c.sys, 'platform', 'win32'), patch.dict(os.environ, GITHUB_RUN_ID='123', GITHUB_RUN_ATTEMPT='1',
                    CYBERSAND_CI_WATCHDOG_SCALE='1', GIT_INDEX_FILE='owner-index'), patch.object(c, 'IsolatedPopen', return_value=Adapter()), \
                    patch.object(c, 'apparatus_snapshot', side_effect=snapshot), \
                    patch.object(c, 'source_snapshot', side_effect=ValueError('synthetic early source refusal')):
                self.assertEqual(c.execute(args, request(), dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=50)), 1)
            self.assertEqual(len(calls), 4)
            self.assertTrue(all(not any(k.upper().startswith('GIT_') for k in env) for env in calls))
            self.assertEqual(calls[0]['CYBERSAND_MATURE_CADENCE_DIR'], 'owned')
            self.assertEqual(calls[1]['CYBERSAND_SOURCE_REVISION'], c.SOURCE)
            self.assertEqual(c.read(output / 'execution.json')['status'], 'failed')

    def test_unreadable_staged_hash_or_normalization_retains_failed_result_and_raw_log(self):
        for failure in ('sha', 'content_digest'):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as d:
                root = Path(d);project = root / 'project';source = root / 'source';output = root / 'output';output.mkdir()
                relative = 'godot/owned.gdextension';path = project / relative;path.parent.mkdir(parents=True);path.write_bytes(b'original input')
                copied = {relative: c.sha(path)}
                if failure == 'content_digest':path.write_bytes(b'changed import descriptor raw bytes')
                windows = SimpleNamespace(RAPIER_IMPORT_DESCRIPTORS=(relative,),
                    content_digest=lambda *_a: (_ for _ in ()).throw(PermissionError('synthetic descriptor read refusal')))
                failed_row = {'role': 'case', 'status': 'failed', 'timeout_kind': 'case_deadline', 'seconds': 1200.030, 'natural': False}
                report = {'status': 'failed', 'process_status': 'failed', 'results': [copy.deepcopy(failed_row)], 'errors': ['retained original process failure']}
                original_sha = c.sha
                def unreadable(p):
                    if Path(p) == path:raise PermissionError('synthetic staged hash refusal')
                    return original_sha(p)
                if failure == 'sha':
                    with patch.object(c, 'sha', side_effect=unreadable):c.staged_postcheck(report, project, copied, source, windows)
                else:c.staged_postcheck(report, project, copied, source, windows)
                self.assertEqual(report['status'], 'failed');self.assertEqual(report['results'], [failed_row])
                self.assertEqual(report['process_status'], 'failed');self.assertIn('retained original process failure', report['errors'])
                self.assertTrue(any('PermissionError' in error for error in report['staged_custody_errors']))
                self.assertEqual(report['staged_raw_input_drift'], [relative])
                case = root / 'case';case.mkdir();log = case / (c.CASE + '.log');log.write_bytes(b'synthetic original process failure\n')
                c.save(output / 'execution.json', report);c.curate_original_artifacts(case, output / 'upload')
                self.assertEqual(c.read(output / 'execution.json')['results'], [failed_row])
                self.assertEqual((output / 'upload/original-case' / log.name).read_bytes(), log.read_bytes())

    def test_staged_postcheck_keeps_existing_readable_import_allowances_and_fails_new_drift(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);project = root / 'project';source = root / 'source'
            copied = {}
            for relative in ('godot/.godot/uid_cache.bin', 'godot/owned.gdextension', 'godot/stable.gd'):
                path = project / relative;path.parent.mkdir(parents=True, exist_ok=True);path.write_bytes(b'original');copied[relative] = c.sha(path)
            (project / 'godot/.godot/uid_cache.bin').write_bytes(b'original import-generated bootstrap')
            (project / 'godot/owned.gdextension').write_bytes(b'raw descriptor normalized by original reader')
            windows = SimpleNamespace(RAPIER_IMPORT_DESCRIPTORS=('godot/owned.gdextension',), content_digest=lambda *_a:'same-normalized-content')
            report = {'status': 'passed', 'errors': []};c.staged_postcheck(report, project, copied, source, windows)
            self.assertEqual(report['status'], 'passed');self.assertEqual(report['staged_custody_errors'], [])
            self.assertEqual(set(report['staged_raw_input_drift']), {'godot/.godot/uid_cache.bin', 'godot/owned.gdextension'})
            (project / 'godot/stable.gd').write_bytes(b'unexpected source drift')
            report = {'status': 'passed', 'errors': []};c.staged_postcheck(report, project, copied, source, windows)
            self.assertEqual(report['status'], 'failed');self.assertTrue(any('stable.gd' in error for error in report['errors']))

    def test_first_dirty_status_is_retained_but_never_admitted(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d).resolve();root = setup / 'measured-L';root.mkdir();receipt = setup / 'source-dirty.json'
            raw = b' M godot/selected.dll\0?? generated-stamp.json\0';calls = []
            def git(_root, *args):
                calls.append(args)
                if args == ('rev-parse', 'HEAD'):return c.SOURCE.encode()
                if args == ('rev-parse', 'HEAD^{tree}'):return c.TREE.encode()
                if args == ('status', '--porcelain=v1', '-z'):return raw
                self.fail('Dirty guard must stop before tracked inventory')
            with patch.object(c, 'git', side_effect=git):
                with self.assertRaisesRegex(ValueError, '^Measured checkout is not clean$'):c.source_snapshot(root, receipt)
            observed = c.read(receipt)
            self.assertEqual(observed['bytes'], len(raw));self.assertEqual(observed['sha256'], hashlib.sha256(raw).hexdigest())
            self.assertEqual(c.base64.b64decode(observed['status_base64']), raw)
            self.assertEqual(observed['porcelain_entries'], [' M godot/selected.dll', '?? generated-stamp.json'])
            self.assertFalse(observed['truncated']);self.assertFalse(observed['file_contents_exported'])
            self.assertEqual(calls.count(('status', '--porcelain=v1', '-z')), 1)

    def test_dirty_status_capture_is_capped_and_keeps_full_bytecount_hash(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d).resolve();root = setup / 'measured-L';root.mkdir();receipt = setup / 'source-dirty.json'
            raw = b'?? generated.log\0' * 20000
            def git(_root, *args):return c.SOURCE.encode() if args == ('rev-parse', 'HEAD') else c.TREE.encode() if args == ('rev-parse', 'HEAD^{tree}') else raw
            with patch.object(c, 'git', side_effect=git):
                with self.assertRaisesRegex(ValueError, 'not clean'):c.source_snapshot(root, receipt)
            observed = c.read(receipt)
            self.assertTrue(observed['truncated']);self.assertEqual(observed['bytes'], len(raw))
            self.assertEqual(observed['sha256'], hashlib.sha256(raw).hexdigest())
            self.assertEqual(c.base64.b64decode(observed['status_base64']), raw[:256 * 1024])

    def test_dirty_observer_write_refusal_or_foreign_target_preserves_original_rejection(self):
        for failure in ('write', 'existing', 'foreign'):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as d:
                setup = Path(d).resolve();root = setup / 'measured-L';root.mkdir();target = setup / ('unowned.json' if failure == 'foreign' else 'source-dirty.json')
                if failure == 'existing':target.write_bytes(b'retained existing observation')
                def git(_root, *args):return c.SOURCE.encode() if args == ('rev-parse', 'HEAD') else c.TREE.encode() if args == ('rev-parse', 'HEAD^{tree}') else b' M tracked.gd\0'
                original = Path.open
                def refuse(path, mode='r', *a, **kw):
                    if path == target and mode == 'x':raise PermissionError('synthetic observer refusal')
                    return original(path, mode, *a, **kw)
                with patch.object(c, 'git', side_effect=git), patch.object(Path, 'open', new=refuse):
                    with self.assertRaisesRegex(ValueError, '^Measured checkout is not clean$'):c.source_snapshot(root, target)
                if failure == 'existing':self.assertEqual(target.read_bytes(), b'retained existing observation')
                else:self.assertFalse(target.exists())

if __name__ == '__main__':
    unittest.main()
