"""Additive owner checks; original portable verdicts and logs stay unchanged."""
import hashlib
import json
import math
import os
from pathlib import Path
import re
from coverage_inventory import digest, require, strict_json
import owner_cache_custody

HARDWARE_FIELDS={"cpu":{"Name","NumberOfCores","NumberOfLogicalProcessors"},
    "gpu":{"Name","PNPDeviceID","DriverVersion","CurrentHorizontalResolution","CurrentVerticalResolution"},
    "os":{"Caption","Version","BuildNumber"}}
OWNER_CONFIGURATION = {"os": "Windows 11", "cpu": "AMD Ryzen 5 5600X", "cores": 6,
    "logical_processors": 12, "gpu": "NVIDIA TITAN RTX", "window_size": [1920, 1080],
    "rendering_method": "Compatibility", "driver": "opengl3_angle", "backend": "D3D11"}


def strict_payload(raw):
    def pairs(items):
        result={}
        for key,value in items:
            require(key not in result,"Duplicate JSON key: "+key)
            result[key]=value
        return result
    def invalid(value):
        raise ValueError("Nonfinite JSON number: "+value)
    return json.loads(raw,object_pairs_hook=pairs,parse_constant=invalid)


def retain_hardware(path, output):
    path=Path(path)
    require(path.is_file() and not path.is_symlink() and path.stat().st_size<=1024*1024,
            "Hardware census must be a bounded ordinary JSON file")
    # Parse, retain and hash one bounded byte snapshot. Re-reading the source
    # after validation could certify different bytes if the census changes.
    with path.open("rb") as stream:
        raw=stream.read(1024*1024+1)
    require(len(raw)<=1024*1024,"Hardware census exceeded its byte capacity")
    value=strict_payload(raw.decode("utf-8-sig"))
    require(set(value)==set(HARDWARE_FIELDS)|{"physicalAcceptance","driverCacheColdness"}
        and value["physicalAcceptance"] is False and value["driverCacheColdness"]=="unverified",
        "Hardware census schema or scope differs")
    for key,fields in HARDWARE_FIELDS.items():
        require(isinstance(value[key],list) and value[key]
            and all(isinstance(row,dict) and set(row)<=fields for row in value[key]),
            "Hardware census contains unexpected fields")
    target=Path(output)/"hardware-census.json"
    target.write_bytes(raw)
    return {"file":target.name,"sha256":hashlib.sha256(raw).hexdigest(),"bytes":len(raw),
        "scope":"Actual CIM inventory; engine adapter selection is independently observed, not inferred",
        "physical_acceptance":False}


