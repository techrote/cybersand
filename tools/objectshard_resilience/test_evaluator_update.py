"""Adversarial byte-custody controls; actual shipped CMD runs on Windows CI."""
from __future__ import annotations

from contextlib import ExitStack
import argparse
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import evaluator_update as update
from support import lab


class SiblingUpdate(unittest.TestCase):
    def setUp(self):
        self.stack = ExitStack()
        self.root = Path(self.stack.enter_context(tempfile.TemporaryDirectory()))
        self.base = self.root / 'original.zip'
        old_files = {'dependencies/python/python.exe': b'fixture runner, never executed',
                     'dependencies/python/Lib/json.py': b'fixture stdlib',
                     'assets/intact-tower': b'unchanged functional asset',
                     'source/native.dll': b'original native', 'source/app.gd': b'original app'}
        old = {'source_commit': update.BASE_SOURCE,
               'files_sha256': {n: update.raw_sha(raw) for n, raw in old_files.items()}}
        original_manifest = json.dumps(old).encode()
        with zipfile.ZipFile(self.base, 'x') as bundle:
            for name, raw in old_files.items():
                bundle.writestr(name, raw)
            bundle.writestr(update.BASE_MANIFEST, original_manifest)
            bundle.writestr(update.BASE_MANIFEST + '.sha256', update.raw_sha(original_manifest))
        # Fixture identities are confined to this in-memory test seam. The
        # shipped CLI has no alternate-base or skip-verification option.
        self.stack.enter_context(patch.object(update, 'BASE_ARCHIVE_SHA256', update.sha(self.base)))
        self.stack.enter_context(patch.object(update, 'BASE_MANIFEST_SHA256', update.raw_sha(original_manifest)))
        self.complete = self.root / 'complete'
        new_files = {**old_files, 'source/native.dll': b'new source-matched native',
                     'source/app.gd': b'corrected app', 'source/constraint.gd': b'new exact helper'}
        for name, raw in new_files.items():
            path = self.complete / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(raw)
        manifest = {'schema': 'objectshard-m4-resilience-evaluator-v1', 'mission': 'M4-RESILIENCE-001',
                    'source_commit': 'a' * 40, 'source_tree': 'b' * 40,
                    'physical_owner_evaluated': False, 'merge_authorized': False,
                    'objectshard_default_enabled': False,
                    'qualification_scope': 'focused resilience only; full admission deferred',
                    'files_sha256': {n: update.raw_sha(raw) for n, raw in new_files.items()},
                    'file_count': len(new_files), 'expanded_bytes': sum(map(len, new_files.values()))}
        raw = json.dumps(manifest).encode()
        (self.complete / update.TARGET_MANIFEST).write_bytes(raw)
        (self.complete / (update.TARGET_MANIFEST + '.sha256')).write_text(update.raw_sha(raw))
        self.folder = self.root / 'update'
        self.archive = self.root / 'update.zip'
        self.receipt = update.build(self.complete, old, self.folder, self.archive)
        self.base_hash = update.sha(self.base)

    def tearDown(self):
        self.stack.close()

    def test_exact_new_sibling_preserves_every_original_byte(self):
        unpacked = update.unpack(self.archive, self.root / 'unpacked', self.receipt['archive_sha256'])
        output = self.root / 'Owner (new) Ω'
        receipt = update.materialize(unpacked, self.base, output, run_verifier=False)
        self.assertFalse(receipt['actual_complete_verifier_executed'])
        expected = {p.relative_to(self.complete).as_posix(): update.sha(p)
                    for p in self.complete.rglob('*') if p.is_file()}
        actual = {p.relative_to(output).as_posix(): update.sha(p) for p in output.rglob('*') if p.is_file()}
        self.assertEqual(actual, expected)
        self.assertEqual(update.sha(self.base), self.base_hash)
        self.assertFalse(list(output.parent.glob('.cybersand-resilience-incomplete-*')))

    def test_wrong_base_and_stale_native_cannot_create_completed_evaluator(self):
        output = self.root / 'rejected'
        wrong = self.root / 'wrong-base.zip'
        wrong.write_bytes(self.base.read_bytes() + b'changed')
        with self.assertRaisesRegex(RuntimeError, 'original sequence-17'):
            update.materialize(self.folder, wrong, output, run_verifier=False)
        self.assertFalse(output.exists())
        (self.folder / 'payload/source/native.dll').write_bytes(b'original native')
        with self.assertRaisesRegex(RuntimeError, 'Changed or unexpected update files'):
            update.materialize(self.folder, self.base, output, run_verifier=False)
        self.assertFalse(output.exists())
        self.assertEqual(update.sha(self.base), self.base_hash)

    def test_existing_output_and_untracked_shadow_are_refused(self):
        output = self.root / 'existing'
        output.mkdir()
        sentinel = output / 'owner-save'; sentinel.write_bytes(b'keep')
        with self.assertRaisesRegex(RuntimeError, 'fresh evaluator'):
            update.materialize(self.folder, self.base, output, run_verifier=False)
        self.assertEqual(sentinel.read_bytes(), b'keep')
        shadow = self.folder / 'runner/python/Lib/RESILIENCE-UPDATE.json'
        shadow.write_text('{}')
        with self.assertRaisesRegex(RuntimeError, 'Changed or unexpected update files'):
            update.read_update(self.folder)

    def test_target_partition_and_owner_acceptance_cannot_be_forged(self):
        path = self.folder / update.UPDATE_MANIFEST
        original = json.loads(path.read_bytes())
        altered = json.loads(path.read_bytes())
        name = next(iter(altered['borrowed_files_sha256']))
        del altered['borrowed_files_sha256'][name]
        path.write_text(json.dumps(altered))
        with self.assertRaisesRegex(RuntimeError, 'target partition'):
            update.read_update(self.folder)
        altered = {**original, 'physical_owner_accepted': True}
        path.write_text(json.dumps(altered))
        with self.assertRaisesRegex(RuntimeError, 'changed scope'):
            update.read_update(self.folder)

    def test_archive_paths_aliases_links_and_budgets_fail_before_output(self):
        for names in (['../escape'], ['C:/absolute'], ['a/../../escape'], ['Foo', 'foo'],
                      ['a\\b'], ['CON'], ['dir./file']):
            archive = self.root / 'hostile.zip'
            with zipfile.ZipFile(archive, 'w') as bundle:
                for name in names:
                    bundle.writestr(name, b'bad')
            output = self.root / 'must-not-exist'
            with self.subTest(names=names), self.assertRaises(RuntimeError):
                update.unpack(archive, output, update.sha(archive))
            self.assertFalse(output.exists())
        linked = zipfile.ZipInfo('linked')
        linked.create_system = 3; linked.external_attr = (stat.S_IFLNK | 0o777) << 16
        with zipfile.ZipFile(archive, 'w') as bundle:
            bundle.writestr(linked, b'../outside')
        with self.assertRaises(RuntimeError):
            update.unpack(archive, output, update.sha(archive))
        self.assertFalse(output.exists())
        with patch.object(update, 'MAX_MEMBER', 1), self.assertRaises(RuntimeError):
            update.unpack(self.archive, output, self.receipt['archive_sha256'])


