"""Bounded adversaries for the two fixed isolated original workflow dispatches."""
import copy
import unittest
from unittest.mock import patch
import dispatch_publication_trial as d

def row(identity=1, source='0'*40, workflow='admission-003-completion-002.yml'):
    return {'id': identity, 'workflow_id': 42, 'head_branch': d.BRANCH, 'event': 'workflow_dispatch',
        'path': '.github/workflows/' + workflow, 'run_attempt': 1, 'head_sha': source}

def good_lease():
    return {
        'git/ref/heads/' + d.BRANCH: {'object': {'sha': d.APPLICATION}},
        'git/ref/heads/' + d.PRINCIPAL_BRANCH: {'object': {'sha': d.BASE}},
        'git/commits/' + d.APPLICATION: {'sha': d.APPLICATION, 'tree': {'sha': d.TREE}, 'parents': [{'sha': d.BASE}]},
        'pulls/966': {'state': 'open', 'draft': True, 'merged': False,
                      'head': {'sha': d.BASE, 'ref': d.PRINCIPAL_BRANCH}},
    }

class DispatchControls(unittest.TestCase):
    def exercise(self, workflow='admission-003-completion-002.yml', first=None, second=None,
                 after=None, lease_error=False, snapshot_error=False, uncertain=False):
        first = [] if first is None else first
        second = first if second is None else second
        after = [row(101, d.APPLICATION, workflow)] if after is None else after
        inventories = iter([first, second, after])
        reads = good_lease()
        if lease_error:
            reads['git/ref/heads/' + d.BRANCH]['object']['sha'] = 'f'*40
        def read(endpoint):
            if endpoint == 'actions/workflows/' + workflow:
                return {'id': 42, 'path': '.github/workflows/' + workflow, 'state': 'active'}
            return reads[endpoint]
        writes = []
        checkpoints = []
        result = {}
        def invoke(argv):
            writes.append(argv)
            if uncertain:
                raise RuntimeError('Write result unknown')
            return b'original dispatch accepted'
        def snapshot():
            if snapshot_error:
                raise ValueError('Changed source')
        error = None
        with patch.object(d, 'inventory', side_effect=lambda *a: next(inventories)):
            try:
                d.dispatch_one(workflow, read, invoke, snapshot,
                    lambda: checkpoints.append(copy.deepcopy(result)), result)
            except (ValueError, RuntimeError) as exception:
                error = exception
        return result, writes, checkpoints, error

    def test_both_fixed_original_no_input_routes(self):
        for workflow in d.WORKFLOWS:
            result, writes, _, error = self.exercise(workflow)
            self.assertIsNone(error)
            self.assertEqual(writes, [['gh', 'workflow', 'run', workflow, '--repo', d.REPOSITORY, '--ref', d.BRANCH]])
            self.assertEqual(result['inputs'], {})
            self.assertEqual(result['new_run_ids'], [101])

    def test_any_prior_exact_campaign_refuses(self):
        for state in ('success', 'failure', 'cancelled', None):
            prior = row(source=d.APPLICATION); prior['conclusion'] = state
            result, writes, _, error = self.exercise(first=[prior])
            self.assertIsInstance(error, ValueError)
            self.assertEqual(writes, [])

    def test_second_inventory_race_refuses(self):
        _, writes, _, error = self.exercise(second=[row(source=d.APPLICATION)])
        self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_stale_isolated_lease_refuses(self):
        _, writes, _, error = self.exercise(lease_error=True)
        self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_source_change_refuses_before_write(self):
        _, writes, _, error = self.exercise(snapshot_error=True)
        self.assertIsInstance(error, ValueError); self.assertEqual(writes, [])

    def test_uncertain_write_occurs_once_and_is_checkpointed(self):
        result, writes, checkpoints, error = self.exercise(uncertain=True)
        self.assertIsInstance(error, RuntimeError); self.assertEqual(len(writes), 1)
        self.assertIn('DISPATCH_ATTEMPTED', checkpoints[-1]['status'])
        self.assertNotIn('complete_dispatch', result)

    def test_delayed_run_visibility_does_not_redispatch(self):
        result, writes, _, error = self.exercise(after=[])
        self.assertIsNone(error); self.assertEqual(len(writes), 1)
        self.assertEqual(result['new_run_ids'], [])

    def test_multiple_new_exact_runs_refuse_without_another_write(self):
        _, writes, _, error = self.exercise(after=[row(101, d.APPLICATION), row(102, d.APPLICATION)])
        self.assertIsInstance(error, ValueError); self.assertEqual(len(writes), 1)

    def test_unknown_workflow_refuses(self):
        with self.assertRaises(ValueError):
            d.dispatch_one('foreign.yml', lambda _: None, lambda _: self.fail('write'),
                           lambda: None, lambda: None, {})

    def test_complete_two_page_inventory(self):
        rows = [row(i) for i in range(1, 102)]
        replies = iter([{'total_count': 101, 'workflow_runs': rows[:100]},
                        {'total_count': 101, 'workflow_runs': rows[100:]}])
        self.assertEqual(d.inventory(lambda _: next(replies), 'admission-003-completion-002.yml', 42), rows)

    def test_inventory_duplicate_and_foreign_rows_refuse(self):
        corruptions = [('head_branch', d.PRINCIPAL_BRANCH), ('event', 'push'),
                       ('workflow_id', 43), ('run_attempt', 0), ('path', '.github/workflows/foreign.yml')]
        populations = [[row(), row()]]
        for name, value in corruptions:
            bad = row(); bad[name] = value; populations.append([bad])
        for rows in populations:
            with self.assertRaises(ValueError):
                d.inventory(lambda _: {'total_count': len(rows), 'workflow_runs': rows},
                            'admission-003-completion-002.yml', 42)

    def test_inventory_total_change_refuses(self):
        replies = iter([{'total_count': 101, 'workflow_runs': [row(i) for i in range(1, 101)]},
                        {'total_count': 102, 'workflow_runs': [row(101)]}])
        with self.assertRaises(ValueError):
            d.inventory(lambda _: next(replies), 'admission-003-completion-002.yml', 42)

    def test_all_remote_source_and_disposition_guards(self):
        mutations = [
            ('git/ref/heads/' + d.BRANCH, ('object', 'sha'), 'f'*40),
            ('git/ref/heads/' + d.PRINCIPAL_BRANCH, ('object', 'sha'), 'f'*40),
            ('git/commits/' + d.APPLICATION, ('tree', 'sha'), 'f'*40),
            ('git/commits/' + d.APPLICATION, ('parents',), [{'sha': 'f'*40}]),
            ('pulls/966', ('draft',), False), ('pulls/966', ('merged',), True),
            ('pulls/966', ('state',), 'closed'), ('pulls/966', ('head', 'sha'), 'f'*40),
        ]
        for endpoint, keys, value in mutations:
            reads = good_lease(); target = reads[endpoint]
            for key in keys[:-1]:
                target = target[key]
            target[keys[-1]] = value
            with self.assertRaises(ValueError):
                d.lease(lambda path: reads[path])

    def test_duplicate_or_nonfinite_json_refuses(self):
        for raw in ('{"x":1,"x":2}', '{"x":NaN}'):
            with self.assertRaises(ValueError):
                d.strict(raw)

if __name__ == '__main__':
    unittest.main()