def physical_configuration(directory, census_path, census_receipt, packet):
    """Join actual engine output to the requested physical machine inventory.

    This additive identity gate does not change any original execution verdict,
    or infer uncapped rendering, GPU-cache coldness or a 60 FPS qualification.
    """
    def snapshot(path, limit):
        path = Path(path)
        require(path.is_file() and not path.is_symlink() and path.stat().st_size <= limit,
                "Physical identity input is missing, linked or oversized")
        with path.open("rb") as stream:
            raw = stream.read(limit + 1)
        require(len(raw) <= limit, "Physical identity input exceeded its capacity")
        return raw
    require(packet.get("required_physical_configuration") == OWNER_CONFIGURATION,
            "Physical configuration differs from the sealed owner contract")
    census_raw = snapshot(census_path, 1024 * 1024)
    require(len(census_raw) == census_receipt.get("bytes") and
        hashlib.sha256(census_raw).hexdigest() == census_receipt.get("sha256"),
        "Retained hardware census changed")
    census = strict_payload(census_raw.decode("utf-8-sig"))
    require(census.get("physicalAcceptance") is False and census.get("driverCacheColdness") == "unverified",
            "Hardware census scope differs")
    cpus = census.get("cpu", [])
    require(len(cpus) == 1 and re.search(r"\bAMD\s+Ryzen\s+5\s+5600X\b", str(cpus[0].get("Name", "")), re.I)
        and type(cpus[0].get("NumberOfCores")) is int and cpus[0]["NumberOfCores"] == 6
        and type(cpus[0].get("NumberOfLogicalProcessors")) is int and cpus[0]["NumberOfLogicalProcessors"] == 12,
        "Requested physical Ryzen 5 5600X configuration was not observed")
    systems = census.get("os", [])
    require(len(systems) == 1 and re.search(r"\bWindows\s+11\b", str(systems[0].get("Caption", "")), re.I)
        and systems[0].get("Version") and systems[0].get("BuildNumber"),
        "Requested physical Windows 11 configuration was not observed")
    gpus = [row for row in census.get("gpu", [])
            if re.search(r"\bNVIDIA\s+TITAN\s+RTX\b", str(row.get("Name", "")), re.I)]
    require(len(gpus) == 1 and gpus[0].get("PNPDeviceID") and gpus[0].get("DriverVersion")
        and type(gpus[0].get("CurrentHorizontalResolution")) is int
        and type(gpus[0].get("CurrentVerticalResolution")) is int
        and [gpus[0]["CurrentHorizontalResolution"], gpus[0]["CurrentVerticalResolution"]] == [1920, 1080],
        "Requested TITAN RTX and 1920x1080 physical display were not observed")
    directory = Path(directory)
    report_raw = snapshot(directory / "owner-main1080-execution.json", 16 * 1024 * 1024)
    report = strict_payload(report_raw.decode("utf-8-sig"))
    require(report.get("schema") == "cybersand.admission003.owner-main1080-execution.v1"
        and report.get("status") == "passed" and report.get("source_commit") == packet["source"]
        and report.get("source_tree") == packet["tree"] and report.get("errors") == []
        and report.get("source_drift") == [] and report.get("physical_acceptance") is False,
        "Original 1080p execution failed or its exact source changed")
    runtime, engine = report.get("runtime", {}), report.get("godot_identity", {})
    require(runtime.get("cybersand_runtime", {}).get("sha256") == packet["native_sha256"]
        and runtime.get("rapier_runtime", {}).get("sha256") == packet["rapier_sha256"]
        and all(engine.get(key) == packet["engine"][key]
                for key in ("version", "runtime_sha256", "console_sha256", "archive_sha512")),
        "Physical execution runtime or engine differs from the sealed packet")
    cases = [row.get("receipt", {}) for row in report.get("cases", []) if row.get("directory") == "main1080"]
    require(len(cases) == 1 and cases[0].get("name") == "admission003_owner_main1080"
        and cases[0].get("status") == "passed" and cases[0].get("natural_completion") is True
        and type(cases[0].get("returncode")) is int and cases[0]["returncode"] == 0
        and cases[0].get("timeout_seconds") == 1200
        and cases[0].get("timeout_kind") is None and type(cases[0].get("seconds")) in (int, float)
        and math.isfinite(cases[0]["seconds"]) and 0 <= cases[0]["seconds"] < 1200,
        "Physical engine did not naturally complete the original bounded process")
    process = cases[0]
    require(process.get("log") == "admission003_owner_main1080.log", "Original physical process log differs")
    log_raw = snapshot(directory / "main1080" / process["log"], 32 * 1024 * 1024)
    require(hashlib.sha256(log_raw).hexdigest() == process.get("log_sha256"),
            "Physical engine log changed")
    frames_raw = snapshot(directory / "main1080/foundation-main-frames.json", 64 * 1024 * 1024)
    require(hashlib.sha256(frames_raw).hexdigest() == report.get("raw_frames_sha256"),
            "Physical raw frame receipt changed")
    frames = strict_payload(frames_raw.decode("utf-8-sig"))
    require(frames.get("schema") == "cybersand.admission003.owner-main1080.v1"
        and frames.get("passed") is True and frames.get("failures") == []
        and frames.get("source_revision") == packet["source"] and frames.get("display") == "Windows"
        and frames.get("driver") == "opengl3_angle" and frames.get("window_size") == [1920, 1080]
        and frames.get("adapter") == report.get("adapter") and type(frames.get("vsync_mode")) is int
        and frames.get("vsync_mode") == report.get("vsync_mode"),
        "Actual physical engine output identity differs")
    adapter, vendor = str(frames.get("adapter", "")), str(frames.get("vendor", ""))
    require(re.search(r"\bNVIDIA\b.*\bTITAN\s+RTX\b", adapter, re.I)
        and "nvidia" in vendor.lower()
        and not re.search(r"software|swiftshader|llvmpipe|basic render|microsoft", adapter, re.I),
        "Actual engine selected a different or software adapter")
    headers = [line for line in log_raw.decode("utf-8", errors="replace").splitlines()
               if line.startswith("OpenGL API ")]
    require(len(headers) == 1 and "Compatibility" in headers[0] and adapter in headers[0]
        and "ANGLE" in headers[0] and re.search(r"\b(?:Direct3D11|D3D11)\b", headers[0], re.I),
        "Actual Compatibility ANGLE/D3D11 adapter header was not observed")
    return {"schema": "cybersand.owner-physical-configuration.v1", "ok": True,
        "source": packet["source"], "tree": packet["tree"], "required": OWNER_CONFIGURATION,
        "cpu": cpus[0], "gpu": gpus[0], "os": systems[0], "engine_adapter": adapter,
        "engine_vendor": vendor, "graphics_header": headers[0], "vsync_mode": frames["vsync_mode"],
        "hardware_census_sha256": hashlib.sha256(census_raw).hexdigest(),
        "original_receipt_sha256": hashlib.sha256(report_raw).hexdigest(),
        "raw_frames_sha256": hashlib.sha256(frames_raw).hexdigest(), "process_log_sha256": process["log_sha256"],
        "physical_identity_verified": True, "physical_acceptance": False,
        "global_driver_cache_coldness": "unverified", "uncapped_rendering_verified": False,
        "reliable_60_fps_verified": False,
        "scope": "CIM machine inventory joined to actual source-bound engine adapter, renderer, 1080p output and natural exit; performance and owner acceptance remain independent"}


