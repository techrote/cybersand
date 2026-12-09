import copy
import unittest
import run_mature_render_state as observer


class ReadbackRefusals(unittest.TestCase):
    def setUp(self):
        self.rows=[]
        self.costs=[]
        for phase in observer.PHASES:
            self.rows.append({"schema":"cybersand.completion004.mature-render-state.v1", "phase":phase,
                "source":observer.SOURCE,"observer_sha256":"a"*64,"original_fixture_sha256":"b"*64,
                "original_acceptance":False,"physical_acceptance":False,
                "environment":{"driver":"opengl3_angle"},"truncated":False,
                "viewports":[{"instance_id":8}],"owner":{"world_shader_material_id":10},
                "materials":{"10":{"shader_code_sha256":"c"*64,"users":[{"path":"/root/Main/World","visible_in_tree":True,"use_parent_material":False}],
                    "visible_direct_user_count":1,"gpu_draw_proven":False,"binding_scope":"visible direct CanvasItem references; no GPU draw proof",
                    "parameters":{"ambient_sources_absent":{"value":True},
                                  "particle_sources_absent":{"value":False},
                                  "vapour_trail_strength":{"value":1.0}}}},
                "tick":33026,"snapshot_serial":400,"process_frame":100,"rendered_frame":99,
                "after_read":{"tick":33026,"snapshot_serial":400,"process_frame":100,"rendered_frame":100},
                "read_elapsed_usec":200})
            self.costs.append({"phase":phase,"file_written":True,"observer_acceptance":False,
                               "read_and_primary_emission_elapsed_usec":350})

    def validate(self, complete=True):
        return observer.validate_observations(self.rows,self.costs,"a"*64,"b"*64,complete)

    def test_observed_values_are_not_expected_absence_predicates(self):
        self.assertTrue(self.validate()["both_rest_boundaries"])
        self.rows[0]["materials"]["10"]["parameters"]["ambient_sources_absent"]["value"]=False
        self.rows[0]["materials"]["10"]["parameters"]["vapour_trail_strength"]["value"]=0.0
        self.assertTrue(self.validate()["both_rest_boundaries"])

    def test_partial_failed_work_remains_explicit(self):
        self.rows=self.rows[:1];self.costs=self.costs[:1]
        self.assertFalse(self.validate(False)["both_rest_boundaries"])
        with self.assertRaises(ValueError):self.validate(True)

    def test_duplicate_or_reordered_phase_refused(self):
        for order in [(1,0),(0,0)]:
            rows=[copy.deepcopy(self.rows[i]) for i in order]
            with self.assertRaises(ValueError):observer.validate_observations(rows,self.costs,"a"*64,"b"*64,True)

    def test_identity_changes_refused(self):
        for key in ("source","observer_sha256","original_fixture_sha256"):
            rows=copy.deepcopy(self.rows);rows[0][key]="d"*64
            with self.assertRaises(ValueError):observer.validate_observations(rows,self.costs,"a"*64,"b"*64,True)

    def test_non_angle_or_truncation_refused(self):
        for key in ("driver","truncated"):
            rows=copy.deepcopy(self.rows)
            if key=="driver":rows[0]["environment"]["driver"]="headless"
            else:rows[0][key]=True
            with self.assertRaises(ValueError):observer.validate_observations(rows,self.costs,"a"*64,"b"*64,True)

    def test_mutated_owner_state_refused(self):
        self.rows[0]["after_read"]["tick"]+=1
        with self.assertRaises(ValueError):self.validate()

    def test_missing_shader_or_missing_guard_refused(self):
        for mutate in (lambda r:r["materials"]["10"].pop("shader_code_sha256"),
                       lambda r:r["materials"]["10"]["parameters"].pop("particle_sources_absent")):
            rows=copy.deepcopy(self.rows);mutate(rows[0])
            with self.assertRaises(ValueError):observer.validate_observations(rows,self.costs,"a"*64,"b"*64,True)

    def test_zero_visible_users_remains_observed_state(self):
        material=self.rows[0]["materials"]["10"]
        material.update(users=[],visible_direct_user_count=0,
                        binding_scope="referenced material; no visible direct CanvasItem user observed")
        self.assertTrue(self.validate()["both_rest_boundaries"])

    def test_reference_count_or_gpu_draw_claim_refused(self):
        for mutation in ({"visible_direct_user_count":0},{"gpu_draw_proven":True}):
            rows=copy.deepcopy(self.rows);rows[0]["materials"]["10"].update(mutation)
            with self.assertRaises(ValueError):observer.validate_observations(rows,self.costs,"a"*64,"b"*64,True)

    def test_admission_claim_refused(self):
        self.rows[0]["original_acceptance"]=True
        with self.assertRaises(ValueError):self.validate()

    def test_missing_cost_or_file_refused(self):
        self.costs[0]["file_written"]=False
        with self.assertRaises(ValueError):self.validate()


if __name__=="__main__":unittest.main()
