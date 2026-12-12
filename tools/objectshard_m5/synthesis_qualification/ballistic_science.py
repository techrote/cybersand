"""Independent original-state error bounds for uncapped native free flight.

The native q256 launch is a documented representation conversion. Its exact
integrator must not hide that initial error by comparing only with q256 input.
No contact, coherent rotation, or capped flight is qualified by this helper.
"""
from fractions import Fraction
import math


class OriginalBallisticError:
    def __init__(self, original_velocity, velocity_q):
        if len(original_velocity) != 2 or len(velocity_q) != 2:
            raise ValueError("Ballistic velocity needs two coordinates")
        if any(isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v)
               for v in original_velocity):
            raise ValueError("Original velocity must be finite")
        if any(isinstance(v, bool) or not isinstance(v, (int, float)) or
               not math.isfinite(v) or not float(v).is_integer() for v in velocity_q):
            raise ValueError("Represented velocity must be integral q256")
        self.original = tuple(Fraction(v) for v in original_velocity)
        self.represented = tuple(Fraction(int(v) * 60, 256) for v in velocity_q)
        self.error = tuple(a - b for a, b in zip(self.represented, self.original))
        if any(abs(v) > Fraction(30, 256) for v in self.error):
            raise ValueError("Initial q256 velocity exceeds nearest quantization bound")
        self.samples = 0
        self.maximum_continuous = [Fraction(0), Fraction(0)]
        self.maximum_stored = [Fraction(0), Fraction(0)]

    def observe(self, interval, initial_position_q, position_q, position_residual, occupied):
        if type(interval) is not int or interval < 0:
            raise ValueError("Invalid completed interval")
        if any(len(v) != 2 for v in (initial_position_q, position_q, occupied)):
            raise ValueError("Ballistic positions need two coordinates")
        if any(isinstance(v, bool) or not isinstance(v, (int, float)) or
               not math.isfinite(v) or not float(v).is_integer()
               for values in (initial_position_q, position_q, occupied) for v in values) or type(position_residual) is not int:
            raise ValueError("Position and residual require exact integer readback")
        initial_position_q, position_q, occupied = [tuple(map(int, values))
            for values in (initial_position_q, position_q, occupied)]
        if abs(position_residual) > 960:
            raise ValueError("Noncanonical position residual")
        if tuple(q // 256 for q in position_q) != tuple(occupied):
            raise ValueError("Continuous claim does not identify its stored cell")
        time = Fraction(interval, 60)
        exact = [Fraction(initial_position_q[k], 256) + self.original[k] * time
                 + (30 * time * time if k == 1 else 0) for k in range(2)]
        actual = [Fraction(position_q[0], 256),
                  Fraction(position_q[1] * 1920 + position_residual, 256 * 1920)]
        for k in range(2):
            expected_error = self.error[k] * time
            if actual[k] - exact[k] != expected_error:
                raise ValueError("Ballistic error exceeds initial-state quantization alone")
            stored_error = abs(Fraction(occupied[k]) + Fraction(1, 2) - exact[k])
            # The occupied cell comes from the rounded q256 position, while
            # continuous y also retains its half-q residual. Derive the bound
            # before looking at observed errors; no fitted occupancy epsilon.
            bound = abs(expected_error) + Fraction(1, 2) + Fraction(1, 512)
            if stored_error > bound:
                raise ValueError("Stored-cell centre exceeds the lattice/launch bound")
            self.maximum_continuous[k] = max(self.maximum_continuous[k], abs(expected_error))
            self.maximum_stored[k] = max(self.maximum_stored[k], stored_error)
        self.samples += 1

    def result(self):
        return {
            "scope": "ORIGINAL INITIAL STATE; CONTACT-FREE UNCAPPED TRANSLATION ONLY",
            "samples": self.samples,
            "initial_velocity_error_cells_s": [float(v) for v in self.error],
            "maximum_continuous_position_error_cells": [float(v) for v in self.maximum_continuous],
            "maximum_stored_cell_centre_error_cells": [float(v) for v in self.maximum_stored],
            "continuous_error_contract": "initial_velocity_quantization_error * completed_time",
            "stored_centre_error_bound_cells": "abs(initial_velocity_error * time) + 1/2 + 1/512",
        }
