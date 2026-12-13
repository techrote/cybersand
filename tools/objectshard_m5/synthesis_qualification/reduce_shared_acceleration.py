"""Independent exact-rational readback of the separately versioned shared60 owner."""
from __future__ import annotations
import copy
from fractions import Fraction
from canonical import require

REFUSALS = {
    "shared60-refuse-gravity-24": "native_acceleration_mismatch",
    "shared60-refuse-gravity-156": "native_acceleration_mismatch",
    "shared60-refuse-installed-scale": "native_installed_gravity_mismatch",
    "shared60-refuse-custom-integrator": "native_gravity_resource_unqualified",
    "shared60-refuse-area-field": "native_area_gravity_unqualified",
    "shared60-refuse-live-field-change": "native_installed_gravity_mismatch",
}


def integer(value):
    require(not isinstance(value, bool) and float(value).is_integer(), "Noninteger native scalar")
    return int(value)


def motion(rows, interval):
    require(len(rows) == 9 and len({row["serial"] for row in rows}) == 9, "Lost or aliased native identity")
    expected = {(256*x+128, 256*y+128) for x in range(24, 27) for y in range(40, 43)}
    actual = set()
    identities = {}
    for row in rows:
        require(integer(row["material"]) == 43, "Changed native material")
        vx, vy = map(integer, row["velocity_q"])
        x, y = map(integer, row["subcell_position_q"])
        vr, pr = integer(row["velocity_residual"]), integer(row["position_residual"])
        require(abs(vr) <= 7 and abs(pr) <= 960, "Unnormalized rational phase")
        require(vx == 0 and Fraction(vy) + Fraction(vr, 15) == Fraction(64*interval, 15),
                "Native velocity differs from original rest under exact60 acceleration")
        origin_y = Fraction(y) + Fraction(pr, 1920) - Fraction(32*interval*interval, 15)
        require(origin_y.denominator == 1, "Native endpoint differs from original unquantized centre")
        origin = (x, int(origin_y))
        actual.add(origin)
        identities[row["serial"]] = origin
        require(tuple(map(integer, row["position"])) == (x//256, y//256), "Native carrier differs from continuous endpoint")
    require(actual == expected, "Original nine unit-cell centres changed or duplicated")
    return identities


def reduce_report(report):
    require(report.get("schema") == "cybersand.objectshard004.shared-acceleration.v1" and
            report.get("ok") is True and report.get("failures") == [], "Shared60 engine failure")
    records = report["records"]
    indexed = {row["case_id"]: row for row in records}
    require(len(indexed) == len(records) == 8 and set(indexed) == set(REFUSALS) | {
        "shared60-native-transfer-v1", "shared60-native-wake-v1"}, "Changed separately versioned population")
    for name, reason in REFUSALS.items():
        row = indexed[name]
        require(row["receipt"].get("accepted") is False and row["receipt"]["reason"] == reason,
                "Invalid acceleration or resource admitted")
        require(row["before"] == row["after"] and row["before"]["census"] == 18,
                "Refusal changed material, resource, motion, or consumed time")
    row = indexed["shared60-native-transfer-v1"]
    require(row["transfer"].get("accepted") is True and row["transfer"]["motion_admitted"] == 9,
            "Native production transfer not executed")
    require(row["initial_contract"]["contract"] == "shared_uniform60" and
            row["initial_contract"].get("accepted") is True, "Diagnostic law substituted for production admission")
    require(len(row["observations"]) == 60, "Incomplete shared60 one-second trajectory")
    identities = None
    for interval, sample in enumerate(row["observations"], 1):
        frontier, contract, debris = sample["frontier"], sample["contract"], sample["debris"]
        require(sample["interval"] == interval and frontier["tick"] == row["before"]["tick"]+interval and
                frontier["step"] == row["before"]["step"]+4*interval and frontier["census"] == 18,
                "Incorrect time or material during shared60 motion")
        require(contract.get("accepted") is True and contract["contract"] == "shared_uniform60" and
                contract["coherent_acceleration"] == contract["native_acceleration"] == 60 and
                contract["native_motion_law"] == "original_60_ballistic", "Acceleration contract changed")
        require(contract["physical"] and all(body["total_gravity"] == [0, 60] and
                body["integrated_gravity_available"] is True for body in contract["physical"]),
                "Actual selected-backend effective acceleration differs")
        require(debris["gravity_law"] == "original_60_ballistic" and
                debris["contact_law"] == "unit_cell_integer_unilateral_v2" and
                integer(debris["revoked"]) == integer(debris["contacts"]) == 0, "Unexpected flight contact or lost claim")
        current = motion(frontier["motion"], interval)
        require(identities is None or current == identities, "Claim identity migrated between native atoms")
        identities = current
    require(row["after"] == row["observations"][-1]["frontier"], "Terminal frontier differs from completed interval")
    wake = indexed["shared60-native-wake-v1"]
    require(wake["placement"].get("accepted") is True and wake["before"]["motion"] == [] and
            wake["wake"].get("accepted") is True, "Wake did not start from actually placed stationary native matter")
    require(wake["after"]["census"] == wake["before"]["census"] == 18 and
            wake["after"]["tick"] == wake["before"]["tick"]+30 and
            wake["after"]["step"] == wake["before"]["step"]+120, "Wake consumed incorrect material or time")
    motion(wake["after"]["motion"], 30)
    return {"ok": True, "observations": 8, "refusals": 6, "completed_intervals": 90,
            "completed_segments": 360, "exact_rational_atom_checks": 549,
            "original_405_inputs_changed": False}


def adverse(report):
    mutations = {
        "incomplete_population": lambda x: x["records"].pop(),
        "unjustified_refusal": lambda x: x["records"][0]["receipt"].update(accepted=True),
        "lost_custody": lambda x: x["records"][0]["after"].update(census=17),
        "wrong_actual_gravity": lambda x: x["records"][-2]["observations"][20]["contract"]["physical"][0].update(total_gravity=[0, 30]),
        "wrong_residual_phase": lambda x: x["records"][-2]["observations"][20]["frontier"]["motion"][0].update(position_residual=1),
        "invented_step": lambda x: x["records"][-2]["observations"][20]["frontier"].update(step=0),
        "lost_wake_claim": lambda x: x["records"][-1]["after"]["motion"].pop(),
    }
    for name, mutate in mutations.items():
        value = copy.deepcopy(report)
        mutate(value)
        try:
            reduce_report(value)
        except (ValueError, KeyError, TypeError):
            continue
        raise ValueError("Shared60 adverse incorrectly accepted: " + name)
    return {"passed": len(mutations), "cases": list(mutations)}
