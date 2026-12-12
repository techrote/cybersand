"""Adverse terminal-oracle controls; actual engine evidence remains separate."""
import copy
import unittest
from reduce_translating_native import reduce_translating_terminal


def example():
    counts = [0]*256
    counts[1], counts[43] = 2048, 18
    receipt = {"tick":2,"world_identity":"17","transaction":"19"}
    rows = []
    for offset in range(3):
        active = offset < 2
        position = [510+offset,219]
        motion = [{"serial":"9","material":43,"position":position,"subcell_position_q":[256*position[0]+128,256*219+128],
                   "velocity_q":[256,0],"velocity_residual":0,"position_residual":0}] if active else []
        payload = {"ok":True,"owner":"World","material":43,"state_a":0,"state_b":0,"temperature":200}
        actual = [{"serial":"9","position":position,"actual":payload,"mask":0,
                   "below":{"ok":True,"owner":"World","material":1},"below_mask":0}] if active else []
        stats = {"active":str(int(active)),"admitted":"9","deposited":str(8 if active else 9),"revoked":"0",
                 "launch_x":2304,"launch_y":2304,"gravity_y":0,"clamp_y":0,
                 "contact_x":-2048 if active else -2304,"contact_y":-2304,"revoked_x":0,"revoked_y":0,
                 "intervals":str(305+offset),"contact_law":"unit_cell_integer_unilateral_v2","gravity_law":"original_60_ballistic"}
        rows.append({"tick":307+offset,"physics_step":1232+4*offset,"world_identity":"17","transaction":"19",
                     "motion_frontier":str(307+offset),"motion_active":int(active),"motion_held":False,
                     "motion":motion,"actual_cells":actual,"newly_deposited":[],"debris":stats,"complete_material_counts":counts[:]})
    rows[-1]["newly_deposited"]=[{"serial":"9","previous":copy.deepcopy(rows[-2]["motion"][0]),
        "position":rows[-2]["motion"][0]["position"],"actual":payload,"mask":0}]
    rest = {"contract":"frictionless-boundary-horizon-v2","historical_window":{"intervals":300,"retirement_pass":False,"sample":copy.deepcopy(rows[0])},
            "derived_bound":{"world_extent":[512,256],"right_frontier_q":131072,
                "claims":[{"serial":"9","x_q":130688,"speed_q":256,"distance_q":384,"intervals":2}],
                "flight_intervals":2,"support_depth_intervals":1,"maximum_extension":3},
            "continuation":rows,"completed_intervals":302,"status":copy.deepcopy(rows[-1])}
    return rest, receipt, counts


class TranslatingTerminalTests(unittest.TestCase):
    def test_actual_boundary_contract_positive(self):
        result = reduce_translating_terminal(*example())
        self.assertEqual(result["actual_extension"],2)
        self.assertFalse(result["historical_retirement_pass"])

    def rejected(self, mutate):
        rest, receipt, counts = example()
        mutate(rest)
        with self.assertRaises((ValueError, AssertionError, KeyError)):
            reduce_translating_terminal(rest,receipt,counts)

    def test_fitted_extension_rejected(self):
        self.rejected(lambda r:r["derived_bound"].update(maximum_extension=4))

    def test_historical_failure_rewrite_rejected(self):
        self.rejected(lambda r:r["historical_window"].update(retirement_pass=True))

    def test_time_rewind_rejected(self):
        self.rejected(lambda r:r["continuation"][1].update(physics_step=1232))

    def test_wrong_payload_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["actual_cells"][0]["actual"].update(temperature=201))

    def test_protected_occupancy_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["actual_cells"][0].update(mask=17))

    def test_tangential_slowdown_rejected(self):
        def mutate(r):
            row=r["continuation"][1]
            row["motion"][0]["velocity_q"][0]=128
            row["debris"]["contact_x"]=-2176
        self.rejected(mutate)

    def test_unwitnessed_motion_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["actual_cells"].clear())

    def test_census_loss_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["complete_material_counts"].__setitem__(43,17))

    def test_unexplained_normal_subcell_displacement_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["motion"][0]["subcell_position_q"].__setitem__(1,56200))

    def test_unexplained_normal_phase_rejected(self):
        self.rejected(lambda r:r["continuation"][1]["motion"][0].update(position_residual=1))

    def test_deposited_payload_loss_rejected(self):
        self.rejected(lambda r:r["continuation"][-1]["newly_deposited"][0]["actual"].update(material=0))

    def test_missing_actual_deposition_rejected(self):
        self.rejected(lambda r:r["continuation"][-1]["newly_deposited"].clear())

    def test_premature_deposit_rejected_even_with_closed_ledgers(self):
        def mutate(r):
            final=copy.deepcopy(r["continuation"][-1])
            final.update(tick=308,physics_step=1236,motion_frontier="308")
            final["debris"]["intervals"]="306"
            final["newly_deposited"][0]["previous"]=copy.deepcopy(r["continuation"][0]["motion"][0])
            final["newly_deposited"][0]["position"]=r["continuation"][0]["motion"][0]["position"]
            r["continuation"]=[r["continuation"][0],final]
            r["completed_intervals"]=301
            r["status"]=copy.deepcopy(final)
        self.rejected(mutate)


if __name__ == "__main__":
    unittest.main()