class StagedTreeCleanup(unittest.TestCase):
    def test_actual_readonly_pack_is_removed_without_touching_original(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value)
            original = root / 'original.idx'; original.write_bytes(b'keep original')
            staged = root / 'private'; pack = staged / '.git/objects/pack/pack-fixture.idx'
            pack.parent.mkdir(parents=True); pack.write_bytes(b'disposable staged pack')
            pack.chmod(stat.S_IREAD)
            self.assertFalse(pack.stat().st_mode & stat.S_IWUSR)
            if os.name == 'nt':
                # This is the actual Windows failure, not a simulated exception.
                with self.assertRaises(PermissionError): pack.unlink()
            update.remove_private_tree(staged)
            self.assertFalse(staged.exists())
            self.assertEqual(original.read_bytes(), b'keep original')

    def test_nonpermission_outside_directory_and_writable_failures_propagate(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); staged = root / 'private'; staged.mkdir()
            outside = root / 'original.idx'; outside.write_bytes(b'keep')
            writable = staged / 'locked.idx'; writable.write_bytes(b'keep')
            error = PermissionError('fixture denial')
            for function, target, failure in [(os.unlink, outside, error), (os.rmdir, staged, error),
                    (os.unlink, writable, error), (os.unlink, writable, OSError('fixture I/O failure'))]:
                with self.subTest(target=target, error=type(failure).__name__), \
                        patch.object(update.os, 'chmod') as chmod, self.assertRaises(type(failure)):
                    try: update._retry_private_readonly(staged, set(), function, target, failure)
                    finally: chmod.assert_not_called()
            self.assertEqual(outside.read_bytes(), b'keep')
            self.assertEqual(writable.read_bytes(), b'keep')

    def test_failed_readonly_retry_is_once_and_never_swallowed(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value); target = root / 'pack.idx'; target.write_bytes(b'keep')
            target.chmod(stat.S_IREAD); retried = set()
            error = PermissionError('fixture still locked')
            with patch.object(update.os, 'unlink', side_effect=error) as unlink:
                for _ in range(2):
                    with self.assertRaises(PermissionError):
                        update._retry_private_readonly(root, retried, unlink, target, error)
                self.assertEqual(unlink.call_count, 1)
            self.assertEqual(target.read_bytes(), b'keep')
            self.assertEqual(retried, {target})


