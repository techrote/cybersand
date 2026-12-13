"""Explicit translating, grid-aligned native destination qualification domain."""
import math
from canonical import digest_value, integer, require
from reduce_engine import close, grid_integer, mass_properties, quantiles, reduce_source_partition, reduce_transfer, vector
from reduce_inherited_motion import cross, world_com
from reduce_lifecycle import closed_inventory, motion_ledger, retired


def source_motion(value):
    require(value["completed_tick"] == value["initial_tick"]+1 and
            value["gravity_scale"] == value["linear_damping"] == value["angular_damping"] == 0 and
            digest_value(value["resource_id"]) > 0 and digest_value(value["space_id"]) > 0,
            "Source motion lacks a completed actual constant-velocity interval")
    velocity = vector(value["completed_velocity"], 2, "completed source velocity")
    initial = vector(value["initial_position"], 2, "initial source position")
    completed = vector(value["completed_position"], 2, "completed source position")
    for got, before, v in zip(completed, initial, velocity):
        close(got, before+v/60, "actual source displacement per native interval")
    return completed, velocity



def reduce_translating_terminal(rest, receipt, expected_counts):
    """Versioned continuation; never substitute a live claim for retirement."""
    require(rest.get("contract") == "frictionless-boundary-horizon-v2", "Unknown translating terminal contract")
    old, bound, rows = rest["historical_window"], rest["derived_bound"], rest["continuation"]
    require(old["intervals"] == 300 and old["retirement_pass"] is False and
            isinstance(rows, list) and rows and rows[0] == old["sample"],
            "Historical 300-interval nonretirement observation was changed")
    first = rows[0]
    initial = motion_ledger(first)
    require(initial["active"] > 0 and initial["revoked"] == 0 and
            first["tick"] == receipt["tick"] + 5 + 300 and
            first["physics_step"] == 1 + sum([1, 2, 4, 8, 16]) + 4*300,
            "Continuation does not begin at the original loaded frontier")
    require(bound["world_extent"] == [512, 256] and bound["right_frontier_q"] == 512*256,
            "Side-contact horizon changed the authored World boundary")
    claimed = {digest_value(cell["serial"]): cell for cell in first["motion"]}
    witnesses = {digest_value(cell["serial"]): cell for cell in bound["claims"]}
    require(len(witnesses) == len(bound["claims"]) == len(claimed) and set(witnesses) == set(claimed),
            "Derived travel bound omitted a live claim")
    derived = []
    for serial, claim in claimed.items():
        q = [grid_integer(v, "subcell position") for v in vector(claim["subcell_position_q"], 2, "subcell position")]
        velocity = [grid_integer(v, "native velocity") for v in vector(claim["velocity_q"], 2, "native velocity")]
        require(velocity == [256, 0] and claim["velocity_residual"] == 0 and 0 <= q[0] < 512*256,
                "Continuing carrier lacks the admitted tangential speed and completed normal support")
        distance = 512*256-q[0]
        intervals = (distance+velocity[0]-1)//velocity[0]
        require(witnesses[serial] == {"serial": claim["serial"], "x_q": q[0], "speed_q": velocity[0],
                                    "distance_q": distance, "intervals": intervals},
                "Travel horizon was not derived from the actual q256 state")
        derived.append(intervals)
    flight, depth = max(derived), len(claimed)
    require(bound["flight_intervals"] == flight and bound["support_depth_intervals"] == depth and
            bound["maximum_extension"] == flight+depth and 0 < len(rows)-1 <= flight+depth and
            rest["completed_intervals"] == 300+len(rows)-1,
            "Continuation widened its physically derived side/support bound")
    previous = None
    stopped, deposited = set(), set()
    for offset, row in enumerate(rows):
        ledger = motion_ledger(row)
        require(row["tick"] == first["tick"]+offset == digest_value(row["motion_frontier"]) and
                row["physics_step"] == first["physics_step"]+4*offset and
                row["world_identity"] == receipt["world_identity"] and row["transaction"] == receipt["transaction"] and
                digest_value(row["debris"]["intervals"]) == row["tick"]-receipt["tick"] and
                row["motion_held"] is False and ledger["revoked"] == 0 and
                row["complete_material_counts"] == expected_counts,
                "Boundary continuation changed custody, census, time or native ownership")
        require(row["debris"]["contact_law"] == "unit_cell_integer_unilateral_v2" and
                row["debris"]["gravity_law"] == "original_60_ballistic", "Unregistered contact/flight law")
        current = {digest_value(c["serial"]): c for c in row["motion"]}
        actual = {digest_value(c["serial"]): c for c in row["actual_cells"]}
        require(len(actual) == len(row["actual_cells"]) == len(current) and set(actual) == set(current),
                "Completed native readback omitted or duplicated a claim")
        occupied = {tuple(c["position"]) for c in row["motion"]}
        for serial, claim in current.items():
            observed, raw = actual[serial], actual[serial]["actual"]
            q = [grid_integer(v, "actual subcell") for v in claim["subcell_position_q"]]
            require([v//256 for v in q] == claim["position"] == observed["position"] and
                    raw.get("ok") is True and raw.get("owner") == "World" and raw.get("material") == 43 and
                    raw.get("state_a") == raw.get("state_b") == 0 and raw.get("temperature") == 200 and
                    observed["mask"] == observed["below_mask"] == 0,
                    "Completed live claim lost its exact native payload or entered a coherent mask")
            require(claim["velocity_q"] in ([256, 0], [0, 0]) and claim["velocity_residual"] == 0,
                    "Unsupported tangential impulse or vertical flight entered the terminal control")
            below = observed["below"]
            require(below.get("ok") is True and below.get("owner") == "World" and below.get("material") in (1, 43),
                    "Continuing carrier lacks authenticated native hard support")
            # A claim below is provisional. Its chain must end at actual native
            # Wall/deposited RedBrick within the finite live population.
            point = tuple(claim["position"])
            for _ in range(depth):
                beneath = (point[0], point[1]+1)
                if beneath not in occupied:
                    break
                point = beneath
            else:
                require(False, "Support chain exceeds its finite downward depth")
        new_deposits = {digest_value(c["serial"]): c for c in row["newly_deposited"]}
        require(len(new_deposits) == len(row["newly_deposited"]), "Duplicated deposited-cell readback")
        if previous is None:
            require(not new_deposits, "Historical boundary invented a new deposition")
        if previous is not None:
            prior = {digest_value(c["serial"]): c for c in previous["motion"]}
            prior_at = {tuple(c["position"]): c for c in previous["motion"]}
            require(set(current) <= set(prior), "Continuation created or replaced a live claim")
            require(set(new_deposits) == set(prior)-set(current),
                    "Natural-deposition claim lacks its actual completed native payload readback")
            for serial, witness in new_deposits.items():
                raw = witness["actual"]
                require(witness["previous"] == prior[serial] and witness["position"] == prior[serial]["position"] and
                        tuple(witness["position"]) not in occupied and witness["mask"] == 0 and
                        raw.get("ok") is True and raw.get("owner") == "World" and raw.get("material") == 43 and
                        raw.get("state_a") == raw.get("state_b") == 0 and raw.get("temperature") == 200,
                        "Deposited native material moved, changed payload, became protected or retained a live claim")
            for serial, before in prior.items():
                after = current.get(serial)
                changing = after is None or after["velocity_q"][0] != before["velocity_q"][0]
                if changing and before["velocity_q"][0] == 256:
                    x, y = (grid_integer(v, "boundary row position") for v in before["position"])
                    require(all((p, y) in prior_at for p in range(x, 512)),
                            "Tangential momentum vanished before a connected side-boundary reaction")
                    stopped.add(serial)
                if after is not None:
                    require(after["position"][1] == before["position"][1] and
                            after["velocity_q"][0] <= before["velocity_q"][0],
                            "Supported carrier acquired speed or changed its lattice row")
                    require(after["subcell_position_q"][1] == before["subcell_position_q"][1],
                            "Supported normal position changed without motion")
                    if after["velocity_q"][0] == before["velocity_q"][0]:
                        require(after["position_residual"] == before["position_residual"],
                                "Unsupported normal position phase change during supported continuation")
                    else:
                        require(after["position_residual"] == 0,
                                "Authenticated stopping contact did not use its declared zero position phase")
                    if after["velocity_q"][0] == 256:
                        require(after["subcell_position_q"][0] == before["subcell_position_q"][0]+256,
                                "Frictionless tangential flight lost its exact one-cell increment")
                    else:
                        require(after["subcell_position_q"][0] == before["subcell_position_q"][0],
                                "Stopping response rewound or teleported the material")
                else:
                    deposited.add(serial)
                    if before["velocity_q"][0] == 0:
                        x, y = before["position"]
                        require((x, y+1) not in prior_at, "Deposition used a still-live supporting carrier")
            require(digest_value(row["debris"]["deposited"])-digest_value(previous["debris"]["deposited"]) ==
                    len(prior)-len(current), "Lost claims were not actual natural deposits")
        previous = row
    require(set(claimed) == stopped == deposited and not rows[-1]["motion"] and
            rows[-1]["tick"] == rest["status"]["tick"] and rows[-1]["debris"] == rest["status"]["debris"],
            "Side-boundary control did not stop and naturally deposit every continuing claim")
    return {"contract":rest["contract"],"historical_window_intervals":300,"historical_retirement_pass":False,
            "continuing_claims":len(claimed),"derived_flight_intervals":flight,"support_depth_bound":depth,
            "maximum_extension":flight+depth,"actual_extension":len(rows)-1,
            "native_readback_samples":len(rows),"actual_new_deposit_readbacks":len(deposited),
            "normal_subcell_phase":"PASS","side_boundary_reaction":"PASS",
            "tangential_flight":"PASS","natural_deposition":"PASS"}


def reduce_translating_native(report):
    require(report.get("ok") is True and report.get("failures") == [] and
            report.get("canonical_405_matched_cases") == "NOT_RUN", "Actual translating-native campaign failed or changed scope")
    transfers = report["completed_transfers"]
    require(len(transfers) == 1 and transfers[0]["case_id"] == "synthesis-translating-native-release",
            "Missing unique translating-native completed receipt")
    receipt = transfers[0]["transfer"]
    reduced = reduce_transfer(receipt, "translating_native")
    source = reduce_source_partition(receipt, "translating_native")
    require(receipt["destination"] == "native_lattice" and receipt["dynamic"] is True and
            receipt["motion_admitted"] == source["count"] == 9 and receipt["motion_capacity"] == 4096,
            "Wrong translating destination or experimental budget")
    expected = {"synthesis-translating-native-lifecycle", "synthesis-translating-fractional-refusal", "synthesis-translating-speed-refusal"}
    rows = {r["case_id"]: r for r in report["records"]}
    require(len(rows) == len(report["records"]) == 3 and set(rows) == expected, "Missing or duplicate translating specimen")
    row = rows["synthesis-translating-native-lifecycle"]
    inventory = closed_inventory(row)
    position, velocity = source_motion(row["source_motion"])
    require(position == source["pose"][:2] and velocity == source["pose"][3:5] and
            row["source_motion"]["completed_tick"] == source["tick"] and
            digest_value(row["source_motion"]["resource_id"]) == source["resource"] and
            digest_value(row["source_motion"]["space_id"]) == source["space"],
            "Transferred source is not the completed actual moving resource")
    require(row["reference_refusal"].get("accepted") is False and row["reference_refusal"].get("outcome") == "Unsupported",
            "Original stationary holder silently broadened its eligibility")
    admitted = motion_ledger(receipt)
    require(admitted["active"] == admitted["admitted"] == source["count"] and
            admitted["deposited"] == admitted["revoked"] == 0 and
            digest_value(receipt["motion_frontier"]) == source["tick"] and
            digest_value(receipt["debris"]["intervals"]) == 0,
            "Native motion claims are missing immediately at admission or invent native time")
    claims = {tuple(m["position"]): m for m in receipt["motion"]}
    px, py = [v*256/60 for v in velocity]
    max_error = 0
    launch_linear, launch_angular, launch_energy = [0.0, 0.0], 0.0, 0.0
    pm, pcx, pcy, pi = mass_properties(source["source_before"], source["width"])
    rm, rcx, rcy, ri = mass_properties(source["source_after"], source["width"])
    parent_com = world_com(source["pose"], [pcx, pcy])
    for credit in receipt["native_credit"]:
        key = (credit["x"], credit["y"])
        require(key in claims and credit["motion_admission"] == 0, "Native credit has no successful motion claim")
        q = [grid_integer(v, "admitted q256 velocity") for v in vector(claims[key]["velocity_q"], 2, "admitted motion")]
        require(q == credit["initial_velocity_q"] and max(abs(v) for v in q) <= 2048,
                "Native motion differs from admitted bounded launch")
        require(abs(q[0]-px) <= .5 and abs(q[1]-py) <= .5, "Inherited native velocity quantization exceeds half a quantum")
        represented = [v*60/256 for v in q]
        max_error = max(max_error, math.dist(represented, velocity))
        for i in (0, 1): launch_linear[i] += represented[i]
        offset = [key[0]+.5-parent_com[0], key[1]+.5-parent_com[1]]
        launch_angular += cross(offset, represented)
        launch_energy += .5*sum(v*v for v in represented)
    retained_velocity = source["retained_pose"][3:5]
    before_linear = [pm*v for v in velocity]
    after_linear = [launch_linear[i]+rm*retained_velocity[i] for i in (0, 1)]
    linear_residual = [after_linear[i]-before_linear[i] for i in (0, 1)]
    retained_com = world_com(source["retained_pose"], [rcx, rcy])
    retained_angular = cross([retained_com[i]-parent_com[i] for i in (0, 1)], [rm*v for v in retained_velocity])
    before_angular = pi*source["pose"][5]
    angular_residual = launch_angular+retained_angular-before_angular
    before_energy = .5*pm*sum(v*v for v in velocity)
    retained_energy = .5*rm*sum(v*v for v in retained_velocity)
    energy_residual = launch_energy+retained_energy-before_energy
    for got, expected_value in zip(vector(row["launch_momentum_residual"], 2, "reported launch momentum"), linear_residual):
        close(got, expected_value, "independent launch linear momentum")
    for key, value in (("source", before_energy), ("retained", retained_energy), ("destination", launch_energy), ("residual", energy_residual)):
        close(row["launch_energy"][key], value, "independent launch energy "+key)
    for key, value in (("source", before_angular), ("retained", retained_angular), ("destination", launch_angular), ("residual", angular_residual)):
        close(row["launch_orbital_angular_momentum"][key], value, "independent launch angular momentum "+key)
    close(row["maximum_launch_velocity_quantization_error"], max_error, "launch quantization")
    require(row["unrepresented_intrinsic_spin"] == 0 and row["automatic_native_wake"] is False,
            "Native domain silently claims rotation or automatic wake")
    samples = row["segment_samples"]
    require([x["segments"] for x in samples] == [1, 2, 4, 8, 16], "Bounded requested segment coverage missing")
    times, ledgers = [], []
    for i, sample in enumerate(samples, 1):
        status = sample["status"]
        require(sample["tick"] == status["tick"] == digest_value(status["motion_frontier"]) == source["tick"]+i and
                digest_value(status["debris"]["intervals"]) == i and status["world_identity"] == receipt["world_identity"] and
                status["transaction"] == receipt["transaction"], "Native destination stepped independently or changed ownership identity")
        ledgers.append(motion_ledger(status))
        times.append(integer(sample["owner_interval_usec"], "whole-owner timing", 0, (1 << 53)-1))
    terminal = None
    if "terminal_contract" in report:
        require(report["terminal_contract"] == "frictionless-boundary-horizon-v2", "Unknown terminal report version")
        terminal = reduce_translating_terminal(row["rest"], receipt, row["initial_material_counts"])
    else:
        require("contract" not in row["rest"], "Versioned terminal record lacks its report identity")
    rest = retired(row["rest"], source["count"])
    total = len(samples)+rest["completed_intervals"]
    final = row["rest"]["status"]
    require(final["tick"] == digest_value(final["motion_frontier"]) == source["tick"]+total and
            digest_value(final["debris"]["intervals"]) == total and
            digest_value(final["debris"]["relocations"]) > 0 and final["transaction"] == receipt["transaction"],
            "Natural native deposition lacks completed common time or retained transaction identity")
    times.extend(row["rest"]["interval_usec"])
    refusals = []
    for case_id in ("synthesis-translating-fractional-refusal", "synthesis-translating-speed-refusal"):
        candidate = rows[case_id]
        census = closed_inventory(candidate)
        refused_position, refused_velocity = source_motion(candidate["source_motion"])
        require(candidate["refusal"].get("accepted") is False and candidate["refusal"].get("ok") is False,
                "Ineligible moving source was not explicitly refused")
        if case_id.endswith("fractional-refusal"):
            require(any(v != int(v) for v in refused_position) and candidate["refusal"].get("outcome") == "Unsupported",
                    "Fractional projection refusal does not observe a fractional actual source")
        else:
            require(max(abs(v*256/60) for v in refused_velocity) > 2048 and
                    candidate["refusal"].get("reason") == "native_inherited_velocity_outside_q256_domain",
                    "Speed refusal does not observe an actual out-of-domain source")
        refusals.append({"case_id": case_id, **census, "refusal": candidate["refusal"],
                         "completed_position": refused_position, "completed_velocity": refused_velocity})
    return {"schema": "cybersand.m5.translating-native-reduction.v2" if terminal else "cybersand.m5.translating-native-reduction.v1",
            "terminal_qualification": terminal, "ok": True, "transfer": reduced,
            "inventory": inventory, "admission_motion": admitted, "launch_point_velocity": velocity,
            "maximum_quantization_error": max_error, "linear_momentum_residual": linear_residual,
            "orbital_angular_momentum_residual": angular_residual, "kinetic_energy_residual": energy_residual,
            "initial_kinetic_energy": before_energy, "retained_motion_scope": "Authenticated completed retained COM motion; no separate reactivated-parent readback in this marker",
            "segment_samples": ledgers, "requested_mechanical_segments": [1, 2, 4, 8, 16],
            "completed_native_intervals": total, "natural_deposition": rest, "whole_owner_timing": quantiles(times),
            "refusals": refusals, "automatic_native_wake": False,
            "mass_policy": "Unit occupied cell gameplay mass; q256 native movement; no calibrated SI equivalence",
            "postlaunch_physical_fidelity": "INCONCLUSIVE; gravity, quantization and inelastic contact are experimental",
            "common_405_matched_cases": "NOT_RUN", "source_runtime_custody": "Requires external exact-source manifests"}
