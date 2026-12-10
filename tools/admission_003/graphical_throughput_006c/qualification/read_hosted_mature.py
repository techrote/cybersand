#!/usr/bin/env python3
"""Independently replay one actual original hosted Mature/Megaflora artifact.

Provider success is insufficient. This reader checks exact registrations,
source/runtime custody, natural process outcome, original terminal and every
captured PNG. Failed/censored original runs remain failed evidence.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import struct

from original_routes import BASELINE, ROUTES, git, load_originals, protected_inputs, select
from read_mature_phases import FIXTURE, RECIPE, CAPTURES, TERMINAL, reduce_log, require, strict_json

MATURE = ("mature-default", "mature-domain-off", "mature-domain-on", "mature-region-on", "focused-megaflora")
NATIVE = {"windows": "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26",
          "linux": "4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c"}
PRODUCTION = ("main.gd", "exact_material_upload.gd", "palette_material_domain_certificate.gd",
              "vapour_source_certificate.gd", "emission_presentation_reuse.gd")


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def captures(directory, frames):
    require([f.get("name") for f in frames] == list(CAPTURES), "all five original capture identities required")
    result = []
    for frame in frames:
        name = frame.get("file")
        require(name == frame["name"]+".png" and Path(name).name == name, "bounded original capture name")
        files = list(directory.rglob(name))
        require(len(files) == 1 and files[0].is_file() and not files[0].is_symlink(), "one actual retained PNG required")
        raw = files[0].read_bytes()
        require(sha(raw) == frame["sha256"] and raw[:8] == b"\x89PNG\r\n\x1a\n" and
                raw[12:16] == b"IHDR" and struct.unpack(">II",raw[16:24]) == (frame["width"],frame["height"]) == (1600,900),
                "original full capture bytes/dimensions differ")
        witness = frame["publication_witness"]
        # This is the original capture contract, which permits a later
        # authoritative revision in the same generation.
        require(witness["native_revision"] <= witness["uploaded_revision"] and
                witness["world_generation"] == witness["uploaded_world_generation"] and witness["render_serial"] > 0,
                "capture does not name its completed authoritative image")
        result.append({"name":frame["name"],"sha256":frame["sha256"],"bytes":len(raw),"publication_witness":witness})
    return result


def replay(directory, source_root, source_commit, platform_name="windows"):
    receipt = directory/"original-observer.json"; value = strict_json(receipt.read_bytes())
    route = value.get("route")
    require(value.get("schema") == "cybersand.006c.original-observer.v1" and route in MATURE,
            "known actual original Mature route required")
    require(platform_name in NATIVE and value["host"]["platform"].lower().startswith(platform_name),
            "explicit requested platform differs from actual process host")
    # The separate Linux path is intentionally bounded to the literal domain
    # OFF original selected for the source-separated whole-application run.
    require(platform_name == "windows" or route == "mature-domain-off",
            "Linux reader currently requires the original explicit domain OFF route")
    native = NATIVE[platform_name]
    require(value.get("original_acceptance_fixture") is True and value.get("full_campaign_qualification") is False and
            value.get("physical_owner_acceptance") is False, "original route scope differs")
    require(value["source"]["commit"] == source_commit and value["source"]["tree"] ==
            git(source_root,"rev-parse",source_commit+"^{tree}").decode().strip(), "exact requested application source/tree differs")
    if platform_name == "windows":
        request_bytes = git(source_root,"show",source_commit+":.github/admission-003-graphical-throughput-006c-request.json")
        request = strict_json(request_bytes)
        require(value["configuration_source"]["sha256"] == sha(request_bytes) and route in request["routes"]
                and value["configuration"] == request["configuration"], "Hosted route/configuration differs from its committed request")
    for name in PRODUCTION:
        path = "godot/scripts/"+name
        if source_commit == BASELINE and name in ("exact_material_upload.gd", "emission_presentation_reuse.gd"):
            # Both helpers are new in 006C. Genuine B must have neither an
            # executed input entry nor a Git object at these paths.
            files = git(source_root,"ls-tree",source_commit,"--",path)
            require(not files and path not in value["source"]["inputs"], "Untouched B acquired a candidate helper")
            continue
        expected = sha(git(source_root,"show",source_commit+":"+path))
        require(value["source"]["inputs"].get(path) == expected, "executed graphical source differs: "+path)
    require(value["original_inputs"] == protected_inputs(source_root), "original registered sources differ from B")
    require(value["runtime"]["runtime_source_commit"] == "5feaf97c9bde0525b360bbb3f25a978d75aaddc6" and
            value["runtime"]["cybersand_runtime"]["sha256"] == native and
            value["rapier_source_commit"] == "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52", "retained runtime custody differs")
    require(value["engine"]["version"] == "4.7.stable.official.5b4e0cb0f", "pinned Godot changed")
    if platform_name == "linux":
        lock = strict_json(git(source_root,"show",source_commit+":third_party/godot-runtime.lock.json"))
        require(value["engine"]["archive_sha256"] == lock["editor"]["sha256"] and
                value["engine"]["archive_size"] == lock["editor"]["size"], "Pinned Linux archive custody differs")
    originals = load_originals(source_root); runner,_,_,controls,_ = originals
    plan = [runner.case_dict(c) for c in select(route,platform_name,originals)]
    require(plan == value["plan"] and len(plan) == 1 and plan[0]["timeout_seconds"] == 1200,
            "original case registration/population/watchdog differs")
    require(len(value["cases"]) == 2 and value["cases"][0]["case"]["name"] == "import" and
            value["cases"][1]["case"] == plan[0], "every original case and import must actually execute")
    case = value["cases"][1]
    raw = None
    for index,item in enumerate(value["cases"]):
        process = item["process"]; relative = Path(item["relative_directory"])
        require(not relative.is_absolute() and ".." not in relative.parts, "bounded original process directory")
        log = directory/relative/process["log"]
        require(log.is_file() and not log.is_symlink() and log.resolve().is_relative_to(directory.resolve()), "actual bounded process log")
        data = log.read_bytes()
        require(sha(data) == item["log_sha256"] == process["log_sha256"], "raw original log differs")
        if not index:
            require(not item["failed"] and process["natural_completion"] is True and process["returncode"] == 0,
                    "original dependency import did not complete")
        else: raw = data
    process = case["process"]
    require("--headless" not in process["command"] and plan[0]["requires_display"] is True,
            "actual original graphical process required")
    if platform_name == "linux":
        command = process["command"]
        require("--display-driver" in command and command[command.index("--display-driver") + 1] == "x11"
                and "opengl3_angle" not in command, "Actual original NativeGL/x11 process required")
    provenance = {"source_commit":source_commit,"source_tree":value["source"]["tree"],"route":route,
                  "run":value["run_id"],"host":value["host"],"process_seconds":process["seconds"],
                  "natural_completion":process["natural_completion"]}
    phase = reduce_log(raw,provenance)
    result = {"schema":"cybersand.006c.independent-hosted-mature.v1","status":"FAIL","route":route,
              "independent_reader_sha256":sha(Path(__file__).read_bytes()),
              "source_commit":source_commit,"source_tree":value["source"]["tree"],"run":value["run_id"],
              "platform":platform_name,
              "receipt_sha256":sha(receipt.read_bytes()),"log_sha256":sha(raw),"case_seconds":process["seconds"],
              "original_watchdog_seconds":1200,"route_seconds":value["wall_seconds"],"configuration":value["configuration"],
              "host":value["host"],"original_registration":plan[0],"process_outcome":{key:process.get(key) for key in
              ("status","returncode","natural_completion","termination","timeout_kind","timeout_seconds",
               "diagnostic_seconds","diagnostic_error","capture_error","launch_error")},
              "producer_status":value["status"],"producer_errors":value["errors"],"phase_account":phase,
              "checks":phase.get("checks"),"original_failures":phase.get("failures"),
              "same_host_equal_work_speedup_claim":False,"complete_campaign_acceptance":False,"physical_gpu_acceptance":False}
    resource = process.get("process_tree_resources", {})
    result["sampled_process_tree"] = {key:resource.get(key) for key in
        ("available","observed_cpu_seconds","peak_observed_tree_rss_bytes","sample_count",
         "sample_interval_seconds","observation_errors","sample_clock_origin")}
    if case["failed"] or value["status"] != "passed" or not process["natural_completion"] or process["returncode"] != 0:
        result["failure_scope"] = "Original adverse process retained; missing terminal/captures are not promoted to natural success."
        result["partial_capture_files"] = []
        for name in CAPTURES:
            files = list((directory/case["relative_directory"]).rglob(name+".png"))
            require(len(files) <= 1, "Duplicate partial original capture")
            if files:
                partial = files[0].read_bytes()
                require(partial[:8] == b"\x89PNG\r\n\x1a\n" and partial[12:16] == b"IHDR" and
                        struct.unpack(">II",partial[16:24]) == (1600,900), "Partial original capture is malformed")
                result["partial_capture_files"].append({"name":name,"bytes":len(partial),"sha256":sha(partial),
                    "scope":"Retained PNG bytes only; absent original terminal cannot supply a completed five-capture or publication-witness claim"})
        result["censoring_scope"] = "Retained progress may include diagnostic intervals around watchdog expiry. Engine and supervisor clock origins are not joined; late progress is not natural completion or a deadline extension."
        return result
    require(value["completed"] is True and not value["errors"] and 0 < process["seconds"] <= 1200,
            "all original work did not naturally complete inside its unchanged deadline")
    text = raw.decode("utf-8-sig")
    require("SCRIPT ERROR:" not in text and "\nERROR:" not in text, "original process emitted an error")
    terminals = [strict_json(line[len(TERMINAL):]) for line in text.splitlines() if line.startswith(TERMINAL)]
    require(len(terminals) == 1, "one original terminal required")
    terminal = terminals[0]; identity = terminal["source_identity"]
    require(terminal["ok"] is True and terminal["failures"] == [] and terminal["native_backend"] is True and
            terminal["performance"]["natural_shutdown"] is True, "complete original assertions/native shutdown required")
    require(identity["source_sha"] == source_commit and identity["native_sha256"] == identity["expected_native_sha256"] == native and
            identity["performance_app_sha256"] == FIXTURE and identity["performance_fixture_sha256"] == RECIPE and
            identity["godot"] == "4.7-stable (official)" and identity["display"] ==
            ("Windows" if platform_name == "windows" else "X11"), "actual original execution identity differs")
    result.update(status="PASS",checks=terminal["checks"],natural_completion=True,
                  damage_steps=terminal["performance"]["response_steps"],growth=terminal["play_windows"],
                  captures=captures(directory/Path(case["relative_directory"]),terminal["frames"]))
    if "group" in ROUTES[route]:
        installed = strict_json((directory/case["relative_directory"]/"installed-world.json").read_bytes())
        if platform_name == "windows":
            result["variant_scope"] = controls.validate_installed_world(installed,ROUTES[route]["domain"],ROUTES[route]["group"])
        else:
            ready = [strict_json(line.split(" ",1)[1]) for line in text.splitlines() if line.startswith("WORKBENCH_LAUNCH_READY ")]
            require(ready and ready[-1] == installed, "Linux serialized readiness differs from actual original READY")
            palette_sha = sha(git(source_root,"show",source_commit+":godot/shaders/material_palette.gdshader"))
            for row in ready:
                publication = row["material_publication"]; shader = row["palette_shader"]
                require(row["first_requested_world_drawn"] is True and row["source"] == source_commit and
                        row["rendering_driver"] == "opengl3" and row["root_hdr_2d"] is True,
                        "Original Linux requested world or HDR rendering differs")
                require(publication["palette_material_domain_policy"] == "off" and
                        publication["palette_static_region_requested"] is False and
                        shader["variant"] == "full_crossfade" and shader["program_specialization"] == "none" and
                        shader["full_history_transport"] is False and shader["source_bound"] is True and
                        shader["source_file_bound"] is True and
                        shader["source_sha256"] == shader["source_file_sha256"] == shader["variant_sha256"] == palette_sha,
                        "Original Linux domain OFF full-shader policy or exact source differs")
            result["variant_scope"] = "Actual Linux domain OFF requested-world receipts: original full shader, HDR, NativeGL; separate from Windows ANGLE numerical acceptance"
    return result


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory",type=Path);parser.add_argument("--source-root",type=Path,required=True)
    parser.add_argument("--expected-source",required=True);parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--platform",choices=("windows","linux"),default="windows")
    args=parser.parse_args()
    try: result=replay(args.directory,args.source_root,args.expected_source,args.platform)
    except (ValueError,KeyError,TypeError,OSError,struct.error) as error:
        result={"schema":"cybersand.006c.independent-hosted-mature.v1","status":"INVALID","error":str(error),"complete_campaign_acceptance":False}
    args.output.write_text(json.dumps(result,indent=2,allow_nan=False)+"\n")
    print(json.dumps({key:result[key] for key in ("status","route","case_seconds","checks","damage_steps","error") if key in result}))
    return 0 if result["status"] == "PASS" else 1


if __name__ == "__main__":raise SystemExit(main())
