"""Local temporary files and mocks only; no network, clone, engine or Case."""
import contextlib
import datetime as dt
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
from types import SimpleNamespace
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import prepare_hosted_input as p
import run_diagnostic as c

REAL_GIT_CONTROL = None
REAL_GIT_FAILURE_CONTROL = None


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
            setup = Path(d).resolve();calls = []
            def clone(command, *_a, **_kw):
                calls.append(command)
                if command[:2] == ['git', 'clone']:(Path(command[-1]) / '.git').mkdir(parents=True)
            def metadata(command, **_kw):
                flag = command[-1]
                return SimpleNamespace(returncode=0, stdout=(str(setup / 'measured-L').encode() if flag == '--show-toplevel' else b'false' if flag == '--is-bare-repository' else b'true'))
            recorder = SimpleNamespace(capture=metadata)
            with patch.object(p, 'run', side_effect=clone), patch.object(p, 'LocalGitDiagnostics', return_value=recorder), patch.object(p, 'describe_clone', return_value={'status': 'passed'}):
                source = p.clone_measured(setup, deadline())
            self.assertEqual(calls, [
                ['git', 'clone', '--shared', '--no-checkout', '--', str(c.APPARATUS), str(source)],
                ['git', '-C', str(source), 'config', '--local', 'core.longpaths', 'true'],
                ['git', '-C', str(source), 'lfs', 'install', '--local'],
                ['git', '-C', str(source), 'checkout', '--detach', c.SOURCE],
                ['git', '-C', str(source), 'sparse-checkout', 'disable'],
                ['git', '-C', str(source), 'read-tree', '--reset', '-u', c.SOURCE]])
            with patch.object(p, 'run', side_effect=AssertionError('Do not reuse an existing clone')):
                with self.assertRaisesRegex(ValueError, 'new inside exclusive'):p.clone_measured(setup, deadline())

    def test_clone_layout_retains_missing_policy_or_raw_drift_and_fails_closed(self):
        for mutation in ('none', 'missing', 'changed', 'sparse'):
            with self.subTest(mutation=mutation), tempfile.TemporaryDirectory() as d:
                setup = Path(d).resolve();source = setup / 'measured-L';source.mkdir();policy = source / p.POLICY
                policy.parent.mkdir(parents=True);raw = b'{"original-policy":true}\n'
                if mutation != 'missing':policy.write_bytes(b'changed' if mutation == 'changed' else raw)
                def git(_root, *args):
                    if args == ('rev-parse', '--is-inside-work-tree'):return b'true'
                    if args == ('rev-parse', '--is-bare-repository'):return b'false'
                    if args == ('rev-parse', '--show-toplevel'):return str(source).encode()
                    if args == ('rev-parse', 'HEAD'):return c.SOURCE.encode()
                    if args == ('rev-parse', 'HEAD^{tree}'):return c.TREE.encode()
                    if args == ('config', '--bool', '--get', 'core.sparseCheckout'):return b'true' if mutation == 'sparse' else b'false'
                    if args == ('config', '--bool', '--get', 'core.sparseCheckoutCone'):raise subprocess.CalledProcessError(1, ['synthetic-config'])
                    if args == ('ls-tree', '-r', '-z', c.SOURCE):return b'100644 blob ' + b'1' * 40 + b'\t' + p.POLICY.encode() + b'\0'
                    if args == ('show', c.SOURCE + ':' + p.POLICY):return raw
                    if args == ('rev-parse', c.SOURCE + ':' + p.POLICY):return b'1' * 40
                    self.fail('Unexpected clone layout read')
                with patch.object(c, 'git', side_effect=git):
                    if mutation == 'none':self.assertEqual(p.describe_clone(source, setup)['status'], 'passed')
                    else:
                        with self.assertRaisesRegex(ValueError, 'layout authentication'):p.describe_clone(source, setup)
                layout = c.read(setup / 'clone-layout.json');self.assertEqual(layout['status'], 'passed' if mutation == 'none' else 'failed')
                if mutation == 'missing':
                    self.assertEqual(layout['missing_or_aliased_count'], 1);self.assertEqual(layout['missing_paths'], [p.POLICY])
                    self.assertIsNone(layout['policy']['actual_sha256'])
                if mutation == 'changed':self.assertFalse(layout['policy']['matched'])

    def test_real_standalone_sparse_git_source_materializes_complete_owned_clone(self):
        global REAL_GIT_CONTROL
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve();repo = root / 'repository';repo.mkdir();setup = root / 'setup';setup.mkdir();home = root / 'isolated-git-home';home.mkdir()
            (repo / '.gitattributes').write_text('*.json text eol=lf\n', encoding='utf-8')
            policy = repo / p.POLICY;policy.parent.mkdir(parents=True);policy.write_bytes(b'{"tiny-policy":true}\n')
            tools = repo / 'tools/owned.txt';tools.parent.mkdir();tools.write_bytes(b'tiny tools\n')
            adapter = p.IsolatedPopen(root / 'metadata-profiles', subprocess.Popen)
            def forward(*a, **kw):
                kw['env'] = p.child_env(kw.get('env'));kw['env']['HOME'] = str(home)
                return adapter(*a, **kw)
            with patch.object(subprocess, 'Popen', new=forward):
                for command in (['git', 'init', str(repo)], ['git', '-C', str(repo), 'add', '--all'],
                        ['git', '-C', str(repo), '-c', 'user.name=Diagnostic fixture', '-c', 'user.email=fixture@example.invalid', '-c', 'commit.gpgSign=false', 'commit', '-m', 'tiny immutable control'],
                        ['git', '-C', str(repo), 'sparse-checkout', 'set', '--cone', 'tools']):p.run(command, deadline())
                self.assertTrue((repo / '.git').is_dir());self.assertFalse(policy.exists())
                commit = c.git(repo, 'rev-parse', 'HEAD').decode().strip();tree = c.git(repo, 'rev-parse', 'HEAD^{tree}').decode().strip()
                with patch.object(c, 'APPARATUS', repo), patch.object(c, 'SOURCE', commit), patch.object(c, 'TREE', tree):
                    clone = p.clone_measured(setup, deadline())
            layout = c.read(setup / 'clone-layout.json')
            self.assertEqual(layout['status'], 'passed');self.assertTrue(layout['policy']['matched'])
            self.assertEqual(layout['missing_or_aliased_count'], 0);self.assertEqual(layout['tracked_non_gitlink_count'], 3)
            self.assertEqual((clone / p.POLICY).read_bytes(), b'{"tiny-policy":true}\n');self.assertEqual(layout['configuration']['core.sparseCheckout'], 'false')
            self.assertFalse(policy.exists());self.assertFalse(adapter.diagnostic_errors)
            self.assertTrue(all(row['command'][0] == 'git' for row in adapter.rows))
            self.assertEqual(len({path for row in adapter.rows for path in row['profiles'].values()}), 7 * len(adapter.rows))
            REAL_GIT_CONTROL = {'schema': 'cybersand.vapour-elision.tiny-git-control.v1', 'source_is_standalone_sparse_repo': True,
                'source_policy_absent_before_and_after': True, 'layout': layout, 'commands': [row['command'] for row in adapter.rows],
                'metadata_children': len(adapter.rows), 'seven_profile_roots_unique': True, 'network_or_engine_calls': 0,
                'notice': 'Synthetic Git fixture only; not a reproduction of the unresolved hosted omission or application qualification.'}

    def test_apparatus_requires_every_committed_helper_and_exact_blob_bytes(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d);here = root / 'tools/admission_003/vapour_elision';here.mkdir(parents=True)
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
                blobs.pop('tools/admission_003/vapour_elision/test_prepare_input.py')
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
            setup = Path(d);source = setup / 'measured-L';native = setup / 'native';rapier = setup / 'rapier';native.mkdir();rapier.mkdir()
            target = source / c.NATIVE;target.parent.mkdir(parents=True);pointer = b'original LFS pointer';target.write_bytes(pointer)
            binary = native / Path(c.NATIVE).name;binary.write_bytes(b'MZsynthetic');digest = c.sha(binary);calls = []
            verifier = SimpleNamespace(__file__=str(source / 'tools/ci/native_candidate_identity.py'),
                                       verify=lambda root, payload: calls.append(('native', root, payload)) or {'sha256': digest})
            def install(*a, **kw):
                calls.append(('rapier', a, kw));self.assertEqual(target.read_bytes(), binary.read_bytes());return {'status': 'passed'}
            api = SimpleNamespace(lfs=SimpleNamespace(install=install))
            with patch.object(c, 'load_original_modules', return_value=api), patch.object(p.importlib, 'import_module', return_value=verifier), \
                    patch.dict(c.PINS, {c.NATIVE: digest}), patch.object(c, 'verify_runtime_original', return_value={'verified': True}) as retained, \
                    patch.object(p, 'refresh_runtime_index', return_value={'status': 'passed'}) as refresh, \
                    patch.object(c, 'source_snapshot', return_value={'tracked': 'pinned'}) as snapshot:
                result, identity, tracked = p.materialize(source, native, rapier, setup)
            self.assertIs(result, api);self.assertEqual(identity, {'verified': True});snapshot.assert_called_once_with(source, dirty_receipt=setup / 'source-dirty.json')
            retained.assert_called_once_with(api, source, native, rapier)
            refresh.assert_called_once_with(source, setup)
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

    def _mock_prepare(self, root, *, fail=False, observer_errors=False, missing_layout=False):
        setup = root / 'setup';control = root / 'control';source = setup / 'measured-L'
        args = SimpleNamespace(setup_root=setup, controller_output=control, deadline_utc=deadline().isoformat())
        identity = {'apparatus_commit': 'c' * 40, 'apparatus_tree': 'd' * 40,
                    'apparatus_files': {name: '1' * 64 for name in c.REQUIRED_APPARATUS}}
        artifact = {'path': 'synthetic.zip', 'metadata': 'synthetic-api.json', 'metadata_sha256': '2' * 64}
        adapter = SimpleNamespace(diagnostic_errors=[{'error': 'synthetic observer failure'}] if observer_errors else [], __call__=lambda *_a, **_kw:None)
        def clone(_setup, _deadline):
            source.mkdir()
            c.save(setup / 'clone-layout.json', {'status': 'failed' if missing_layout else 'passed', 'source_root': str(source),
                'commit': c.SOURCE, 'tree': c.TREE, 'missing_or_aliased_count': 1 if missing_layout else 0,
                'policy': {'matched': not missing_layout}, 'errors': ['missing critical policy'] if missing_layout else []})
            return source
        with contextlib.ExitStack() as stack:
            loader = stack.enter_context(patch.object(c, 'load_original_modules', return_value=object()))
            for context in (patch.object(p.sys, 'platform', 'win32'), patch.dict(os.environ, RUNNER_TEMP=str(root), GITHUB_RUN_ID='123', GITHUB_RUN_ATTEMPT='1', GH_TOKEN='synthetic-secret'),
                    patch.object(p, 'apparatus_identity', return_value=(identity, {'matched': True})), patch.object(p, 'clone_measured', side_effect=clone),
                    patch.object(p, 'acquire_artifact', side_effect=ValueError('synthetic artifact refusal') if fail else lambda *_a: (dict(artifact), root / 'extracted', {'authenticated': True})),
                    patch.object(p, 'materialize', return_value=(object(), {'pinned': True}, {'tracked': 'unchanged'})),
                    patch.object(p, 'acquire_engine', return_value=(setup / 'official.zip', {'authenticated': True})),
                    patch.object(c, 'apparatus_snapshot', return_value={'matched': True}), patch.object(p, 'IsolatedPopen', return_value=adapter),
                    contextlib.redirect_stdout(io.StringIO())):stack.enter_context(context)
            result = p.prepare(args)
            if missing_layout:loader.assert_not_called()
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

    def test_clone_layout_failure_is_recorded_before_original_loader(self):
        with tempfile.TemporaryDirectory() as d:
            result, report, setup, control = self._mock_prepare(Path(d), missing_layout=True)
            self.assertEqual(result, 1);self.assertEqual(report['failure_phase'], 'clone_materialization_and_layout')
            self.assertEqual(c.read(setup / 'clone-layout.json')['status'], 'failed')
            self.assertFalse((setup / 'controller-input.json').exists());self.assertFalse(control.exists())


    def test_stderr_fixed_reasons_and_safe_text_deny_unknown_or_sensitive_payloads(self):
        examples = [(b'fatal: this operation must be run in a work tree\n', 'worktree_not_recognized'),
                    (b'fatal: index.lock: File exists', 'index_lock'), (b'fatal: bad object 0000', 'object_or_ref_unavailable'),
                    (b'error: unpack-trees cannot update files', 'checkout_update'),
                    (b'fatal: -u is meaningless without -m, --reset, or --prefix\n', 'readtree_argument')]
        for raw, category in examples:
            summary = p.git_stderr_summary(raw, len(raw), hashlib.sha256(raw).hexdigest(), {})
            self.assertIn(category, summary['categories']);self.assertFalse(summary['raw_exported'])
        raw = examples[0][0];self.assertEqual(p.git_stderr_summary(raw, len(raw), 'digest', {})['safe_text'], raw.decode().strip())
        for raw in (b'https://service.invalid/token?value=synthetic-secret', b'Authorization: Bearer synthetic-secret',
                    b'C:\\Users\\someone\\private.txt', b'/home/someone/private.txt', b'unknown arbitrary hook output',
                    b'\x1b[31mfatal: this operation must be run in a work tree\n', b'\xff', b'x' * 9000 + examples[0][0]):
            sample = raw[-8192:];self.assertIsNone(p.git_stderr_summary(sample, len(raw), 'digest', {})['safe_text'])

    def test_git_stderr_temporary_file_is_deleted_and_service_output_is_refused(self):
        with tempfile.TemporaryDirectory() as d:
            setup = Path(d);recorder = p.LocalGitDiagnostics(setup, setup / 'measured-L');raw = b'private hook text https://example.invalid/?token=synthetic-secret'
            def child(_command, **kw):kw['stderr'].write(raw);return SimpleNamespace(returncode=128)
            with patch.object(p.subprocess, 'run', side_effect=child):
                with self.assertRaisesRegex(ValueError, 'exit 128'):
                    p.run(['git', 'read-tree'], deadline(), git_diagnostics=recorder, git_operation='read-tree-L')
            journal = c.read(setup / 'local-git-diagnostics.json');row = journal['commands'][0]
            self.assertEqual(row['returncode'], 128);self.assertEqual(row['stderr']['bytes'], len(raw))
            self.assertEqual(row['stderr']['sha256'], hashlib.sha256(raw).hexdigest());self.assertIsNone(row['stderr']['safe_text'])
            self.assertNotIn('synthetic-secret', json.dumps(journal));self.assertEqual([x.name for x in setup.iterdir()], ['local-git-diagnostics.json'])
            with self.assertRaisesRegex(ValueError, 'service commands'):
                recorder.capture(['gh', 'api', 'private'], operation='read-tree-L')

    def test_real_bare_git_readtree_failure_has_safe_reason_and_worktree_proof(self):
        global REAL_GIT_FAILURE_CONTROL
        with tempfile.TemporaryDirectory() as d:
            root = Path(d).resolve();bare = root / 'bare';home = root / 'home';home.mkdir()
            adapter = p.IsolatedPopen(root / 'profiles', subprocess.Popen);recorder = p.LocalGitDiagnostics(root, bare)
            def forward(*a, **kw):
                kw['env'] = p.child_env(kw.get('env'));kw['env']['HOME'] = str(home);return adapter(*a, **kw)
            with patch.object(subprocess, 'Popen', new=forward):
                p.run(['git', 'init', '--bare', str(bare)], deadline())
                tree = subprocess.check_output(['git', '-C', str(bare), 'hash-object', '-t', 'tree', '-w', '--stdin'], input=b'', timeout=30).decode().strip()
                result = recorder.capture(['git', '-C', str(bare), 'read-tree', '--reset', '-u', tree], operation='read-tree-L', stdout=subprocess.PIPE, timeout=30, env=p.child_env())
                def reader(repo, *args):
                    argv = ['git', '--no-lazy-fetch', '-C', str(repo), *args]
                    row = recorder.capture(argv, operation='metadata:rev-parse', stdout=subprocess.PIPE, timeout=30, env=p.child_env())
                    if row.returncode:raise subprocess.CalledProcessError(row.returncode, argv)
                    return row.stdout
                topology = p.worktree_observation(bare, reader)
            self.assertEqual(result.returncode, 128);self.assertFalse(topology['inside_work_tree']);self.assertTrue(topology['bare_repository'])
            self.assertIsNone(topology['toplevel_matches_expected']);self.assertIn('worktree_not_recognized', recorder.rows[0]['stderr']['categories'])
            self.assertEqual(recorder.rows[0]['stderr']['safe_text'], 'fatal: this operation must be run in a work tree')
            self.assertFalse(list(root.glob('.git-stderr-private-*')));self.assertFalse(adapter.diagnostic_errors)
            REAL_GIT_FAILURE_CONTROL = {'schema': 'cybersand.vapour-elision.tiny-git-failure-control.v1', 'notice': 'Synthetic bare Git fixture; not the hosted cause.',
                'returncode': result.returncode, 'worktree': topology, 'journal': recorder.rows, 'metadata_children': len(adapter.rows),
                'no_network_or_engine': True, 'private_raw_stderr_deleted': True}

    def test_primary_readtree_128_survives_final_layout_and_probe_failure(self):
        for failure in ('primary-only', 'also-probe'):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as d:
                setup = Path(d).resolve();source = setup / 'measured-L';raw = b'{"policy":true}\n';calls = []
                def command(argv, *_a, **_kw):
                    calls.append(argv)
                    if argv[:2] == ['git', 'clone']:
                        (source / '.git').mkdir(parents=True);path = source / p.POLICY;path.parent.mkdir(parents=True);path.write_bytes(raw)
                    if 'read-tree' in argv:raise ValueError('Preparation command failed (exit 128)')
                def metadata(argv, **_kw):
                    args = tuple(argv[4:])
                    if args == ('rev-parse', '--is-inside-work-tree'):value = b'true'
                    elif args == ('rev-parse', '--is-bare-repository'):value = b'false'
                    elif args == ('rev-parse', '--show-toplevel'):value = str(source).encode()
                    elif args == ('rev-parse', 'HEAD'):value = c.SOURCE.encode()
                    elif args == ('rev-parse', 'HEAD^{tree}'):value = c.TREE.encode()
                    elif args[:1] == ('config',):value = b'false'
                    elif args[:1] == ('ls-tree',):value = b'100644 blob ' + b'1' * 40 + b'\t' + p.POLICY.encode() + b'\0'
                    elif args == ('show', c.SOURCE + ':' + p.POLICY):value = raw
                    else:value = b'1' * 40
                    self.assertEqual(argv[1], '--no-lazy-fetch');return SimpleNamespace(returncode=0, stdout=value)
                kwargs = {'wraps': p.describe_clone} if failure == 'primary-only' else {'side_effect': PermissionError('synthetic observer refusal')}
                with patch.object(p, 'run', side_effect=command), patch.object(p, 'LocalGitDiagnostics', return_value=SimpleNamespace(capture=metadata)), patch.object(p, 'describe_clone', **kwargs):
                    with self.assertRaisesRegex(ValueError, 'exit 128'):p.clone_measured(setup, deadline())
                layout = c.read(setup / 'clone-layout.json');self.assertEqual(layout['status'], 'failed');self.assertEqual(layout['materialization_error']['returncode'], 128)
                self.assertEqual(sum('read-tree' in argv for argv in calls), 1)
                if failure == 'primary-only':
                    self.assertTrue(layout['before_read_tree']['policy']['present']);self.assertTrue(layout['policy_presence_final']['present'])
                    self.assertTrue(layout['worktree']['inside_work_tree']);self.assertTrue(layout['policy']['matched'])
                else:self.assertEqual(layout['observation_error_type'], 'PermissionError')

    def test_worktree_probe_never_exports_unrecognized_stdout_or_resolves_foreign_path(self):
        def reader(_source, _command, flag):
            return b'false' if flag == '--is-bare-repository' else b'https://private.invalid/token?value=synthetic-secret'
        result = p.worktree_observation(Path('owned'), reader)
        self.assertIsNone(result['inside_work_tree']);self.assertFalse(result['bare_repository']);self.assertFalse(result['toplevel_matches_expected'])
        self.assertNotIn('synthetic-secret', json.dumps(result));self.assertNotIn('private.invalid', json.dumps(result))

    def test_runtime_index_refresh_only_accepts_matching_bytes_filter_and_logical_index(self):
        for failure in ('none', 'filter', 'index', 'refresh', 'raw-before', 'raw-after'):
            with self.subTest(failure=failure), tempfile.TemporaryDirectory() as d:
                setup = Path(d).resolve();source = setup / 'measured-L';(source / '.git').mkdir(parents=True)
                paths = (c.NATIVE, c.RAPIER);pins = {};oids = {c.NATIVE: '1' * 40, c.RAPIER: '2' * 40}
                for relative in paths:
                    path = source / relative;path.parent.mkdir(parents=True, exist_ok=True);path.write_bytes(('MZsynthetic ' + relative).encode());pins[relative] = c.sha(path)
                before = b''.join(b'100644 ' + oids[name].encode() + b' 0\t' + name.encode() + b'\0' for name in paths)
                calls = [];index_reads = 0
                def git(root, *args):
                    nonlocal index_reads
                    self.assertEqual(root, source);calls.append(args)
                    if args == ('ls-files', '--stage', '-z'):
                        index_reads += 1
                        return before.replace(b'1' * 40, b'4' * 40) if failure == 'index' and index_reads > 1 else before
                    if args[0] == 'rev-parse':return oids[args[1][len('HEAD:'):]].encode()
                    if args[0] == 'hash-object':
                        relative = args[-1];self.assertEqual(args[1], '--path=' + relative)
                        return ('3' * 40 if failure == 'filter' and relative == c.NATIVE else oids[relative]).encode()
                    self.assertEqual(args, ('update-index', '-q', '--refresh', '--', *paths))
                    if failure == 'refresh':raise subprocess.CalledProcessError(1, ['git', *args])
                    if failure == 'raw-after':(source / c.NATIVE).write_bytes(b'changed runtime bytes')
                    return b''
                if failure == 'raw-before':(source / c.NATIVE).write_bytes(b'wrong initial runtime')
                with patch.dict(c.PINS, pins), patch.object(c, 'git', side_effect=git):
                    if failure == 'none':self.assertEqual(p.refresh_runtime_index(source, setup)['status'], 'passed')
                    else:
                        with self.assertRaisesRegex(ValueError, 'Runtime index metadata preparation failed'):p.refresh_runtime_index(source, setup)
                receipt = c.read(setup / 'runtime-index-refresh.json')
                self.assertEqual(receipt['status'], 'passed' if failure == 'none' else 'failed')
                self.assertFalse(any(args[0] == 'add' for args in calls))
                if failure in ('filter', 'raw-before'):self.assertFalse(any(args[0] == 'update-index' for args in calls))
                if failure == 'none':
                    self.assertTrue(receipt['all_index_entries_unchanged']);self.assertEqual(receipt['raw_before'], pins);self.assertEqual(receipt['raw_after'], pins)
                    self.assertEqual(receipt['refresh_returncode'], 0);self.assertEqual(receipt['logical_index_before_sha256'], receipt['logical_index_after_sha256'])
                elif failure == 'index':self.assertFalse(receipt['all_index_entries_unchanged'])
                elif failure == 'refresh':self.assertEqual(receipt['refresh_returncode'], 1)

if __name__ == '__main__':
    unittest.main()
