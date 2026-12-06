"""Independent admission of actual sustained nine-hull loading observations."""
import math
import re


def verify_sustained_loading(row: dict, protocol: dict) -> None:
    # Original short windows, including adverse observations, stay explicit.
    # Reflected waves confound their absolute-origin comparison; the new
    # sustained instrument keeps the same 0.15-cell threshold and all phases.
    def finite(value):
        return type(value) in (int, float) and math.isfinite(value)

    def close(a, b, tolerance=1e-7):
        return finite(a) and finite(b) and math.isclose(a, b, rel_tol=0, abs_tol=tolerance)

    def quantity(value):
        if type(value) is int or (isinstance(value, str) and re.fullmatch(r"[0-9]+", value)):
            number = int(value)
            if 0 < number < 2**63:
                return number
        raise ValueError("Sustained loading needs an exact positive Water quantity")

    if not isinstance(protocol, dict) or protocol.get("version") != 2 \
            or protocol.get("steps") != 3600 or protocol.get("window_steps") != 240 \
            or not close(protocol.get("seconds"), 60) or not close(protocol.get("threshold_cells"), .15) \
            or protocol.get("selection") != "all 3600 observations in both matched fresh Worlds; no favorable window selection":
        raise ValueError("The sustained protocol must declare its complete fixed observation population")
    phases = (("rest", 720), ("loaded", 480), ("stern_trim", 480),
              ("bow_trim", 480), ("recovered", 360), ("driven", 180), ("coasting", 360))
    for name, ticks in phases:
        phase = row.get(name, {})
        if phase.get("ticks") != ticks or phase.get("samples") != min(ticks, 240):
            raise ValueError("An original sequential scientific phase was shortened or omitted")
    if any(p.get("ticks") != 1200 or p.get("samples") != 240 for p in row.get("paired_trim", [])):
        raise ValueError("Original matched trim durations must remain intact")
    old = row.get("short_window_loading", {})
    difference = row["loaded"]["mean_y"] - row["rest"]["mean_y"]
    if not isinstance(old, dict) or not close(old.get("difference"), difference) \
            or not close(old.get("threshold"), .15) \
            or old.get("passed") is not (difference > .15) \
            or not close(old.get("dry_mean_y"), row["rest"]["mean_y"]) \
            or not close(old.get("loaded_mean_y"), row["loaded"]["mean_y"]) \
            or (old.get("dry_ticks"), old.get("loaded_ticks"), old.get("averaging_ticks")) != (720, 480, 240) \
            or not isinstance(old.get("disposition"), str) or not old["disposition"]:
        raise ValueError("Original short-window results must remain explicit and numerically truthful")
    arms = row.get("sustained_loading", [])
    if not isinstance(arms, list) or len(arms) != 2 \
            or any(not finite(a.get("ballast")) for a in arms) or [a.get("ballast") for a in arms] != [0, 1]:
        raise ValueError("Both matched fresh-World loading arms are required for every hull")
    for arm in arms:
        if any(type(arm.get(key)) is not int or arm[key] != 3600 for key in
               ("ticks", "samples", "physics_ticks", "water_checks", "identity_checks", "mass_checks")) \
                or not close(arm.get("seconds"), 60) \
                or any(type(arm.get(key)) is not int or arm[key] != 0 for key in
                       ("water_errors", "identity_errors", "mass_errors")):
            raise ValueError("Each loading arm requires all 3600 physical and custody observations")
        if quantity(arm.get("water_before")) != quantity(arm.get("water_after")):
            raise ValueError("Sustained loading changed exact Water custody")
        ids = arm.get("body_ids_before", [])
        masses = arm.get("body_masses_before", [])
        if not isinstance(ids, list) or len(ids) != 5 \
                or any(type(value) is not int or value <= 0 for value in ids) \
                or len(set(ids)) != len(ids) or arm.get("body_ids_after") != ids \
                or not isinstance(masses, list) or len(masses) != len(ids) \
                or any(not finite(value) or value <= 0 for value in masses) \
                or arm.get("body_masses_after") != masses:
            raise ValueError("A sustained trial lost or changed an original physical body or mass")
        if any(not finite(arm.get(key)) for key in
               ("mean_y", "mean_displaced_assembly_mass", "hull_mass", "assembly_mass", "inertia")) \
                or not close(sum(masses), arm["assembly_mass"], 1e-4) \
                or not close(masses[0], arm["hull_mass"], 1e-4):
            raise ValueError("Loading statistics do not match the actual finite assembly masses")
        windows = arm.get("windows", [])
        if not isinstance(windows, list) or len(windows) != 15:
            raise ValueError("All fifteen consecutive four-second windows must be retained")
        for index, window in enumerate(windows):
            if (window.get("first_tick"), window.get("ticks"), window.get("samples")) != (index*240, 240, 240) \
                    or any(not finite(window.get(key)) for key in ("mean_y", "mean_displaced_assembly_mass")) \
                    or window["mean_displaced_assembly_mass"] <= 0:
                raise ValueError("A sustained window is missing, reordered or nonfinite")
        for key in ("mean_y", "mean_displaced_assembly_mass"):
            if not close(arm[key], sum(window[key] for window in windows)/15):
                raise ValueError("The sustained mean differs from its complete recorded windows")
    dry, loaded = arms
    if quantity(dry["water_before"]) != quantity(loaded["water_before"]) \
            or not close(loaded["hull_mass"]-dry["hull_mass"], 1, 1e-4) \
            or not close(loaded["assembly_mass"]-dry["assembly_mass"], 1, 1e-4) \
            or loaded["inertia"] <= dry["inertia"] \
            or loaded["mean_y"] <= dry["mean_y"]+.15 \
            or loaded["mean_displaced_assembly_mass"] <= dry["mean_displaced_assembly_mass"]:
        raise ValueError("Sustained loading failed its unchanged depth threshold or actual mass response")
    result = row.get("sustained_loading_result", {})
    if not isinstance(result, dict) or result.get("vessel") != row.get("vessel") \
            or not close(result.get("threshold"), .15) or result.get("passed") is not True \
            or not close(result.get("difference"), loaded["mean_y"]-dry["mean_y"]) \
            or not close(result.get("displaced_mass_difference"), loaded["mean_displaced_assembly_mass"]-dry["mean_displaced_assembly_mass"]):
        raise ValueError("The reported loading outcome contradicts its observed arms")
    differences = result.get("temporal_window_differences", [])
    if not isinstance(differences, list) or len(differences) != 15:
        raise ValueError("Every temporal-window outcome must remain visible")
    for index, item in enumerate(differences):
        difference = loaded["windows"][index]["mean_y"]-dry["windows"][index]["mean_y"]
        if (item.get("first_tick"), item.get("ticks")) != (index*240, 240) \
                or not close(item.get("difference"), difference) \
                or item.get("short_window_criterion_passed") is not (difference > .15):
            raise ValueError("A short-window outcome hides or changes an actual adverse observation")
