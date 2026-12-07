"""Local temporary files and mocks only; no network, clone, engine or Case."""
import contextlib
import datetime as dt
import hashlib
import io
import json
import os
from pathlib import Path
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import prepare_hosted_input as p
import run_diagnostic as c


def deadline():
    return dt.datetime.now(dt.timezone.utc) + dt.timedelta(minutes=50)


def bundle():
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, 'w') as archive:archive.writestr('synthetic-payload.txt', b'not executable')
    return stream.getvalue()


class PrepareTests(unittest.TestCase):
    def test_default_help_and_missing_explicit_inputs_are_effect_free(self):
        with patch.object(p, 'prepare', side_effect=AssertionError('No preparation')), contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertEqual(p.main([]), 0);self.assertEqual(json.loads(output.getvalue())['network_calls'], 0)
            with self.assertRaises(SystemExit) as stop:p.main(['--help'])
            self.assertEqual(stop.exception.code, 0)
            with self.assertRaises(ValueError):p.main(['--prepare'])

    def test_paths_are_new_separate_owned_and_nonaliased(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve();setup = root / 'setup';control = root / 'control'
            self.assertEqual(p.validate_paths(setup, control, root), (setup, control))
            for first, second in ((root, control), (setup, setup), (setup, setup / 'nested'), (root.parent / 'outside', control)):
                with self.subTest(first=first), self.assertRaises(ValueError):p.validate_paths(first, second, root)
            setup.mkdir()
            with self.assertRaises(ValueError):p.validate_paths(setup, control, root)
            with patch.object(c, 'APPARATUS', root):
                with self.assertRaises(ValueError):p.validate_paths(root / 'inside-apparatus', control, root)
            original = Path.resolve
            def alias(path, *a, **kw):return root / 'aliased' if path == control else original(path, *a, **kw)
            with patch.object(Path, 'resolve', autospec=True, side_effect=alias):
                with self.assertRaises(ValueError):p.validate_paths(root / 'another', control, root)

    def test_timezone_and_original_enclosing_budget_required(self):
        self.assertIsNotNone(p.deadline_value(deadline().isoformat()).tzinfo)
        for value in ('2026-12-07T00:00:00', '2020-01-01T00:00:00Z', (deadline() + dt.timedelta(hours=2)).isoformat()):
            with self.subTest(value=value), self.assertRaises(ValueError):p.deadline_value(value)

    def test_child_environment_preserves_auth_without_emitting_or_reusing_selectors(self):
        env = p.child_env({'GH_TOKEN': 'synthetic-secret', 'PATH': 'retained', 'GIT_DIR': 'wrong', 'GIT_WORK_TREE': 'wrong',
                           'GIT_CONFIG_COUNT': '99', 'CYBERSAND_TEST': 'wrong', 'ARCHITECTURE_TEST': 'wrong',
                           'MEGAFLORA_TEST': 'wrong', 'GODOT_TEST': 'wrong', 'GIT_INDEX_FILE': 'owner-index',
                           'GIT_COMMON_DIR': 'owner-common', 'GIT_OBJECT_DIRECTORY': 'owner-objects'})
        self.assertEqual(env['GH_TOKEN'], 'synthetic-secret');self.assertEqual(env['GIT_LFS_SKIP_SMUDGE'], '1')
        self.assertFalse(any(k.startswith(('CYBERSAND_', 'ARCHITECTURE_', 'MEGAFLORA_', 'GODOT_', 'GIT_CONFIG_')) for k in env))
        self.assertNotIn('GIT_DIR', env);self.assertNotIn('GIT_WORK_TREE', env)
        self.assertEqual({k for k in env if k.startswith('GIT_')}, {'GIT_LFS_SKIP_SMUDGE'})

    def test_raw_download_stream_and_failure_do_not_decode_or_print_service_output(self):
        raw = b'PK\x03\x04\x00\x1b\xff\r\n'
        with tempfile.TemporaryDirectory() as d:
            target = Path(d) / 'raw.zip'
            def fake(command, **kw):
                self.assertFalse(kw.get('text', False));kw['stdout'].write(raw)
                return SimpleNamespace(returncode=0, stderr=b'never emit synthetic secret')
            with patch.object(p.subprocess, 'run', side_effect=fake):p.run(['gh', 'api', 'fixed', '--allow-escape-sequences'], deadline(), stdout_path=target)
            self.assertEqual(target.read_bytes(), raw)
            with patch.object(p.subprocess, 'run', return_value=SimpleNamespace(returncode=1, stderr=b'synthetic-secret')):
                with self.assertRaisesRegex(ValueError, 'exit 1') as refused:p.run(['gh', 'api', 'fixed'], deadline())
                self.assertNotIn('synthetic-secret', str(refused.exception))

    def test_clone_only_changes_local_new_clone_settings_and_exact_detached_source(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d);calls = []
            def git(_root, *args):return (c.SOURCE if args[-1] == 'HEAD' else c.TREE).encode()
            with patch.object(p, 'run', side_effect=lambda command, *_a, **_kw:calls.append(command)), patch.object(c, 'git', side_effect=git):
                source = p.clone_measured(setup, deadline())
            self.assertEqual(calls, [
                ['git', 'clone', '--shared', '--no-checkout', '--', str(c.APPARATUS), str(source)],
                ['git', '-C', str(source), 'config', '--local', 'core.longpaths', 'true'],
                ['git', '-C', str(source), 'lfs', 'install', '--local'],
                ['git', '-C', str(source), 'checkout', '--detach', c.SOURCE]])
            with patch.object(p, 'run'), patch.object(c, 'git', return_value=b'wrong'):
                with self.assertRaisesRegex(ValueError, 'clone identity'):p.clone_measured(setup, deadline())

    def test_apparatus_requires_every_committed_helper_and_exact_blob_bytes(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);here = root / 'tools/admission_003/mature_cadence';here.mkdir(parents=True)
            names = c.REQUIRED_APPARATUS | {'prepare_hosted_input.py', 'test_prepare_input.py'}
            blobs = {}
            for name in names:
                path = here / name;path.write_bytes(('synthetic ' + name).encode());blobs[path.relative_to(root).as_posix()] = path.read_bytes()
            def git(_root, *args):
                if args == ('rev-parse', 'HEAD'):return b'c' * 40
                if args == ('rev-parse', 'HEAD^{tree}'):return b'd' * 40
                if args[:2] == ('ls-files', '-z'):return b'\0'.join(k.encode() for k in blobs) + b'\0'
                if args[0] == 'show':return blobs[args[1].split(':', 1)[1]]
                self.fail('Unexpected apparatus read')
            with patch.object(c, 'APPARATUS', root), patch.object(c, 'HERE', here), patch.object(c, 'git', side_effect=git):
                identity, observed = p.apparatus_identity();self.assertTrue(observed['matched'])
                self.assertEqual(set(identity['apparatus_files']), names)
                (here / 'prepare_hosted_input.py').write_bytes(b'uncommitted changed helper')
                with self.assertRaisesRegex(ValueError, 'committed-byte'):p.apparatus_identity()
                blobs.pop('tools/admission_003/mature_cadence/test_prepare_input.py')
                with self.assertRaisesRegex(ValueError, 'inventory incomplete'):p.apparatus_identity()

    def test_artifact_api_source_and_bytes_are_authenticated_before_extraction(self):
        raw = bundle();digest = hashlib.sha256(raw).hexdigest();aid = 123
        for mutation in ('none', 'source', 'run', 'id', 'bytes'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as d:
                setup = Path(d);calls = []
                metadata = {'id': aid, 'size_in_bytes': len(raw), 'digest': 'sha256:' + digest,
                            'workflow_run': {'id': int(c.PRODUCER_RUN), 'head_sha': c.SOURCE}, 'name': 'synthetic-' + c.PRODUCER_RUN + '-1'}
                if mutation == 'source':metadata['workflow_run']['head_sha'] = '0' * 40
                elif mutation == 'run':metadata['workflow_run']['id'] = 1
                elif mutation == 'id':metadata['id'] = 1
                def download(command, _deadline, *, stdout_path, **_kw):
                    calls.append(command);stdout_path.write_bytes((raw + b'changed') if mutation == 'bytes' and command[2].endswith('/zip')
                        else raw if command[2].endswith('/zip') else json.dumps(metadata).encode())
                with patch.object(c, 'ARTIFACTS', {'native': (aid, len(raw), digest)}), patch.object(p, 'run', side_effect=download):
                    if mutation == 'none':
                        item, extracted, receipt = p.acquire_artifact('native', setup, deadline())
                        self.assertEqual((extracted / 'synthetic-payload.txt').read_bytes(), b'not executable')
                        self.assertEqual(item['metadata_sha256'], c.sha(item['metadata']));self.assertTrue(receipt['zip_crc_checked'])
                    else:
                        with self.assertRaises(ValueError):p.acquire_artifact('native', setup, deadline())
                        self.assertFalse((setup / 'producer-artifacts/native/extracted').exists())
                self.assertEqual(len(calls), 2);self.assertTrue(all(command[-1] == '--allow-escape-sequences' for command in calls))

    def test_engine_only_downloads_and_authenticates_without_extracting_or_running(self):
        raw = bundle();pin = hashlib.sha512(raw).hexdigest()
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d);calls = []
            def download(command, *_a, **_kw):calls.append(command);Path(command[command.index('--output') + 1]).write_bytes(raw)
            api = SimpleNamespace(windows=SimpleNamespace(GODOT_SHA512=pin, GODOT_VERSION='4.7.stable.official.5b4e0cb0f'))
            with patch.object(p, 'ENGINE_SHA512', pin), patch.object(p, 'ENGINE_SIZE', len(raw)), patch.object(p, 'run', side_effect=download):
                path, receipt = p.acquire_engine(setup, deadline(), api)
            self.assertEqual(path.read_bytes(), raw);self.assertFalse(receipt['engine_extracted_or_executed'])
            self.assertEqual(calls[0][0], 'curl.exe');self.assertEqual(calls[0][-1], p.ENGINE_URL)
            self.assertEqual(list(setup.iterdir()), [path])
            with patch.object(p, 'run', side_effect=AssertionError('No wrong-pin download')):
                with self.assertRaises(ValueError):p.acquire_engine(setup, deadline(), api)

    def test_engine_wrong_bytes_fail_before_zip_parser(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d)
            def download(command, *_a, **_kw):Path(command[command.index('--output') + 1]).write_bytes(b'wrong bytes')
            api = SimpleNamespace(windows=SimpleNamespace(GODOT_SHA512=p.ENGINE_SHA512, GODOT_VERSION='4.7.stable.official.5b4e0cb0f'))
            with patch.object(p, 'run', side_effect=download), patch.object(p.zipfile, 'ZipFile', side_effect=AssertionError('No unauthenticated parse')):
                with self.assertRaisesRegex(ValueError, 'size/hash'):p.acquire_engine(setup, deadline(), api)

    def test_materialization_uses_original_validators_only_on_new_source(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d);source = setup / 'measured-K';native = setup / 'native';rapier = setup / 'rapier';native.mkdir();rapier.mkdir()
            target = source / c.NATIVE;target.parent.mkdir(parents=True);pointer = b'original LFS pointer';target.write_bytes(pointer)
            binary = native / Path(c.NATIVE).name;binary.write_bytes(b'MZsynthetic');digest = c.sha(binary);calls = []
            verifier = SimpleNamespace(__file__=str(source / 'tools/ci/native_candidate_identity.py'),
                                       verify=lambda root, payload: calls.append(('native', root, payload)) or {'sha256': digest})
            def install(*a, **kw):
                calls.append(('rapier', a, kw));self.assertEqual(target.read_bytes(), binary.read_bytes());return {'status': 'passed'}
            api = SimpleNamespace(lfs=SimpleNamespace(install=install))
            with patch.object(c, 'load_original_modules', return_value=api), patch.object(p.importlib, 'import_module', return_value=verifier), \
                    patch.dict(c.PINS, {c.NATIVE: digest}), patch.object(c, 'verify_runtime_original', return_value={'verified': True}) as retained, \
                    patch.object(c, 'source_snapshot', return_value={'tracked': 'pinned'}) as snapshot:
                result, identity, tracked = p.materialize(source, native, rapier, setup)
            self.assertIs(result, api);self.assertEqual(identity, {'verified': True});snapshot.assert_called_once_with(source)
            retained.assert_called_once_with(api, source, native, rapier)
            self.assertEqual(calls[1][1][:6], (source, [c.RAPIER], [c.RAPIER], c.SOURCE, c.PRODUCER_RUN, 1))
            self.assertEqual(calls[1][1][6:], (rapier, setup / 'rapier-installation.json'))
            self.assertEqual(binary.read_bytes(), b'MZsynthetic');self.assertEqual(list(rapier.iterdir()), [])
            target.write_bytes(pointer);verifier.verify = lambda *_a: {'sha256': '0' * 64}
            with patch.object(c, 'load_original_modules', return_value=api), patch.object(p.importlib, 'import_module', return_value=verifier):
                with self.assertRaisesRegex(ValueError, 'selected pinned'):p.materialize(source, native, rapier, setup)
            self.assertEqual(target.read_bytes(), pointer)

    def test_actual_hosted_context_is_required_before_output(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);args = SimpleNamespace(setup_root=root / 'setup', controller_output=root / 'control', deadline_utc=deadline().isoformat())
            with patch.object(p.sys, 'platform', 'linux'):
                with self.assertRaises(ValueError):p.prepare(args)
            with patch.object(p.sys, 'platform', 'win32'), patch.dict(os.environ, GITHUB_RUN_ID='', GITHUB_RUN_ATTEMPT=''):
                with self.assertRaises(ValueError):p.prepare(args)
            self.assertFalse(args.setup_root.exists())

    def _mock_prepare(self, root, *, fail=False, observer_errors=False):
        setup = root / 'setup';control = root / 'control';source = setup / 'measured-K'
        args = SimpleNamespace(setup_root=setup, controller_output=control, deadline_utc=deadline().isoformat())
        identity = {'apparatus_commit': 'c' * 40, 'apparatus_tree': 'd' * 40,
                    'apparatus_files': {name: '1' * 64 for name in c.REQUIRED_APPARATUS}}
        artifact = {'path': 'synthetic.zip', 'metadata': 'synthetic-api.json', 'metadata_sha256': '2' * 64}
        adapter = SimpleNamespace(diagnostic_errors=[{'error': 'synthetic observer failure'}] if observer_errors else [], __call__=lambda *_a, **_kw:None)
        with contextlib.ExitStack() as stack:
            for context in (patch.object(p.sys, 'platform', 'win32'), patch.dict(os.environ, RUNNER_TEMP=str(root), GITHUB_RUN_ID='123', GITHUB_RUN_ATTEMPT='1', GH_TOKEN='synthetic-secret'),
                    patch.object(p, 'apparatus_identity', return_value=(identity, {'matched': True})), patch.object(p, 'clone_measured', return_value=source),
                    patch.object(p, 'acquire_artifact', side_effect=ValueError('synthetic artifact refusal') if fail else lambda *_a: (dict(artifact), root / 'extracted', {'authenticated': True})),
                    patch.object(p, 'materialize', return_value=(object(), {'pinned': True}, {'tracked': 'unchanged'})),
                    patch.object(p, 'acquire_engine', return_value=(setup / 'official.zip', {'authenticated': True})),
                    patch.object(c, 'apparatus_snapshot', return_value={'matched': True}), patch.object(p, 'IsolatedPopen', return_value=adapter),
                    contextlib.redirect_stdout(io.StringIO())):stack.enter_context(context)
            result = p.prepare(args)
        return result, c.read(setup / 'prepare-result.json'), setup, control

    def test_success_writes_exact_controller_schema_hash_and_no_control_output(self):
        with tempfile.TemporaryDirectory() as d:
            result, report, setup, control = self._mock_prepare(Path(d))
            self.assertEqual(result, 0);self.assertEqual(report['status'], 'passed');self.assertEqual(report['engine_calls'], 0)
            data = c.read(setup / 'controller-input.json');c.validate_request(data)
            self.assertEqual(data['execution_seconds'], 3300);self.assertEqual(data['source_commit'], c.SOURCE)
            self.assertEqual(data['source_inputs'], {c.SCRIPT:c.FIXTURE, c.RECIPE:c.RECIPE_SHA})
            self.assertEqual((setup / 'controller-input.sha256').read_text().strip(), c.sha(setup / 'controller-input.json'))
            self.assertFalse(control.exists());self.assertNotIn('synthetic-secret', json.dumps(report))

    def test_setup_or_environment_observer_failure_cannot_authorize_controller(self):
        for failure in ('artifact', 'observer'):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as d:
                result, report, setup, control = self._mock_prepare(Path(d), fail=failure == 'artifact', observer_errors=failure == 'observer')
                self.assertEqual(result, 1);self.assertEqual(report['status'], 'failed');self.assertFalse(control.exists())
                if failure == 'artifact':self.assertFalse((setup / 'controller-input.json').exists())
                self.assertNotIn('synthetic-secret', json.dumps(report))


if __name__ == '__main__':
    unittest.main()
