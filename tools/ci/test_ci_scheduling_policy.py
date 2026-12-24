import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import re
import yaml

from check_ci_scheduling_policy import check, inventory, matrix_cardinality, routine_concurrency, WorkflowLoader


class SchedulingPolicyTests(unittest.TestCase):
    def test_empty_discovery_fails_cli_instead_of_qualifying_wrong_checkout(self):
        checker = Path(__file__).with_name('check_ci_scheduling_policy.py')
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            empty_checkout = folder / 'empty checkout'
            empty_checkout.mkdir()
            empty_workflows = folder / 'empty workflows'
            (empty_workflows / '.github/workflows').mkdir(parents=True)
            for root in (folder / 'missing checkout', empty_checkout, empty_workflows):
                with self.subTest(root=root.name):
                    output = folder / (root.name + '.json')
                    result = subprocess.run(
                        [sys.executable, str(checker), '--root', str(root), '--output', str(output)],
                        capture_output=True, text=True, timeout=30, check=False)
                    self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
                    report = json.loads(output.read_text(encoding='utf-8'))
                    self.assertEqual(report['status'], 'failed')
                    self.assertEqual(report['workflow_count'], 0)
                    self.assertIn('no Actions workflows discovered', '\n'.join(report['errors']))

    def test_isolated_workflow_passes_cli(self):
        checker = Path(__file__).with_name('check_ci_scheduling_policy.py')
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            folder = root / '.github/workflows'
            folder.mkdir(parents=True)
            (folder / 'sample.yaml').write_text(
                'name: Isolated sample\non: push\njobs:\n  test:\n'
                '    runs-on: ubuntu-24.04\n    steps:\n      - run: echo okay\n',
                encoding='utf-8')
            result = subprocess.run(
                [sys.executable, str(checker), '--root', str(root)],
                capture_output=True, text=True, timeout=30, check=False)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            report = json.loads(result.stdout)
            self.assertEqual(report['status'], 'passed')
            self.assertEqual(report['workflow_count'], 1)
            self.assertEqual(report['errors'], [])

    def test_every_workflow_is_inventoried_and_valid(self):
        root = Path(__file__).resolve().parents[2]
        report = inventory(root)
        expected = {p.relative_to(root).as_posix() for p in (root / '.github/workflows').glob('*.y*ml')}
        self.assertEqual({w['file'] for w in report['workflows']}, expected)
        self.assertEqual(check(report), [])

    def test_actions_on_key_and_duplicate_rejection(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            folder = root / '.github/workflows'
            folder.mkdir(parents=True)
            path = folder / 'sample.yml'
            path.write_text('on: [push, workflow_dispatch]\njobs:\n  test:\n    runs-on: ubuntu-24.04\n')
            self.assertEqual(set(inventory(root)['workflows'][0]['triggers']), {'push', 'workflow_dispatch'})
            path.write_text('on: push\njobs:\n  test: {}\n  test: {}\n')
            with self.assertRaisesRegex(ValueError, 'duplicate YAML key'):
                inventory(root)

    def test_cartesian_exclusion_and_include_expansion(self):
        self.assertEqual(matrix_cardinality({'os': ['linux', 'windows'], 'n': ['1', '2']}), 4)
        self.assertEqual(matrix_cardinality({'os': ['linux', 'windows'], 'n': ['1', '2'],
            'exclude': [{'os': 'linux', 'n': '1'}], 'include': [{'extra': 'yes'}, {'os': 'macos'}]}), 4)
        # Includes augment original rows; incompatible includes become new rows.
        self.assertEqual(matrix_cardinality({'fruit': ['apple', 'pear'],
            'include': [{'color': 'green'}, {'fruit': 'apple', 'color': 'red'},
                        {'fruit': 'banana'}, {'fruit': 'banana', 'color': 'yellow'}]}), 4)
        self.assertEqual(matrix_cardinality({'include': [{'x': '1'}, {'x': '2'}]}), 2)
        self.assertEqual(matrix_cardinality({'os': []}), 0)

    def test_dynamic_counts_are_never_invented(self):
        for matrix in ['${{ fromJSON(needs.plan.outputs.matrix) }}',
                       {'case': '${{ inputs.cases }}'}, {'case': ['${{ inputs.case }}']}]:
            self.assertIsNone(matrix_cardinality(matrix))

    def report(self):
        return {'workflows': [{'file': '.github/workflows/example.yml',
            'triggers': {'workflow_dispatch': None}, 'concurrency': None,
            'jobs': [{'id': 'test', 'strategy': {'matrix': {'case': ['a', 'b', 'c']},
                     'fail-fast': 'false', 'max-parallel': '2'}, 'literal_matrix_jobs': 3}]}]}

    def test_missing_or_unbounded_parallelism_is_rejected(self):
        for value in [None, '0', '9', '${{ inputs.parallelism }}', 'true']:
            report = self.report()
            strategy = report['workflows'][0]['jobs'][0]['strategy']
            if value is None:
                del strategy['max-parallel']
            else:
                strategy['max-parallel'] = value
            self.assertTrue(check(report))

    def test_manual_cancellation_and_matrix_fail_fast_are_rejected(self):
        report = self.report()
        self.assertEqual(check(report), [])
        report['workflows'][0]['concurrency'] = {'group': 'same-ref', 'cancel-in-progress': 'true'}
        self.assertTrue(check(report))
        report['workflows'][0]['concurrency'] = None
        report['workflows'][0]['jobs'][0]['strategy']['fail-fast'] = 'true'
        self.assertTrue(check(report))

    def test_broad_godot_capacity_is_local_and_bounded(self):
        report = inventory(Path(__file__).resolve().parents[2])
        workflow = next(w for w in report['workflows'] if w['file'].endswith('/gdextension.yml'))
        selected = [j for j in workflow['jobs'] if j['id'] in {'linux-regression', 'windows-regression'}]
        self.assertEqual(len(selected), 2)
        self.assertEqual(sum(j['runner_slots_upper_bound'] for j in selected), 39)
        self.assertEqual({j['runs_on'] for j in selected}, {'ubuntu-24.04', 'windows-2022'})
        self.assertEqual(check(report), [])
        for job in selected:
            original = job['strategy']['max-parallel']
            job['strategy']['max-parallel'] = str(int(original) + 1)
            self.assertTrue(check(report))
            job['strategy']['max-parallel'] = original
        for filename, job_id in [('example.yml', 'linux-regression'), ('gdextension.yml', 'unrelated')]:
            changed = self.report()
            current = changed['workflows'][0]
            current.update(file='.github/workflows/' + filename,
                           concurrency=routine_concurrency('gdextension') if filename == 'gdextension.yml' else None)
            current['jobs'][0]['id'] = job_id
            current['jobs'][0]['strategy']['max-parallel'] = '20'
            self.assertTrue(check(changed))

    def test_routine_pr_group_and_manual_run_identity_are_enforced(self):
        report = self.report()
        workflow = report['workflows'][0]
        workflow['file'] = '.github/workflows/native.yml'
        workflow['concurrency'] = routine_concurrency('native')
        self.assertEqual(check(report), [])
        for group in ['native-${{ github.ref }}', 'all-ci', 'native-${{ github.sha }}']:
            changed = copy.deepcopy(report)
            changed['workflows'][0]['concurrency']['group'] = group
            self.assertTrue(check(changed))

    def test_stress_inventory_is_preserved_and_capped(self):
        report = inventory(Path(__file__).resolve().parents[2])
        stress = next(w for w in report['workflows'] if w['file'].endswith('/physical-timeout-stress.yml'))
        cases = [j for j in stress['jobs'] if j['id'] in {'stress-linux', 'stress-windows'}]
        self.assertEqual(len(cases), 2)
        self.assertTrue(all(j['literal_matrix_jobs'] == 10 for j in cases))
        self.assertTrue(all(j['runner_slots_upper_bound'] == 3 for j in cases))

    def test_rapier_exception_cannot_hide_growing_fanout(self):
        report = self.report()
        report['workflows'][0]['file'] = '.github/workflows/rapier-bvh-build.yml'
        job = report['workflows'][0]['jobs'][0]
        del job['strategy']['max-parallel']
        job['literal_matrix_jobs'] = 2
        self.assertEqual(check(report), [])
        job['literal_matrix_jobs'] = 3
        self.assertTrue(check(report))

    def test_repaired_parent_budgets_cover_explicit_children_and_headroom(self):
        root = Path(__file__).resolve().parents[2]
        repaired = {
            'physical-actor-stress.yml': ['linux-build'],
            'physical-timeout-stress.yml': ['linux-build'],
            'issue49-water-apparatus.yml': ['apparatus'],
            'release-hashes.yml': ['hashes'],
            'play-busy001b-host.yml': ['linux-real-host', 'windows-build'],
        }
        for filename, names in repaired.items():
            workflow = yaml.load((root / '.github/workflows' / filename).read_text(), Loader=WorkflowLoader)
            for name in names:
                with self.subTest(workflow=filename, job=name):
                    job = workflow['jobs'][name]
                    scripts = '\n'.join(step.get('run', '') for step in job['steps'])
                    child_minutes = sum(int(value) for value in re.findall(r'\btimeout (\d+)m\b', scripts))
                    self.assertGreater(child_minutes, 0)
                    self.assertGreaterEqual(int(job['timeout-minutes']), child_minutes + 10)

    def test_published_checkout_gate_is_bounded_and_cannot_repeat_candidate_or_package_populations(self):
        root = Path(__file__).resolve().parents[2]
        workflow = yaml.load((root / '.github/workflows/cumulative-production-published-runtime.yml').read_text(),
                             Loader=WorkflowLoader)
        self.assertEqual(workflow['on']['push']['branches'], [
            'integration/cumulative-production-admission-closure-001',
            'integration/cumulative-production-admission-recovery-002',
            'integration/cumulative-production-delivery-closure-003',
            'integration/cumulative-foundation-performance-closure-002',
        ])
        paths = workflow['on']['push']['paths']
        self.assertEqual(len(paths), 8)
        self.assertEqual(len(set(paths)), 8)
        self.assertTrue(all(path.startswith(('godot/addons/cybersand_native/', 'godot/addons/godot-rapier2d/')) for path in paths))
        self.assertTrue(all('runtime-provenance' in path or '/bin/' in path for path in paths))
        jobs = workflow['jobs']
        self.assertEqual(set(jobs), {'committed-checkout-linux', 'committed-checkout-windows'})
        for platform, runner in (('linux', 'ubuntu-24.04'), ('windows', 'windows-2022')):
            job = jobs['committed-checkout-' + platform]
            self.assertEqual(job['runs-on'], runner)
            self.assertEqual(job['env']['TARGET_PLATFORM'], platform)
            self.assertNotIn('strategy', job)
            self.assertGreaterEqual(int(job['timeout-minutes']), sum(int(step['timeout-minutes']) for step in job['steps']))
            self.assertLessEqual(int(job['timeout-minutes']), 360)
            script = '\n'.join(step.get('run', '') for step in job['steps'])
            for forbidden in ('qualify_application.py', 'package_evaluator.py', '--rapier-build', '--native-build', '--cases'):
                self.assertNotIn(forbidden, script)
            self.assertIn('qualify_published.py', script)
            self.assertIn('application_qualification_matches_current', script)
            self.assertIn('publication.publication_frontier', script)
            preparation = next(index for index, step in enumerate(job['steps']) if 'core.longpaths true' in step.get('run', ''))
            checkout = next(index for index, step in enumerate(job['steps']) if step.get('uses', '').startswith('actions/checkout@'))
            self.assertLess(preparation, checkout)

    def test_cumulative_campaigns_fit_before_separately_gated_packaging(self):
        root = Path(__file__).resolve().parents[2]
        workflow = yaml.load((root / '.github/workflows/cumulative-mechanical-001.yml').read_text(),
                             Loader=WorkflowLoader)
        jobs = workflow['jobs']
        required = {'process_memory', 'application', 'donor_replay', 'ordinary_comparison',
                    'ordinary_readback', 'intervals', 'cold_direct', 'cold_owned', 'graphical'}
        for name in ('linux', 'windows'):
            job = jobs[name]
            steps = {step['id']: step for step in job['steps'] if 'id' in step}
            self.assertTrue(required <= set(steps))
            scripts = '\n'.join(step.get('run', '') for step in job['steps'])
            declared_seconds = sum(int(value) for value in re.findall(r'--wall-budget\s+(\d+)', scripts))
            self.assertGreater(declared_seconds, 0)
            # Separate catalogues and eight unchanged 180-second cold inputs,
            # including process retirement, fit in the 30-minute reservation.
            # Source acquisition, readback/artifacts and headroom retain 60m.
            self.assertGreaterEqual(int(job['timeout-minutes']) * 60, declared_seconds + 90 * 60)
            self.assertLessEqual(int(job['timeout-minutes']), 360)
            self.assertNotIn('package_evaluator.py', scripts)
        package = jobs['windows-evaluator']
        self.assertEqual(package['needs'], 'windows')
        self.assertEqual(package['if'], "always() && needs.windows.result == 'success'")
        self.assertGreaterEqual(int(package['timeout-minutes']), 300)
        self.assertLessEqual(int(package['timeout-minutes']), 360)
        downloads = [step for step in package['steps'] if step.get('uses', '').startswith('actions/download-artifact@')]
        self.assertEqual(len(downloads), 1)
        self.assertEqual(downloads[0]['with']['artifact-ids'], '${{ needs.windows.outputs.qualification_artifact_id }}')
        for name in ('windows-independent-archive-review', 'windows-independent-registry'):
            self.assertEqual(jobs[name]['needs'], 'windows-evaluator')
            self.assertEqual(jobs[name]['if'], "always() && needs.windows-evaluator.outputs.packaged == 'success'")
        self.assertGreaterEqual(int(jobs['windows-independent-archive-review']['timeout-minutes']), 150)

    def test_workflow_selects_reuse_only_in_the_explicit_manual_mode(self):
        workflow = yaml.load((Path(__file__).resolve().parents[2] / '.github/workflows/cumulative-runtime-delivery-001.yml').read_text(),
                             Loader=yaml.BaseLoader)
        self.assertEqual(workflow['on']['workflow_dispatch']['inputs']['use_committed_selection']['default'], 'false')
        self.assertEqual(workflow['env']['USE_COMMITTED_SELECTION'],
                         "${{ github.event_name == 'workflow_dispatch' && inputs.use_committed_selection }}")
        job = workflow['jobs']['windows-cold-portable-readback']
        script = next(step['run'] for step in job['steps'] if 'foundation_portable_readback.py' in step.get('run', ''))
        self.assertIn('selection_args=()\n', script)
        self.assertIn('if [ "$USE_COMMITTED_SELECTION" = "true" ]; then\n'
                      '  selection_args+=(--use-committed-selection)\nfi', script)
        self.assertEqual(script.count('--use-committed-selection'), 1)
        self.assertEqual(job['needs'], 'windows-evaluator')
        self.assertEqual(job['if'], "always() && needs.windows-evaluator.outputs.packaged == 'success'")


if __name__ == '__main__':
    unittest.main()
