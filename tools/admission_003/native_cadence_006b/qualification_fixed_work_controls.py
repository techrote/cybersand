#!/usr/bin/env python3
"""Independent refusal controls for the additive actual-Main fixed-work reader.

Mutations are synthetic controls derived from an explicitly supplied real raw
record. They cannot grant an application, graphical, timing or ABBA pass.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import tempfile


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def main(args):
    spec = importlib.util.spec_from_file_location("independent_fixed_reader", args.reader)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    original = json.loads(args.actual.read_bytes())
    report = dict(schema="cybersand.006b.independent-fixed-work-controls.v1", status="running",
                  reader_sha256=sha(args.reader), controls_sha256=sha(__file__),
                  actual_sha256=sha(args.actual), positive_controls=[], adverse_controls=[],
                  scope="Synthetic readback refusals and exact supplied raw replay; no performance or application acceptance.")
    with tempfile.TemporaryDirectory(prefix="006b-fixed-readback-") as temporary:
        directory = Path(temporary)
        def encoded(value):
            return (json.dumps(value, sort_keys=True, separators=(",", ":"))+"\n").encode()
        def check(name, values, adverse, raw_override=None, expected_source=None):
            paths = []
            for index, value in enumerate(values):
                path = directory / (str(index)+".json")
                path.write_bytes(raw_override if raw_override is not None else encoded(value))
                paths.append(path)
            error = None
            value = None
            try:
                value = reader.read(paths[0], expected_source=expected_source) if len(paths) == 1 else reader.compare(paths)
                assert value["original_mature_qualification"] is False
                if len(paths) == 4:
                    assert value["status"] == "EQUAL_WORK_ONLY" and value["balanced_abba_admitted"] is False
                else:
                    assert value["timer_expiration_attribution"] is False
                    assert value["wake_to_resumption_attribution"] is False
            except (ValueError, KeyError, TypeError, IndexError, AssertionError, ZeroDivisionError) as exc:
                error = type(exc).__name__+": "+str(exc)
            item = dict(name=name, sha256=[sha(p) for p in paths], accepted=error is None, error=error)
            report["adverse_controls" if adverse else "positive_controls"].append(item)
            return value
        def mutate(name, action):
            value = copy.deepcopy(original)
            action(value)
            check(name, [value], True)
        check("actual-source-bound-record", [original], False, expected_source=original["source_revision"])
        check("source-identity-mismatch", [original], True, expected_source="0"*40)
        for key in original:
            mutate("missing-top-"+key, lambda x, k=key: x.pop(k))
        mutate("extra-top-field", lambda x: x.update(unrecognized=1))
        for key in ("checks", "workers_requested", "ticks_requested", "warmup_requested", "shutdown_usec"):
            for label, replacement in (("bool", True), ("float", float(original[key])), ("negative", -1), ("huge", 1 << 64)):
                mutate(label+"-"+key, lambda x, k=key, v=replacement: x.__setitem__(k, v))
        for key, replacement in (("failures", ["failure"]), ("schema", "unknown"), ("fixture", "changed"),
                                 ("source_revision", "a"*39), ("engine", "4.7.2-stable (official)"),
                                 ("platform", "Unknown"), ("execution_id", "a"*31),
                                 ("requested_arm", "unknown"), ("scope", "production pass"),
                                 ("display_server", "")):
            mutate("bad-"+key, lambda x, k=key, v=replacement: x.__setitem__(k, v))
        mutate("reference-arm-with-candidate-policy", lambda x: x.update(requested_arm="candidate"))
        for label in ("wait_policy_before", "wait_policy_after"):
            for key in original[label]:
                mutate(label+"-missing-"+key, lambda x, k=key, l=label: x[l].pop(k))
            for key, value in (("mode", "unrestricted_spin"), ("slice_usec", True), ("slice_usec", 250.0),
                               ("slice_usec", 249), ("binding_available", 0), ("statistics", [])):
                mutate(label+"-bad-"+key+"-"+str(value), lambda x, k=key, v=value, l=label: x[l].__setitem__(k, v))
        mutate("strategy-changed-during-work", lambda x: x["wait_policy_after"].update(
            mode="native_inner_poll", binding_available=True))
        for key in original["recipe"]:
            mutate("missing-recipe-"+key, lambda x, k=key: x["recipe"].pop(k))
        for key in ("version", "next_id", "selected", "rule_radius", "material", "brush"):
            for label, replacement in (("bool", True), ("float", float(original["recipe"][key]))):
                mutate("recipe-"+label+"-"+key, lambda x, k=key, v=replacement: x["recipe"].__setitem__(k, v))
        for label, replacement in (("bool", True), ("float", 0.0), ("negative", -1)):
            mutate("recipe-edit-"+label, lambda x, v=replacement: x["recipe"]["edits"][0].__setitem__(0, v))
        mutate("recipe-extent-bool", lambda x: x["recipe"]["extent"].__setitem__(0, True))
        mutate("recipe-extent-float", lambda x: x["recipe"]["extent"].__setitem__(0, 2048.0))
        mutate("recipe-actors-added", lambda x: x["recipe"].__setitem__("actors", [1]))
        mutate("recipe-fire-enabled", lambda x: x["recipe"].__setitem__("fire", True))
        mutate("recipe-liquid-policy-bool", lambda x: x["recipe"]["liquid_policy"].__setitem__(0, True))
        for key in original["result"]:
            mutate("missing-result-"+key, lambda x, k=key: x["result"].pop(k))
        for key, old in original["result"].items():
            if type(old) is int:
                for label, replacement in (("bool", True), ("float", float(old)), ("negative", -1), ("huge", 1 << 64)):
                    mutate("result-"+label+"-"+key, lambda x, k=key, v=replacement: x["result"].__setitem__(k, v))
        for key, replacement in (("native_failed", True), ("native_failed", 0), ("production_acceptance", True),
                                 ("production_acceptance", 0), ("trace_dropped", 1),
                                 ("target_tick", original["result"]["target_tick"]+1),
                                 ("physical_hash_after_first_tick", "z"*16),
                                 ("physical_hash_after_last_tick", "0"*15), ("terminal_fence", "skip")):
            mutate("result-bad-"+key+"-"+str(replacement), lambda x, k=key, v=replacement: x["result"].__setitem__(k, v))
        event_index = original["warmup_requested"]
        for key, old in original["result"]["events"][event_index].items():
            mutate("event-missing-"+key, lambda x, k=key: x["result"]["events"][event_index].pop(k))
            if type(old) is int:
                for label, replacement in (("bool", True), ("float", float(old)), ("too-negative", -2), ("huge", 1 << 64)):
                    mutate("event-"+label+"-"+key, lambda x, k=key, v=replacement: x["result"]["events"][event_index].__setitem__(k, v))
        for key, replacement in (("world_generation", 999), ("tick_index", 1), ("body_sample", 1),
                                 ("offered_body_sample", 0), ("requested_hz", 61), ("requested_interval_usec", 16666),
                                 ("kind", "snapshot"), ("sample_wake", False), ("sample_wake", 1)):
            mutate("event-bad-"+key, lambda x, k=key, v=replacement: x["result"]["events"][event_index].__setitem__(k, v))
        mutate("event-lateness-forged", lambda x: x["result"]["events"][event_index].__setitem__("lateness_usec", 0))
        mutate("event-completed-before-start", lambda x: x["result"]["events"][event_index].__setitem__(
            "completed_usec", x["result"]["events"][event_index]["start_usec"]-1))
        mutate("event-worker-after-start", lambda x: x["result"]["events"][event_index].__setitem__(
            "worker_turn_started_usec", x["result"]["events"][event_index]["start_usec"]+1))
        def change_deadline(x, value):
            e = x["result"]["events"][event_index]
            e["deadline_usec"] = value(e)
            e["lateness_usec"] = max(0, e["start_usec"]-e["deadline_usec"])
        mutate("future-deadline-erases-lateness", lambda x: change_deadline(x, lambda e: e["start_usec"]+1_000_000))
        mutate("deadline-rewound-without-reset", lambda x: change_deadline(x, lambda e: e["deadline_usec"]-1))
        mutate("deadline-jump-without-reset", lambda x: change_deadline(x, lambda e: e["deadline_usec"]+1))
        def overrun_jump(x):
            for e in x["result"]["events"][event_index:]: e["scheduler_overruns"] += 2
        mutate("impossible-double-backlog-reset", overrun_jump)
        mutate("event-dropped", lambda x: x["result"]["events"].pop(event_index))
        mutate("event-duplicated", lambda x: x["result"]["events"].append(copy.deepcopy(x["result"]["events"][-1])))
        for label, frames in (("empty", []), ("zero", [0]), ("bool", [True]), ("float", [1.0]),
                              ("long", [120_000_001]), ("too-many", [1]*100_001)):
            mutate("frames-"+label, lambda x, v=frames: x.__setitem__("frame_intervals_usec", v))
        raw = encoded(original)
        check("duplicate-json-key", [original], True, raw_override=raw.replace(b'"checks":', b'"checks":1,"checks":', 1))
        check("nonfinite-json", [original], True, raw_override=re.sub(rb'"checks":\d+', b'"checks":NaN', raw, count=1))
        copies = [copy.deepcopy(original) for _ in range(4)]
        for i, value in enumerate(copies): value["execution_id"] = f"{i+1:032x}"
        check("synthetic-equal-work-no-abba-credit", copies, False)
        check("same-execution-reused-four-times", [original]*4, True)
        for field, replacement in (("workers_requested", 2), ("platform", "Windows"), ("display_server", "windows")):
            values = copy.deepcopy(copies); values[1][field] = replacement
            check("comparison-mismatched-"+field, values, True)
        values = copy.deepcopy(copies); values[1]["result"]["physical_hash_after_last_tick"] = "0"*16
        check("comparison-mismatched-final-physical-state", values, True)
        values = copy.deepcopy(copies); values[1]["recipe"]["liquid_policy"][0] += 1
        check("comparison-mismatched-liquid-policy", values, True)
        # Ancillary unvalidated diagnostic fields cannot acquire boundary credit.
        ancillary = copy.deepcopy(original)
        ancillary["result"]["events"][event_index]["wait_boundaries"] = {"arbitrary": "unused"}
        check("ignored-boundary-addendum-gains-no-attribution", [ancillary], False)
        # CPU-accounting values are manufactured separately from actual raw
        # observations. The identity/method/window controls grant no CPU result.
        if "thread_accounting_begin" in original["result"]:
            keys = ("thread_accounting_begin", "thread_accounting_end")
            for platform, method, cycles_valid in (("Linux", "CLOCK_THREAD_CPUTIME_ID", False),
                                                   ("Windows", "GetThreadTimes", True)):
                value = copy.deepcopy(original)
                value["platform"] = platform
                value["display_server"] = "headless"
                for label in ("wait_policy_before", "wait_policy_after"):
                    value[label]["binding_available"] = True
                for i, key in enumerate(keys):
                    value["result"][key] = dict(schema="cybersand.native-owner-thread-accounting.v1",
                        valid=True, cycles_valid=cycles_valid, effective_accounting_resolution_known=False,
                        cpu_nanoseconds=1_000_000+i*15_625_000, cycles=(1000+i*10_000) if cycles_valid else 0,
                        thread_id=23, process_id=7, method=method,
                        observed_godot_usec=original["result"][key]["observed_godot_usec"])
                check("synthetic-"+platform+"-cpu-accounting-provenance", [value], False)
                def account_mutation(name, action):
                    changed = copy.deepcopy(value); action(changed)
                    check("account-"+platform+"-"+name, [changed], True)
                for key in keys:
                    for field in value["result"][key]:
                        account_mutation(key+"-missing-"+field, lambda x, k=key, f=field: x["result"][k].pop(f))
                        if type(value["result"][key][field]) is int:
                            for label, replacement in (("bool", True), ("float", float(value["result"][key][field])), ("negative", -1)):
                                account_mutation(key+"-"+label+"-"+field,
                                    lambda x, k=key, f=field, v=replacement: x["result"][k].__setitem__(f, v))
                for label, replacement in (("wrong-method", "wall-clock"), ("untyped-method", []),
                                            ("foreign-platform-method", "GetThreadTimes" if platform == "Linux" else "CLOCK_THREAD_CPUTIME_ID")):
                    account_mutation(label, lambda x, v=replacement: [x["result"][k].__setitem__("method", v) for k in keys])
                account_mutation("thread-changed", lambda x: x["result"][keys[1]].__setitem__("thread_id", 24))
                account_mutation("process-changed", lambda x: x["result"][keys[1]].__setitem__("process_id", 8))
                account_mutation("cpu-reversed", lambda x: x["result"][keys[1]].__setitem__("cpu_nanoseconds", 0))
                account_mutation("begin-before-warmup", lambda x: x["result"][keys[0]].__setitem__("observed_godot_usec", 1))
                account_mutation("end-before-final-completion", lambda x: x["result"][keys[1]].__setitem__(
                    "observed_godot_usec", x["result"]["events"][-1]["completed_usec"]-1))
                if cycles_valid:
                    account_mutation("cycles-reversed", lambda x: x["result"][keys[1]].__setitem__("cycles", 0))
                else:
                    account_mutation("cycles-without-available-counter", lambda x: x["result"][keys[1]].__setitem__("cycles", 1))
            for field, replacement in (("requested_mode", "native_inner_poll"), ("instance_available", True),
                                       ("deadline_wait_available", True)):
                mutate("policy-identity-changed-"+field, lambda x, f=field, v=replacement: x["wait_policy_after"].__setitem__(f, v))
            value = copy.deepcopy(original)
            value["requested_arm"] = "candidate"
            for label in ("wait_policy_before", "wait_policy_after"):
                value[label].update(mode="native_inner_poll", requested_mode="native_inner_poll",
                                    binding_available=True, instance_available=True, statistics={})
            check("candidate-without-actual-bridge-or-slice-witness", [value], True)
    report["unexpectedly_accepted"] = [x["name"] for x in report["adverse_controls"] if x["accepted"]]
    report["unexpectedly_rejected"] = [x["name"] for x in report["positive_controls"] if not x["accepted"]]
    report["status"] = "FAIL" if report["unexpectedly_accepted"] or report["unexpectedly_rejected"] else "PASS"
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps({k: report[k] for k in ("status", "unexpectedly_accepted", "unexpectedly_rejected")}, sort_keys=True))
    print(json.dumps(dict(adverse_count=len(report["adverse_controls"]), positive_count=len(report["positive_controls"]))))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, required=True)
    parser.add_argument("--actual", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
