#!/usr/bin/env python3
"""Replay original Linux B controls and reject corrupt evidence; no GPU credit."""
from __future__ import annotations

import argparse
import ast
from copy import deepcopy
import inspect
import json
from pathlib import Path
from types import SimpleNamespace
from zipfile import ZipFile

import run_original_linux as observer
import linux_runtime

common = observer.common
ARCHIVES = {
    "source-controls": "1041f651ced32b063847849c01bd97d747170f7d04df2dd1170e18bc47ce9aee",
    "render-controls": "5f8cf912dbc04ca82725a550837ec1c9f67051e5283a6c7330ccd20e345b3427",
    "region-render-controls": "1a1f9dcebfc7cc09cb49d87f56dbb9ed4467725631c640e5b550f6e1a0c4e3bd",
}


def change_row(raw, marker, mutation):
    result = []
    for line in raw.splitlines():
        if line.startswith(marker):
            value = common.strict_json(line[len(marker):])
            mutation(value)
            line = marker + json.dumps(value, separators=(",", ":"))
        result.append(line)
    return "\n".join(result) + "\n"


def readback_parity():
    """Prove the static Linux reader copies retain every original predicate."""
    pairs = ((observer.scoped.validate_domain_render, observer.validate_domain_render_linux),
             (common.validate_side, observer.validate_side_linux))
    for original, linux in pairs:
        expected = inspect.getsource(original).replace("def " + original.__name__ + "(", "def " + linux.__name__ + "(", 1)
        expected = expected.replace('"opengl3_angle"', '"opengl3"').replace(
            '"Actual ANGLE control did not execute"', '"Actual original Linux OpenGL3 control did not execute"')
        common.require(ast.dump(ast.parse(expected)) == ast.dump(ast.parse(inspect.getsource(linux))),
                       "Linux readback changed an original assertion beyond its actual backend label")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-artifact", type=Path, required=True)
    parser.add_argument("--render-artifact", type=Path, required=True)
    parser.add_argument("--region-artifact", type=Path, required=True)
    parser.add_argument("--runtime-artifact", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    report = {"schema": "cybersand.006a.linux-observer-adversaries.v1", "status": "running",
              "candidate_execution": False, "positive_controls": [], "rejected_adversaries": []}
    def reject(name, action):
        try:
            action()
        except (ValueError, RuntimeError, KeyError, TypeError, AttributeError, FileNotFoundError) as error:
            report["rejected_adversaries"].append({"name": name, "reason": type(error).__name__ + ": " + str(error)})
        else:
            raise AssertionError("Invalid Linux evidence accepted: " + name)
    readback_parity()
    registered = linux_runtime.registration()
    provider = dict(registered["provider"], expired=False)
    linux_runtime.validate_provider(provider, registered)
    raw = args.runtime_artifact.read_bytes()
    members = linux_runtime.archive_members(raw, registered)
    report["positive_controls"].append({"name": "original_runtime", "members": len(members), "zip_sha256": common.sha(raw)})
    source = linux_runtime.native_source_identity(observer.windows)
    report["positive_controls"].append({"name": "canonical_native_source", "native_input_count": len(source["native_source_inputs"]),
                                         "native_build_input_count": len(source["native_build_inputs"]), "source": source["source_commit"]})
    for key, wrong in (("id", 1), ("name", "different"), ("size_in_bytes", 1), ("digest", "sha256:" + "0"*64), ("expired", True)):
        value = deepcopy(provider); value[key] = wrong
        reject("provider_" + key, lambda value=value: linux_runtime.validate_provider(value, registered))
    for key, wrong in (("id", 1), ("head_sha", "0"*40), ("repository_id", 1)):
        value = deepcopy(provider); value["workflow_run"][key] = wrong
        reject("provider_run_" + key, lambda value=value: linux_runtime.validate_provider(value, registered))
    reject("archive_truncated", lambda: linux_runtime.archive_members(raw[:-1], registered))
    reject("archive_modified", lambda: linux_runtime.archive_members(bytes([raw[0] ^ 1]) + raw[1:], registered))
    samples = {}
    for group, path in (("source-controls", args.source_artifact), ("render-controls", args.render_artifact),
                        ("region-render-controls", args.region_artifact)):
        data = path.read_bytes()
        common.require(common.sha(data) == ARCHIVES[group], "Original Linux evidence ZIP differs")
        with ZipFile(path) as archive:
            common.require(len(archive.namelist()) == len(set(archive.namelist())) and archive.testzip() is None,
                           "Original Linux evidence archive has duplicated/corrupt members")
            prefix = "completion-002-linux-" + group + "/"
            receipt = common.strict_json(archive.read(prefix + "scoped-candidate.json"))
            common.require(receipt["status"] == "passed" and receipt["source"]["commit"] == common.BASELINE,
                           "Original Linux receipt is not passed B")
            expected = [observer.runner.case_dict(case) for case in observer.scoped.select_cases(group, "linux", observer.runner.discover_cases())]
            common.require(receipt["plan"] == expected, "Original Linux case graph/flags/deadlines differ")
            for index, entry in enumerate(receipt["cases"]):
                case = entry["case"]
                process = entry["process"]
                text = archive.read(prefix + str(index).zfill(2) + "-" + case["name"] + "/" + process["log"])
                common.validate_process(process, text, case["timeout_seconds"])
                if index:
                    result = observer.validate_control(SimpleNamespace(name=case["name"]), text.decode(), common.BASELINE)
                    report["positive_controls"].append({"name": case["name"], "readers": list(result), "original_timeout_seconds": case["timeout_seconds"]})
                    samples[case["name"]] = {"raw": text.decode(), "case": case, "process": process}
            report.setdefault("archives", {})[group] = ARCHIVES[group]
    domain = samples["test_palette_material_domain_render"]
    name = SimpleNamespace(name=domain["case"]["name"])
    marker = "PALETTE_MATERIAL_DOMAIN_RENDER_RESULT "
    domain_changes = {
        "wrong_driver": lambda r: r.update(driver="opengl3_angle"),
        "wrong_source": lambda r: r.update(source_sha256="0"*64),
        "no_forced_bounded_source": lambda r: r.update(forced_angle_source=False),
        "incomplete_59": lambda r: r.update(rows=58),
        "inexact_59": lambda r: r.update(exact_rows=58),
        "failed_control": lambda r: r.update(failures=1),
        "smoke_substitution": lambda r: r.update(smoke_only=True),
    }
    for label, mutation in domain_changes.items():
        altered = change_row(domain["raw"], marker, mutation)
        reject(label, lambda altered=altered: observer.validate_control(name, altered, common.BASELINE))
    for label, altered in (
        ("missing_terminal", "\n".join(line for line in domain["raw"].splitlines() if not line.startswith(marker))),
        ("duplicated_terminal", domain["raw"] + next(line for line in domain["raw"].splitlines() if line.startswith(marker)) + "\n"),
        ("wrong_row_exactness", change_row(domain["raw"], "PALETTE_MATERIAL_DOMAIN_RENDER_ROW ", lambda r: r.update(exact=False))),
        ("missing_adverse_control", change_row(domain["raw"], "PALETTE_MATERIAL_DOMAIN_RENDER_ROW ", lambda r: r.update(adverse_control_differs=False))),
        ("wrong_retained_count", change_row(domain["raw"], "PALETTE_MATERIAL_DOMAIN_RETAINED_RENDER_RESULT ", lambda r: r.update(retained_rows=1))),
        ("duplicate_json_key", domain["raw"].replace('"forced_angle_source":true', '"forced_angle_source":true,"forced_angle_source":true')),
        ("nonfinite_json", domain["raw"].replace('"failures":0', '"failures":NaN')),
    ):
        reject(label, lambda altered=altered: observer.validate_control(name, altered, common.BASELINE))
    side = samples["test_palette_side_alpha_transport_render"]
    side_name = SimpleNamespace(name=side["case"]["name"])
    for label, marker, mutation in (
        ("side_wrong_driver", "PALETTE_SIDE_ALPHA_TRANSPORT ", lambda r: r.update(driver="opengl3_angle")),
        ("side_5126", "PALETTE_SIDE_ALPHA_TRANSPORT ", lambda r: r.update(values=5126)),
        ("side_wrong_function", "PALETTE_SIDE_ALPHA_TRANSPORT ", lambda r: r.update(functions_sha256="0"*64)),
        ("side_changed_rgb_bits", "PALETTE_SIDE_RGB_TRANSPORT ", lambda r: r["values"][0].update(observed_bits=42)),
    ):
        altered = change_row(side["raw"], marker, mutation)
        reject(label, lambda altered=altered: observer.validate_control(side_name, altered, common.BASELINE))
    for label, change in (
        ("forced_completion", lambda p: p.update(natural_completion=False)),
        ("deadline_relaxed", lambda p: p.update(timeout_seconds=2400)),
        ("clock_scale_relaxed", lambda p: p["execution_policy"].update(scale=2)),
        ("nonzero_exit", lambda p: p.update(returncode=1)),
    ):
        process = deepcopy(domain["process"]); change(process)
        reject(label, lambda process=process: common.validate_process(process, domain["raw"].encode(), domain["case"]["timeout_seconds"]))
    report["status"] = "passed"
    report["static_reader_predicate_parity"] = True
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + "\n")
    print(json.dumps({"status": report["status"], "positive_controls": len(report["positive_controls"]),
                      "rejected_adversaries": len(report["rejected_adversaries"])}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