def cache_before_launches(directory, source, tree):
    directory = Path(directory)
    index = strict_json(directory / "child-environments.json")
    require(index.get("schema") == "cybersand.admission003.child-profiles.v2"
        and index.get("source") == source and index.get("tree") == tree
        and not index.get("errors"), "Child cache inventory source or observer status differs")
    children = index.get("children", [])
    require(isinstance(children, list) and children, "No actual owned child launches were recorded")
    rows = []
    names = set()
    for child in children:
        seal = child.get("cache_before", {})
        filename = seal.get("file", "")
        require(Path(filename).name == filename and filename.endswith("-cache-before.json")
            and filename not in names, "Missing, duplicate or escaping cache-before seal")
        names.add(filename)
        path = directory / filename
        require(path.is_file() and not path.is_symlink() and path.stat().st_size == seal.get("bytes")
            and digest(path) == seal.get("sha256"), "Before-launch cache receipt changed")
        value = strict_json(path)
        require(value.get("schema") == owner_cache_custody.SCHEMA
            and value.get("source") == source and value.get("tree") == tree
            and value.get("command") == child.get("command")
            and value.get("boundary") == "immediately_before_original_Popen"
            and value.get("complete") is True and value.get("physical_acceptance") is False
            and value.get("global_driver_cache_coldness") == "unverified",
            "Before-launch cache scope or source binding differs")
        if value.get("applicable") is not True:
            continue
        roots = value.get("roots", [])
        require(len(roots) == 4 and {item.get("kind") for item in roots} == {
            "godot_runtime_shader_cache", "angle_egl_blob_cache", "godot_editor_cache_envelope", "project_shader_cache"}
            and all(item.get("complete") is True for item in roots), "Configured cache-root inventory is incomplete")
        empty = all(item.get("empty") is True for item in roots)
        require(value.get("configured_roots_empty") is empty
            and seal.get("configured_roots_empty") is empty, "Cache emptiness sidecar contradicts actual roots")
        for item in roots:
            files = item.get("files", [])
            require(item.get("inventory_sha256") == hashlib.sha256(json.dumps(files,
                sort_keys=True,separators=(",",":")).encode()).hexdigest(), "Cache inventory digest differs")
            require(item.get("empty") is (not files), "Cache emptiness contradicts file inventory")
        rows.append({"child":child["child"],"pid":child["pid"],"command":child["command"],
            "receipt":filename,"sha256":seal["sha256"],"configured_roots_empty":empty,
            "launch":value["launch"],"project":value["project"],"roots":roots,
            "observation_seconds":value["elapsed_seconds"]})
    require(rows, "No actual project/launcher cache observations were recorded")
    return {"schema":"cybersand.owner-cache-custody.v1","ok":True,"rows":rows,
        "index_sha256":digest(directory/"child-environments.json"),"global_driver_cache_coldness":"unverified",
        "scope":"Only configured owned roots and their actual launch joins; physical/driver cache coldness remains unverified"}


