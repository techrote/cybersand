"""Six-arm accounting and timing-clock regressions; no runtime qualification."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import run_performance as runner
from measurement_custody import registered_sources, EvidenceError
from measurement_registered_renderer import window

class CohortTests(unittest.TestCase):
    def fixture(self):
        order=['M','P','C','C','P','M']
        match={'engine':'engine','render_thread':{'requested':'safe','runtime':'safe'},'water_law':'wave_flow_v1','water_profile':'gameplay_main846f'}
        stats={'registered_material_treatment':{'backend':'full','policy':''},'same_frame_continuation':{'enabled':False},'match':match,
               'windows':{'whole_capture':{'physical_gap_ms':{'p95':90,'max':200},'physical_no_step_prefix_ms':0,'physical_no_step_suffix_ms':0}},
               'first_144_body_trajectory_sha256':'body','first_144_admitted_moves_sha256':'moves','command_counts':{},'command_mode':'repeated_callback'}
        arms=[{'arm':role,'index':i,'statistics':dict(copy.deepcopy(stats),source=role),'observers':{'presentation_enabled':False}} for i,role in enumerate(order)]
        return arms,{role:{'source_commit':role} for role in 'MPC'},{'order':order,'physical_targets':{'p95_ms':100,'maximum_ms':250}}
    def reduce(self,arms,sources,registration):
        with patch.object(runner,'digest',return_value='engine'),patch.object(runner,'compare_registered_direction',return_value={}):
            return runner.cohort(arms,sources,Path('engine'),registration)
    def test_six_roles_and_all_fifteen_equal_step_pairs(self):
        arms,sources,registration=self.fixture()
        result=self.reduce(arms,sources,registration)
        self.assertTrue(result['comparative_timing_qualified'])
        self.assertEqual(len(result['physical_outcome_parity']['pairs']),15)
        arms[0]['statistics']['first_144_body_trajectory_sha256']='different'
        self.assertFalse(self.reduce(arms,sources,registration)['comparative_timing_qualified'])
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
