#!/usr/bin/env python3
"""Source-pinned vehicle mass/trim references; no native or backend execution.

Hypothetical attached point cargo adds mass but no displacement or local inertia.
These cases are not admitted Pixelboats configurations or a cargo implementation.
"""
from __future__ import annotations
import argparse, datetime, hashlib, json, math, pathlib, re, subprocess
import integration_model as integration
import pixelboat_analytic_reference as reference

HERE = pathlib.Path(__file__).resolve().parent
SOURCE = integration.DONOR
PATHS = ["godot/scripts/" + name for name in (
    "pixelboat_profile.gd", "pixelboat_controller.gd", "pixelboats_config.gd",
    "pixelboats_panel.gd", "physical_actor_rig.gd", "workbench_physics_bridge.gd",
    "workbench_sandbox_capacity.gd")]
PATHS += ["godot/native_extension/workbench_granular_coupling.inc"]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def point_cargo(hull_mass, hull_inertia, cargo_mass, position):
    mass = hull_mass + cargo_mass
    com = [cargo_mass * value / mass for value in position]
    inertia = hull_inertia + hull_mass * sum(value * value for value in com)
    inertia += cargo_mass * sum((x - c) ** 2 for x, c in zip(position, com))
    return mass, com, inertia


def wrench(force, mount, trim_degrees, hull_angle=0.0):
    trim = math.radians(trim_degrees)
    fx, fy = force * math.cos(hull_angle + trim), force * math.sin(hull_angle + trim)
    rx = mount[0] * math.cos(hull_angle) - mount[1] * math.sin(hull_angle)
    ry = mount[0] * math.sin(hull_angle) + mount[1] * math.cos(hull_angle)
    return {"force": [fx, fy], "torque": rx * fy - ry * fx}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=pathlib.Path, default=HERE.parents[2])
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    sources = {path: subprocess.check_output(["git", "show", SOURCE + ":" + path], cwd=args.repo) for path in PATHS}
    texts = {pathlib.Path(path).name: data.decode() for path, data in sources.items()}
    profile = texts["pixelboat_profile.gd"]
    found = re.findall(r'\{"center":Vector2\(([-\d.]+),([-\d.]+)\),"size":Vector2\(([-\d.]+),([-\d.]+)\)\}', profile)
    if len(found) != 6:
        raise ValueError("The exact donor hull parser no longer matches")
    raw = [tuple(map(float, row)) for row in found]
    hull_mass = float(re.search(r'const MASS: float = ([\d.]+)', profile)[1])
    thrust = float(re.search(r'const FORCE: float = ([\d.]+)', profile)[1])
    density = float(re.search(r'return \{"density":([\d.]+)', profile)[1])
    area, centroid, rectangles, hull_inertia = reference.properties(raw, hull_mass)
    mount_raw = re.search(r'var mount: Vector2 = Vector2\(([-\d.]+),([-\d.]+)\)-centroid', profile)
    mount = [float(mount_raw[index + 1]) - centroid[index] for index in range(2)]
    block = texts["pixelboats_config.gd"].split("const FEELS := [", 1)[1].split("]", 1)[0]
    feels = [json.loads(row) for row in re.findall(r'\{[^}]+\}', block)]
    if [row["id"] for row in feels] != ["balanced", "light", "loaded", "low_drag"]:
        raise ValueError("Unexpected source-pinned feel roster")
    guards = {
        "rig_mass_scales_mass": 'body.mass = float(part.get("mass", 1.0))*float(review_options.get("mass_multiplier",1.0))',
        "rig_compound_inertia_scales_mass": 'body.inertia=float(part.inertia)*float(review_options.get("mass_multiplier",1.0))',
        "rig_extra_inertia_factor": 'body.inertia *= float(review_options.inertia_multiplier)',
        "rig_fixed_compound_com": 'body.center_of_mass=Vector2.ZERO',
        "native_mass_and_inertia_immutable": 'previous.mass != b.mass || previous.inertia != b.inertia',
        "native_compound_area_centroid_at_com": '(owner.count>1 && (std::abs(mx/area)>tolerance || std::abs(my/area)>tolerance))',
        "native_geometry_from_com": 'const auto expected = com + sampled_vec(shape[0],shape[1]).rotated',
        "controller_trim_limit": 'trim*deg_to_rad(12.0)',
        "controller_reverse_multiplier": 'if amount<0.0: amount*=0.55',
    }
    combined = "\n".join(texts.values())
    checks = [{"id": key, "passed": snippet in combined} for key, snippet in guards.items()]
    if not all(row["passed"] for row in checks):
        raise ValueError("Source contract guard changed; revise declared analysis")
    presets = []
    for feel in feels:
        mass = hull_mass * feel["mass"]
        inertia = hull_inertia * feel["mass"] * feel["inertia"]
        full_thrust = thrust * feel["thrust"]
        presets.append({"id": feel["id"], "authored_factors": feel, "mass": mass, "inertia": inertia,
            "inertia_relative_to_default": inertia / hull_inertia, "centre_of_mass": [0.0, 0.0],
            "fully_wet_unresisted_acceleration": full_thrust / mass,
            "zero_trim_unresisted_angular_acceleration": wrench(full_thrust, mount, 0)["torque"] / inertia,
            "static_required_displaced_area": mass / density})
    cases = [("default", hull_mass, [0.0, 0.0], hull_inertia, "authored default"),
             ("uniform_mass_1.6", hull_mass * 1.6, [0.0, 0.0], hull_inertia * 1.6,
              "theoretical uniform mass scaling; unchanged shape"),
             ("curated_loaded", hull_mass * 1.6, [0.0, 0.0], hull_inertia * 1.6 * 1.4,
              "source-authored mass/inertia factors; also changes drag")]
    cargo_mass = 2.1
    cargo_positions = {"point_cargo_centre": [0.0, 0.0], "point_cargo_stern_high": [-15.0, -5.0],
                       "point_cargo_bow_high": [15.0, -5.0], "point_cargo_centre_high": [0.0, -10.0]}
    for name, position in cargo_positions.items():
        mass, com, inertia = point_cargo(hull_mass, hull_inertia, cargo_mass, position)
        cases.append((name, mass, com, inertia, "hypothetical point cargo; zero added displacement"))
        expected = hull_inertia + hull_mass * cargo_mass / mass * sum(x * x for x in position)
        checks.append({"id": name + "_parallel_axis", "passed": abs(inertia - expected) < 1e-10})
    cargo_rows = []
    for name, mass, com, inertia, classification in cases:
        shifted = [(x - com[0], y - com[1], w, h) for x, y, w, h in rectangles]
        shifted_mount = [x - c for x, c in zip(mount, com)]
        roots = [reference.equilibrium(shifted, mass, density, angle) for angle in (0.0, math.pi)]
        for index, root in enumerate(roots):
            if root["found"]:
                checks.append({"id": name + "_root_" + str(index),
                    "passed": abs(root["displaced_area"] - mass / density) < 1e-9
                              and abs(root["buoyancy_first_moment_x"]) < 1e-8})
        cargo_rows.append({"id": name, "classification": classification, "mass": mass,
            "centre_of_mass_relative_to_default": com, "inertia": inertia, "displaced_solid_area": area,
            "stern_mount_relative_to_new_com": shifted_mount,
            "rectangle_area_centroid_relative_to_new_com": [-c for c in com],
            "satisfies_current_compound_area_centroid_rule": math.hypot(*com) <= 0.0001,
            "zero_trim_thrust_torque": wrench(thrust, shifted_mount, 0)["torque"],
            "ideal_hydrostatic_roots": roots,
            "cargo_mass": cargo_mass if name in cargo_positions else None,
            "cargo_position_relative_to_default": cargo_positions.get(name)})
    trim_rows = []
    zero_torque_trim = math.degrees(math.atan(mount[1] / mount[0]))
    for trim in (-12.0, zero_torque_trim, 0.0, 12.0):
        value = wrench(thrust, mount, trim)
        rotated = wrench(thrust, mount, trim, 1.123)
        checks.append({"id": "trim_rotation_invariance_" + str(trim),
                       "passed": abs(value["torque"] - rotated["torque"]) < 1e-10})
        trim_rows.append({"trim_degrees": trim, **value,
                          "unresisted_angular_acceleration": value["torque"] / hull_inertia})
    checks.append({"id": "zero_torque_trim_within_source_limit", "passed": abs(zero_torque_trim) < 12.0})
    checks.append({"id": "zero_torque_trim_residual", "passed": abs(trim_rows[1]["torque"]) < 1e-10})
    result = {"schema": "rr002.vehicle-mass-reference.v1", "source_commit": SOURCE,
        "classification": "executed theoretical mass/actuator/hydrostatic analysis; no native or backend execution",
        "recorded_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source_sha256": {path: digest(data) for path, data in sources.items()},
        "apparatus_sha256": digest(pathlib.Path(__file__).read_bytes()),
        "dependencies_sha256": {pathlib.Path(module.__file__).name: digest(pathlib.Path(module.__file__).read_bytes())
                                for module in (integration, reference)},
        "hull_reference": {"mass": hull_mass, "inertia": hull_inertia, "area": area,
                           "density": density, "stern_mount": mount, "full_thrust": thrust},
        "curated_presets": presets, "cargo_cases": cargo_rows, "trim_cases": trim_rows,
        "limitations": ["Hypothetical cargo is a rigidly attached point: no added area or local inertia",
            "No cargo configuration was admitted to the native adapter or application",
            "Double geometry can differ slightly from Godot Vector2 construction",
            "Ideal connected flat-reservoir roots omit native gauge/quadrature/feedback effects",
            "Root brackets are 0 and pi, each plus/minus0.5 radian; no bracketed root is not no equilibrium",
            "Restoring quasi-static pitch stiffness does not predict dynamic capsize or handling",
            "Unresisted accelerations omit resistance, gravity, contacts and generic damping"]}
    checks_result = {"assertions": len(checks), "all_passed": all(row["passed"] for row in checks), "checks": checks}
    (args.output / "vehicle-mass-reference.json").write_text(json.dumps(result, indent=2, sort_keys=True) + "\n")
    (args.output / "vehicle-mass-checks.json").write_text(json.dumps(checks_result, indent=2, sort_keys=True) + "\n")
    for module in (pathlib.Path(__file__), pathlib.Path(integration.__file__), pathlib.Path(reference.__file__)):
        (args.output / module.name).write_bytes(module.read_bytes())
    for name in ("pixelboat_profile.gd", "pixelboat_controller.gd", "pixelboats_config.gd"):
        (args.output / name).write_text(texts[name])
    print(json.dumps({"checks": len(checks), "all_passed": checks_result["all_passed"],
        "presets": presets, "cargo_cases": [{"id": row["id"], "mass": row["mass"],
            "com": row["centre_of_mass_relative_to_default"], "inertia": row["inertia"],
            "upright": row["ideal_hydrostatic_roots"][0]} for row in cargo_rows], "trim": trim_rows}))
    return 0 if checks_result["all_passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
