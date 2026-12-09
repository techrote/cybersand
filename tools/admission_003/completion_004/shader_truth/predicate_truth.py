#!/usr/bin/env python3
"""Supplementary actual-Godot/ANGLE truth witness for three frozen predicates.

This is a tiny standalone renderer diagnostic, not an original application,
performance, Main startup, native runtime or physical-owner acceptance case.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
import zipfile

ROOT = Path(__file__).resolve().parents[4]
SELF = "tools/admission_003/completion_004/shader_truth/predicate_truth.py"
SHADER = "godot/shaders/material_palette.gdshader"
SOURCES = {
    "baseline": ("4ef3b80abec9ffb29186467ba11258abb538ef3b", "f22108570a1da921814793ddae503590a213b89d", "8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349"),
    "failed": ("ed6f59f642bdfc31a3c9e9b6e56746811209bfb8", "f74bd5e9897a79386b8bc3d967862a6768d945ac", "6504e02be94edee72d4d7f26fd7606ca9acb4961706fa3994f16ceff87f63506"),
    "corrected": ("a7aca74f2117d209de853e8e77122c6b60387407", "844d7dc47b94cad80f196acfa4666a91529095d7", "969dba62d6059a18fc2ceac95be6d096e0a526e8d57163d937271e9d7b037aaf"),
}
GODOT_VERSION = "4.7.stable.official.5b4e0cb0f"
GODOT_SHA512 = ("41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e"
                "6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9")
SOLID = {1, 7, 9, 13, 28, 29, 31, 35}
LIQUID = {3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36}
PROFILE_NAMES = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
HEIGHT = 15


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def identity(path):
    data = path.read_bytes()
    return {"bytes": len(data), "sha256": sha(data)}


def write(path, value):
    path.write_bytes((json.dumps(value, indent=2, sort_keys=True) + "\n").encode())


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def values():
    result = set(range(-257, 513)) | {-2**31, -2**31 + 1, 2**31 - 2, 2**31 - 1}
    for bit in range(31):
        for offset in (-2, -1, 0, 1, 2):
            result.add(2**bit + offset)
            result.add(-2**bit + offset)
    return sorted(v for v in result if -2**31 <= v <= 2**31 - 1)


def body(source, name):
    matches = list(re.finditer(r"bool " + name + r"\(int material_id\) \{.*?\n\}", source, re.S))
    require(len(matches) == 1, "Nonunique exact predicate boundary: " + name)
    return matches[0]


def source_payload(root):
    records, extracted, original = {}, [], None
    words = {}
    for arm, (commit, tree, digest) in SOURCES.items():
        require(git(root, "rev-parse", commit + "^{tree}").decode().strip() == tree, "Source tree mismatch: " + arm)
        raw = git(root, "show", commit + ":" + SHADER)
        require(sha(raw) == digest, "Exact shader mismatch: " + arm)
        text = raw.decode()
        require(re.findall(r"const int LAST_MATERIAL_ID = (\d+);", text) == ["131"], "High range changed")
        if original is None:
            original = text
        restored = text
        predicates = {}
        for name in ("is_relief_solid", "is_liquid_surface"):
            found = body(text, name)[0]
            predicates[name] = {"sha256": sha(found.encode()), "text": found}
            # Only the function identifier changes. Its complete body is literal.
            extracted.append(found.replace("bool " + name + "(", "bool " + arm + "_" + name + "(", 1))
            current = body(restored, name)
            restored = restored[:current.start()] + body(original, name)[0] + restored[current.end():]
        require(restored == original, "Unexpected shader changes outside the two predicates: " + arm)
        if arm != "baseline":
            expressions = re.findall(r"uint members = (.*);", predicates["is_relief_solid"]["text"])
            require(len(expressions) == 1, "Mask expression boundary differs")
            words[arm] = expressions[0]
        records[arm] = {"commit": commit, "tree": tree, "shader": {"path": SHADER, "bytes": len(raw), "sha256": digest}, "predicates": predicates}
    require(set(map(int, re.findall(r"material_id == (\d+)", body(original, "is_relief_solid")[0]))) == SOLID,
            "Original solid set differs")
    require(set(map(int, re.findall(r"material_id == (\d+)", body(original, "is_liquid_surface")[0]))) == LIQUID,
            "Original liquid set differs")
    shader = """shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D input_bytes : filter_nearest, repeat_disable;