def portable(directory, source, *, cache_directory=None, tree=None):
    directory=Path(directory)
    data=strict_json(directory/"portable-readback.json")
    population={"short-workbench":"res://main.tscn","spaced-workbench":"res://main.tscn",
                "physics-workshop":"res://rapier_synthesis.tscn"}
    require(data.get("complete") is True and data.get("ok") is True
        and data.get("expected_source")==source and data.get("cold_deadline_seconds")==90,
        "Original portable readback failed or source/deadline differs")
    paths=data.get("paths",[])
    require(len(paths)==3 and {row.get("label") for row in paths}==set(population),
        "Original portable three-route population differs")
    rows=[]
    cache = cache_before_launches(cache_directory,source,tree) if cache_directory is not None else None
    for row in paths:
        label=row["label"];process=row.get("process",{})
        require(row.get("scene")==population[label] and row.get("ok") is True
            and row.get("post_integrity") is True and row.get("timeout_seconds")==90,
            "Original portable route or extracted integrity failed")
        elapsed=process.get("seconds")
        require(type(elapsed) in (int,float) and math.isfinite(elapsed) and 0<=elapsed<90,
            "Portable process was not actually observed to complete before its literal90-second deadline")
        require(process.get("ok") is True and process.get("joined") is True
            and process.get("returncode")==0 and process.get("timeout_seconds")==90
            and process.get("timed_out") is False and process.get("forced_cleanup",False) is False
            and process.get("wm_close"),
            "Portable natural process retirement differs")
        log=directory/"execution"/(label+".log")
        require(digest(log)==process.get("log_sha256"),"Portable raw process log changed")
        record={"label":label,"original_ok":row["ok"],"observed_seconds":elapsed,
            "outer_margin_seconds":90-elapsed,"log_sha256":digest(log)}
        if cache is not None:
            joined = [item for item in cache["rows"] if item["pid"] == process.get("pid")
                and item["command"] == process.get("command")]
            require(len(joined) == 1 and joined[0]["launch"].get("kind") == "delivered_launcher"
                and joined[0]["configured_roots_empty"], "Cold launcher lacks one empty configured-cache prelaunch seal")
            ready = process.get("ready_report",{})
            normal = lambda path: os.path.normcase(os.path.abspath(path))
            require(normal(ready.get("project_path", "")) == normal(str(Path(joined[0]["project"]["path"]).parent)),
                "Returned engine project does not join the observed cache configuration")
            headers = [line for line in log.read_text(errors="replace").splitlines() if line.startswith("OpenGL API ")]
            record["cache_before"] = {"receipt":joined[0]["receipt"],"sha256":joined[0]["sha256"],
                "configured_roots_empty":True,"launch_pid":process["pid"],
                "actual_engine_pid":ready.get("process_id"),"actual_rendering_driver":ready.get("rendering_driver"),
                "actual_video_adapter":ready.get("video_adapter"),"graphics_headers":headers,
                "global_driver_cache_coldness":"unverified"}
        if row["scene"]=="res://main.tscn":
            ready=process.get("ready_report",{})
            generation=ready.get("first_requested_world_draw_generation")
            require(ready.get("first_requested_world_drawn") is True and type(generation) is int and generation>0
                and ready.get("world_generation")==generation and ready.get("source")==source,
                "Ready receipt does not identify the actual returned requested world")
            phases=[strict_payload(line.split(" ",1)[1]) for line in log.read_text(errors="replace").splitlines()
                    if line.startswith("WORKBENCH_LAUNCH_PROGRESS ")]
            require(all(isinstance(item,dict) for item in phases),"Progress payload must be a JSON object")
            returned=[(index,item) for index,item in enumerate(phases) if item.get("phase")=="first_requested_world_return"]
            submitted=[(index,item) for index,item in enumerate(phases) if item.get("phase")=="first_requested_world_submission"]
            require(len(submitted)==len(returned)==1 and submitted[0][0]<returned[0][0],
                "Requested-world submission and return are absent, duplicated or reordered")
            for _,item in [*submitted,*returned]:
                elapsed_msec=item.get("elapsed_msec")
                require(type(elapsed_msec) is int and 0<=elapsed_msec<90000,
                    "Requested-world progress time is not a bounded integer before90 seconds")
                require(type(item.get("uploaded_world_generation")) is int
                    and type(item.get("snapshot_world_generation")) is int
                    and item["uploaded_world_generation"]==generation
                    and item["snapshot_world_generation"]==generation
                    and item.get("workbench_installed") is True and item.get("pending_apply") is False
                    and item.get("worker_failed") is False and item.get("snapshot_failed") is False,
                    "Requested-world generation or health differs between submission and return")
            require(submitted[0][1]["elapsed_msec"]<=returned[0][1]["elapsed_msec"],"Requested world return precedes submission")
            record.update(requested_world_generation=generation,submission=submitted[0][1],returned=returned[0][1])
        rows.append(record)
    return {"schema":"cybersand.owner-portable-adjudication.v1","ok":True,
        "original_receipt_sha256":digest(directory/"portable-readback.json"),"rows":rows,
        "physical_acceptance":False,"scope":"Additional strict outer90 and requested-world generation checks; original verdict retained"}
