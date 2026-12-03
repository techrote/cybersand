"""Exact companion and source prerequisites, including failed validation."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import documentation as subject


class Documentation(unittest.TestCase):
    def test_pinned_companion_and_existing_conflict(self):
        with tempfile.TemporaryDirectory() as name:
            parent = Path(name)
            root = parent / 'source'
            root.mkdir()
            with patch.object(subject, 'git', return_value=b'pinned bytes'):
                self.assertEqual(subject.prepare_companion(root), subject.prepare_companion(root))
                path = parent / subject.COMPANION_PATHS[-1]
                path.write_bytes(b'owner content')
                first = parent / subject.COMPANION_PATHS[0]
                first.unlink()
                with self.assertRaises(ValueError):
                    subject.prepare_companion(root)
                self.assertEqual(b'owner content', path.read_bytes())
                self.assertFalse(first.exists())

    def test_aliased_parent_is_refused(self):
        with tempfile.TemporaryDirectory() as name:
            parent = Path(name)
            root = parent / 'source'
            root.mkdir()
            target = parent / 'elsewhere'
            target.mkdir()
            (parent / 'docs').symlink_to(target, target_is_directory=True)
            with patch.object(subject, 'git', return_value=b'pin'), self.assertRaises(ValueError):
                subject.prepare_companion(root)
            self.assertEqual([], list(target.iterdir()))

    def test_real_commit_scope(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            def git(*args):
                return subprocess.check_output(['git', '-C', str(root), *args], text=True).strip()
            def commit():
                git('add', '.')
                git('commit', '-qm', 'fixture')
            git('init', '-q')
            git('config', 'user.name', 'Local test')
            git('config', 'user.email', 'test@example.invalid')
            paths = subject.publication_paths(os.environ.get('GITHUB_REF'))
            for name in paths | {'source.cpp'}:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('old\n')
            commit()
            source = git('rev-parse', 'HEAD')
            self.assertEqual(source, subject.source_scope(root, source, False)['checked_commit'])
            with self.assertRaises(ValueError):
                subject.source_scope(root, source[:8], False)
            for name in paths:
                (root / name).write_text('new runtime\n')
            with self.assertRaises(ValueError):
                subject.source_scope(root, source, True)
            commit()
            self.assertEqual('local-runtime-commit-before-push', subject.source_scope(root, source, True)['scope'])
            with self.assertRaises(ValueError):
                subject.source_scope(root, source, False)
            (root / 'source.cpp').write_text('changed simulation\n')
            commit()
            with self.assertRaises(ValueError):
                subject.source_scope(root, source, True)

    def test_failed_provenance_or_timeout_cannot_pass(self):
        scope = {'qualified_source': 'a'*40, 'checked_commit': 'b'*40, 'scope': 'test'}
        def execute(command, **kwargs):
            failed = command[1].endswith('check_repository.py')
            return subprocess.CompletedProcess(command, 1 if failed else 0, b'result\n')
        for effect in (execute, subprocess.TimeoutExpired('check', 900)):
            with self.subTest(effect=type(effect).__name__), tempfile.TemporaryDirectory() as name:
                output = Path(name) / 'result.json'
                with patch.object(subject, 'source_scope', return_value=scope), patch.object(subject, 'prepare_companion', return_value={}), patch.object(subject.subprocess, 'run', side_effect=effect):
                    result = subject.run_checks(Path(name), output, 'a'*40, True)
                self.assertEqual('failed', result['status'])
                self.assertEqual(5, len(result['checks']))
                self.assertEqual('failed', result['checks'][-1]['status'])
                self.assertTrue(output.is_file())
                self.assertTrue(all((output.parent / row['log']).is_file() for row in result['checks']))


if __name__ == '__main__':
    unittest.main()