class SuccessorHistory(unittest.TestCase):
    def test_standard_bundle_keeps_base_objects_and_complete_new_ancestry(self):
        with tempfile.TemporaryDirectory() as value:
            root = Path(value)
            source = root / 'source'; source.mkdir()
            subprocess.run(['git', 'init', '-q', str(source)], check=True)
            def commit(text):
                (source / 'app.gd').write_text(text)
                subprocess.run(['git', '-C', str(source), 'add', 'app.gd'], check=True)
                subprocess.run(['git', '-C', str(source), '-c', 'user.name=Fixture',
                                '-c', 'user.email=fixture@example.invalid', 'commit', '-qm', text], check=True)
                return lab.git(source, 'rev-parse', 'HEAD').decode().strip()
            baseline = commit('original')
            destination = root / 'portable'
            lab.stage_source(source, baseline, destination)
            old_objects = {p.relative_to(destination / '.git/objects').as_posix(): update.sha(p)
                           for p in (destination / '.git/objects').rglob('*') if p.is_file()}
            candidate = commit('corrected')
            with patch.object(update, 'BASE_SOURCE', baseline):
                record = update.stage_reusable_source(source, candidate, destination, lab)
            self.assertEqual(record['source_commit'], candidate)
            for name in ('HEAD', lab.PORTABLE_SOURCE_REF):
                self.assertEqual((destination / '.git' / name).read_bytes(),
                                 (candidate + '\n').encode('ascii'))
            self.assertEqual((destination / 'app.gd').read_text(), 'corrected')
            self.assertEqual(record['source_object_reuse']['original_objects_sha256'], old_objects)
            for name, digest in old_objects.items():
                self.assertEqual(update.sha(destination / '.git/objects' / name), digest)
            self.assertEqual(lab.git(destination, 'show', baseline + ':app.gd'), b'original')
            self.assertFalse(lab.git(destination, 'fsck', '--connectivity-only', '--no-reflogs', '--unreachable').strip())
            self.assertFalse(lab.git(destination, 'remote').strip())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument('--require-windows', action='store_true')
    args, remaining = parser.parse_known_args()
    if args.require_windows and os.name != 'nt':
        raise RuntimeError('The actual read-only Git-pack control requires Windows')
    unittest.main(argv=[sys.argv[0], *remaining])
