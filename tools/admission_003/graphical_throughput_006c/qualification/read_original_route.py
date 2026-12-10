#!/usr/bin/env python3
"""Replay ordinary original observer artifacts using exact registered readers."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import struct

from original_routes import BASELINE, ROUTES, git, load_originals, protected_inputs, select
from read_mature_phases import strict_json, require
from run_originals import validate_case

PRODUCTION = ("main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
              "vapour_source_certificate.gd", "emission_presentation_reuse.gd")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replay(directory, root, source):
    value = strict_json((directory / "original-observer.json").read_bytes())
    route = value["route"]
    require(route in ROUTES and ROUTES[route].get("group") != "mature" and route != "focused-megaflora",
            "Use the complete Mature reader for graphical botanical routes")
    require(value["schema"] == "cybersand.006c.original-observer.v1" and value["original_acceptance_fixture"] is True
            and value["full_campaign_qualification"] is False and value["physical_owner_acceptance"] is False,
            "Known original artifact scope required")
    require(value["source"]["commit"] == source and value["source"]["tree"] ==
            git(root, "rev-parse", source + "^{tree}").decode().strip(), "Exact requested source/tree differs")
    request_bytes = git(root, "show", source + ":.github/admission-003-graphical-throughput-006c-request.json")
    request = strict_json(request_bytes)
    require(value["configuration_source"]["sha256"] == hashlib.sha256(request_bytes).hexdigest()
            and route in request["routes"] and value["configuration"] == request["configuration"],
            "Executed route/configuration differs from the committed hosted request")
    require(value["original_inputs"] == protected_inputs(root), "Original source/registration/predicates changed")
    for name in PRODUCTION:
        path = "godot/scripts/" + name
        require(value["source"]["inputs"].get(path) == hashlib.sha256(git(root, "show", source + ":" + path)).hexdigest(),
                "Executed production input differs: " + name)
    for name, digest in value["observer"].items():
        path = "tools/admission_003/graphical_throughput_006c/qualification/" + name
        require(hashlib.sha256(git(root, "show", source + ":" + path)).hexdigest() == digest, "Executed observer differs")
    require(value["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
            and value["runtime"]["cybersand_runtime"]["sha256"] == "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
            and value["rapier_source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
            and value["engine"]["version"] == "4.7.stable.official.5b4e0cb0f"
            and value["host"]["platform"].startswith("Windows"), "Actual Windows/engine/native/Rapier custody differs")
    originals = load_originals(root)
    runner = originals[0]
    cases = select(route, "windows", originals)
    plan = [runner.case_dict(case) for case in cases]
    require(value["plan"] == plan and len(value["cases"]) == len(cases) + 1
            and [r["case"] for r in value["cases"][1:]] == plan and value["cases"][0]["case"]["name"] == "import",
            "All original exact descriptors must actually execute once")
    rows = []
    for index, item in enumerate(value["cases"]):
        process = item["process"]
        relative = Path(item["relative_directory"])
        require(not relative.is_absolute() and ".." not in relative.parts, "Bounded process directory required")
        folder = directory / relative
        path = folder / process["log"]
        require(path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(directory.resolve())
                and sha(path) == item["log_sha256"] == process["log_sha256"], "Actual raw log custody differs")
        natural = (not item["failed"] and process["natural_completion"] is True and process["returncode"] == 0
                   and process["status"] == "passed" and not process["diagnostic_error"]
                   and process.get("capture_error") is None and process.get("launch_error") is None
                   and 0 < process["seconds"] <= item["case"]["timeout_seconds"])
        row = {"name": item["case"]["name"], "status": "PASS" if natural else "FAIL",
               "original_registration":item["case"], "actual_command":process["command"],
               "case_seconds": process["seconds"], "original_watchdog_seconds": item["case"]["timeout_seconds"],
               "log_sha256": sha(path), "natural_completion": process["natural_completion"], "returncode": process["returncode"]}
        text = path.read_text(encoding="utf-8-sig")
        if natural:
            require("SCRIPT ERROR:" not in text and "\nERROR:" not in text, "Original process reported an error")
        if index and natural:
            case = cases[index - 1]
            if "--script" in case.flags:
                script = case.flags[case.flags.index("--script") + 1]
                require(script.startswith("res://"), "Original fixture path differs")
                fixture_path = "godot/" + script.removeprefix("res://")
                original_digest = hashlib.sha256(git(root, "show", BASELINE + ":" + fixture_path)).hexdigest()
                require(value["source"]["inputs"].get(fixture_path) == original_digest
                        and hashlib.sha256(git(root, "show", source + ":" + fixture_path)).hexdigest() == original_digest,
                        "Executed original fixture source changed")
            if case.requires_display:
                require("--headless" not in process["command"] and not process.get("skip_messages"), "Skipped original graphical work")
            row["original_reader"] = validate_case(case, process, text, folder, source, "windows", ROUTES[route], originals)
            if case.name == "test_workbench_wave":
                terminals = [strict_json(line.split(" ", 1)[1]) for line in text.splitlines()
                             if line.startswith("WORKBENCH_WAVE_RESULT ")]
                require(len(terminals) == 1 and terminals[0]["failures"] == 0 and terminals[0]["failure_details"] == [],
                        "Original Wave terminal failed or missing")
                row.update(assertions=terminals[0]["assertions"], native_ticks=terminals[0]["native_ticks"])
            if case.name == "test_liquid_default_resource_lifetime":
                footer = "LIQUID_DEFAULT_RESOURCE_LIFETIME: 11 assertions; 0 failures"
                require(text.splitlines().count(footer) == 1, "Original liquid lifetime terminal missing")
                row["assertions"] = 11
            if route == "main":
                terminals = [strict_json(line.split(" ", 1)[1]) for line in text.splitlines()
                             if line.startswith("CUMULATIVE_MECHANICAL_WORKBENCH ")]
                require(len(terminals) == 1 and terminals[0]["ok"] is True and terminals[0]["failures"] == []
                        and terminals[0]["display"] == "Windows" and terminals[0]["engine"] == "4.7-stable (official)",
                        "Complete original mechanical Main terminal required")
                terminal = terminals[0]
                require(terminal["native_sha256"] == value["runtime"]["cybersand_runtime"]["sha256"], "Main native bytes differ")
                capture_rows = []
                require([x["specimen"] for x in terminal["captures"]] == ["cumulative-mechanical-authoring", "cumulative-mechanical-fragments"],
                        "Original Main capture population differs")
                for frame in terminal["captures"]:
                    name = frame["specimen"] + ".png"
                    files = list(folder.rglob(name))
                    require(frame["saved"] is True and len(files) == 1, "Actual original Main capture missing")
                    data = files[0].read_bytes()
                    require(data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR"
                            and struct.unpack(">II", data[16:24]) == (frame["width"], frame["height"]) == (1920, 1080),
                            "Original Main full-size PNG differs")
                    capture_rows.append({"name": name, "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
                row.update(checks=terminal["checks"], captures=capture_rows, original_records=terminal["records"])
        if index:
            resource = process.get("process_tree_resources", {})
            row["sampled_process_tree"] = {k: resource.get(k) for k in ("available", "observed_cpu_seconds",
                "peak_observed_tree_rss_bytes", "sample_count", "observation_errors", "sample_interval_seconds")}
            rows.append(row)
    result = {"schema": "cybersand.006c.independent-original-route.v1", "route": route,
              "independent_reader_sha256":sha(Path(__file__)),
              "status": "PASS" if value["status"] == "passed" and value["completed"] and not value["errors"]
              and all(x["status"] == "PASS" for x in rows) else "FAIL",
              "source": source, "tree": value["source"]["tree"], "run": value["run_id"], "host": value["host"],
              "receipt_sha256": sha(directory / "original-observer.json"), "configuration": value["configuration"],
              "cases": rows, "original_case_count": len(cases), "original_acceptance_fixture": True,
              "full_campaign_acceptance": False, "same_host_speedup_claim": False, "physical_gpu_acceptance": False}
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    result = replay(args.directory.resolve(), args.source_root.resolve(), args.expected_source)
    args.output.write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps({k: result[k] for k in ("route", "status", "original_case_count")}))
    raise SystemExit(result["status"] != "PASS")
