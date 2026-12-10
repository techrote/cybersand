#!/usr/bin/env python3
"""Adversarial value controls seeded from actual retained original-case logs."""
import argparse
import copy
import importlib.util
import json
from pathlib import Path


def main(args):
    spec = importlib.util.spec_from_file_location("original_readback_under_test", args.reader)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    report = {"schema": "cybersand.006b.original-readback-adverse-controls.v1",
        "reader_sha256": reader.sha(args.reader), "controls_sha256": reader.sha(__file__),
        "scope": "Mutated value copies seeded from retained actual logs; no new process execution",
        "positive_controls": [], "adverse_controls": []}
    results = {}
    native = None
    for path in sorted(args.artifacts.glob("*/cadence-originals/qualification.json")):
        group = reader.load(path)
        if group["requested_mode"] != "native_inner_poll":
            continue
        native = group["cybersand_runtime"]["sha256"]
        for row in group["results"]:
            if row["role"] != "case":
                continue
            log = (path.parent / row["evidence_directory"] / row["log"]).read_text()
            results[row["name"]] = row, log
            reader.process_success(row)
            reader.case_result(row["name"], log, native)
            report["positive_controls"].append({"case": row["name"], "passed": True})

    def reject(label, function):
        try:
            function()
        except (ValueError, KeyError, TypeError) as error:
            report["adverse_controls"].append({"name": label, "rejected": True, "error": repr(error)})
            return
        report["adverse_controls"].append({"name": label, "rejected": False})

    sample = next(iter(results.values()))[0]
    for key, value in (("status", "timeout"), ("returncode", 1), ("returncode", True), ("natural_completion", False),
        ("diagnostic_error", True), ("skip_messages", ["skipped"]), ("launch_error", "failure"),
        ("timeout_kind", "physical"), ("capture_error", "failure")):
        forged = copy.deepcopy(sample)
        forged[key] = value
        reject("process-" + key + "-" + repr(value), lambda forged=forged: reader.process_success(forged))
    for name, (prefix, key, count) in reader.JSON_CASES.items():
        raw = results[name][1]
        document = reader.embedded(raw, prefix)
        for kind in ("missing-assertion", "failure"):
            value = copy.deepcopy(document)
            if kind == "missing-assertion":
                value[key] = count - 1
            else:
                value["failures"] = ["adverse"] if isinstance(value["failures"], list) else 1
            forged = "\n".join(line if not line.startswith(prefix) else prefix + json.dumps(value) for line in raw.splitlines())
            reject(name + "-" + kind, lambda name=name, forged=forged: reader.case_result(name, forged, native))
    raw = reader.embedded(results["test_workbench_step_material_completion"][1], "WORKBENCH_STEP_MATERIAL_RESULT ")
    for label, mutate in (
        ("extra-native-tick", lambda d: d["observations"][1].update(tick=2)),
        ("stale-generation", lambda d: d["observations"][1].update(generation=1)),
        ("stale-image", lambda d: d["observations"][1].update(image_sha256="0" * 64)),
        ("uncompleted-revision", lambda d: d["observations"][1].update(uploaded_revision=0)),
        ("pending-UI-ack", lambda d: d["observations"][1].update(step_pending=True)),
        ("water-loss", lambda d: d["observations"][1]["wave"].update(water_quantity="0")),
        ("wrong-render-control", lambda d: d.update(render_snapshot_hz=60)),
        ("wrong-engine", lambda d: d.update(engine="4.7.2")),
        ("missing-step-phase", lambda d: d["observations"].pop()),
        ("extra-later-native-work", lambda d: d["observations"][2].update(tick=5))):
        document = copy.deepcopy(raw)
        mutate(document)
        reject("Step-" + label, lambda document=document: reader.step_semantics(document))
    report["status"] = "PASS" if len(results) == 18 and all(row["rejected"] for row in report["adverse_controls"]) else "FAIL"
    report["positive_count"] = len(report["positive_controls"])
    report["adverse_count"] = len(report["adverse_controls"])
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({key: report[key] for key in ("status", "positive_count", "adverse_count")}))
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader", type=Path, required=True)
    parser.add_argument("--artifacts", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(main(parser.parse_args()))
