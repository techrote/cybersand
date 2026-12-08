"""Pure bounded reader for the external within-L warm ABBA diagnostic.

No engine, staging, scene mutation, process launch, or admission decision.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics

SOURCE = "b2ae3e736af64d8ebd15cc787e6caa892f03d7dc"
TREE = "2bc3fd9af802035f48fe9fac1cdc6da79c2cce90"
NATIVE = "659b414a156a330d450c6f32235cb8c8e45afc90fd31ea37c4ff600c1e958b66"
PALETTE = "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"
SHADERS = {PALETTE,
    "eba0fa886aaa011824cb8d9500fe9b3222ce5352a3a18e32a732253a91525268",
    "2e433cf2c00fca95878a404ea7e1f032ca93e72bbe03b1e6b14bbca2d2f829a2"}
FOOTER = "VAPOUR_ELISION_ABBA_RESULT "
PROFILES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
LIMIT = 4 * 1024 * 1024


class Invalid(ValueError):
    pass


def require(condition, label):
    if not condition:
        raise Invalid(label)


def integer(value, label, minimum=0):
    require(type(value) is int and value >= minimum, label)
    return value


def identity64(value, label):
    """GDScript int represents ObjectID/RID bits as a signed 64-bit value."""
    require(type(value) is int and -(1 << 63) <= value < (1 << 63) and value != 0, label)
    return value


def strict_json(raw):
    require(len(raw) <= LIMIT, "bounded JSON input")
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, "duplicate JSON key")
            result[key] = value
        return result
    def constant(value):
        raise Invalid("nonfinite JSON number: " + value)
    decoded = json.loads(raw, object_pairs_hook=pairs, parse_constant=constant)
    def walk(value):
        if type(value) is float:
            require(math.isfinite(value), "nonfinite decoded JSON number")
        elif isinstance(value, dict):
            for item in value.values(): walk(item)
        elif isinstance(value, list):
            for item in value: walk(item)
    walk(decoded)
    return decoded


def finite(value):
    require(type(value) in (int, float) and math.isfinite(value), "finite numeric value")
    return value


def environment(env):
    require(env["platform"] == env["display"] == "Windows", "graphical Windows")
    require(env["driver"] in ("opengl3", "opengl3_angle") and bool(env["adapter"]), "recorded compatibility renderer")
    require(env["window_size"] == [1600, 900], "fixed viewport")
    require(env["max_fps"] == 0 and env["physics_ticks"] == 60 and env["native_workers"] == 1, "original pacing/worker controls")
    require(type(env["vsync_mode"]) is int and env["vsync_mode"] in range(4), "recorded VSync control")
    require(set(env["profiles"]) == set(PROFILES), "seven child profiles")
    require(all(isinstance(env["profiles"][k], str) and env["profiles"][k] for k in PROFILES), "profile paths present")


def material(control):
    require(type(control["cache_requested"]) is bool and type(control["cache_active"]) is bool, "typed cache control")
    integer(control["cache_contract"], "cache contract")
    require(control["palette_source_sha256"] == PALETTE and control["shader_code_sha256"] in SHADERS, "unchanged known palette")
    require(control["material_lut_matches"] is True and control["material_program_matches"] is True, "owned LUT bindings")
    require(control["world_extent"] == [2048, 1024] and control["render_channels"] == 2, "original render extent/channels")
    require(len(control["view_size"]) == 2 and all(type(v) is int and v > 0 for v in control["view_size"]), "recorded view dimensions")


def row_context(row, cohort):
    require(row["context_valid"] is True and row["classification"] != "UNKNOWN", "known raw context")
    for key in ("processing", "can_process", "world_visible", "paused", "certified", "sources_absent", "texture_matches", "plane_matches", "palette_accepted", "palette_matches", "palette_code_matches", "enabled"):
        require(row[key] is True, "raw true: " + key)
    for key in ("actual_submission", "simulation_failed", "worker_failed", "poisoned"):
        require(row[key] is False, "raw false: " + key)
    generation = integer(cohort["generation"], "cohort generation", 1)
    for key in ("expected_installed_generation", "last_uploaded_world_generation", "snapshot_render_world_generation", "native_generation", "uploaded_generation"):
        require(integer(row[key], key, 1) == generation, "generation binding: " + key)
    tick = integer(row["tick"], "native tick")
    require(integer(row["snapshot_tick"], "snapshot tick") == tick, "snapshot/native tick binding")
    require(integer(row["uploaded_tick"], "uploaded tick") <= tick, "uploaded tick bounded")
    require(integer(row["upload_record_serial"], "upload serial", 1) == integer(row["uploaded_render_serial"], "Main upload serial", 1), "upload serial binding")
    integer(row["upload_completed_usec"], "actual upload timestamp", 1)
    require(row["upload_record_event"] == "texture_upload", "actual upload event")
    require(row["extent"] == row["image_extent"] == [2048, 1024], "exact original world and CPU image")
    require(row["format"] == 3 and row["channels"] == 2 and row["mode"] == "full", "RG8/full publication")
    for key in ("format", "channels", "active", "viewport_count", "material_count"):
        integer(row[key], "typed " + key)
    integer(row["latest"], "typed latest target", -1)
    integer(row["vapour_frame"], "typed trail frame", -1)
    require(row["active"] == 0 and row["viewport_count"] == row["material_count"] == 2, "no active lease and two consumers")
    require(len(row["trails"]) == 2, "two raw trail records")
    for trail in row["trails"]:
        identity64(trail["viewport_id"], "owned viewport identity")
        identity64(trail["material_id"], "owned trail material identity")
        require(trail["world_texture_matches"] is True and trail["update_mode"] in (0, 1), "owned trail binding/mode")
    for key in ("process_frame", "rendered_frame"):
        integer(row[key], key, 1)
    for key in ("proof_id", "texture_id", "previous_texture_id", "plane_id", "texture_rid", "previous_texture_rid", "host_id", "worker_id"):
        identity64(row[key], "signed nonzero identity: " + key)
    require(row["host_id"] == cohort["host_id"] and row["worker_id"] == cohort["worker_id"], "fresh lifetime binding")
    require(row["cache_requested"] == cohort["material_before"]["cache_requested"] and row["cache_active"] == cohort["material_before"]["cache_active"] and row["cache_contract"] == cohort["material_before"]["cache_contract"], "stable cache binding")
    require(type(row["cache_requested"]) is bool and type(row["cache_active"]) is bool, "typed cache flags")
    integer(row["cache_contract"], "typed cache contract")
    for key in ("decision_calls", "super_true", "super_false", "forced_false"):
        integer(row[key], key)
    finite(row["actual_strength"])


def eligible(row):
    require(row["eligible"] is True and row["classification"] == "ELIGIBLE_RAW_STATE", "stock raw eligibility")
    require(row["history_possible"] is False and row["latest"] == row["vapour_frame"] == -1 and row["actual_strength"] == 0, "never-seeded stock history")
    require(all(t["update_mode"] == 0 for t in row["trails"]), "stock disables both targets")


def arm_row(row, cohort, initial=False):
    row_context(row, cohort)
    if initial:
        require(row["armed"] is False and row["force_false"] is False, "no early diagnostic selection")
        require(all(row[k] == 0 for k in ("decision_calls", "super_true", "super_false", "forced_false")), "unarmed counters")
        eligible(row)
        return
    require(row["armed"] is True and row["decision_calls"] > 0 and row["super_true"] == row["decision_calls"] and row["super_false"] == 0, "actual super true on reached calls")
    if cohort["arm"] == "A":
        require(row["force_false"] is True and row["forced_false"] == row["decision_calls"], "A decision-only forcing")
        require(row["history_possible"] is True and row["latest"] in (0, 1) and row["actual_strength"] == 1 and row["vapour_frame"] >= 0, "A ordinary sticky trail")
        require(row["eligible"] is False and row["classification"] == "INELIGIBLE_RAW_STATE", "A raw history distinguishes stock")
    else:
        require(row["force_false"] is False and row["forced_false"] == 0, "B returns stock")
        eligible(row)


def validate(data, process, log, expected_observer_sha):
    require(len(log) <= LIMIT, "bounded retained log")
    require(hashlib.sha256(log).hexdigest() == process["log_sha256"], "original log authentication")
    require(process["status"] == "passed" and process["natural_completion"] is True and process["returncode"] == 0, "original natural successful process required")
    require(process["timeout_seconds"] == 1200 and process["requires_display"] is True, "original 1200s/display guard")
    for key in ("timeout_kind", "diagnostic_error", "launch_error", "capture_error"):
        require(not process.get(key), "original process error: " + key)
    require(not process.get("skip_messages"), "no skip credit")
    command = process["command"]
    require(isinstance(command, list) and "res://tests/test_vapour_elision_abba_render.gd" in command and "--headless" not in command, "actual diagnostic graphical command")
    lines = log.decode("utf-8", errors="strict").splitlines()
    footers = [line[len(FOOTER):] for line in lines if line.startswith(FOOTER)]
    require(len(footers) == 1 and strict_json(footers[0]) == data, "one exact own terminal footer")
    require(not any(line.startswith("MEGAFLORA_PERFORMANCE_APP_RESULT ") for line in lines), "no original Mature footer")
    require(data["schema"] == "cybersand.vapour.elision-abba.v1" and data["source"] == SOURCE and data["tree"] == TREE and data["native_sha256"] == NATIVE, "exact L identity")
    require(data["observer_sha256"] == expected_observer_sha and len(expected_observer_sha) == 64, "reviewed sole overlay identity")
    require(data["source_identity"]["source_sha"] == SOURCE and data["source_identity"]["native_sha256"] == NATIVE, "observed source/native identity")
    require(data["source_identity"]["performance_app_sha256"] == "329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40" and data["source_identity"]["performance_fixture_sha256"] == "3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864", "unchanged original recipe/Step source")
    require(data["complete"] is True and data["ok"] is True and data["phase"] == "complete" and data["failures"] == [], "complete diagnostic controls")
    require(data["original_mature_qualified"] is False and data["admission"] is False, "diagnostic scope only")
    require(data["order"] == ["A", "B", "B", "A"] and len(data["cohorts"]) == 4, "four fresh ABBA cohorts")
    environment(data["environment"])
    hosts, workers, arm_intervals, controls = set(), set(), {"A": [], "B": []}, None
    for index, cohort in enumerate(data["cohorts"]):
        require(cohort["index"] == index and cohort["arm"] == data["order"][index], "ABBA cohort order")
        for key, seen in (("host_id", hosts), ("worker_id", workers)):
            value = identity64(cohort[key], "fresh signed nonzero " + key)
            require(value not in seen, "distinct fresh " + key)
            seen.add(value)
        require(cohort["complete"] is True and cohort["natural_host_retirement"] is True and cohort["controller_references_released"] is True and cohort.get("pending") == {}, "completed retired lifetime")
        require(cohort["environment_before"] == cohort["environment_after"] == data["environment"], "same warm process/profile/pacing controls")
        material(cohort["material_before"])
        require(cohort["material_before"] == cohort["material_after"], "unchanged within-cohort material/cache controls")
        if controls is None:
            controls = cohort["material_before"]
        require(controls == cohort["material_before"], "same controls across A and B")
        require(len(cohort["initial"]) == 3, "three eligible unarmed initial draws")
        prior = None
        for row in cohort["initial"]:
            arm_row(row, cohort, initial=True)
            if prior:
                require(row["process_frame"] > prior["process_frame"] and row["rendered_frame"] > prior["rendered_frame"], "initial draws advance")
            prior = row
        require(len(cohort["windows"]) == 4 and len(cohort["steps"]) == 2, "fixed window/Step populations")
        for wi, (phase, count, measured) in enumerate((("warmup", 8, False), ("paused", 32, True), ("post_step_1", 8, True), ("post_step_2", 8, True))):
            window = cohort["windows"][wi]
            require(window["phase"] == phase and window["requested"] == count and window["measured"] is measured and window["complete"] is True and len(window["rows"]) == count, "complete fixed window: " + phase)
            previous = window["anchor"]
            arm_row(previous, cohort)
            require(previous["process_frame"] > prior["process_frame"] and previous["rendered_frame"] > prior["rendered_frame"], "excluded natural anchor advances")
            if wi < 2:
                require(previous["tick"] == prior["tick"], "no native work outside original Steps")
            for ri, row in enumerate(window["rows"]):
                arm_row(row, cohort)
                require(row["index"] == ri and row["tick"] == window["anchor"]["tick"], "paused row sequence/tick")
                require(row["process_frame"] > previous["process_frame"] and row["rendered_frame"] == previous["rendered_frame"] + 1, "one actual natural drawn frame")
                require(row["decision_calls"] >= previous["decision_calls"], "monotone diagnostic counters")
                if cohort["arm"] == "A":
                    require(row["vapour_frame"] > previous["vapour_frame"], "ordinary A trail advances")
                if measured:
                    duration = integer(row["interval_usec"], "positive natural interval", 1)
                    require(duration == integer(row["time_usec"], "natural endpoint", 1) - integer(row["previous_time_usec"], "natural start", 1), "interval arithmetic")
                    if ri:
                        require(row["previous_time_usec"] == previous["time_usec"], "contiguous natural intervals")
                    arm_intervals[cohort["arm"]].append(duration / 1000)
                else:
                    require("interval_usec" not in row, "warmup excluded from measurements")
                previous = row
            prior = previous
        for si, step in enumerate(cohort["steps"]):
            require(step["index"] == si + 1 and step["acknowledged"] is True and step["new_upload_observed"] is True, "two original exact Steps with new upload")
            before, after = step["before"], step["after_ack"]
            arm_row(before, cohort)
            row_context(after, cohort)
            require(after["tick"] == before["tick"] + 1 and step["original_sample"]["tick"] == after["tick"], "literal original one-tick ACK")
            require(before["tick"] == cohort["windows"][si + 1]["rows"][-1]["tick"], "Step follows previous paused window")
            post = cohort["windows"][si + 2]
            require(post["anchor"]["tick"] == after["tick"], "post-Step paused tick")
            last = post["rows"][-1]
            require(last["uploaded_render_serial"] > before["uploaded_render_serial"] and last["uploaded_tick"] > before["uploaded_tick"] and last["upload_completed_usec"] > before["upload_completed_usec"], "genuine newly uploaded material publication")
    require(len(arm_intervals["A"]) == len(arm_intervals["B"]) == 96, "192 fixed measured intervals")
    def summary(values):
        ordered = sorted(values)
        return {"intervals": len(values), "median_ms": statistics.median(values), "p95_ms": ordered[math.ceil(.95 * len(values)) - 1], "min_ms": min(values), "max_ms": max(values)}
    return {"schema": "cybersand.vapour.elision-abba.readback.v1", "diagnostic_complete": True,
        "source": SOURCE, "tree": TREE, "observer_sha256": expected_observer_sha,
        "arms": {arm: summary(values) for arm, values in arm_intervals.items()},
        "cohorts": [{"index": c["index"], "arm": c["arm"], "windows": {
            w["phase"]: summary([row["interval_usec"] / 1000 for row in w["rows"]])
            for w in c["windows"] if w["measured"]}} for c in data["cohorts"]],
        "original_mature_qualified": False, "admission": False,
        "scope": "Within-L decision counterfactual, one shared warm process/profile/cache. Both arms pay L certificate costs. Step ACK/publication execution is outside timed windows. Descriptive natural intervals include engine/driver/wait/observer work; no isolated GPU, cold, K-to-L feature cost, causal speedup threshold or original Mature credit."}


def read_bounded(path):
    path = Path(path)
    require(path.stat().st_size <= LIMIT, "bounded retained input: " + str(path))
    return path.read_bytes()


def analyze(result_path, process_path, log_path, expected_observer_sha):
    """Fail-closed path interface; never replaces the original process outcome."""
    try:
        result = validate(strict_json(read_bounded(result_path)), strict_json(read_bounded(process_path)), read_bounded(log_path), expected_observer_sha)
        result["issues"] = []
        return result
    except (Invalid, KeyError, IndexError, TypeError, ValueError, OSError, UnicodeError) as error:
        return {"diagnostic_complete": False, "issues": [type(error).__name__ + ": " + str(error)], "admission": False, "original_mature_qualified": False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("result", "process", "log", "expected-observer-sha", "output"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    result = analyze(args.result, args.process, args.log, args.expected_observer_sha)
    Path(args.output).write_text(json.dumps(result, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    return 0 if result["diagnostic_complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
