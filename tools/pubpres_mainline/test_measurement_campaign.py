"""Six-arm accounting and timing-clock regressions; no runtime qualification."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import run_performance as runner
from measurement_custody import registered_sources, EvidenceError
from measurement_registered_renderer import severe_gap_runs, window


class SevereGapTests(unittest.TestCase):
    def test_adjacent_gaps_break_at_exact_threshold(self):
        result = severe_gap_runs([110, 300, 100, 1100, 101, 250, 250.1])
        self.assertEqual(result["100"], {"count": 6, "chains": 2, "longest_chain": 4})
        self.assertEqual(result["250"], {"count": 3, "chains": 3, "longest_chain": 1})
        self.assertEqual(result["1000"], {"count": 1, "chains": 1, "longest_chain": 1})

    def test_empty_window_has_no_completed_gap_or_chain(self):
        for row in severe_gap_runs([]).values():
            self.assertEqual(row, {"count": 0, "chains": 0, "longest_chain": 0})


class ObserverRoleTests(unittest.TestCase):
    def test_stage_and_read_only_the_registered_host_for_each_role(self):
        common = {"tests/measurement_host.gd": "shared", runner.MEASUREMENT_OBSERVER: "entry"}
        modern = dict(common, **{runner.MODERN_HOST: "modern"})
        self.assertEqual(runner.observer_files_by_role(modern), {"M": common, "P": modern, "C": modern})

class CohortTests(unittest.TestCase):
    def fixture(self):
        order=['M','P','C','C','P','M']
        match={'engine':'engine','render_thread':{'requested':'safe','runtime':'safe'},'water_law':'wave_flow_v1','water_profile':'gameplay_main846f'}
        stats={'registered_material_treatment':{'backend':'full','policy':''},'same_frame_continuation':{'enabled':False},'match':match,
               'windows':{'whole_capture':{'physical_gap_ms':{'p95':90,'max':200},'physical_no_step_prefix_ms':0,'physical_no_step_suffix_ms':0}},
               'first_144_body_trajectory_sha256':'body','first_144_admitted_moves_sha256':'moves','command_counts':{},'command_mode':'repeated_callback','physical_gap_counts_above_ms':{'first_144_steps':{str(k):0 for k in (100,250,500,1000)}}}
        stats['windows']['first_144_steps']={'completed_rapier_steps':144,'rapier_steps_per_second':12,'physical_gap_ms':{'p95':90,'p99':100,'max':200}}
        arms=[{'arm':role,'index':i,'statistics':dict(copy.deepcopy(stats),source=role),'observers':{'presentation_enabled':False}} for i,role in enumerate(order)]
        return arms,{role:{'source_commit':role} for role in 'MPC'},{'order':order,'physical_targets':{'p95_ms':100,'maximum_ms':250}}
    def reduce(self,arms,sources,registration):
        with patch.object(runner,'digest',return_value='engine'):
            return runner.cohort(arms,sources,Path('engine'),registration)
    def test_six_roles_and_all_fifteen_equal_step_pairs(self):
        arms,sources,registration=self.fixture()
        result=self.reduce(arms,sources,registration)
        self.assertTrue(result['comparative_timing_qualified'])
        self.assertEqual({(p['left_index'],p['right_index']) for p in result['physical_outcome_parity']['pairs']},{(i,j) for i in range(6) for j in range(i+1,6)})
        self.assertTrue(all(c['physical_outcome_attribution_qualified'] for c in result['registered_direction'].values()))
        arms[0]['statistics']['first_144_body_trajectory_sha256']='different'
        failed=self.reduce(arms,sources,registration)
        self.assertFalse(failed['comparative_timing_qualified'])
        self.assertEqual(sum(not p['bodies_equal'] for p in failed['physical_outcome_parity']['pairs']),5)
        self.assertTrue(all(not c['physical_outcome_attribution_qualified'] for c in failed['registered_direction'].values()))
    def test_raw_supported_direction_does_not_override_any_physical_pair_failure(self):
        arms,sources,registration=self.fixture()
        for arm in arms:
            if arm['arm']=='C':
                arm['statistics']['windows']['first_144_steps'].update(rapier_steps_per_second=15,physical_gap_ms={'p95':60,'p99':70,'max':100})
        arms[0]['statistics']['first_144_body_trajectory_sha256']='different'
        result=self.reduce(arms,sources,registration)
        self.assertFalse(result['comparative_timing_qualified'])
        self.assertTrue(all(c['repeatable_direction'] for c in result['registered_direction'].values()))
        self.assertTrue(all(not c['physical_outcome_attribution_qualified'] for c in result['registered_direction'].values()))
        self.assertEqual(result['comparative_timing_window'],'first_144_steps')

    def test_missing_reordered_and_foreign_source_refused(self):
        for mutation in ('missing','reorder','source','match'):
            arms,sources,registration=self.fixture()
            if mutation=='missing':arms.pop()
            if mutation=='reorder':arms[0],arms[1]=arms[1],arms[0]
            if mutation=='source':arms[0]['statistics']['source']='foreign'
            if mutation=='match':arms[0]['statistics']['match']['water_profile']='foreign'
            with self.subTest(mutation=mutation),self.assertRaises(ValueError):self.reduce(arms,sources,registration)
    def test_candidate_cannot_alias_historical_role(self):
        root=Path(__file__).resolve().parents[2]
        for source in registered_sources(root,'c'*40).values():
            if source=='c'*40:continue
            with self.assertRaises(EvidenceError):registered_sources(root,source)

if __name__=='__main__':unittest.main()
