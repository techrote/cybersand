"""Completed physical orientation, separately from continuous angular motion.

Godot's single-precision Transform2D readback is a principal angle. The native
coherent pose retains its continuous winding. This comparison changes only the
coordinate chart: callers retain their own exact or pre-existing error gate.
It does not compare angular velocity, authorize a full-turn solver segment, or
replace the native continuous-angle motion envelope.
"""
import math
import struct
from fractions import Fraction

from canonical import require

PRINCIPAL_LIMIT = struct.unpack("<f", struct.pack("<f", math.pi))[0]


def periodic_rotation_difference(actual, continuous):
    require(type(actual) in (int, float) and math.isfinite(actual)
            and abs(actual) <= PRINCIPAL_LIMIT,
            "Actual selected-backend rotation is not a finite principal angle")
    require(type(continuous) in (int, float) and math.isfinite(continuous),
            "Completed native rotation is not finite")
    # Subtracting a large winding in binary64 can erase the entire principal
    # phase (or a one-ulp error at the branch cut) before remainder sees it.
    # Reduce the exact dyadic difference against the stored binary64 period;
    # round only the bounded final residue. This changes no caller's gate.
    difference = Fraction(actual) - Fraction(continuous)
    period = Fraction(math.tau)
    return float(difference - round(difference / period) * period)
