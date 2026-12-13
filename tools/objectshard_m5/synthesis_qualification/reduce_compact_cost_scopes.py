"""Independent exact compact custody and non-additive owner timing reduction."""
import copy
import math

from canonical import digest_value, integer, require
from metrics import timing
from reduce_cost_scopes import STAGES
from reduce_engine import vector
from reduce_lifecycle import counts
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_roster import roster_inventory

NESTED = ("rapier_space_step_usec", "query_flush_usec", "pose_publication_usec",
          "native_owner_tick_usec", "command_latency_usec")
ADMISSION = ("prepare_micro", "micro_reserved", "frozen", "geometry", "micro_install")
CASES = {(2, 1, "separated"): 180, (4, 4, "separated"): 180,
         (2, 4, "contact"): 360, (4, 4, "contact"): 360}


def duration(value, label):
    require(type(value) in (int, float) and math.isfinite(value) and value >= 0,
            "Invalid measured duration: " + label)
    return value


def reduce_report(report):
    require(report.get("ok") is True and report.get("failures") == [],
            "Actual compact cost-scope execution failed")
    cases = report["records"]
    require(len(cases) == 4 and {(r["population"], r["segments"], r["layout"]) for r in cases} == set(CASES),
            "Missing or duplicated registered population/contact combinations")
    results = []
    for case in cases:
        population, segments, layout = case["population"], case["segments"], case["layout"]
        completed = CASES[(population, segments, layout)]
        require(case["case_id"] == f"M5-R12-compact-{population}-{layout}-s{segments}-001" and
                case["authored_cut_count"] == (population if layout == "contact" else population + 1),
                "Measured fixture identity or cut population changed")
        initial, installed, final = (roster_inventory(case[key]) for key in ("initial", "installed", "final"))
        require(initial["complete"] == installed["complete"] == final["complete"] and
                initial["native"] == installed["native"] == final["native"] and
                not initial["held"] and not installed["held"] and not final["held"] and
                not initial["compact"] and len(installed["compact"]) == len(final["compact"]) == population,
                "Complete measured material partition changed")
        require(len(case["transfers"]) == len(case["actual_installed"]) ==
                len(case["admission_usec"]) == len(case["admission_stages"]) == population,
                "Measured admission population missing")
        actual = {digest_value(row["resource_id"]): row for row in case["actual_installed"]}
        full = {digest_value(row["rid"]) for row in case["physical_full_roster"]}
        require(len(actual) == population and len(full) == len(case["physical_full_roster"]) == 16 and
                not full.intersection(actual), "Compact resources duplicate or replace ordinary full bodies")
        expected = dict(initial["full"])
        admitted, destinations = {}, set()
        admission_stages = {name: [] for name in ADMISSION}
        admission_remainder = []
        for index, original in enumerate(case["transfers"]):
            transfer = copy.deepcopy(original)
            selected = [row for row in transfer["microfragments"] if row["slot"] == transfer["micro_slot"]]
            require(len(selected) == 1 and selected[0]["active"] is True, "Actual reserved slot absent")
            transfer["microfragment"] = selected[0]
            resource = digest_value(selected[0]["observation"]["resource_id"])
            require(resource in actual, "Missing independent installed compact resource")
            source, _ = reduce_micro_transfer(transfer, actual[resource])
            tx = digest_value(transfer["transaction"])
            generation = digest_value(transfer["destination_generation"])
            require(tx not in admitted and generation not in destinations,
                    "Transaction or destination generation reused")
            admitted[tx] = {"source": source, "resource": resource, "generation": generation}
            destinations.add(generation)
            require(installed["compact"][tx][1] == final["compact"][tx][1] == source["capture"]["atoms"],
                    "Measured compact payload changed")
            for atom in source["capture"]["atoms"]:
                key = (digest_value(source["capture"]["source_id"]), atom["source_index"])
                payload = tuple(atom[k] for k in ("material", "state_a", "state_b", "temperature", "role", "incarnation"))
                require(expected.pop(key, None) == payload, "Captured material source debit missing or duplicated")
            elapsed = duration(case["admission_usec"][index], "complete compact admission")
            stages = case["admission_stages"][index]
            require(tuple(row["operation"] for row in stages) == ADMISSION and
                    all(row["accepted"] is True and digest_value(row["transaction"]) == tx for row in stages),
                    "Actual admission stage order, result or transaction differs")
            measured = 0
            for row in stages:
                measured += duration(row["duration_usec"], row["operation"])
                admission_stages[row["operation"]].append(row["duration_usec"])
            require(measured <= elapsed + 2, "Nested admission timings exceed complete admission")
            admission_remainder.append(max(0, elapsed - measured))
        require(expected == installed["full"] == final["full"] and len({key[0] for key in expected}) == 16,
                "Retained ordinary coherent inventory changed")
        require(case["native_tick_before"] == next(iter(admitted.values()))["source"]["tick"] and
                case["final"]["tick"] == case["native_tick_before"] + completed,
                "Measured admission or final native frontier differs")
        samples = case["rows"]
        require(len(samples) == case["completed_intervals"] == completed, "Incomplete measured owner sequence")
        contacts = {"compact": 0, "full": 0, "terrain": 0}
        loaded, all_loaded, gaps, advance_remainder, completion_remainder = [], [], [], [], []
        previous_compact, previous_backend = population, 16 + population
        for index, row in enumerate(samples, 1):
            require(row.get("accepted") is True and row["segments"] == segments and
                    row["native_tick"] == case["native_tick_before"] + index and
                    row["physics_step"] == case["physics_step_before"] + index * segments,
                    "Measured completed time skipped, repeated or split across clocks")
            for key in STAGES + NESTED + ("total_owner_sequence_usec", "independent_observation_usec"):
                duration(row[key], key)
            disjoint = sum(row[key] for key in STAGES)
            mechanical = row["rapier_space_step_usec"] + row["query_flush_usec"] + row["pose_publication_usec"]
            require(disjoint <= row["total_owner_sequence_usec"] + 2 and mechanical <= row["advance_usec"] + 2 and
                    row["native_owner_tick_usec"] <= row["complete_native_boundary_usec"] + 2,
                    "Containing and contained timing scopes are inconsistent")
            gaps.append(max(0, row["total_owner_sequence_usec"] - disjoint))
            advance_remainder.append(max(0, row["advance_usec"] - mechanical))
            completion_remainder.append(max(0, row["complete_native_boundary_usec"] - row["native_owner_tick_usec"]))
            require(counts(row["complete_material_counts"]) == initial["complete"], "Measured interval lost material")
            require(row["compact_active_at_entry"] == previous_compact and row["backend_active_at_entry"] == previous_backend,
                    "Loaded interval attribution does not use the actual prior completed population")
            current_compact = integer(row["compact_active_at_end"], "active compact population", 0, population)
            current_backend = integer(row["backend_active_at_end"], "active backend population", 0, 16 + population)
            if previous_compact > 0:
                loaded.append(row)
            if previous_backend > 0:
                all_loaded.append(row)
            previous_compact, previous_backend = current_compact, current_backend
            physical = {digest_value(p["resource_id"]): p for p in row["actual_physical"]}
            observations = row["compact_observations"]
            require(len(physical) == len(row["actual_physical"]) == len(observations) == population and
                    set(physical) == set(actual), "Actual completed compact cohort missing or duplicated")
            observed_full = {digest_value(r) for r in row["full_resources"]}
            terrain = {digest_value(r) for r in row["terrain_resources"]}
            require(observed_full == full and len(row["full_resources"]) == 16 and terrain and
                    len(terrain) == len(row["terrain_resources"]) and
                    not (set(physical) | full).intersection(terrain), "Actual contact-owner identities changed")
            seen, active = set(), 0
            for observation in observations:
                tx = digest_value(observation["transaction"])
                require(tx in admitted and tx not in seen, "Unknown or duplicated compact observation")
                seen.add(tx)
                item = admitted[tx]
                require(digest_value(observation["resource_id"]) == item["resource"] and
                        digest_value(observation["destination_generation"]) == item["generation"] and
                        digest_value(observation["completed_tick"]) == row["native_tick"] - 1 and
                        digest_value(observation["physics_step"]) == row["physics_step"] and
                        type(observation["sleeping"]) is bool, "Compact cohort mixes resources or completed frontiers")
                current = physical[item["resource"]]
                raw_physical(current, item["source"]["capture"], item["resource"], item["source"]["space"],
                             vector(observation["pose"], 6, "actual compact pose"))
                require(current["sleeping"] == observation["sleeping"], "Independent backend sleep readback disagrees")
                active += int(not observation["sleeping"])
                for target in current["contacts"]:
                    target = digest_value(target)
                    require(target != item["resource"] and target in set(physical) | full | terrain,
                            "Contact refers to an unobserved or self resource")
                    contacts["compact"] += int(target in physical)
                    contacts["full"] += int(target in full)
                    contacts["terrain"] += int(target in terrain)
            require(active == current_compact, "Actual awake compact population disagrees with loaded attribution")
        require(contacts == case["contact_samples"] and
                (layout != "contact" or all(count > 0 for count in contacts.values())),
                "Declared contact-rich workload lacks actual multiscale contact")
        retirement = case["whole_owner_retirement"]["m5_micro_resource_retirement"]
        receipts = retirement["resources"]
        require(retirement["all_bodies_freed"] is True and case["helper_resources_retired"] is True and
                len(receipts) == population and
                {digest_value(r["resource_id"]) for r in receipts} == set(actual) and
                all(r["body_freed"] is True and r["natural_material_retirement"] is False and
                    digest_value(r["completed_tick"]) == case["native_tick_before"] + completed for r in receipts),
                "Actual final resource retirement missing, duplicated or relabelled")
        stages = {key: timing([row[key] for row in samples], "Disjoint observed owner stage: " + key) for key in STAGES}
        nested = {key: timing([row[key] for row in samples],
                    "Command age, not additive work" if key == "command_latency_usec"
                    else "Nested diagnostic; never add to its containing owner stage: " + key) for key in NESTED}
        results.append({"case_id": case["case_id"], "population": population, "segments": segments, "layout": layout,
            "full_bodies": 16, "completed_native_intervals": completed, "complete_custody": "PASS_EXACT_PARTITION",
            "actual_contact_samples": contacts, "admission": timing(case["admission_usec"], "Complete synchronous compact admission"),
            "admission_native_stages": {key: timing(values, "Sequential native bridge operation inside admission: " + key)
                                        for key, values in admission_stages.items()},
            "admission_unattributed_main": timing(admission_remainder, "Admission remainder; helper geometry, application orchestration and observation"),
            "owner_sequence": timing([row["total_owner_sequence_usec"] for row in samples], "Complete admitted owner sequence; independent observer excluded"),
            "disjoint_owner_stages": stages, "nested_diagnostics": nested,
            "advance_remainder": timing(advance_remainder, "Advance excluding measured Rapier step, query flush and pose publication; includes native cohort work"),
            "completion_remainder": timing(completion_remainder, "Completion excluding native timer; includes owner coordination and compact observations"),
            "unattributed_owner_gap": timing(gaps, "Loop and timer overhead outside named disjoint scopes"),
            "observer": timing([row["independent_observation_usec"] for row in samples], "Independent complete census and actual physical evidence after owner sequence"),
            "compact_loaded_intervals": len(loaded), "backend_loaded_intervals": len(all_loaded),
            "compact_loaded_owner": timing([row["total_owner_sequence_usec"] for row in loaded], "Owner interval with active compact population at entry") if loaded else None,
            "loaded_disjoint_stages": {key: timing([row[key] for row in loaded], "Loaded disjoint owner stage: " + key) for key in STAGES} if loaded else {}})
    return {"schema": "cybersand.m5.renaissance.compact-cost-scopes.v1", "ok": True, "cases": results,
            "nested_scope_tolerance_usec": 2, "source_comparison": "Requires identical harness and independently attributed earlier source; no speedup inferred",
            "rendering": "NOT_MEASURED", "cross_thread_queue": "NOT_PRESENT_IN_THIS_CONTROL",
            "allocation_and_process_rss": "NOT_MEASURED", "owner_hardware_acceptance": "NOT_ESTABLISHED",
            "source_runtime_custody": "EXTERNAL_MANIFEST_REQUIRED", "disposition": "EXPERIMENTAL_DRAFT_HOLD"}


