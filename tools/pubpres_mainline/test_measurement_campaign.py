"""Six-arm accounting and timing-clock regressions; no runtime qualification."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import run_performance as runner
from measurement_custody import registered_sources, EvidenceError
from measurement_registered_renderer import severe_gap_runs, window, clock_measurements, HOOK_CLOCK, SOURCE_CLOCK, HOOK_POINT, SOURCE_POINT, HOOK_RESOURCE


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
        stats['windows']['first_144_steps']={'completed_rapier_steps':144,'rapier_steps_per_second':12,'physical_gap_ms':{'p95':90,'p99':100,'max':200},'physical_severe_gaps_ms':severe_gap_runs([])}
        for view in stats['windows'].values():view.setdefault('physical_severe_gaps_ms',severe_gap_runs([]))
        arms=[{'arm':role,'index':i,'statistics':dict(copy.deepcopy(stats),source=role),'observers':{'presentation_enabled':False}} for i,role in enumerate(order)]
        for arm in arms:
            clocks=[HOOK_CLOCK] if arm['arm']=='M' else [HOOK_CLOCK,SOURCE_CLOCK]
            arm['statistics']['comparison_clock_measurements']={clock:{'clock':clock,'sampling_point':HOOK_POINT if clock==HOOK_CLOCK else SOURCE_POINT,
                'sampling_point_verified':True,'sampling_source_sha256':'a'*64,'windows':copy.deepcopy(arm['statistics']['windows'])} for clock in clocks}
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
                for family in arm['statistics']['comparison_clock_measurements'].values():
                    family['windows']['first_144_steps'].update(rapier_steps_per_second=15,physical_gap_ms={'p95':60,'p99':70,'max':100})
        arms[0]['statistics']['first_144_body_trajectory_sha256']='different'
        result=self.reduce(arms,sources,registration)
        self.assertFalse(result['comparative_timing_qualified'])
        self.assertTrue(all(c['repeatable_direction'] for c in result['registered_direction'].values()))
        self.assertTrue(all(not c['physical_outcome_attribution_qualified'] for c in result['registered_direction'].values()))
        self.assertEqual(result['comparative_timing_window'],'first_144_steps')

    def test_m_comparison_uses_hook_and_p_comparison_uses_source_clock(self):
        arms,sources,registration=self.fixture()
        for arm in arms:
            if arm['arm']=='C':
                clocks=arm['statistics']['comparison_clock_measurements']
                clocks[SOURCE_CLOCK]['windows']['first_144_steps'].update(rapier_steps_per_second=15,physical_gap_ms={'p95':60,'p99':70,'max':100})
                clocks[HOOK_CLOCK]['windows']['first_144_steps'].update(rapier_steps_per_second=8,physical_gap_ms={'p95':130,'p99':150,'max':240})
        result=self.reduce(arms,sources,registration)
        self.assertFalse(result['registered_direction']['M']['repeatable_direction'])
        self.assertTrue(result['registered_direction']['P']['repeatable_direction'])
        self.assertEqual(result['registered_direction']['M']['physical_completion_clock'],HOOK_CLOCK)
        self.assertEqual(result['registered_direction']['P']['physical_completion_clock'],SOURCE_CLOCK)

    def test_missing_or_foreign_sampling_point_reports_explicit_limit(self):
        for mutation in ('unverified','foreign_source','foreign_point','missing'):
            arms,sources,registration=self.fixture()
            family=arms[2]['statistics']['comparison_clock_measurements'][HOOK_CLOCK]
            if mutation=='unverified':family['sampling_point_verified']=False
            if mutation=='foreign_source':family['sampling_source_sha256']='b'*64
            if mutation=='foreign_point':family['sampling_point']='a different hook'
            if mutation=='missing':del arms[2]['statistics']['comparison_clock_measurements'][HOOK_CLOCK]
            result=self.reduce(arms,sources,registration)
            self.assertIsNone(result['registered_direction']['M']['repeatable_direction'])
            self.assertIn('attribution_limit',result['registered_direction']['M'])
            self.assertFalse(result['comparative_timing_qualified'])
            self.assertTrue(result['registered_direction']['P']['sampling_point_equivalence_verified'])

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

class ClockViewTests(unittest.TestCase):
    def test_parallel_clocks_keep_the_same_first_144_steps_and_raw_values(self):
        import hashlib
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);hook=root/'hook.gd';main=root/'main.gd'
            hook.write_text('func _record_completed_playable_course_step() -> void:\n\t\tvar completed_usec := Time.get_ticks_usec()\n\t\tsuper._record_completed_playable_course_step()\n{\"time_usec\":completed_usec}',newline='\n')
            main.write_text('func _complete() -> void:\n\t\t\tphysical_actor_session.complete_step()\n\t\t\tvar cadence_step_completed_usec: int = Time.get_ticks_usec()\n\t\t\tif physical_actor_session.tick > before_completed_tick:\n\t\t\t\t_workbench_completed_step_usec = cadence_step_completed_usec\n\t\t\t\t_record_completed_playable_course_step()',newline='\n')
            data={'capture_start_usec':100,'capture_end_usec':20000000,'source_identity':{'files':{HOOK_RESOURCE:hashlib.sha256(hook.read_bytes()).hexdigest(),'res://scripts/main.gd':hashlib.sha256(main.read_bytes()).hexdigest()}}}
            events=[{'event':'rapier_step','step':i+1,'time_usec':1000+i*1000+10+i%2,
                     'measurement_execution':{'completed_usec':1000+i*1000,'completed_clock':SOURCE_CLOCK}} for i in range(144)]
            original=copy.deepcopy(events)
            result=clock_measurements(data,events,hook_path=hook,main_path=main)
            self.assertTrue(all(view['sampling_point_verified'] for view in result.values()))
            self.assertEqual({view['windows']['first_144_steps']['completed_rapier_steps'] for view in result.values()},{144})
            self.assertNotEqual(result[HOOK_CLOCK]['windows']['first_144_steps']['end_usec'],result[SOURCE_CLOCK]['windows']['first_144_steps']['end_usec'])
            self.assertNotEqual(result[HOOK_CLOCK]['windows']['first_144_steps']['physical_gap_ms'],result[SOURCE_CLOCK]['windows']['first_144_steps']['physical_gap_ms'])
            self.assertEqual(events,original)
            main.write_text(main.read_text().replace('if physical_actor_session.tick > before_completed_tick:','if true:'),newline='\n')
            self.assertFalse(clock_measurements(data,events,hook_path=hook,main_path=main)[HOOK_CLOCK]['sampling_point_verified'])
            hook.write_text('different observer',newline='\n')
            self.assertFalse(clock_measurements(data,events,hook_path=hook,main_path=main)[HOOK_CLOCK]['sampling_point_verified'])


class PresentationContractTests(unittest.TestCase):
    def fixture(self):
        import hashlib, subprocess
        import measurement_registered_renderer as reader
        source="cc82ceaf38d666233cd24918279dbdbd5e2af4b2"
        raw=subprocess.check_output(["git","-C",str(reader.ROOT),"show",source+":godot/scripts/main.gd"])
        status={"requested":{"CYBERSAND_DIAG_PRESENTATION":"coherent"},"physics":"early","presentation":"physical_owner","cadence":"repaired","rendezvous":{"mode":"off","separate_render_thread":False}}
        data={"source_identity":{"source_sha":source,"engine_sha256":"engine","files":{"res://scripts/main.gd":hashlib.sha256(raw).hexdigest()}},"case_nonce":"nonce","fixture":{"name":"fixture"},"renderer":"gl_compatibility","render_thread":{"requested":"safe","runtime":"safe"},"camera":"follow","workers":4,"water_law":"wave_flow_v1","water_profile":"profile","water_variant":"reference","input_mode":"tape","command_mode":"repeated_callback","observer_mode":"full","selectors_before":copy.deepcopy(status),"selectors_after":copy.deepcopy(status)}
        case={"fixture":"fixture","camera":"follow","workers":4,"water_law":"wave_flow_v1"}
        campaign={"measurement_sources":{"C":source},"measurement":{"water_profile":"profile"}}
        return reader,data,case,campaign
    def validate(self, reader,data,case,campaign):
        return reader.validate_requested_measurement_renderer(data,case,campaign,data['source_identity']['source_sha'],'nonce','engine','safe',expected_driver='gl_compatibility',source_role='C')
    def test_hash_bound_actual_c_policy_and_requested_mode_remain_distinct(self):
        reader,data,case,campaign=self.fixture()
        self.assertEqual(self.validate(reader,data,case,campaign)['effective'],'physical_owner')
        self.assertEqual(data['selectors_before']['requested']['CYBERSAND_DIAG_PRESENTATION'],'coherent')
    def test_foreign_and_unexpected_raw_policies_refuse(self):
        for mutation in ('hash','source','effective','requested','owner','after'):
            reader,data,case,campaign=self.fixture()
            if mutation=='hash':data['source_identity']['files']['res://scripts/main.gd']='0'*64
            if mutation=='source':campaign['measurement_sources']['C']='0'*40
            if mutation=='effective':data['selectors_before']['presentation']='coherent'
            if mutation=='requested':data['selectors_before']['requested']['CYBERSAND_DIAG_PRESENTATION']='physical_owner'
            if mutation=='owner':data['selectors_before']['rendezvous']['separate_render_thread']=True
            if mutation=='after':data['selectors_after']['presentation']='foreign'
            with self.subTest(mutation=mutation),self.assertRaises(ValueError):self.validate(reader,data,case,campaign)
    def test_p_is_still_exact_historical_coherent(self):
        reader,data,case,campaign=self.fixture()
        registration=json.loads((reader.ROOT/'tools/pubpres_mainline/performance-registration.json').read_bytes())
        data['source_identity']['source_sha']=registration['owner_reference']
        self.assertEqual(reader.effective_presentation_contract(data,'P')['effective'],'coherent')
        with self.assertRaises(ValueError):reader.effective_presentation_contract(data,'C')
        data['source_identity']['source_sha']='0'*40
        with self.assertRaises(ValueError):reader.effective_presentation_contract(data,'P')
    def test_unknown_c_source_implementation_refuses_even_matching_file_hash(self):
        import hashlib
        reader,data,case,campaign=self.fixture()
        with tempfile.TemporaryDirectory() as folder:
            project=Path(folder);(project/'scripts').mkdir();raw=b'func workbench_actor_authority():\n\treturn "physical_owner"\n'
            (project/'scripts/main.gd').write_bytes(raw)
            data['source_identity']['files']['res://scripts/main.gd']=hashlib.sha256(raw).hexdigest()
            with self.assertRaises(ValueError):reader.effective_presentation_contract(data,'C',project)
    def test_optional_confirmation_preserves_primary_registration(self):
        reader,_,_,_=self.fixture()
        registration=json.loads((reader.ROOT/'tools/pubpres_mainline/performance-registration.json').read_bytes())
        original=json.loads((reader.ROOT/'tools/pubpres_final/registration.json').read_bytes())
        self.assertEqual(registration['cases'][:3],['wave_512_follow','wave_1024_follow_4','wave_gameplay_2048_follow'])
        self.assertEqual(registration['cases'][3:],['freemass_2048_follow'])
        self.assertIn(registration['cases'][3],original['confirmation_cases'])
        self.assertIn('optional secondary',registration['fixtures'])

if __name__=='__main__':unittest.main()
