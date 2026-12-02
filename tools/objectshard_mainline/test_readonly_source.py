"""Real Git index-preservation regressions; no application execution is claimed.

Only the explicitly named parser controls use fabricated query output. The
source change cases create real repositories and inspect their actual Git bytes.
"""
from __future__ import annotations

import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import package
import run_m4
import readonly_git
import native_candidate_identity
import execution_telemetry


class ReadOnlySourceGitTests(unittest.TestCase):
    SCOPES = ('godot', 'tools/objectshard_mainline')
    MAIN = 'godot/scripts/main.gd'
    BINARY = 'godot/fixture.bin'
    SELECTED_BINARY = 'godot/fixture-binary.json'
    NATIVE = 'native/src/index-fixture.cpp'
    CONTENT = {
        MAIN: b'extends Node\n# Disposable Git fixture; never executed.\n',
        BINARY: b'\0original binary bytes\xff\n',
        SELECTED_BINARY: b'\0original selected-suffix binary bytes\xff\n',
        'tools/objectshard_mainline/fixture.py': b'VALUE = 1\n',
        NATIVE: b'// Disposable native source identity fixture; never compiled.\n',
    }

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.package_root = Path(temporary.name)
        self.root = self.package_root / 'source'
        self.root.mkdir()

        # Do not inherit a developer's Git directory, hooks, filters or signing
        # preferences. The production callable still executes actual Git.
        environment = {key: value for key, value in os.environ.items()
                       if not key.startswith('GIT_')}
        global_config = self.package_root / 'empty.gitconfig'
        global_config.write_bytes(b'')
        environment.update(GIT_CONFIG_NOSYSTEM='1', GIT_CONFIG_GLOBAL=str(global_config),
                           GIT_TERMINAL_PROMPT='0')
        self.environment = patch.dict(os.environ, environment, clear=True)
        self.environment.start()
        self.addCleanup(self.environment.stop)
        self.git('init', '--quiet')
        for key, value in (('user.name', 'ObjectShard Git regression'),
                           ('user.email', 'objectshard-test@example.invalid'),
                           ('core.autocrlf', 'false'), ('core.filemode', 'false'),
                           ('commit.gpgsign', 'false')):
            self.git('config', key, value)
        for name, content in self.CONTENT.items():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        self.git('add', '--', *self.CONTENT)
        self.git('commit', '--quiet', '--no-gpg-sign', '-m', 'Disposable Git fixture')
        self.index = self.root / '.git/index'
        self.original_index = self.index.read_bytes()
        self.original_head = self.observe('rev-parse', 'HEAD')
        self.original_tree = self.observe('rev-parse', 'HEAD^{tree}')

    def git(self, *arguments):
        """Explicit fixture setup/mutation, never a custody observation."""
        return subprocess.check_output(['git', '-C', str(self.root), *arguments],
                                       stderr=subprocess.PIPE, timeout=30)

    def observe(self, *arguments):
        return self.git('--no-optional-locks', *arguments)

    def stale_stat_cache(self):
        # A large time difference is portable to Windows filesystem timestamp
        # precision and needs no sleep. Source and the cached index stay intact.
        stamp = 1_600_000_000_000_000_000
        for name, content in self.CONTENT.items():
            path = self.root / name
            self.assertNotEqual(path.stat().st_mtime_ns, stamp)
            os.utime(path, ns=(stamp, stamp))
            self.assertEqual(path.read_bytes(), content)
        self.assertEqual(self.index.read_bytes(), self.original_index)

    def assert_changed_without_index_write(self, expected):
        index_before = self.index.read_bytes()
        git_files_before = self.git_files()
        stages_before = self.observe('ls-files', '--stage', '-z')
        self.assertEqual(self.index.read_bytes(), index_before,
                         'Observation itself must preserve the input index')
        self.assertEqual(run_m4.changed_worktree_paths(self.root, self.SCOPES), set(expected))
        self.assertEqual(self.index.read_bytes(), index_before,
                         'Source admission must not rewrite cached Git stat metadata')
        self.assertEqual(self.observe('ls-files', '--stage', '-z'), stages_before)
        self.assertEqual(self.observe('rev-parse', 'HEAD'), self.original_head)
        self.assertEqual(self.observe('rev-parse', 'HEAD^{tree}'), self.original_tree)
        self.assertEqual(self.index.read_bytes(), index_before)
        self.assertEqual(self.git_files(), git_files_before,
                         'Source admission must not rewrite or add other Git payload files')

    def git_files(self):
        return {path.relative_to(self.root / '.git').as_posix(): path.read_bytes()
                for path in (self.root / '.git').rglob('*') if path.is_file()}

    def test_stale_stat_clean_source_preserves_exact_index_and_reports_no_change(self):
        self.stale_stat_cache()
        self.assert_changed_without_index_write(set())
        self.assertEqual(self.index.read_bytes(), self.original_index)

    def test_racy_same_size_same_mtime_change_matches_original_git_without_index_write(self):
        path = self.root / self.MAIN
        # Isolate Git's mtime/racy-entry rule from ctime and inode checks. Age
        # the clean cached entry deterministically so a freshly written private
        # index cannot accidentally share this timestamp in a fast test run.
        self.git('config', 'core.trustctime', 'false')
        self.git('config', 'core.checkstat', 'minimal')
        stamp = 1_600_000_000_123_456_789
        os.utime(path, ns=(stamp, stamp))
        self.git('add', '--', self.MAIN)
        index_before = self.index.read_bytes()
        path_stat = path.stat()
        index_stat = self.index.stat()

        # Reproduce Git's racy-entry boundary: the tracked file retains the
        # exact cached size and timestamp while its bytes change, and the real
        # index has the same mtime. The original query must re-hash the file.
        os.utime(self.index, ns=(index_stat.st_atime_ns, path_stat.st_mtime_ns))
        racy_index_mtime = self.index.stat().st_mtime_ns
        replacement = self.CONTENT[self.MAIN].replace(b'Node', b'node', 1)
        self.assertEqual(len(replacement), len(self.CONTENT[self.MAIN]))
        path.write_bytes(replacement)
        os.utime(path, ns=(path_stat.st_atime_ns, path_stat.st_mtime_ns))

        direct = self.git('diff', '--name-only', '-z', 'HEAD', '--', *self.SCOPES)
        self.assertIn(self.MAIN.encode() + b'\0', direct)

        # Restore only the disposable fixture between oracle and subject. The
        # production helper itself must never restore or exempt source bytes.
        self.index.write_bytes(index_before)
        os.utime(self.index, ns=(index_stat.st_atime_ns, racy_index_mtime))
        self.assertEqual(self.index.read_bytes(), index_before)
        self.assert_changed_without_index_write({self.MAIN})

    def test_unstaged_source_change_is_reported_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN] + b'# Unstaged change.\n')
        self.assert_changed_without_index_write({self.MAIN})

    def test_staged_and_working_source_change_is_reported_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN] + b'# Staged change.\n')
        self.git('add', '--', self.MAIN)
        self.assert_changed_without_index_write({self.MAIN})

    def test_working_and_staged_deletion_are_reported_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).unlink()
        self.assert_changed_without_index_write({self.MAIN})
        self.git('add', '-u', '--', self.MAIN)
        self.assert_changed_without_index_write({self.MAIN})

    def test_real_binary_content_change_is_reported_without_index_write(self):
        self.stale_stat_cache()
        for name in (self.BINARY, self.SELECTED_BINARY):
            with self.subTest(path=name):
                (self.root / name).write_bytes(b'\0changed binary bytes\xff\n')
                self.assert_changed_without_index_write({name})
                (self.root / name).write_bytes(self.CONTENT[name])

    def test_unicode_space_rename_retains_original_query_semantics_without_index_write(self):
        self.stale_stat_cache()
        renamed = 'godot/scripts/\u03a9 renamed source.gd'
        self.git('mv', '--', self.MAIN, renamed)
        # Preserve the original name-only query's default rename detection.
        self.assert_changed_without_index_write({renamed})

    def test_split_index_clean_and_dirty_queries_preserve_all_git_payload_bytes(self):
        self.git('update-index', '--split-index')
        for name in self.CONTENT:
            os.utime(self.root / name, ns=(1_600_000_000_000_000_000,) * 2)
        self.assertTrue(list((self.root / '.git').glob('sharedindex.*')))
        self.assert_changed_without_index_write(set())
        (self.root / self.SELECTED_BINARY).write_bytes(b'\0changed split-index fixture\xff\n')
        self.assert_changed_without_index_write({self.SELECTED_BINARY})

    def test_external_copy_is_exact_environment_is_local_and_copy_is_cleaned(self):
        self.stale_stat_cache()
        original_environment = dict(os.environ)
        original_call = subprocess.check_output
        copies = []

        def observed_call(command, *args, **kwargs):
            if command[3:4] == ['diff']:
                copied = Path(kwargs['env']['GIT_INDEX_FILE'])
                self.assertFalse(copied.resolve().is_relative_to(self.root.resolve()))
                self.assertEqual(copied.read_bytes(), self.index.read_bytes())
                self.assertEqual(copied.stat().st_mtime_ns, self.index.stat().st_mtime_ns)
                self.assertEqual(dict(os.environ), original_environment)
                copies.append(copied)
            return original_call(command, *args, **kwargs)

        with patch.object(readonly_git.subprocess, 'check_output', side_effect=observed_call):
            self.assert_changed_without_index_write(set())
        self.assertEqual(len(copies), 1)
        self.assertFalse(copies[0].parent.exists())
        self.assertEqual(dict(os.environ), original_environment)

    def test_failed_real_git_query_cleans_copy_and_preserves_original_index(self):
        # Remove this disposable repository's only branch. The real original
        # query must fail for absent HEAD, without leaking its temporary copy.
        self.git('update-ref', '-d', 'HEAD')
        original_environment = dict(os.environ)
        index_before = self.index.read_bytes()
        original_call = subprocess.check_output
        copies = []

        def observed_call(command, *args, **kwargs):
            if command[3:4] == ['diff']:
                copies.append(Path(kwargs['env']['GIT_INDEX_FILE']))
            return original_call(command, *args, **kwargs)

        with patch.object(readonly_git.subprocess, 'check_output', side_effect=observed_call):
            with self.assertRaises(subprocess.CalledProcessError):
                run_m4.changed_worktree_paths(self.root, self.SCOPES)
        self.assertEqual(len(copies), 1)
        self.assertFalse(copies[0].parent.exists())
        self.assertEqual(self.index.read_bytes(), index_before)
        self.assertEqual(dict(os.environ), original_environment)

    def test_temporary_copy_inside_source_is_refused_before_index_write(self):
        original_temporary = tempfile.TemporaryDirectory
        original_files = self.git_files()
        folders = []

        def internal_temporary(**kwargs):
            temporary = original_temporary(dir=self.root, **kwargs)
            folders.append(Path(temporary.name))
            return temporary

        with patch.object(readonly_git.tempfile, 'TemporaryDirectory', side_effect=internal_temporary):
            with self.assertRaisesRegex(ValueError, 'outside the source tree'):
                run_m4.changed_worktree_paths(self.root, self.SCOPES)
        self.assertEqual(len(folders), 1)
        self.assertFalse(folders[0].exists())
        self.assertEqual(self.git_files(), original_files)

    def test_native_source_preserves_stale_index_and_exact_inputs(self):
        self.stale_stat_cache()
        before = self.git_files()
        environment = dict(os.environ)
        commit, tree, inputs = native_candidate_identity.source(self.root)
        self.assertEqual(commit, self.original_head.decode().strip())
        self.assertEqual(tree, self.original_tree.decode().strip())
        self.assertEqual(inputs, {self.NATIVE: hashlib.sha256(self.CONTENT[self.NATIVE]).hexdigest()})
        self.assertEqual(self.git_files(), before)
        self.assertEqual(dict(os.environ), environment)

    def test_native_unstaged_and_staged_changes_still_refuse_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.NATIVE).write_bytes(self.CONTENT[self.NATIVE] + b'// Changed.\n')
        for staged in (False, True):
            if staged:
                self.git('add', '--', self.NATIVE)
            before = self.git_files()
            with self.subTest(staged=staged):
                with self.assertRaises(subprocess.CalledProcessError) as failure:
                    native_candidate_identity.source(self.root)
                self.assertEqual(failure.exception.returncode, 1)
                self.assertEqual(self.git_files(), before)
                # Execute the actual original query only after checking the
                # corrected callable's immutability; this is the output oracle.
                with self.assertRaises(subprocess.CalledProcessError) as original:
                    self.git('diff', '--exit-code', 'HEAD', '--',
                             'native/include', 'native/src', 'godot/native_extension')
                self.assertEqual(failure.exception.output, original.exception.output)

    def test_untracked_native_source_still_refuses_without_index_write(self):
        self.stale_stat_cache()
        (self.root / 'native/src/untracked.cpp').write_bytes(b'// Untracked.\n')
        before = self.git_files()
        with self.assertRaisesRegex(ValueError, 'Untracked native candidate source'):
            native_candidate_identity.source(self.root)
        self.assertEqual(self.git_files(), before)

    def assert_telemetry_matches_original_without_index_write(self):
        before = self.git_files()
        working = {name: (self.root / name).read_bytes() if (self.root / name).exists() else None
                   for name in self.CONTENT}
        environment = dict(os.environ)
        execution_telemetry.source_identity.cache_clear()
        try:
            actual = execution_telemetry.source_identity(self.root)
        finally:
            execution_telemetry.source_identity.cache_clear()
        self.assertEqual(self.git_files(), before)
        self.assertEqual(dict(os.environ), environment)
        self.assertEqual({name: (self.root / name).read_bytes() if (self.root / name).exists() else None
                          for name in self.CONTENT}, working)
        original = self.git('diff', '--binary', 'HEAD').decode().strip()
        expected = hashlib.sha256(original.encode()).hexdigest() if original else None
        self.assertEqual(actual['tracked_delta_sha256'], expected)
        self.assertEqual(actual['commit'], self.original_head.decode().strip())
        self.assertEqual(actual['tree'], self.original_tree.decode().strip())
        return actual

    def test_clean_telemetry_preserves_stale_index_and_null_delta(self):
        self.stale_stat_cache()
        self.assertIsNone(self.assert_telemetry_matches_original_without_index_write()['tracked_delta_sha256'])

    def test_text_telemetry_preserves_original_patch_hash_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN] + b'# Real text delta.\n')
        self.assertIsNotNone(self.assert_telemetry_matches_original_without_index_write()['tracked_delta_sha256'])

    def test_binary_telemetry_preserves_original_patch_hash_without_index_write(self):
        self.stale_stat_cache()
        (self.root / self.BINARY).write_bytes(b'\0changed binary payload\xff\n')
        self.assertIsNotNone(self.assert_telemetry_matches_original_without_index_write()['tracked_delta_sha256'])

    def test_staged_and_deleted_telemetry_preserves_original_patch_hash(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN] + b'# Staged.\n')
        self.git('add', '--', self.MAIN)
        (self.root / self.BINARY).unlink()
        self.assertIsNotNone(self.assert_telemetry_matches_original_without_index_write()['tracked_delta_sha256'])

    def test_split_index_telemetry_preserves_all_git_payload_bytes(self):
        self.git('update-index', '--split-index')
        for name in self.CONTENT:
            os.utime(self.root / name, ns=(1_600_000_000_000_000_000,) * 2)
        (self.root / self.BINARY).write_bytes(b'\0changed split-index binary\xff\n')
        self.assertIsNotNone(self.assert_telemetry_matches_original_without_index_write()['tracked_delta_sha256'])

    def test_real_failed_native_query_cleans_private_copy(self):
        self.stale_stat_cache()
        (self.root / self.NATIVE).write_bytes(b'// Changed native input.\n')
        before = self.git_files()
        original_call = subprocess.check_output
        copies = []
        def observed(command, *args, **kwargs):
            if command[3:4] == ['diff']:
                copies.append(Path(kwargs['env']['GIT_INDEX_FILE']))
            return original_call(command, *args, **kwargs)
        with patch.object(readonly_git.subprocess, 'check_output', side_effect=observed):
            with self.assertRaises(subprocess.CalledProcessError):
                native_candidate_identity.source(self.root)
        self.assertEqual(len(copies), 1)
        self.assertFalse(copies[0].parent.exists())
        self.assertEqual(self.git_files(), before)

    def test_original_index_mutation_is_refused_without_restoring_its_bytes(self):
        self.stale_stat_cache()
        before = self.index.read_bytes()
        original_call = subprocess.check_output
        def changed_after_real_query(command, *args, **kwargs):
            result = original_call(command, *args, **kwargs)
            if command[3:4] == ['diff']:
                self.index.write_bytes(before + b'\0')
            return result
        with patch.object(readonly_git.subprocess, 'check_output', side_effect=changed_after_real_query):
            with self.assertRaisesRegex(readonly_git.IndexIsolationError, 'Original source index changed'):
                run_m4.changed_worktree_paths(self.root, self.SCOPES)
        self.assertEqual(self.index.read_bytes(), before + b'\0')

    def test_original_index_guard_also_runs_after_real_query_failure(self):
        self.stale_stat_cache()
        (self.root / self.NATIVE).write_bytes(b'// Refused native delta.\n')
        before = self.index.read_bytes()
        original_call = subprocess.check_output
        def changed_after_failed_query(command, *args, **kwargs):
            try:
                return original_call(command, *args, **kwargs)
            finally:
                if command[3:4] == ['diff']:
                    self.index.write_bytes(before + b'\0')
        with patch.object(readonly_git.subprocess, 'check_output', side_effect=changed_after_failed_query):
            with self.assertRaisesRegex(readonly_git.IndexIsolationError, 'Original source index changed') as failure:
                native_candidate_identity.source(self.root)
        self.assertIsInstance(failure.exception.__context__, subprocess.CalledProcessError)
        self.assertEqual(failure.exception.__context__.returncode, 1)
        self.assertEqual(self.index.read_bytes(), before + b'\0')

    def test_index_discovery_and_query_share_one_operation_allowance(self):
        # Controlled clock only; both subprocess calls still execute real Git.
        self.stale_stat_cache()
        before = self.git_files()
        original_call = subprocess.check_output
        observed = []
        def actual(command, *args, **kwargs):
            observed.append((command, kwargs['timeout']))
            return original_call(command, *args, **kwargs)
        with patch.object(readonly_git, 'time') as clock, \
             patch.object(readonly_git.subprocess, 'check_output', side_effect=actual):
            clock.monotonic.side_effect = (0, 10, 20)
            self.assertEqual(readonly_git.diff_output(self.root, '--binary', 'HEAD', timeout=60), b'')
        self.assertEqual([row[1] for row in observed], [50, 40])
        self.assertEqual([row[0][3] for row in observed], ['rev-parse', 'diff'])
        self.assertEqual(self.git_files(), before)

    def test_exhausted_operation_allowance_cannot_start_diff(self):
        self.stale_stat_cache()
        before = self.git_files()
        original_call = subprocess.check_output
        observed = []
        copies = []
        original_temporary = tempfile.TemporaryDirectory
        def actual(command, *args, **kwargs):
            observed.append(command)
            return original_call(command, *args, **kwargs)
        def temporary(**kwargs):
            value = original_temporary(**kwargs)
            copies.append(Path(value.name))
            return value
        with patch.object(readonly_git, 'time') as clock, \
             patch.object(readonly_git.subprocess, 'check_output', side_effect=actual), \
             patch.object(readonly_git.tempfile, 'TemporaryDirectory', side_effect=temporary):
            clock.monotonic.side_effect = (0, 10, 61)
            with self.assertRaises(subprocess.TimeoutExpired):
                readonly_git.diff_output(self.root, '--binary', 'HEAD', timeout=60)
        self.assertEqual([row[3] for row in observed], ['rev-parse'])
        self.assertEqual(len(copies), 1)
        self.assertFalse(copies[0].exists())
        self.assertEqual(self.git_files(), before)

    def test_native_reader_keeps_direct_script_and_namespace_import_routes(self):
        root = run_m4.ROOT
        output = subprocess.check_output([sys.executable, '-B', '-c',
            'from tools.ci import native_candidate_identity as n;print(n.readonly_git.__file__)'],
            cwd=root, timeout=30).decode().strip()
        self.assertEqual(Path(output).resolve(), root / 'tools/ci/readonly_git.py')
        help_output = subprocess.check_output([sys.executable, '-B',
            str(root / 'tools/ci/native_candidate_identity.py'), '--help'], cwd=root, timeout=30)
        self.assertIn(b'usage:', help_output)

    def test_stage_only_change_is_rejected_by_separate_raw_payload_checksum(self):
        self.stale_stat_cache()
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN] + b'# Index only.\n')
        self.git('add', '--', self.MAIN)
        (self.root / self.MAIN).write_bytes(self.CONTENT[self.MAIN])
        self.assertNotEqual(self.index.read_bytes(), self.original_index)
        # HEAD and working content agree: diff HEAD legitimately reports no
        # path. The unchanged full-payload verifier must still reject the index.
        self.assert_changed_without_index_write(set())
        record = {'files_sha256': {
            'source/.git/index': hashlib.sha256(self.original_index).hexdigest()},
            'file_count': 1}
        # This minimal reader fixture reaches the actual inherited checksum
        # guard; it does not represent a complete admitted evaluator manifest.
        with patch.object(package._base, 'read_manifest', return_value=record):
            with self.assertRaisesRegex(ValueError, r'Changed evaluator payload: source/\.git/index'):
                package.verify(self.package_root, pristine=False)


class ReadOnlySourceParserUnitTests(unittest.TestCase):
    """Reader-unit controls only: these rows are not real Git execution output."""

    def test_empty_diff_is_empty(self):
        self.assertEqual(run_m4.parse_changed_paths(b''), set())

    def test_space_tab_and_unicode_paths_are_preserved(self):
        unusual = 'godot/\u03a9 space\tname.gd'
        raw = b'godot/text.gd\0' + unusual.encode('utf-8') + b'\0'
        self.assertEqual(run_m4.parse_changed_paths(raw), {'godot/text.gd', unusual})

    def test_malformed_framing_paths_and_duplicates_are_rejected(self):
        malformed = {
            'missing terminator': b'godot/main.gd',
            'empty record': b'\0',
            'extra empty record': b'godot/main.gd\0\0',
            'invalid UTF-8 path': b'godot/\xff.gd\0',
            'duplicate path': b'godot/main.gd\0godot/main.gd\0',
        }
        for label, raw in malformed.items():
            with self.subTest(label=label), self.assertRaises(ValueError):
                run_m4.parse_changed_paths(raw)


if __name__ == '__main__':
    unittest.main()
