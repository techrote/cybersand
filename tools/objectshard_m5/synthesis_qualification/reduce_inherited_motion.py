"""Independent actual moving-source ownership and initial mechanics reduction.

The original stationary reducer remains strict.  This explicit supplementary
domain distinguishes the physically stopped preparation resource from retained
completed motion, then checks the actual reactivated parent and child.
"""
import math
from canonical import digest_value, require
from reduce_engine import atoms, close, mass_properties, vector
from reduce_micro_material import reduce_micro_transfer


def world_com(pose, centre):
    c, s = math.cos(pose[2]), math.sin(pose[2])
    return [pose[0]+c*centre[0]-s*centre[1], pose[1]+s*centre[0]+c*centre[1]]


def cross(a, b):
    return a[0]*b[1]-a[1]*b[0]


def reduce_micro_inheritance(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual inherited micro-material campaign failed")
    rows = [r for r in report["records"] if "transfer" in r]
    require(len(rows) == 1 and rows[0]["case_id"] == "M5-supp-micro-inherited-motion-001",
            "Missing unique inherited-motion specimen")
    row = rows[0]
    actual = row["actual_micro_initial"]
    source, result = reduce_micro_transfer(row["transfer"], actual, "coherent_micro")
    capture, pose = source["capture"], source["pose"]
    require(math.hypot(*pose[3:5]) > 1 and abs(pose[5]) > .1,
            "Inherited-motion specimen does not have actual completed translation and rotation")
    pm, px, py, pi = mass_properties(source["source_before"], source["width"])
    rm, rx, ry, ri = mass_properties(source["source_after"], source["width"])
    cm, cx, cy, ci = mass_properties(capture["atoms"], capture["bounds"][2])
    require(pm == rm+cm, "Initial moving mass partition does not close")
    offsets = {(a["source_index"] % source["width"] - a["local_index"] % capture["bounds"][2],
                a["source_index"] // source["width"] - a["local_index"] // capture["bounds"][2])
               for a in capture["atoms"]}
    require(len(offsets) == 1, "Compact geometry is not the exact captured source-coordinate subset")
    offset = list(offsets.pop())
    expected_origin = world_com(pose, offset)
    child = vector(actual["pose"], 3, "actual inherited child pose") + vector(actual["velocity"], 3, "actual inherited child motion")
    for got, expected in zip(child[:3], expected_origin+[pose[2]]):
        close(got, expected, "child physical geometry projection")
    parent_com = world_com(pose, [px, py])
    child_com = world_com(child, [cx, cy])
    child_offset = [child_com[i]-parent_com[i] for i in (0, 1)]
    expected_velocity = [pose[3]-pose[5]*child_offset[1], pose[4]+pose[5]*child_offset[0]]
    velocity_error = math.dist(expected_velocity, child[3:5])
    angular_error = abs(child[5]-pose[5])
    require(velocity_error <= .0001 and angular_error <= .00001,
            "Actual child COM-point or angular velocity was not inherited")
    retained = row["actual_retained_parent_after_activation"]
    require(digest_value(retained["resource"]) == source["resource"] and
            digest_value(retained["space"]) == source["space"] and
            retained["mode"] == 2 and retained["layer"] == retained["mask"] == 1 and
            retained["node_freeze"] is False and retained["shape_count"] > 0,
            "Retained material did not reactivate on its actual same-space resource")
    retained_pose = vector(retained["pose"], 6, "reactivated retained pose")
    for got, expected in zip(retained_pose, source["retained_pose"]):
        close(got, expected, "reactivated retained COM motion")
    for got, expected in zip(vector(retained["node_pose"], 3, "retained node pose"), retained_pose[:3]):
        close(got, expected, "retained node/backend pose")
    for got, expected in zip([retained["mass"], *vector(retained["com"], 2, "retained COM"), retained["inertia"]], (rm, rx, ry, ri)):
        close(got, expected, "reactivated retained mass properties")
    retained_com = world_com(retained_pose, [rx, ry])
    retained_offset = [retained_com[i]-parent_com[i] for i in (0, 1)]
    before_linear = [pm*pose[3], pm*pose[4]]
    after_linear = [rm*retained_pose[i+3]+cm*child[i+3] for i in (0, 1)]
    before_angular = pi*pose[5]
    after_angular = (ri*retained_pose[5]+ci*child[5] +
                     cross(retained_offset, [rm*retained_pose[3], rm*retained_pose[4]]) +
                     cross(child_offset, [cm*child[3], cm*child[4]]))
    before_energy = .5*pm*sum(v*v for v in pose[3:5]) + .5*pi*pose[5]**2
    after_energy = (.5*rm*sum(v*v for v in retained_pose[3:5])+.5*ri*retained_pose[5]**2 +
                    .5*cm*sum(v*v for v in child[3:5])+.5*ci*child[5]**2)
    linear_error = math.dist(after_linear, before_linear)
    momentum_error = abs(after_angular-before_angular)
    energy_error = abs(after_energy-before_energy)
    require(linear_error <= .00001*(1+math.hypot(*before_linear)) and
            momentum_error <= .00001*(1+abs(before_angular)) and
            energy_error <= .00001*(1+before_energy),
            "Actual initial linear/angular momentum or energy partition exceeds registered tolerance")
    final = row["final"]["microfragment"]
    completed = row["completed_intervals"]
    require(completed == 12 and final.get("active") is True and final.get("quarantined") is False and
            atoms(final["inventory"]) == capture["atoms"], "Continuing inherited compact material custody missing")
    observation = final["observation"]
    initial_observation = row["transfer"]["microfragment"]["observation"]
    require(digest_value(final["completed_native_tick"]) == source["tick"]+completed and
            digest_value(observation["completed_tick"]) == source["tick"]+completed-1 and
            digest_value(observation["physics_step"]) == digest_value(initial_observation["physics_step"])+completed*4,
            "Inherited-motion continuation native/mechanical frontier mismatch")
    for key in ("transaction", "owner_generation", "destination_generation", "resource_id", "space_id", "component_digest"):
        require(digest_value(observation[key]) == digest_value(initial_observation[key]),
                "Inherited-motion continuation changed ownership identity: "+key)
    final_pose = vector(observation["pose"], 6, "continued compact pose")
    require(math.dist(final_pose[:2], child[:2]) > .1 and abs(final_pose[2]-child[2]) > .1,
            "Actual inherited compact translation or rotation did not continue")
    disposals = [r for r in report["records"] if r.get("case_id") == row["case_id"]+"-disposal"]
    require(len(disposals) == 1 and disposals[0]["raw_resources_empty"] is True and
            disposals[0]["retained_micro_atoms_before"] == cm and disposals[0]["natural_material_retirement"] is False,
            "Whole-owner disposal must not be presented as natural compact material retirement")
    reported = {k: row[k] for k in ("velocity_residual", "angular_velocity_residual", "linear_momentum_residual",
                                     "angular_momentum_residual", "kinetic_energy_residual", "initial_kinetic_energy")}
    require(all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in reported.values()),
            "Invalid fixture residual observation")
    result.update(case_id=row["case_id"], completed_native_intervals=completed, mechanical_segments=4,
                  expected_point_velocity=expected_velocity, point_velocity_residual=velocity_error,
                  angular_velocity_residual=angular_error, linear_momentum_residual=linear_error,
                  angular_momentum_residual=momentum_error, kinetic_energy_residual=energy_error,
                  initial_kinetic_energy=before_energy, fixture_reported_residuals=reported,
                  numerical_scope="Independent double-precision reduction of exported backend values; fixture Vector2 arithmetic is single precision",
                  freeze_observation="Actual stopped resource with zero velocity; separately authenticated completed source motion retained",
                  reactivated_retained_motion="PASS", retained_exact_compact_custody="PASS",
                  complete_global_inventory="Fixture assertions only; numeric complete inventory is not exported by this supplementary marker",
                  mass_policy="Unit occupied square gameplay mass; no calibrated SI claim")
    return {"schema": "cybersand.m5.micro-inherited-reduction.v1", "ok": True, "records": [result],
            "physical_fidelity": "INCONCLUSIVE beyond the registered initial-motion screen",
            "common_405_matched_cases": "NOT_RUN", "source_runtime_custody": "Requires external exact-source manifests"}
