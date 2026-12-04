"""Protocol controls only: synthetic processes never count as Windows results."""
from contextlib import ExitStack
from pathlib import Path
import unittest
from unittest.mock import patch
import compact_execution as subject
import test_compact as fixtures


class CompactExecution(unittest.TestCase):
    def setUp(self):
        self.fixture = fixtures.Compact()
        self.fixture.setUp()
        self.addCleanup(self.fixture.doCleanups)
        self.fixture.build()
        self.archive = self.fixture.root / 'compact.zip'
        self.seal = subject.compact.seal(self.fixture.output, self.archive)
        self.evidence = self.fixture.root / 'independent-evidence'
        self.commands = []
        self.populations = []

    def process(self, command, log, environment, timeout, marker=None):
        self.commands.append((command, log, environment, timeout))
        log.write_text('synthetic protocol process, not an execution\n')
        result = {'status': 'passed', 'exit_code': 0, 'timeout_seconds': timeout,
                  'command': command, 'log_sha256': subject.pub.custody.sha(log)}
        subject.pub.custody.write(log.with_suffix('.receipt.json'), result)
        return result

    def operation(self, name, *, mutate=False):
        def execute(root, candidate, engine, output, *, project=None, **kwargs):
            self.populations.append((name, root, project, kwargs))
            self.assertEqual(subject.pub.ROOT, root)
            self.assertIsNotNone(project)
            self.assertNotEqual(root / 'godot', project)
            self.assertTrue((project / 'scripts/botanical.gd').exists())
            if mutate: (project / 'scripts/botanical.gd').write_text('changed source\n')
            output.mkdir()
            result = {'status': 'passed', 'scope': 'synthetic protocol only'}
            subject.pub.custody.write(output / ('presentation.json' if name == 'presentation' else 'execution.json'), result)
            return result
        return execute

    def protocol(self, *, mutate=False, launcher_error=False):
        with ExitStack() as stack:
            stack.enter_context(patch.object(subject.sys, 'platform', 'win32'))
            stack.enter_context(patch.object(subject.pub.custody, 'source_identity', return_value=self.fixture.identity))
            stack.enter_context(patch.object(subject.pub.custody, 'run_process', side_effect=self.process))
            stack.enter_context(patch.object(subject.pub.evaluator.audition, 'verified_launcher',
                side_effect=ValueError('synthetic failed launcher') if launcher_error else None))
            stack.enter_context(patch.object(subject.pub.app, 'verify_execution'))
            for module, method, name in ((subject.pub.custody, 'execute', 'audition'),
                (subject.pub.botanical, 'execute', 'botanical'),
                (subject.pub.evaluator.legacy_app, 'execute', 'legacy-botanical'),
                (subject.pub.app, 'execute', 'performance-application'),
                (subject.pub.renaissance, 'execute_presentation', 'presentation')):
                stack.enter_context(patch.object(module, method, side_effect=self.operation(name, mutate=mutate and name == 'botanical')))
            return subject.execute(self.archive, self.seal['archive_sha256'], self.fixture.source, self.evidence)

    def test_complete_protocol_uses_original_populations_and_actual_shipped_path(self):
        result = self.protocol()
        self.assertEqual('passed', result['status'])
        self.assertEqual(['audition', 'botanical', 'legacy-botanical', 'performance-application', 'presentation'],
                         [row[0] for row in self.populations])
        command, log, environment, timeout = self.commands[0]
        self.assertEqual(['cmd.exe', '/d', '/c', 'call'], command[:4])
        self.assertEqual('--qualification', command[-1])
        self.assertIn('Extracted compact evaluator with spaces', command[4])
        self.assertEqual('unrelated working directory', log.parent.name)
        self.assertFalse(log.parent.is_relative_to(Path(command[4]).parent))
        self.assertEqual(32, len(environment['MAT_AUDITION_LAUNCHER_NONCE']))
        self.assertEqual(1200, timeout)
        self.assertFalse(result['physical_owner_acceptance'])
        self.assertTrue(result['original_archive_unchanged'])

    def test_changed_executed_project_refuses_a_reported_success(self):
        with self.assertRaisesRegex(ValueError, 'source changed'): self.protocol(mutate=True)
        result = subject.pub.read(self.evidence / 'compact-execution.json')
        self.assertEqual('failed', result['status'])
        self.assertNotIn('sealed_payload_unchanged', result)

    def test_failed_shipped_launcher_cannot_be_replaced_with_direct_engine_execution(self):
        with self.assertRaisesRegex(ValueError, 'failed launcher'): self.protocol(launcher_error=True)
        self.assertEqual([], self.populations)

    def test_other_os_does_not_claim_windows_execution(self):
        with patch.object(subject.sys, 'platform', 'linux'), self.assertRaisesRegex(ValueError, 'Windows'):
            subject.execute(self.archive, self.seal['archive_sha256'], self.fixture.source, self.evidence)
        self.assertFalse(self.evidence.exists())


class ExtractedProject(unittest.TestCase):
    def test_binary_source_keeps_raw_crlf_while_registered_text_is_canonical(self):
        fixture = fixtures.Compact()
        fixture.setUp()
        self.addCleanup(fixture.doCleanups)
        fixture.build()
        project = fixture.output / 'godot'
        candidate = fixture.candidate.copy()
        candidate['execution_inputs'] = candidate['execution_inputs'].copy()
        path = project / 'binary.data'
        path.write_bytes(b'raw\r\nbinary')
        candidate['execution_inputs']['godot/binary.data'] = subject.pub.custody.sha(path)
        subject.pub.custody.verify_project_inputs(project, candidate)
        path.write_bytes(b'raw\nbinary')
        with self.assertRaisesRegex(ValueError, 'source changed'):
            subject.pub.custody.verify_project_inputs(project, candidate, after_import=True)

    def test_only_three_generated_bootstrap_files_have_post_import_scope(self):
        fixture = fixtures.Compact()
        fixture.setUp()
        self.addCleanup(fixture.doCleanups)
        fixture.build()
        project = fixture.output / 'godot'
        check = subject.pub.custody.verify_project_inputs
        check(project, fixture.candidate)
        bootstrap = project / '.godot/.gdignore'
        bootstrap.write_bytes(b'generated cache state\n')
        with self.assertRaisesRegex(ValueError, 'source changed'): check(project, fixture.candidate)
        check(project, fixture.candidate, after_import=True)
        (project / 'scripts/botanical.gd').unlink()
        with self.assertRaisesRegex(ValueError, 'Missing'): check(project, fixture.candidate, after_import=True)


if __name__ == '__main__': unittest.main()