const int LAST_MATERIAL_ID = 131;
""" + "\n\n".join(extracted) + "\n"
    for arm in ("failed", "corrected"):
        shader += "uint " + arm + "_word(uint bit) {\n\tuint members = " + words[arm] + ";\n\treturn members;\n}\n"
    shader += """
float output_bit(uint word, int bit) {
    if (bit >= 32) return 0.0;
    return float((word >> (uint(bit) & uint(31))) & uint(1));
}
void fragment() {
    int index = int(floor(UV.x * 992.0));
    int row = int(floor(UV.y * 15.0));
    uvec4 bytes = uvec4(round(textureLod(input_bytes, vec2((float(index)+0.5)/992.0, 0.5), 0.0) * 255.0));
    uint raw = bytes.r | (bytes.g << uint(8)) | (bytes.b << uint(16)) | (bytes.a << uint(24));
    int value = int(raw);
    vec3 result = vec3(0.0);
    if (row == 0) {
        result = vec3(float(baseline_is_relief_solid(value)), float(failed_is_relief_solid(value)), float(corrected_is_relief_solid(value)));
    } else if (row == 1) {
        result = vec3(float(baseline_is_liquid_surface(value)), float(failed_is_liquid_surface(value)), float(corrected_is_liquid_surface(value)));
    } else if (row >= 2 && row <= 12) {
        int bit = (row - 2) * 3;
        result = vec3(output_bit(raw, bit), output_bit(raw, bit+1), output_bit(raw, bit+2));
    } else {
        // Keep the exact dynamic ternary from each actual source. The low-word
        // branch is selected with a varying input in0..31, never a large literal.
        uint word = row == 13 ? failed_word(uint(index % 32)) : corrected_word(uint(index % 32));
        int bit = (index % 11) * 3;
        result = vec3(output_bit(word, bit), output_bit(word, bit+1), output_bit(word, bit+2));
    }
    COLOR = vec4(result, 1.0);
}
"""
    return records, shader


GDSCRIPT = r'''extends SceneTree

func _init() -> void:
    call_deferred("_run")

func _run() -> void:
    var output := OS.get_environment("CS_PREDICATE_OUTPUT")
    var record := {"engine":Engine.get_version_info(), "display":DisplayServer.get_name(),
        "driver":RenderingServer.get_current_rendering_driver_name(),
        "method":RenderingServer.get_current_rendering_method(),
        "adapter":RenderingServer.get_video_adapter_name(), "width":992, "height":15,
        "native_application_executed":false, "original_acceptance":false}
    if DisplayServer.get_name() == "headless":
        push_error("An actual displayed renderer is required")
        quit(2)
        return
    var input_data := FileAccess.get_file_as_bytes("res://input.rgba8")
    if input_data.size() != 992 * 4:
        push_error("Exact signed-int32 input population is absent")
        quit(2)
        return
    var input_image := Image.create_from_data(992, 1, false, Image.FORMAT_RGBA8, input_data)
    var input_texture := ImageTexture.create_from_image(input_image)
    var shader := Shader.new()
    shader.code = FileAccess.get_file_as_string("res://probe.gdshader")
    var material := ShaderMaterial.new()
    material.shader = shader
    material.set_shader_parameter("input_bytes", input_texture)
    var viewport := SubViewport.new()
    viewport.size = Vector2i(992, 15)
    viewport.disable_3d = true
    viewport.transparent_bg = true
    viewport.use_hdr_2d = false
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    root.add_child(viewport)
    var rectangle := ColorRect.new()
    rectangle.size = Vector2(992, 15)
    rectangle.material = material
    viewport.add_child(rectangle)
    await RenderingServer.frame_post_draw
    await RenderingServer.frame_post_draw
    var captured := viewport.get_texture().get_image()
    if captured == null or captured.get_size() != Vector2i(992, 15):
        push_error("Actual GPU readback is absent")
        quit(2)
        return
    captured.convert(Image.FORMAT_RGBA8)
    var pixels := captured.get_data()
    var file := FileAccess.open(output.path_join("readback.rgba8"), FileAccess.WRITE)
    if file == null:
        push_error("Cannot preserve actual GPU bytes")
        quit(2)
        return
    file.store_buffer(pixels)
    file.close()
    record["png_error"] = captured.save_png(output.path_join("readback.png"))
    record["shader_sha256"] = shader.code.sha256_text()
    record["input_sha256"] = input_data.hex_encode().sha256_text()
    record["input_hash_encoding"] = "SHA256 of lower-case hexadecimal raw bytes; supervisor independently seals raw bytes"
    record["output_bytes"] = pixels.size()
    var receipt := FileAccess.open(output.path_join("godot.json"), FileAccess.WRITE)
    receipt.store_string(JSON.stringify(record, "\t"))
    receipt.close()
    print("ACTUAL_GODOT_PREDICATE_TRUTH ", JSON.stringify(record))
    viewport.queue_free()
    await process_frame
    quit(0)
'''


def prepare(root, directory):
    directory.mkdir(parents=True, exist_ok=False)
    records, shader = source_payload(root)
    population = values()
    require(len(population) == 992, "Signed-int32 population changed")
    (directory / "project.godot").write_bytes(b'config_version=5\n[application]\nconfig/name="Supplementary predicate truth"\n[display]\nwindow/size/viewport_width=992\nwindow/size/viewport_height=120\n[rendering]\nrenderer/rendering_method="gl_compatibility"\nrenderer/rendering_method.mobile="gl_compatibility"\n')
    (directory / "probe.gd").write_bytes(GDSCRIPT.encode())
    (directory / "probe.gdshader").write_bytes(shader.encode())
    (directory / "input.rgba8").write_bytes(b"".join(struct.pack("<i", value) for value in population))
    write(directory / "sources.json", records)
    write(directory / "inputs.json", population)
    return {"sources": records, "files": {p.name: identity(p) for p in sorted(directory.iterdir()) if p.is_file()}}


def compare(raw):
    population = values()
    width = len(population)
    require(len(raw) == width * HEIGHT * 4, "Readback extent differs")
    require(set(raw) <= {0, 255}, "Boolean readback contains nonboolean bytes")
    def pixel(x, row):
        offset = (row * width + x) * 4
        require(raw[offset+3] == 255, "Opaque output alpha changed")
        return tuple(int(value == 255) for value in raw[offset:offset+3])
    for x, value in enumerate(population):
        reconstructed = 0
        for row in range(2, 13):
            channels = pixel(x, row)
            for channel, bit_value in enumerate(channels):
                bit = (row - 2) * 3 + channel
                require(bit < 32 or bit_value == 0, "Input padding bit is nonzero")
                if bit < 32:
                    reconstructed |= bit_value << bit
        require(reconstructed == value & 0xffffffff, "Actual GPU input transport differs at " + str(value))
    words = {}
    for row, label in ((13, "failed"), (14, "corrected")):
        word = 0
        for x in range(11):
            for channel, bit_value in enumerate(pixel(x, row)):
                bit = x * 3 + channel
                require(bit < 32 or bit_value == 0, "Word padding bit is nonzero")
                if bit < 32:
                    word |= bit_value << bit
        for x in range(width):
            for channel, observed in enumerate(pixel(x, row)):
                bit = (x % 11) * 3 + channel
                require(observed == (int(bool(word & (1 << bit))) if bit < 32 else 0), "Mask varies across pixels")
        words[label] = word
    require(words == {"failed": 0x80000000, "corrected": 0xb0002282}, "Actual translated mask witness differs")
    differences = []
    for x, value in enumerate(population):
        expected = (value in SOLID or 38 <= value <= 131, value in LIQUID)
        unsigned = value & 0xffffffff
        failed_solid = value <= 131 if value >= 38 else unsigned < 38 and bool((words["failed"] if unsigned < 32 else 8) & (1 << (unsigned & 31)))
        for row in (0, 1):
            observed = pixel(x, row)
            require(observed[0] == expected[row], "Actual baseline truth differs at " + str((value, row)))
            require(observed[2] == expected[row], "Actual corrected truth differs at " + str((value, row)))
            require(observed[1] == (failed_solid if row == 0 else expected[1]), "Failed-source output has another unexplained difference")
            if observed[1] != observed[0]:
                differences.append({"material_id": value, "predicate": "is_relief_solid" if row == 0 else "is_liquid_surface", "baseline": observed[0], "failed": observed[1], "corrected": observed[2]})
    require([row["material_id"] for row in differences] == [1, 7, 9, 13, 28, 29], "Required failed-source witness population differs")
    return {"status": "PASS", "input_values": width, "predicates_per_source": width * 2,
            "all_256_byte_ids": True, "input_bit_reconstruction_exact": True, "translated_low_words": words,
            "baseline_literal_truth_exact": True, "corrected_equals_baseline": True,
            "failed_source_expected_mismatches": differences, "original_application_qualified": False,
            "performance_qualified": False, "physical_owner_acceptance": False}


def engine(archive, output, root):
    data = archive.read_bytes()
    require(hashlib.sha512(data).hexdigest() == GODOT_SHA512, "Pinned official engine archive differs")
    pin_source = git(root, "show", SOURCES["baseline"][0] + ":tools/ci/run_windows_godot_regressions.py").decode()
    match = re.search(r"GODOT_SHA512 = \(\s*\"([0-9a-f]+)\"\s*\"([0-9a-f]+)\"\s*\)", pin_source)
    require(match and "".join(match.groups()) == GODOT_SHA512, "Original engine pin differs")
    names = {"Godot_v4.7-stable_win64_console.exe", "Godot_v4.7-stable_win64.exe"}
    output.mkdir()
    with zipfile.ZipFile(archive) as zipped:
        require(len(zipped.infolist()) == 2 and set(zipped.namelist()) == names and zipped.testzip() is None, "Unexpected engine archive population")
        for name in sorted(names):
            (output / name).write_bytes(zipped.read(name))
    binary = output / "Godot_v4.7-stable_win64_console.exe"
    version = subprocess.check_output([str(binary), "--version"], timeout=30).decode().strip()
    require(version == GODOT_VERSION, "Pinned engine version differs")
    return binary, {"archive": identity(archive), "archive_sha512": GODOT_SHA512, "version": version,
                    "binaries": {name: identity(output / name) for name in sorted(names)}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("prepare", "run", "compare"))
    parser.add_argument("--repo", type=Path, default=ROOT)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--observer-source")
    parser.add_argument("--godot-archive", type=Path)
    parser.add_argument("--readback", type=Path)
    args = parser.parse_args()
    root, output = args.repo.resolve(strict=True), args.output.resolve()
    if args.command == "compare":
        require(args.readback is not None, "Readback required")
        report = compare(args.readback.read_bytes())
        write(output, report)
        return
    if args.command == "prepare":
        prepared = prepare(root, output)
        print(json.dumps({"status": "prepared", "sources": {k: v["commit"] for k, v in prepared["sources"].items()}, "GPU_executed": False}))
        return
    require(os.name == "nt", "Actual Windows is required")
    require(args.observer_source is not None and args.godot_archive is not None, "Observer source and engine archive required")
    require(git(root, "rev-parse", "HEAD").decode().strip() == args.observer_source, "Observer HEAD mismatch")
    before = Path(__file__).read_bytes()
    require(before == git(root, "show", args.observer_source + ":" + SELF), "Observer bytes differ from commit")
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.completion004.actual-godot-predicate-truth.v1", "status": "running", "errors": [],
              "observer_source": args.observer_source, "observer_tree": git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
              "observer_sha256": sha(before), "run_id": os.environ.get("GITHUB_RUN_ID"), "attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
              "original_application_qualified": False, "native_application_executed": False,
              "performance_qualified": False, "physical_owner_acceptance": False,
              "scope": "Supplementary standalone actual Godot/ANGLE truth diagnostic. Fresh user profile is not a cold GPU-cache claim."}
    receipt = output / "receipt.json"
    try:
        prepared = prepare(root, output / "project")
        report["preparation"] = prepared
        binary, report["engine"] = engine(args.godot_archive.resolve(strict=True), output / "engine", root)
        environment = dict(os.environ)
        profiles = {}
        for name in PROFILE_NAMES:
            path = output / "profiles" / name
            path.mkdir(parents=True, exist_ok=False)
            require(not list(path.iterdir()), "Profile is not fresh")
            profiles[name] = str(path)
            environment[name] = str(path)
        environment["CS_PREDICATE_OUTPUT"] = str(output)
        environment["GODOT_SILENCE_ROOT_WARNING"] = "1"
        report["profiles"] = profiles
        command = [str(binary), "--path", str(output / "project"), "--rendering-method", "gl_compatibility",
                   "--rendering-driver", "opengl3_angle", "--audio-driver", "Dummy", "--script", "res://probe.gd"]
        report["process"] = {"command": command, "timeout_seconds": 180, "natural_completion": False}
        write(receipt, report)
        started = time.monotonic()
        with (output / "raw.log").open("wb") as raw:
            process = subprocess.Popen(command, cwd=output, env=environment, stdout=raw, stderr=subprocess.STDOUT)
            try:
                code = process.wait(timeout=180)
                report["process"].update(returncode=code, natural_completion=True, seconds=time.monotonic()-started)
            except subprocess.TimeoutExpired:
                killed = subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=20, check=False)
                (output / "timeout-termination.log").write_bytes(killed.stdout)
                process.wait(timeout=20)
                report["process"].update(returncode=process.returncode, seconds=time.monotonic()-started, timed_out=True)
                raise ValueError("Supplementary renderer diagnostic timed out")
        require(code == 0, "Actual Godot diagnostic failed")
        observed = json.loads((output / "godot.json").read_bytes())
        report["godot"] = observed
        require(observed["driver"] == "opengl3_angle" and observed["method"] == "gl_compatibility"
                and observed["display"] == "Windows" and observed["adapter"], "Actual Windows ANGLE renderer witness absent")
        require(observed["engine"]["string"] == "4.7-stable (official)" and observed["engine"]["hash"] == "5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88", "Actual engine identity differs")
        require(observed["shader_sha256"] == prepared["files"]["probe.gdshader"]["sha256"], "Actual shader differs")
        require(observed["input_sha256"] == sha((output / "project/input.rgba8").read_bytes().hex().encode()), "Actual input bytes differ")
        require(observed["png_error"] == 0 and observed["output_bytes"] == 992*15*4, "Actual readback capture failed")
        png = (output / "readback.png").read_bytes()
        require(png[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II", png[16:24]) == (992, 15), "Actual PNG differs")
        report["comparison"] = compare((output / "readback.rgba8").read_bytes())
        report["status"] = "PASS"
    except Exception as error:
        report["status"] = "FAIL"
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        try:
            require(Path(__file__).read_bytes() == before and before == git(root, "show", args.observer_source + ":" + SELF), "Observer changed during execution")
            require(git(root, "rev-parse", "HEAD").decode().strip() == args.observer_source, "Observer HEAD changed")
            if "preparation" in report:
                for name, expected in report["preparation"]["files"].items():
                    require(identity(output / "project" / name) == expected, "Diagnostic input changed: " + name)
                require(source_payload(root)[0] == report["preparation"]["sources"], "Frozen source input changed")
            report["source_drift"] = False
        except Exception as error:
            report["source_drift"] = True
            report["status"] = "FAIL"
            report["errors"].append(type(error).__name__ + ": " + str(error))
        # Native engine binaries are authenticated but excluded from artifacts;
        # the exact official archive remains independently downloadable.
        report["files"] = {p.relative_to(output).as_posix(): identity(p) for p in sorted(output.rglob("*"))
                           if p.is_file() and p != receipt and "engine" not in p.relative_to(output).parts}
        write(receipt, report)
    print(json.dumps({"status": report["status"], "errors": report["errors"], "original_acceptance": False}))
    if report["status"] != "PASS":
        raise SystemExit(1)


if __name__ == "__main__":
    main()
