#!/usr/bin/env python3
"""Independently reduce exact native Step and BOTH material-history tapes.

v1 observations lacking the per-Step image tape remain adverse evidence. The
literal arm of a single-process test shares candidate resource allocation; it
is not frozen B. Original botanical seed32 ticks is not Mature qualification.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
from collections import Counter
from read_mature_phases import digest, require, strict_json

ENGINE = "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
WORKER = "03481a9e2a1cf2f8cf7c451b8912dd16409aaeb83edbec4d2ce6f3e8031ac4e7"
STEP = "3bf92bdc00692c30e3bf7dec29ecb90b6adb942e8be50c4c981b8ced471175f5"
POPULATIONS = ("empty", "sparse", "water", "dense_mixed", "original_botanical_seed")
ORDER = (False, True, True, False)
IMAGES = ("image_sha256", "current_sha256", "previous_sha256")
WORK = ("visited_cells", "scheduled_jobs", "eligible_blocks", "moves")
TIMERS = ("native_ms", "worker_step_ms", "snapshot_copy_ms", "render_exchange_ms", "snapshot_publication_ms", "hard_surface_packet_ms")
SOURCES = ("scripts/main.gd", "scripts/exact_material_upload.gd", "scripts/palette_material_domain_certificate.gd",
           "scripts/vapour_source_certificate.gd", "scripts/emission_presentation_reuse.gd", "scripts/simulation_worker.gd",
           "tests/test_workbench_step_material_completion.gd", "tests/probe_graphical_fixed_steps_006c.gd")
PROBES = {1:"8c3f898bdf281fe3bac0bfc4560f9c4f55ff641fee525d00ba985720da195a66",
          2:"874cbdd8f7c2141c64d43ca399f09fc4997320b351fba2b8c16c6921c3739107"}
PRODUCTION = {
    "B":("dac4662748d63901a17630e69a2068789861598c8670af96e81f0d03dbcd98e0", "absent",
         "c65afd6cdcf15072ea866bb8cbf0c07a364387fcce45fd9a401fb79416c67ace",
         "d67e3ede4e8c27e831ef59c4347cefcb024037577ee45d2a3168d650d30c38a2", "absent"),
    "C":("6b29725318f728fb3cba3967064deae71bc6c6b9cd87c7894ff1874da38b214d",
         "8ac0d79371b00aa64d0d41e80698c4845d6582e423d2dbc4e72cdfe6844a06aa",
         "29feb0d05a230242d1f9cc95ffff1cfe652d6ed4dc9be620958802dfee30cf3b",
         "e201d6d0615c7fd7281cf55f97d213af017d8c5139fbf1715e40b15b3f68dde0",
         "bfdf3a02c144c9bc8c3f93b070aa84733068614fb15ded2203dd08cfa946cc20")}
FLAGS = ("CYBERSAND_EXACT_MATERIAL_UPLOAD", "CYBERSAND_EXPERIMENTAL_EMISSION_REUSE", "CYBERSAND_VAPOUR_NATIVE_SCAN")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def number(value):
    require(type(value) in (int, float) and math.isfinite(value) and value >= 0, "nonfinite/negative measurement")
    return value


def stats(values, unit="ms"):
    require(values, "empty measured distribution")
    data = sorted(number(value) for value in values)
    return {"n": len(data), "unit": unit, "mean": statistics.fmean(data), "p50": statistics.median(data),
            "p95": data[math.ceil(len(data)*.95)-1], "p99": data[math.ceil(len(data)*.99)-1], "worst": data[-1],
            "sum": math.fsum(data), "quantiles": "p50 median; p95/p99 nearest rank"}


def image_state(state):
    require(all(isinstance(state.get(k), str) and re.fullmatch(r"[0-9a-f]{64}", state[k]) for k in IMAGES),
            "complete exact both-history image identities required")
    require(state["image_sha256"] == state["current_sha256"] and state.get("step_pending") is False and
            state["generation"] == state["uploaded_generation"] and
            state["simulation_revision"] == state["render_revision"] == state["uploaded_revision"] and
            state["uploaded_serial"] == state["render_serial"],
            "acknowledged image is not authoritative/current in the same generation")
    return [state[k] for k in IMAGES]


def compare_population(records, complete_images):
    reasons = []
    for field, reason in (("work", "UNMATCHED_NATIVE_WORK"), ("first_physical_hash", "UNMATCHED_INITIAL_PHYSICAL_HASH"),
                          ("last_physical_hash", "UNMATCHED_FINAL_PHYSICAL_HASH"), ("recipe_sha256", "UNMATCHED_RECIPE"),
                          ("images", "UNMATCHED_HISTORY")):
        if any(record[field] != records[0][field] for record in records): reasons.append(reason)
    if not complete_images: reasons.append("MISSING_PER_STEP_IMAGE_TAPE")
    return reasons


def source_process(value, source, process_path):
    require(value.get("engine", {}).get("hash") == ENGINE and value.get("platform") == "Linux", "actual pinned Linux Godot required")
    require(value.get("original_acceptance") is False and value.get("physical_gpu_acceptance") is False, "invalid expanded acceptance claim")
    hashes = value["source_hashes"].copy()
    canonical = "res://"+SOURCES[-1]
    external = set(hashes)-{"res://"+p for p in SOURCES}
    if external:
        require(len(external) == 1 and canonical not in hashes and value.get("source_arm") == "B",
                "unrecognized external observer identity")
        original_key = external.pop()
        require(Path(original_key).is_absolute() and Path(original_key).name == Path(SOURCES[-1]).name,
                "unrecognized external observer path")
        hashes[canonical] = hashes.pop(original_key)
    require(set(hashes) == {"res://"+p for p in SOURCES}, "complete executed source hash set required")
    version = 2 if value.get("schema") == "cybersand.006c.graphical-fixed-steps.v2" else 1
    require(hashes[canonical] == PROBES[version], "unknown executed observer source")
    for relative, expected in zip(SOURCES[:5], PRODUCTION[value.get("source_arm") or "C"]):
        require(hashes["res://"+relative] == expected, "unknown production source: "+relative)
    require(hashes["res://scripts/simulation_worker.gd"] == WORKER and
            hashes["res://tests/test_workbench_step_material_completion.gd"] == STEP, "original worker/Step fixture changed")
    for relative in SOURCES:
        expected, path = hashes["res://"+relative], source/"godot"/relative
        if expected == "absent":
            require(value.get("source_arm") == "B" and relative in
                    ("scripts/exact_material_upload.gd", "scripts/emission_presentation_reuse.gd") and not path.exists(), "unexpected absent source")
        else:
            require(path.is_file() and not path.is_symlink() and sha(path) == expected, "executed source differs: "+relative)
    process = strict_json(process_path.read_bytes()); log = process_path.with_name("process.log")
    require(process.get("returncode") == 0 and process.get("engine_errors") == process.get("script_errors") == 0
            and process.get("physical_gpu") is False and process.get("log_sha256") == sha(log), "natural graphical process/log custody failed")
    rows = [strict_json(line.removeprefix("GRAPHICAL_FIXED_STEPS_006C ")) for line in log.read_text().splitlines()
            if line.startswith("GRAPHICAL_FIXED_STEPS_006C ")]
    require(len(rows) == 1 and rows[0].get("checks") == value.get("checks") and rows[0].get("failures") == []
            and rows[0].get("steps") == len(value["rows"]) and rows[0].get("blocks") == len(value["blocks"]), "actual terminal/population differs")
    return {"seconds":process["seconds"], "log_sha256":sha(log), "process_receipt_sha256":sha(process_path), "source_hashes":hashes,
            "runtime_scope":"Pinned engine self-identity and unchanged original worker verified here; compiled native binary custody is in the mission runtime manifest."}


def resources(before, after, units):
    keys = ("user_cpu_ticks", "system_cpu_ticks", "resident_pages", "virtual_bytes")
    require(all(type(value.get(key)) is int and value[key] >= 0 for value in (before,after) for key in keys),
            "complete nonnegative actual process accounting required")
    require(all(after[k] >= before[k] for k in keys[:2]), "process CPU counters decreased")
    return {"process_cpu_ms":sum(after[k]-before[k] for k in keys[:2])*1000/units["CLK_TCK"],
            "resident_after_bytes":after["resident_pages"]*units["PAGE_SIZE"],
            "virtual_after_bytes":after["virtual_bytes"]}


def readback(root, entry, expected, population, seen):
    name = entry.get("file")
    require(isinstance(name, str) and Path(name).name == name and ":" not in name and name not in seen, "unsafe/duplicate raw frame")
    path = root/name; extent = [2048,1024] if population == "original_botanical_seed" else [512,512]
    require(path.is_file() and not path.is_symlink() and entry.get("size") == extent and entry.get("logical_format") in (2,3), "missing/wrong raw texture")
    channels = 1 if entry["logical_format"] == 2 else 2
    require(path.stat().st_size == entry.get("bytes") == extent[0]*extent[1]*channels and
            sha(path) == entry.get("sha256") == expected, "actual GPU history differs from authoritative bytes")
    seen.add(name)


def block_record(block, rows, version, units=None):
    first, last = block["first"], block["last"]
    images = [image_state(first)]; final = image_state(last)
    require(block.get("steps") == 32 and first["tick"] == 0 and last["tick"] == 32 and
            last["step_serial"]-first["step_serial"] == 32 and first["generation"] == last["generation"], "fixed native work/ACK count differs")
    require(re.fullmatch(r"[0-9a-f]{64}", block.get("recipe_sha256", "")), "missing authored recipe identity")
    for label in ("first", "last"):
        state, fence, boundary = block[label], block[label+"_physical"], block[label+"_boundary"]
        require(re.fullmatch(r"[0-9a-f]{16}", fence.get("physical_hash", "")), "missing original native64-bit physical identity")
        require(fence["completed_tick"] == state["tick"] == boundary["tick"] and
                fence["world_generation"] == state["generation"] == boundary["generation"] and
                fence["mutation_generation"] == state["simulation_revision"] == boundary["revision"], "physical fence does not name the observed state")
    require(len(rows) == 32 and [r["index"] for r in rows] == list(range(32)), "missing/duplicated/reordered Steps")
    work, timers, frames = [], [], []
    for index, row in enumerate(rows):
        before, after = row["before"], row["after"]
        require(before["tick"] == index and after["tick"] == index+1 and
                before["generation"] == after["generation"] == first["generation"] and
                before.get("image_current") is True and after.get("image_current") is True and
                after["uploaded_serial"] == after["render_serial"], "Step/image generation or exact tick contract failed")
        require(all(type(after[k]) is int and after[k] >= 0 for k in WORK), "invalid native counters")
        work.append({**{k:after[k] for k in WORK}, "tick":after["tick"],
                     "revision_delta":after["revision"]-first["simulation_revision"],
                     "render_serial_delta":after["render_serial"]-first["render_serial"]})
        requested, observed = row["requested_usec"], row["observed_usec"]
        begin, end, handoff = (after[k] for k in ("native_started_usec", "native_completed_usec", "worker_handoff_usec"))
        require(all(type(x) is int for x in (requested, observed, begin, end, handoff)) and
                before["time_usec"] <= requested <= begin <= end <= handoff <= observed <= after["time_usec"] and
                row["elapsed_usec"] == observed-requested > 0, "timing boundaries are unordered/inconsistent")
        timers.append({"acknowledgement_ms":row["elapsed_usec"]/1000, "request_to_native_start_ms":(begin-requested)/1000,
            "native_call_wall_ms":(end-begin)/1000, "native_end_to_worker_handoff_ms":(handoff-end)/1000,
            "worker_handoff_to_observation_ms":(observed-handoff)/1000,
            "native_end_to_observation_ms":(observed-end)/1000,
            "outside_native_bracket_ms":(row["elapsed_usec"]-(end-begin))/1000,
            **{key:number(after[key]) for key in TIMERS}, "memory_static_bytes":number(after["memory_static_bytes"])})
        if units:
            timers[-1].update(resources(before["process_resources"], after["process_resources"], units))
        require(row.get("frames"), "actual acknowledgement frames missing")
        previous = requested
        for frame in row["frames"]:
            require(frame["interval_usec"] == frame["time_usec"]-previous > 0 and frame["time_usec"] <= observed, "actual frame tape inconsistent")
            for key in ("last_main_process_usec", "last_material_consume_usec", "last_shader_update_usec"): number(frame[key])
            previous = frame["time_usec"]; frames.append(frame)
        require(after["process_frame"]-before["process_frame"] == len(row["frames"]), "process frame population differs")
        if version == 2:
            acknowledged = row.get("acknowledged_images")
            require(isinstance(acknowledged, dict), "missing complete per-Step image history tape")
            images.append(image_state(acknowledged))
            require(acknowledged["tick"] == after["tick"] and acknowledged["generation"] == after["generation"] and
                    acknowledged["simulation_revision"] == after["revision"] and acknowledged["step_serial"] == first["step_serial"]+index+1
                    and acknowledged["render_serial"] == after["render_serial"] == acknowledged["uploaded_serial"]
                    and acknowledged["time_usec"] >= observed, "image witness does not belong to the exact acknowledged Step")
    if version == 2: require(images[-1] == final, "last image differs from final acknowledged history")
    images.append(final)
    result = {"work":work, "images":images, "timers":timers, "frames":frames, "recipe_sha256":block["recipe_sha256"],
            "first_physical_hash":block["first_physical"]["physical_hash"], "last_physical_hash":block["last_physical"]["physical_hash"],
            "emission_reasons":dict(Counter(row["after"]["publication"].get("emission_reuse", {}).get("reason", "original_B_without_helper") for row in rows))}
    if units:
        result["block_resources"] = resources(block["first_boundary"]["process_resources"], block["last_boundary"]["process_resources"], units)
    return result


def reduce(value, raw_root, units=None):
    schemas = {"cybersand.006c.graphical-fixed-steps.v1":1, "cybersand.006c.graphical-fixed-steps.v2":2}
    require(value.get("schema") in schemas and value.get("failures") == [] and type(value.get("checks")) is int and value["checks"] > 0, "unknown/failed fixed-Step source")
    version, arm = schemas[value["schema"]], value.get("source_arm", "")
    require(arm in ("", "B", "C") and value.get("steps_per_block") == 32 and
            value.get("order") == ["literal", "candidate", "candidate", "literal"], "unregistered source arm/order")
    order = ORDER if not arm else (arm == "C",)
    expected = [(p,i,c) for p in POPULATIONS for i,c in enumerate(order)]
    require([(b.get("population"),b.get("ordinal"),b.get("candidate")) for b in value["blocks"]] == expected, "complete ordered five-population block set required")
    require([(r.get("population"),r.get("ordinal"),r.get("candidate"),r.get("index")) for r in value["rows"]] ==
            [(p,i,c,j) for p,i,c in expected for j in range(32)], "complete ordered exact native Step set required")
    result = {"schema":"cybersand.006c.fixed-step-independent-replay.v1", "source_arm":arm, "native_steps":len(value["rows"]),
        "blocks":len(value["blocks"]), "populations":{}, "original_mature_acceptance":False, "physical_gpu_acceptance":False,
        "scope":("Untouched production B or integrated C in a fresh process; original botanical seed32ticks, not Mature." if arm else
                 "Controlled integrated Main literal/candidate share resource allocation; original botanical seed32ticks, not Mature."),
        "native_hash_scope":"Original owner-provided64-bit physical endpoints, not reconstructed complete state bytes.",
        "timing_scope":"Acknowledgement and native/worker timestamp partitions are wall intervals including waits/descheduling. Native pacing and GPU execution remain unmeasured.",
        "timer_warning":"Reported worker/snapshot timers and displayed aggregate timing partitions may overlap. The disjoint partition is request-to-native-start + native-call-wall + native-end-to-observation; the latter also equals end-to-handoff + handoff-to-observation. Do not sum aggregates or call submission GPU execution.",
        "memory_scope":("Actual process CPU ticks/RSS pages and Godot tracked static allocations including observer." if units else
                        "Godot tracked static allocations including observer; process CPU/RSS absent."),
        "cpu_scope":"Per-Step CPU includes boundary sampling; block CPU includes between-Step image digests. Both exclude endpoint GPU readbacks. All software-renderer threads count.",
        "image_timing_scope":"v2 CPU digests after the stop timestamp and block GPU readbacks outside measured intervals can perturb subsequent cadence."}
    result["camera_scope"] = "Common source protocol sets camera2, eight settling frames and1600x900 root; actual camera/shader uniforms are not separately receipted in this probe. The Main presentation replay records those actual identities separately."
    reasons, seen = [], set()
    for population in POPULATIONS:
        blocks = [b for b in value["blocks"] if b["population"] == population]
        population_rows = [r for r in value["rows"] if r["population"] == population]
        records = []
        for block in blocks:
            rows = [r for r in population_rows if r["ordinal"] == block["ordinal"]]
            record = block_record(block, rows, version, units)
            if version == 2:
                require(block["first"]["current_sha256"] == block["first"]["previous_sha256"], "initial both-history normalization failed")
                for position in ("first", "last"):
                    entries = block.get(position+"_readback", {})
                    require(set(entries) == {"current", "previous"}, "both actual GPU history endpoints required")
                    for slot in ("current", "previous"): readback(raw_root, entries[slot], block[position][slot+"_sha256"], population, seen)
            if not arm:
                for row in rows:
                    pub = row["after"]["publication"]
                    require(pub["material_domain"]["exact_upload_enabled"] is block["candidate"] and
                            pub["exact_material_upload"]["enabled"] is block["candidate"] and
                            row["after"]["source_scan"]["native_requested"] is block["candidate"], "actual controlled mechanisms differ from declared arm")
            else:
                for boundary in [block["first_boundary"],block["last_boundary"]]+[row["after"] for row in rows]:
                    pub = boundary["publication"]
                    require(pub["palette_material_domain_policy"] == "off" and pub["palette_material_domain_requested"] is False and
                            pub["palette_static_region_requested"] is False and pub["backend"] == "full", "original full literal palette configuration differs")
                    if arm == "C":
                        require(pub["exact_material_upload"]["enabled"] is True and pub["material_domain"]["exact_upload_enabled"] is True and
                                pub["emission_proof_requested"] is True and boundary["source_scan"]["native_requested"] is True,
                                "candidate source mechanisms not actually selected")
                    else:
                        require("exact_material_upload" not in pub and "emission_reuse" not in pub and boundary["source_scan"] == {},
                                "untouched B was replaced by a mechanism toggle")
            records.append(record)
        failures = compare_population(records, version == 2)
        reasons.extend(population+":"+item for item in failures)
        arms = {}
        for candidate in dict.fromkeys(order):
            chosen = [records[i] for i,b in enumerate(blocks) if b["candidate"] is candidate]
            measured = [row for record in chosen for row in record["timers"]]
            frames = [row for record in chosen for row in record["frames"]]
            arms["candidate" if candidate else "literal"] = {
                **{key:stats([r[key] for r in measured], "bytes" if key.endswith("bytes") else "ms") for key in measured[0]},
                "observed_frame_intervals":stats([f["interval_usec"]/1000 for f in frames]),
                **{key:stats([f[field]/1000 for f in frames]) for key,field in
                   (("observed_main_process_samples","last_main_process_usec"),("observed_material_consume_samples","last_material_consume_usec"),
                    ("observed_shader_update_samples","last_shader_update_usec"))},
                "emission_reasons":dict(sum((Counter(record["emission_reasons"]) for record in chosen),Counter()))}
            if units:
                arms["candidate" if candidate else "literal"]["block_process_cpu_ms"] = stats([r["block_resources"]["process_cpu_ms"] for r in chosen])
        tapes = [{key:record[key] for key in ("work", "images", "first_physical_hash", "last_physical_hash", "recipe_sha256")} for record in records]
        result["populations"][population] = {"status":"REFUSED" if failures else "SOURCE_ARM_ONLY" if arm else "PASS", "reasons":failures,
            "arms":arms, "comparison_tapes":tapes, "tape_sha256":[digest(tape) for tape in tapes],
            "measurement_tapes":[{k:record[k] for k in ("timers","frames","emission_reasons","block_resources") if k in record} for record in records]}
    result.update(status="REFUSED" if reasons else "SOURCE_ARM_ONLY" if arm else "PASS", refusal_reasons=reasons,
                  equal_work_graphical_qualification=not reasons and not arm and version == 2, raw_readbacks_authenticated=len(seen))
    return result


def read_tape(path, source, process):
    value = strict_json(path.read_bytes()); custody = source_process(value, source, process)
    launch_path = path.with_name("launch.json")
    units = None
    if value.get("source_arm"):
        launch = strict_json(launch_path.read_bytes()); arm = value["source_arm"]
        require(launch.get("arm") == arm and launch.get("CLK_TCK") == 100 and launch.get("PAGE_SIZE") == 4096,
                "registered source launch and actual procfs units required")
        config = launch["configuration"]
        expected_keys = {"CYBERSAND_006C_FIXED_SOURCE_ARM", "CYBERSAND_006C_FIXED_STEPS_OUTPUT",
                         "CYBERSAND_PALETTE_MATERIAL_DOMAIN", "CYBERSAND_PALETTE_STATIC_REGION_CACHE", "CYBERSAND_FOUNDATION_TIMING"}
        require(set(config) == expected_keys | (set(FLAGS) if arm == "C" else set()) and
                config["CYBERSAND_006C_FIXED_SOURCE_ARM"] == arm and config["CYBERSAND_PALETTE_MATERIAL_DOMAIN"] == "off" and
                config["CYBERSAND_PALETTE_STATIC_REGION_CACHE"] == "0" and config["CYBERSAND_FOUNDATION_TIMING"] == "1" and
                all(config.get(key) == ("1" if arm == "C" else None) for key in FLAGS), "source launch configuration changed")
        expected_source = ("cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f", "907bb921f42375afae6b2b909019b5682c7a3ecc") if arm == "B" else (
                           "79448d4c779d556b0a97a1b196e611c70b2a8a37", "72b97f6949caaed167e311a8273a68f9bec7fdcf")
        require((launch["source_commit"],launch["source_tree"]) == expected_source, "registered source commit/tree differs")
        units = {key:launch[key] for key in ("CLK_TCK","PAGE_SIZE")}
        custody.update(launch_sha256=sha(launch_path), source_commit=launch["source_commit"],source_tree=launch["source_tree"],
                       configuration=config, process_units=units)
    result = reduce(value, path.parent, units); result.update(custody=custody, raw_result_sha256=sha(path)); return result


def source_comparison(reports, session):
    require(isinstance(session, str) and session.strip(), "recorded same-host session required")
    require(len(reports) == 4 and [r.get("source_arm") for r in reports] == ["B","C","C","B"] and
            all(r.get("status") == "SOURCE_ARM_ONLY" for r in reports), "complete qualified source-separated B,C,C,B required")
    result = {"schema":"cybersand.006c.source-separated-fixed-step-comparison.v1", "same_host_session":session,
        "status":"PASS", "populations":{}, "original_mature_acceptance":False,"physical_gpu_acceptance":False,
        "native_steps":640,"blocks":20,"raw_readbacks_authenticated":sum(r["raw_readbacks_authenticated"] for r in reports),
        "host_scope":"Parent execution attests one local session in B/C/C/B order; per-process tapes alone do not encode a host identifier.",
        "visual_scope":"Equal actual native work and both material-image tapes, including actual GPU history endpoints. Authored shader TIME stays live; final framebuffer equality is not asserted.",
        "population_scope":"Empty, sparse, Water, dense mixed and first32ticks of original2048x1024 botanical seed; no Mature growth/rest/deadline claim.",
        "timing_scope":reports[0]["timing_scope"], "timer_warning":reports[0]["timer_warning"],"cpu_scope":reports[0]["cpu_scope"],
        "camera_scope":reports[0]["camera_scope"],"image_timing_scope":reports[0]["image_timing_scope"],
        "custody":[r["custody"] for r in reports]}
    for population in POPULATIONS:
        tapes = [r["populations"][population]["comparison_tapes"][0] for r in reports]
        failures = compare_population(tapes, True)
        if failures: result["status"] = "REFUSED"
        arms = {}
        for arm in ("B","C"):
            chosen = [r["populations"][population]["measurement_tapes"][0] for r in reports if r["source_arm"] == arm]
            measured = [row for record in chosen for row in record["timers"]]
            frames = [row for record in chosen for row in record["frames"]]
            arms[arm] = {**{key:stats([r[key] for r in measured],"bytes" if key.endswith("bytes") else "ms") for key in measured[0]},
                "observed_frame_intervals":stats([f["interval_usec"]/1000 for f in frames]),
                **{key:stats([f[field]/1000 for f in frames]) for key,field in
                   (("observed_main_process_samples","last_main_process_usec"),("observed_material_consume_samples","last_material_consume_usec"),
                    ("observed_shader_update_samples","last_shader_update_usec"))},
                "block_process_cpu_ms":stats([record["block_resources"]["process_cpu_ms"] for record in chosen]),
                "emission_reasons":dict(sum((Counter(record["emission_reasons"]) for record in chosen),Counter()))}
        result["populations"][population] = {"status":"REFUSED" if failures else "PASS", "reasons":failures,
            "arms":arms,"blocks":[r["populations"][population]["arms"] for r in reports],
            "work_identity":tapes[0], "source_result_hashes":[r["raw_result_sha256"] for r in reports]}
    return result


def read_source_comparison(manifest):
    directory, source = Path(manifest["data_directory"]), Path(manifest["source_archive_root"])
    launches = strict_json((directory/"launches.json").read_bytes())
    require(launches.get("schema") == "cybersand.006c.fixed-source-launches.v1" and launches.get("order") == ["B","C","C","B"]
            and len(launches["arms"]) == 4, "complete registered source launcher required")
    reports = []
    for index, arm in enumerate(("B","C","C","B")):
        root = directory/f"{index:02d}-{arm}"
        launch = strict_json((root/"launch.json").read_bytes())
        require(launch == launches["arms"][index] and launch.get("index") == index and launch.get("arm") == arm,
                "source launcher order/custody differs")
        reports.append(read_tape(root/"result.json", source/arm, root/"process/process.json"))
    result = source_comparison(reports, manifest["same_host_session"])
    result["launches_sha256"] = sha(directory/"launches.json")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path); parser.add_argument("--source-root", type=Path); parser.add_argument("--process", type=Path)
    parser.add_argument("--source-comparison", type=Path, help="Manifest with data_directory, source_archive_root and same_host_session; all raw tapes are re-read")
    parser.add_argument("--output", type=Path, required=True); args = parser.parse_args()
    try:
        if args.source_comparison:
            manifest = strict_json(args.source_comparison.read_bytes())
            result = read_source_comparison(manifest)
        else:
            require(args.input and args.source_root and args.process, "input/source/process custody required")
            result = read_tape(args.input.resolve(), args.source_root.resolve(), args.process.resolve())
    except (ValueError, KeyError, OSError, TypeError) as error:
        result = {"schema":"cybersand.006c.fixed-step-independent-replay.v1", "status":"INVALID", "errors":[type(error).__name__+": "+str(error)], "equal_work_graphical_qualification":False}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False)+"\n")
    print(json.dumps({key:result[key] for key in ("status","native_steps","refusal_reasons","errors") if key in result}))
    return 0 if result["status"] in ("PASS","SOURCE_ARM_ONLY") else 1


if __name__ == "__main__":
    raise SystemExit(main())
