#!/usr/bin/env python3
"""Authenticate the actual private-case Godot/ANGLE compiler input.

The first direct specimen differs from actual emission in generated identifiers,
copy-statement parentheses and the lexical position of private declarations.
This imports the observed engine bytes without rewriting or reconstructing them.
Its original startup outcomes and its direct compiler observations are separate.
"""
from __future__ import annotations

import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import zipfile

SOURCE = "ee380ba739d9023816498e8f1a7637443396202e"
TREE = "05e362a6ab5b405fc2ac34f73dfa823facd7e538"
RUN = 48576808222
ARTIFACT = 16421435482
ARCHIVE_BYTES = 5275092
ARCHIVE_SHA256 = "3072daf6c7bf5fab9840767e576fe4d9678fd4c6f6a4705b158f4f119c7d796f"
ARTIFACT_NAME = "shader-compiler-006a-original-main-r1-" + SOURCE + "-48576808222-1"
HLSL_SHA256 = "389bdd9787445774880bdf6b33758e7b20f333554c8edb99547564e00a6c67ad"
DXBC_SHA256 = "fd9f557c1d95163ebe23927ad637a5b834c43985bf560d61e451ae24b1a50f7f"
COMPILER_SHA256 = "e37a92636c21318c95894fa24d779db124f8923f4e77b2f35714275cf81a32f7"
SHADER_SHA256 = "7e758d9759d8cbc5b452edef32ee803c8e1387101ca44758c1dc84bc4315e3bc"
VARIANT_SHA256 = "7d4702207fe5b9ee5aafcb5e57a164e328cb0c5297559f62dbb7139dbeb6b6b3"
ENGINE_SHA256 = "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"
NATIVE_SOURCE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
PREFIX = "emitted-complete/"
MEMBERS = {
    "producer.json": (38685, "be147e882c5cb16b640b530a02a6639319ed47f7755f98f0c1f3639f045a214c"),
    "run.json": (2995, "3bf58794b6784f0bdbe625319b1aa43d15ea67715a437a47d02c5a4081ae1033"),
    "extracted/extraction.json": (27359, "d2d460458ef2d9f98ec2e0557575650112bd77ac8f8550c4850231ed92194ec7"),
    "compiler/compiler.json": (5805, "eb20d314b37c8941cba5b97f18978ff5940a45235a62f28766486967fc396746"),
    "api/stages.json": (7609, "75a1b1ccfee31fc5f875f6585a950365524dded0fcc2d7c04ee30d3b1bc77dcd"),
    "installed-world.json": (3738, "e91db73556d868287150064fce7615d2fb7ed8516fd66a7bd7d09b3b6134b6c5"),
    "extracted/program-000/input.hlsl": (242204, HLSL_SHA256),
    "extracted/program-000/pixels-0.dxbc": (589544, DXBC_SHA256),
    "api/program-0-pixel-0-trial-0/compiled.dxbc": (589544, DXBC_SHA256),
}


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def strict_json(data):
    def unique(items):
        value = {}
        for key, item in items:
            require(key not in value, "Duplicate custody JSON key")
            value[key] = item
        return value
    def nonfinite(value):
        raise ValueError("Nonfinite custody JSON: " + value)
    return json.loads(data, object_pairs_hook=unique, parse_constant=nonfinite)


def validate_provider(metadata):
    require(metadata.get("id") == ARTIFACT and metadata.get("name") == ARTIFACT_NAME
            and metadata.get("size_in_bytes") == ARCHIVE_BYTES and metadata.get("expired") is False
            and metadata.get("digest") == "sha256:" + ARCHIVE_SHA256, "Actual private provider artifact identity differs")
    run = metadata.get("workflow_run", {})
    require(run.get("id") == RUN and run.get("head_sha") == SOURCE
            and run.get("repository_id") == 1350077435, "Actual private provider run/source differs")


def unpack(raw):
    require(len(raw) == ARCHIVE_BYTES and sha(raw) == ARCHIVE_SHA256, "Actual private original ZIP differs")
    selected = {}
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        names = archive.namelist()
        require(len(names) == 111 and len(names) == len(set(names)), "Actual private archive population differs")
        require(all(not PurePosixPath(name).is_absolute() and ".." not in PurePosixPath(name).parts
                    and "\\" not in name for name in names), "Unsafe original archive member")
        require(sum(item.file_size for item in archive.infolist()) <= 256 * 1024 * 1024,
                "Actual private archive expanded capacity exceeded")
        for relative, (size, digest) in MEMBERS.items():
            info = archive.getinfo(PREFIX + relative)
            require(info.file_size == size, "Actual private member size differs: " + relative)
            data = archive.read(info)
            require(len(data) == size and sha(data) == digest, "Actual private member bytes differ: " + relative)
            selected[relative] = data
    return selected


