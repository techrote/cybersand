#!/usr/bin/env python3
"""Independently inspect the retained Windows evaluator artifact on any OS.

This verifies produced bytes and actual retained process observations. It does
not execute Windows, substitute for source/runtime build custody, or grant
physical owner acceptance. A deliverable is copied only after complete review.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import io
import json
import ntpath
from pathlib import Path, PurePosixPath
import struct
import zipfile


# These are two independently versioned delivered formats. Selecting a known
# archive name never permits mixing its schema, scene or process markers with
# the other format. Historical synthesis evidence remains readable unchanged.
PROFILES = {
    "synthesis": {
        "archive_prefix": "CyberSand-ObjectShard-M5-Synthesis-Windows-",
        "manifest_schema": "cybersand.m5.synthesis-windows-evaluator.v1",
        "package_schema": "cybersand.m5.synthesis-package-review.v1",
        "scene": "res://object_shard_m5_synthesis.tscn",
        "terminal": "M5_SYNTHESIS_LAB_RESULT",
        "ready": "OBJECT_SHARD_M5_LAB_READY",
    },
    "renaissance": {
        "archive_prefix": "CyberSand-ObjectShard-M5-Destruction-Renaissance-Windows-",
        "manifest_schema": "cybersand.m5.renaissance-windows-evaluator.v1",
        "package_schema": "cybersand.m5.renaissance-package-review.v1",
        "scene": "res://object_shard_m5_destruction.tscn",
        "terminal": "M5_RENAISSANCE_LAB_RESULT",
        "ready": "OBJECT_SHARD_M5_RENAISSANCE_READY",
    },
}


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def terminal(data, marker="M5_SYNTHESIS_LAB_RESULT"):
    prefix = marker+" "
    rows = [json.loads(line[len(prefix):]) for line in data.decode("utf-8").splitlines()
            if line.startswith(prefix)]
    require(len(rows) == 1 and rows[0].get("ok") is True,
            "Expected one successful actual laboratory terminal")
    return rows[0]


def normalized(path):
    return ntpath.normcase(ntpath.abspath(path))


def select_profile(archives, source):
    matches = [(key, value) for key, value in PROFILES.items()
               if archives == [value["archive_prefix"]+source+".zip"]]
    require(len(matches) == 1, "Unexpected or mixed produced evaluator archive")
    return matches[0]


def manifest_profile(manifest, profile):
    require(manifest.get("m5_schema") == profile["manifest_schema"] and
            manifest.get("scene") == profile["scene"],
            "Archive, manifest schema and actual scene belong to different evaluator versions")


def package_profile(package, profile):
    require(package.get("schema") == profile["package_schema"],
            "Completed package review belongs to a different evaluator version")


def profile_terminal(data, profile, ready=False):
    other_markers = tuple(value[key]+" " for value in PROFILES.values()
                          if value is not profile for key in ("terminal", "ready"))
    require(not any(line.startswith(other_markers) for line in data.decode("utf-8").splitlines()),
            "Actual process contains a different evaluator version marker")
    return terminal(data, profile["ready" if ready else "terminal"])


def profile_adverse_controls(source, selected, manifest, package=None):
    """Mutate actual version metadata; these are parser controls, not physics."""
    profile = PROFILES[selected]
    other = PROFILES[next(key for key in PROFILES if key != selected)]
    own_name = profile["archive_prefix"]+source+".zip"
    other_name = other["archive_prefix"]+source+".zip"
    controls = []
    def refused(name, operation):
        try:
            operation()
        except ValueError:
            controls.append(name)
        else:
            raise ValueError("Cross-profile package metadata accepted: "+name)
    refused("missing_archive", lambda: select_profile([], source))
    refused("multiple_version_archives", lambda: select_profile([own_name, other_name], source))
    refused("unknown_archive_version", lambda: select_profile(["Unknown-"+own_name], source))
    refused("other_archive_current_manifest", lambda: manifest_profile(manifest, select_profile([other_name], source)[1]))
    for key, value, label in (("m5_schema", other["manifest_schema"], "other_manifest_schema"),
                              ("scene", other["scene"], "other_actual_scene")):
        changed = copy.deepcopy(manifest); changed[key] = value
        refused(label, lambda value=changed: manifest_profile(value, profile))
    changed = copy.deepcopy(manifest)
    changed.update(m5_schema=other["manifest_schema"], scene=other["scene"])
    refused("other_manifest_and_scene_current_archive", lambda: manifest_profile(changed, profile))
    for key, ready in (("terminal", False), ("ready", True)):
        own_log = (profile[key]+' {"ok":true}\n').encode("utf-8")
        foreign_log = (other[key]+' {"ok":true}\n').encode("utf-8")
        refused("other_"+key+"_marker", lambda data=foreign_log, ready=ready: profile_terminal(data, profile, ready))
        refused("mixed_"+key+"_markers", lambda data=own_log+foreign_log, ready=ready: profile_terminal(data, profile, ready))
    if package is not None:
        changed_package = copy.deepcopy(package); changed_package["schema"] = other["package_schema"]
        refused("other_complete_package_schema", lambda: package_profile(changed_package, profile))
    return controls


def review(path, source, tree, expected_archive_sha):
    outer_bytes = path.read_bytes()
    require(sha(outer_bytes) == expected_archive_sha, "Downloaded artifact digest differs")
    with zipfile.ZipFile(io.BytesIO(outer_bytes)) as outer:
        require(outer.testzip() is None, "Outer artifact CRC failure")
        require(len(outer.namelist()) == len(set(outer.namelist())), "Duplicate outer entries")
        archives = [n for n in outer.namelist() if n.endswith(".zip")]
        selected, profile = select_profile(archives, source)
        name = profile["archive_prefix"]+source
        produced = outer.read(archives[0])
        with zipfile.ZipFile(io.BytesIO(produced)) as payload:
            require(payload.testzip() is None, "Produced evaluator CRC failure")
            names = payload.namelist()
            require(len(names) == len(set(names)), "Duplicate evaluator entries")
            for entry in names:
                parts = PurePosixPath(entry).parts
                require(parts and parts[0] == name and ".." not in parts and
                        not entry.startswith("/") and "\\" not in entry,
                        "Unexpected evaluator member path")
            prefix = name+"/"
            manifest_bytes = payload.read(prefix+"physics-package.json")
            manifest = json.loads(manifest_bytes)
            manifest_profile(manifest, profile)
            require(payload.read(prefix+"physics-package.sha256").decode("ascii").strip()
                    == sha(manifest_bytes), "Manifest seal mismatch")
            require(manifest["source_commit"] == source and manifest["source_tree"] == tree and
                    manifest["disposition"] == "Draft/HOLD" and
                    manifest["owner_physical_acceptance"] is False and
                    manifest["production_admission"] is False, "Evaluator source or disposition mismatch")
            files = manifest["files_sha256"]
            actual_files = {n[len(prefix):] for n in names if not n.endswith("/")}
            require(actual_files == set(files)|{"physics-package.json","physics-package.sha256"},
                    "Produced file set differs from complete sealed inventory")
            for relative, digest in files.items():
                require(sha(payload.read(prefix+relative)) == digest,
                        "Produced file differs from manifest: "+relative)
            native = json.loads(payload.read(prefix+"native-candidate.json"))
            inputs = json.loads(payload.read(prefix+"native-source-inputs.json"))
            hosted = json.loads(payload.read(prefix+"hosted-qualification.json"))
            require(native["source_commit"] == inputs["commit"] == hosted["source"] == source and
                    native["source_tree"] == inputs["tree"] == hosted["tree"] == tree and
                    inputs["clean"] is True and hosted["ok"] is True and hosted["platform"] == "windows",
                    "Packaged build and complete actual-engine source identities differ")
            dll = "godot/addons/cybersand_native/bin/"+native["artifact"]
            require(files[dll] == native["sha256"] == manifest["native_runtime_sha256"]
                    == hosted["native_runtime_sha256"] and
                    len(payload.read(prefix+dll)) == native["size"], "Native runtime custody mismatch")
            rapier = json.loads(payload.read(prefix+"godot/addons/godot-rapier2d/runtime-provenance.windows.json"))
            require(files[rapier["artifact"]] == rapier["sha256"] == manifest["rapier_runtime_sha256"]
                    == hosted["rapier_runtime_sha256"],
                    "Actual selected backend member differs from provenance or qualified engine campaign")
            require(sha(payload.read(prefix+"hosted-qualification.json")) == manifest["qualification_sha256"],
                    "Packaged engine qualification digest mismatch")
            observed_inputs = 0
            for relative, digest in native["source_inputs"].items():
                if relative in files:
                    require(files[relative] == digest, "Packaged compiled input mismatch: "+relative)
                    observed_inputs += 1
            gui = [n for n in files if "/" not in n and n.startswith("Godot_") and
                   n.endswith(".exe") and not n.endswith("_console.exe")]
            console = [n for n in files if "/" not in n and n.startswith("Godot_") and n.endswith("_console.exe")]
            require(len(gui) == len(console) == 1, "Ambiguous delivered GUI/console engine")
            require(files[gui[0]] == manifest["engine"]["runtime_sha256"] and
                    files[console[0]] == manifest["engine"]["console_sha256"],
                    "Actual delivered engine members differ from pinned engine identity")
        evidence = name+"-package-evidence/"
        layout = json.loads(outer.read(evidence+"extracted-layout.json"))
        root = layout["fresh_root"]
        processes = {}
        graph = None
        for label in ("extracted-owner-launcher","extracted-graphical-launch"):
            process = json.loads(outer.read(evidence+label+".process.json"))
            log = outer.read(evidence+label+".log")
            record = profile_terminal(log, profile)
            require(process["returncode"] == 0 and not process.get("timed_out") and
                    not process.get("diagnostics") and
                    normalized(record["project_path"]) == normalized(ntpath.join(root,"godot")) and
                    normalized(record["executable_path"]) == normalized(ntpath.join(root,gui[0])) and
                    record["scene_path"] == manifest["scene"], "Actual extracted launch identity failed")
            if "terminal_report" in process:
                require(process["terminal_report"] == record, "Process and original terminal differ")
            if "log_sha256" in process:
                require(process["log_sha256"] == sha(log), "Process log digest differs")
            processes[label] = {"returncode":process["returncode"],"log_sha256":sha(log),
                                "actual_executable_project_scene":"PASS","display":record["display"]}
            if label.endswith("graphical-launch"):
                graph = record
        captures = []
        for item in graph["captures"]:
            relative = "windows-captures/"+ntpath.basename(item["path"])
            data = outer.read(evidence+relative)
            require(data[:8] == b"\x89PNG\r\n\x1a\n" and item["saved"] is True,
                    "Retained rendered image is not an actual saved PNG")
            width,height = struct.unpack(">II",data[16:24])
            require((width,height) == (item["width"],item["height"]), "PNG and capture witness differ")
            captures.append({"case":item["case"],"file":relative,"bytes":len(data),
                             "sha256":sha(data),"width":width,"height":height})
        require(len(captures) == 4 and len({x["case"] for x in captures}) == 4,
                "Missing actual capacity/static/native/mixed captures")
        package_name = evidence+"package-review.json"
        complete = package_name in outer.namelist()
        package = json.loads(outer.read(package_name)) if complete else None
        if complete:
            package_profile(package, profile)
            require(package["ok"] is True and package["source"] == source and package["tree"] == tree and
                    package["archive_sha256"] == sha(produced) and package["archive_bytes"] == len(produced) and
                    package["manifest_sha256"] == sha(manifest_bytes) and
                    package["long_engine_path_refused_before_engine"] is True and
                    package["missing_native_refused_before_engine"] is True,
                    "Completed package review differs from independently observed archive")
            display = package["windows_display_review"]
            require(display["graphical"]["qualified"] is True and display["default_owner"]["qualified"] is True,
                    "Actual graphical and default owner routes are incomplete")
            expected_captures = [{**item,"file":ntpath.basename(item["file"])} for item in captures]
            require(sorted(display["captures"],key=lambda x:x["case"]) ==
                    sorted(expected_captures,key=lambda x:x["case"]),
                    "Complete display receipt differs from independently hashed actual PNGs")
            require(display["graphical"]["process"] ==
                    json.loads(outer.read(evidence+"extracted-graphical-launch.process.json")),
                    "Complete display process differs from its retained actual receipt")
            owner = json.loads(outer.read(evidence+"extracted-default-owner.process.json"))
            owner_log = outer.read(evidence+"extracted-default-owner.log")
            require(display["default_owner"]["process"] == owner,
                    "Complete default owner receipt differs from retained actual process")
            require(owner["ok"] is True and owner["returncode"] == 0 and owner["joined"] is True and
                    owner["wm_close"] and not owner.get("forced_cleanup") and not owner.get("diagnostics"),
                    "Default launcher was not actually closed and joined")
            ready = owner["ready_report"]
            require(ready == profile_terminal(owner_log,profile,ready=True) and
                    owner["log_sha256"] == sha(owner_log), "Default READY/log receipt differs from original output")
            require(ready["experimental"] is True and ready["scene_path"] == manifest["scene"] and
                    normalized(ready["project_path"]) == normalized(ntpath.join(root,"godot")) and
                    normalized(ready["executable_path"]) == normalized(ntpath.join(root,gui[0])),
                    "Default owner READY does not identify the extracted application")
            for refusal in ("long-path-refusal","missing-native-refusal"):
                text = outer.read(evidence+refusal+".log")
                require(b"M5_PACKAGE_REFUSED" in text and b"M5_PACKAGE_ENGINE_START" not in text,
                        "Missing explicit pre-engine refusal: "+refusal)
            observed = graph["display_observation"]
            require(observed["configured_target"] == [1920,1080] and all(
                [x["width"],x["height"]] == observed["rendered_viewport_pixels"] for x in captures),
                "Completed package images differ from the actual rendered viewport")
        result = {"schema":"cybersand.m5.independent-evaluator-artifact-review.v2",
                  "evaluator_profile":selected,
                  "profile_metadata_adverse_refusals":profile_adverse_controls(source,selected,manifest,package),
                  "profile_control_scope":"Version metadata/parser controls; independent actual launch, CRC, inventory and physical review remain separately required",
                  "source":source,"tree":tree,"artifact_archive_sha256":sha(outer_bytes),
                  "artifact_archive_bytes":len(outer_bytes),"produced_archive":archives[0],
                  "produced_archive_sha256":sha(produced),"produced_archive_bytes":len(produced),
                  "manifest_sha256":sha(manifest_bytes),"complete_manifest_entries_verified":len(files),
                  "both_archive_crcs":"PASS","packaged_compiled_inputs_verified":observed_inputs,
                  "native_runtime_sha256":native["sha256"],"native_runtime_bytes":native["size"],
                  "rapier_runtime_sha256":manifest["rapier_runtime_sha256"],
                  "actual_extracted_launches":processes,"captures":captures,
                  "display_observation":graph.get("display_observation"),
                  "target_resolution_exercised":all((x["width"],x["height"])==(1920,1080) for x in captures),
                  "complete_package_qualification":complete,"package_review":package,
                  "owner_physical_acceptance":False,"production_admission":False,
                  "scope":"Artifact bytes and retained actual Windows receipts; separate exact-source build review remains required",
                  "reviewer_sha256":sha(Path(__file__).read_bytes()),"disposition":"EXPERIMENTAL_DRAFT_HOLD"}
        return result,produced


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("artifact",type=Path)
    parser.add_argument("--source",required=True)
    parser.add_argument("--tree",required=True)
    parser.add_argument("--expected-artifact-sha256",required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--require-complete",action="store_true")
    parser.add_argument("--deliverable-directory",type=Path)
    args = parser.parse_args()
    result,produced = review(args.artifact,args.source,args.tree,args.expected_artifact_sha256)
    if args.require_complete or args.deliverable_directory:
        require(result["complete_package_qualification"],"Produced package has no complete passing execution review")
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    if args.deliverable_directory:
        args.deliverable_directory.mkdir(parents=True,exist_ok=True)
        target = args.deliverable_directory/result["produced_archive"]
        require(not target.exists(),"Preserve existing deliverable")
        target.write_bytes(produced)
        require(sha(target.read_bytes()) == result["produced_archive_sha256"],"Delivered bytes changed")
        print("DELIVERABLE="+json.dumps(str(target.resolve())))
    print(json.dumps({key:result[key] for key in ("source","complete_manifest_entries_verified",
          "produced_archive_sha256","complete_package_qualification")}))


if __name__ == "__main__":
    main()