def adverse(report):
    mutations = {
        "lost_material": lambda r: r["records"][0]["final"]["micro_slots"][0]["inventory"].pop(),
        "duplicated_resource": lambda r: r["records"][0]["rows"][0]["actual_physical"][1].update(
            resource_id=r["records"][0]["rows"][0]["actual_physical"][0]["resource_id"]),
        "missing_cohort": lambda r: r["records"][0]["rows"][0]["compact_observations"].pop(),
        "stale_frontier": lambda r: r["records"][0]["rows"][0].update(native_tick=1),
        "invented_contact": lambda r: r["records"][0]["rows"][0]["actual_physical"][0]["contacts"].append("999999999"),
        "wrong_orientation": lambda r: r["records"][0]["rows"][0]["actual_physical"][0]["pose"].__setitem__(2,0.125),
        "nonprincipal_backend_orientation": lambda r: r["records"][0]["rows"][0]["actual_physical"][0]["pose"].__setitem__(2,7.0),
        "nonfinite_orientation": lambda r: r["records"][0]["rows"][0]["actual_physical"][0]["pose"].__setitem__(2,float("nan")),
        "nested_double_count": lambda r: r["records"][0]["rows"][0].update(
            rapier_space_step_usec=r["records"][0]["rows"][0]["advance_usec"]+10),
        "disjoint_double_count": lambda r: r["records"][0]["rows"][0].update(
            population_before_usec=r["records"][0]["rows"][0]["total_owner_sequence_usec"]+10),
        "negative_duration": lambda r: r["records"][0]["rows"][0].update(begin_usec=-1),
        "missing_admission_stage": lambda r: r["records"][0]["admission_stages"][0].pop(),
        "changed_transaction": lambda r: r["records"][0]["admission_stages"][0][0].update(transaction="999999"),
        "invented_population": lambda r: r["records"][0].update(population=128),
        "invented_active_count": lambda r: r["records"][0]["rows"][0].update(compact_active_at_end=128),
        "missing_retirement": lambda r: r["records"][0]["whole_owner_retirement"]["m5_micro_resource_retirement"]["resources"].pop(),
    }
    rejected = []
    for name, mutate in mutations.items():
        value = copy.deepcopy(report)
        mutate(value)
        try:
            reduce_report(value)
        except (ValueError, KeyError, TypeError, IndexError):
            rejected.append(name)
        else:
            raise ValueError("Adverse compact timing control accepted: " + name)
    return rejected
