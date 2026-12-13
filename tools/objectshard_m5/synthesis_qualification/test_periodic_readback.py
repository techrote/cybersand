"""Coordinate-chart controls; these are not continuous-motion qualification."""
import math
import unittest

from periodic_readback import PRINCIPAL_LIMIT, periodic_rotation_difference


class PeriodicReadbackTests(unittest.TestCase):
    def test_actual_branch_cut_is_exactly_equivalent(self):
        principal = 3.1415908336639404
        continuous = -3.141594473515646
        self.assertNotEqual(principal, continuous)
        self.assertEqual(periodic_rotation_difference(principal, continuous), 0.0)

    def test_exact_gate_does_not_admit_a_wrong_phase(self):
        for phase in (math.ulp(0.0), 1e-12, 0.125, math.pi):
            self.assertNotEqual(periodic_rotation_difference(phase, 0.0), 0.0)
        self.assertAlmostEqual(periodic_rotation_difference(0.0, 10*math.tau+0.125), -0.125)

    def test_exact_branch_cut_rejects_one_ulp_phase_error(self):
        principal = 3.1415908336639404
        continuous = -3.141594473515646
        for direction in (-math.inf, math.inf):
            changed = math.nextafter(principal, direction)
            self.assertNotEqual(periodic_rotation_difference(changed, continuous), 0.0)

    def test_huge_finite_winding_cannot_erase_actual_phase(self):
        for exponent in (52, 54, 100, 1000, 1021):
            for sign in (-1, 1):
                continuous = sign * math.ldexp(math.tau, exponent)
                self.assertEqual(periodic_rotation_difference(0.0, continuous), 0.0)
                for principal in (-0.125, math.ulp(0.0), 0.125):
                    with self.subTest(exponent=exponent, sign=sign, principal=principal):
                        self.assertEqual(periodic_rotation_difference(principal, continuous), principal)

    def test_backend_principal_domain_includes_rounded_pi_only(self):
        self.assertEqual(periodic_rotation_difference(PRINCIPAL_LIMIT, PRINCIPAL_LIMIT), 0.0)
        self.assertEqual(periodic_rotation_difference(-PRINCIPAL_LIMIT, -PRINCIPAL_LIMIT), 0.0)
        for actual in (math.nextafter(PRINCIPAL_LIMIT, math.inf), math.tau, -math.tau,
                       math.nan, math.inf, -math.inf, True, "0"):
            with self.subTest(actual=actual):
                with self.assertRaises(ValueError): periodic_rotation_difference(actual, 0.0)
        for continuous in (math.nan, math.inf, -math.inf, True, "0"):
            with self.subTest(continuous=continuous):
                with self.assertRaises(ValueError): periodic_rotation_difference(0.0, continuous)


if __name__ == "__main__": unittest.main()