def validate_members(selected):
    producer = strict_json(selected["producer.json"])
    run = strict_json(selected["run.json"])
    extraction = strict_json(selected["extracted/extraction.json"])
    compiler = strict_json(selected["compiler/compiler.json"])
    api = strict_json(selected["api/stages.json"])
    ready = strict_json(selected["installed-world.json"])
    for record in (producer, run, extraction, compiler, api):
        require(record["source"]["commit"] == SOURCE and record["source"]["tree"] == TREE,
                "Actual private source/tree custody differs")
    require(run["status"] == "observed" and run["stages"] == {"build": 0, "extract": 0, "observe": 0, "probe": 0},
            "Actual original source-emission pipeline did not complete")
    process = producer["process"]
    require(producer["status"] == "completed" and producer["profiles_initially_empty"] is True
            and producer["cache_before"] == [] and producer["material_domain_requested"] == "off"
            and producer["observed_angle_revision"] == "aaebda1c5a40", "Original complete-OFF producer differs")
    require(process["watchdog_seconds"] == process["engine_quit_after_frames"] == 180
            and process["completed_before_watchdog"] is True and process["returncode"] == 0
            and process["timed_out"] is False and process["tree_closed"] is True
            and process["had_survivors"] is False and process["ready_pid_in_owned_job"] is True,
            "Original producer did not terminate naturally with complete ownership")
    require(producer["engine"]["version"] == "4.7.stable.official.5b4e0cb0f"
            and producer["engine_executable"]["sha256"] == ENGINE_SHA256, "Original pinned Godot differs")
    require(producer["runtime"]["runtime_source_commit"] == producer["runtime"]["runtime_build_commit"] == NATIVE_SOURCE,
            "Genuine retained native source was relabeled")
    require(ready["source"] == SOURCE and ready["first_requested_world_drawn"] is True
            and ready["workbench_installed"] is True and ready["process_id"] == process["ready_pid"]
            and ready["rendering_driver"] == "opengl3_angle" and ready["root_hdr_2d"] is True,
            "Original complete requested world/backend/precision differs")
    palette = ready["palette_shader"]
    require(palette["source_sha256"] == palette["source_file_sha256"] == SHADER_SHA256
            and palette["variant_sha256"] == VARIANT_SHA256
            and palette["variant"] == "angle_bounded_crossfade" and palette["program_specialization"] == "none"
            and palette["absent_material_families"] == 0 and palette["full_history_transport"] is False
            and palette["source_bound"] is True and palette["source_file_bound"] is True,
            "Actual complete palette source/domain identity differs")
    require(extraction["status"] == "extracted" and extraction["palette_program_count"] == 1
            and extraction["unique_pixel_dxbc"] == 1 and len(extraction["programs"]) == 1,
            "Actual complete program extraction population differs")
    program = extraction["programs"][0]
    require(program["input"]["sha256"] == HLSL_SHA256 and program["input"]["bytes"] == 242204
            and program["fragment_flags"] == [0, 0, 1, 0, 0, 1]
            and len(program["pixels"]) == 1 and program["pixels"][0]["sha256"] == DXBC_SHA256,
            "Actual extracted input/output differs")
    require(compiler["status"] == "observed" and compiler["observation"]["module"]["sha256"] == COMPILER_SHA256
            and compiler["observation"]["requested_pid"] == process["ready_pid"], "Actual producer compiler module differs")
    require(api["status"] == "observed" and api["compiler"]["sha256"] == COMPILER_SHA256
            and api["requested_trials"] == 1 and len(api["trials"]) == 1, "Original direct reproduction differs")
    trial = api["trials"][0]
    require(trial["returncode"] == 0 and trial["timeout"] is False and trial["watchdog_seconds"] == 180
            and trial["compiled"]["sha256"] == DXBC_SHA256, "Original complete DXBC reproduction failed")
    configurations = [row for row in trial["events"] if row.get("event") == "configuration"]
    require(len(configurations) == 1, "Original compiler configuration absent or duplicated")
    config = configurations[0]
    require((config["flags1"], config["flags2"], config["entry"], config["target"], config["loop_flatten_macro"],
             config["source_name"], config["source_bytes"]) == (49152, 0, "main", "ps_5_0", "1", "fakepath", 242204),
            "Original actual-input compiler configuration differs")
    return {"source": SOURCE, "tree": TREE, "shader_sha256": SHADER_SHA256, "variant_sha256": VARIANT_SHA256,
            "hlsl_sha256": HLSL_SHA256, "hlsl_bytes": 242204, "expected_output_sha256": DXBC_SHA256,
            "compiler_sha256": COMPILER_SHA256, "complete_domain_off": True,
            "actual_engine_emitted": True, "original_source_producer_naturally_completed": True,
            "application_admission": False, "rendering_qualification": False,
            "scope": "Actual observed engine input, copied exactly; historical startup outcomes are not new compiler timing credit"}


def acquire(client, output, archive_path=None):
    """Return (actual HLSL bytes, custody); all acquisition precedes timing.

    `client` is the existing performance_history.GitHub API client. Supplying a
    local archive is supported only with the identical immutable ZIP digest.
    The caller's separate expected-source seal must include this Python module.
    """
    output = Path(output)
    output.mkdir(parents=True, exist_ok=False)
    provider = None
    if archive_path is None:
        require(client is not None, "Actual source import requires its provider client or exact retained ZIP")
        provider = client.json(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}")
        validate_provider(provider)
        raw = client.request(f"/repos/techrote/cybersand/actions/artifacts/{ARTIFACT}/zip", limit=ARCHIVE_BYTES + 1)
    else:
        raw = Path(archive_path).read_bytes()
    selected = unpack(raw)
    custody = validate_members(selected)
    (output / "original-artifact.zip").write_bytes(raw)
    for relative, data in selected.items():
        target = output / "selected" / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    custody.update(artifact_id=ARTIFACT, run_id=RUN, provider_url=f"https://github.com/techrote/cybersand/actions/runs/{RUN}",
                   provider_readback=provider, archive_sha256=ARCHIVE_SHA256, archive_bytes=ARCHIVE_BYTES,
                   imported_members={relative: {"bytes": len(data), "sha256": sha(data)} for relative, data in selected.items()})
    (output / "actual-input-custody.json").write_text(json.dumps(custody, indent=2, sort_keys=True, allow_nan=False) + "\n")
    return selected["extracted/program-000/input.hlsl"], custody
