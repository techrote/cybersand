"""Retain the donor's complete graphical gallery author/fresh-reopen protocol.

The unchanged Godot fixture owns geometry, native readback and visible-pixel
predicates. This adapter supplies ordered execution, pristine shared userdata,
the original burst policy, authenticated source/runtime pins and saved-input
custody. Synthetic tests of this adapter are not application qualification.
"""
from __future__ import annotations

from dataclasses import replace
import importlib
from pathlib import Path
import re
import shutil
import struct
import sys

SCRIPT = "test_creative_procedural_gallery"
SCRIPTS = {"gallery": SCRIPT}
AUTHOR, REOPEN = SCRIPT + "_author", SCRIPT + "_reopen"
ROUTES = {AUTHOR: "author", REOPEN: "reopen"}
GRAPHICAL_CASES = frozenset(ROUTES)
# The broad discovery layer selects the intended target platform explicitly;
# Windows shard planning may itself run on a Linux host.
LINUX_TIMEOUT_SECONDS = 780
WINDOWS_TIMEOUT_SECONDS = 600
PAIRS = ((AUTHOR, REOPEN),)
DEPENDENCIES = {REOPEN: (AUTHOR,)}
APPLICATION = "Cyber Sand Reference Sandbox"
SAVE = "workbench/setup-native-creative-gallery-003.json"
WITNESS = "creative-gallery-witness.bin"
SPECIMENS = tuple("specimen-" + str(i) for i in range(8)) + (
    "curve", "mirror-line", "gradient", "texture", "pattern", "contour",
    "flip-h", "flip-v", "rotate-90", "repeat-stamp")
PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")


def registered(name):
    return name in ROUTES


def expand_cases(cases):
    result = []
    for case in cases:
        if case.name == SCRIPT:
            # Keep the original script, watchdog and scheduling estimate.
            result.extend(replace(case, name=name, requires_display=True) for name in ROUTES)
        else:
            result.append(case)
    return result


def group_members(cases):
    found = {case.name for case in cases}.intersection(ROUTES)
    if found and found != set(ROUTES):
        raise RuntimeError("Incomplete Creative Gallery author/reopen pair")
    return {name: PAIRS[0] for name in found}


def failed_dependencies(name, results):
    states = {row["name"]: row.get("status") for row in results if row.get("role") == "case"}
    return [producer for producer in DEPENDENCIES.get(name, ()) if states.get(producer) != "passed"]


def prepare_contexts(cases, output):
    groups = group_members(cases)
    if not groups:
        return {}
    profile = output.resolve() / "creative-gallery-context"
    profile.mkdir(exist_ok=False)
    paths = {"APPDATA": profile / "roaming", "LOCALAPPDATA": profile / "local",
             "XDG_DATA_HOME": profile / "data", "XDG_CONFIG_HOME": profile / "config"}
    for path in paths.values():
        path.mkdir()
    context = {key: str(path) for key, path in paths.items()}
    context["CREATIVE_GALLERY_PROFILE_ROOT"] = str(profile)
    return {name: dict(context) for name in ROUTES}


def contracts(root):
    directory = root / "tools/mainline_feature"
    if str(directory) not in sys.path:
        sys.path.insert(0, str(directory))
    module = importlib.import_module("run_interactions")
    if Path(module.__file__).resolve() != directory / "run_interactions.py":
        raise RuntimeError("Foreign Creative Gallery custody helper")
    return module


def source_identity(root, native_path):
    from strata_generated_imports import is_generated_strata_import
    return contracts(root).source_identity(root, native_path, is_generated_strata_import)


def bind_suite_identity(contexts, identity):
    selected = [name for name in contexts if registered(name)]
    if not selected:
        return
    values = {"CREATIVE_GALLERY_EXPECTED_SOURCE": identity.get("source_commit", identity.get("source_sha")),
              "CREATIVE_GALLERY_EXPECTED_TREE": identity.get("source_tree")}
    for label, field in (("NATIVE", "cybersand_runtime"), ("RAPIER", "rapier_runtime")):
        row = identity.get(field, {})
        values["CREATIVE_GALLERY_EXPECTED_" + label + "_PATH"] = row.get("path")
        values["CREATIVE_GALLERY_EXPECTED_" + label + "_SHA256"] = row.get("sha256")
    if any(not isinstance(value, str) or not value for value in values.values()):
        raise RuntimeError("Creative Gallery requires authenticated suite source/runtime pins")
    for name in selected:
        contexts[name].update(values)


def user_directory(env):
    profile = Path(env["CREATIVE_GALLERY_PROFILE_ROOT"]).resolve()
    expected = {"APPDATA": profile / "roaming", "LOCALAPPDATA": profile / "local",
                "XDG_DATA_HOME": profile / "data", "XDG_CONFIG_HOME": profile / "config"}
    if any(not env.get(key) or Path(env[key]).resolve() != path or not path.is_dir()
           for key, path in expected.items()):
        raise RuntimeError("Creative Gallery requires its isolated registered profile")
    return ((expected["APPDATA"] / "Godot/app_userdata" if sys.platform == "win32" else
             expected["XDG_DATA_HOME"] / "godot/app_userdata") / APPLICATION)


def saved_inputs(module, directory):
    result = {}
    for relative in (SAVE, WITNESS):
        path = directory / relative
        module.regular(path)
        size = path.stat().st_size
        module.require(size == 512 * 512 * 4 if relative == WITNESS else size > 0,
                       "Missing or incomplete Creative Gallery authored/native input")
        result[relative] = {"sha256": module.sha(path), "bytes": size}
    return result


def verify_writer(module, writer, output, fingerprint, directory):
    module.require(isinstance(writer, dict) and writer.get("name") == AUTHOR
                   and writer.get("role") == "case" and writer.get("status") == "passed",
                   "Fresh gallery reopen lacks its successful original author")
    proof = writer.get("creative_gallery", {})
    module.require(isinstance(proof, dict), "Missing Creative Gallery author proof")
    expected = (output / (AUTHOR + "-artifacts") / "gallery-author.json").resolve()
    module.require(proof.get("source_fingerprint") == fingerprint
                   and proof.get("receipt") == str(expected) and module.sha(expected) == proof.get("receipt_sha256"),
                   "Creative Gallery author receipt or source/runtime custody changed")
    module.require(saved_inputs(module, directory) == proof.get("saved_inputs"),
                   "Creative Gallery saved inputs changed before/after fresh reopen")
    original = module.read_json(expected)
    module.require(verify_receipt(module, original, "author", expected.parent) == proof.get("captures"),
                   "Original Creative Gallery framebuffer ledger changed")
    log = (output / writer["log"]).resolve()
    module.require(log.is_relative_to(output.resolve()) and module.sha(log) == writer.get("log_sha256")
                   and module.terminal_marker(log, "CREATIVE_GALLERY ") == original,
                   "Original Creative Gallery author process log changed")
    for relative, filename in ((SAVE, "saved-start.json"), (WITNESS, "native-witness.bin")):
        path = expected.parent / filename
        module.regular(path)
        module.require(proof.get("retained_inputs", {}).get(filename) == proof["saved_inputs"][relative]
                       and module.sha(path) == proof["saved_inputs"][relative]["sha256"],
                       "Original Creative Gallery saved-input evidence changed")
    return proof


def begin(name, env, output, root, writer=None):
    module = contracts(root)
    phase = ROUTES[name]
    evidence = (output / (name + "-artifacts")).resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    source_path = evidence / "context-source.json"
    module.require(not source_path.exists(), "Creative Gallery case evidence was reused")
    native_path = "godot/addons/cybersand_native/bin/" + (
        "cybersand_native.windows.x86_64.dll" if sys.platform == "win32" else
        "libcybersand_native.linux.x86_64.so")
    source = source_identity(root, native_path)
    module.require(env.get("CREATIVE_GALLERY_EXPECTED_SOURCE") == source["source_commit"]
                   and env.get("CREATIVE_GALLERY_EXPECTED_TREE") == source["source_tree"]
                   and env.get("CREATIVE_GALLERY_EXPECTED_NATIVE_PATH") == native_path
                   and env.get("CREATIVE_GALLERY_EXPECTED_NATIVE_SHA256") == source["files_sha256"][native_path]
                   and env.get("CREATIVE_GALLERY_EXPECTED_RAPIER_SHA256") == source["files_sha256"].get(
                       env.get("CREATIVE_GALLERY_EXPECTED_RAPIER_PATH"), "missing"),
                   "Creative Gallery differs from authenticated suite source/runtime pins")
    module.require(env.get("CYBERSAND_SOURCE_REVISION", source["source_commit"]) == source["source_commit"],
                   "Creative Gallery broad-suite source differs")
    directory = user_directory(env)
    fingerprint = module.canonical_sha(module.stable_identity(source))
    if phase == "author":
        module.require(not any(path.is_file() for path in Path(env["CREATIVE_GALLERY_PROFILE_ROOT"]).rglob("*")),
                       "Creative Gallery author requires pristine userdata")
    else:
        verify_writer(module, writer, output, fingerprint, directory)
    import execution_policy
    for key in list(env):
        if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "STRATA_", "CREATIVE_GALLERY_")) \
                and key != execution_policy.SCALE_ENV:
            del env[key]
    env.update(CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_SOURCE_TREE=source["source_tree"],
               CYBERSAND_PAINT_NATIVE_SLICES="1", CYBERSAND_PAINT_NATIVE_BURST="1",
               CYBERSAND_PAINT_HOTPATH_004="0", CYBERSAND_PAINT_CONTRACT_GATES="0",
               CYBERSAND_PAINT_CONTRACT_SAME_CYCLE="0", CREATIVE_GALLERY_REOPEN="1" if phase == "reopen" else "0",
               CREATIVE_GALLERY_CAPTURE_DIR=str(evidence), CYBERSAND_TEST_ARTIFACT_DIR=str(evidence))
    module.write_json(source_path, source)
    return {"source": source, "source_ledger": str(source_path), "phase": phase,
            "native_path": native_path, "native_sha256": source["files_sha256"][native_path],
            "fingerprint": fingerprint, "user_directory": str(directory)}


def png(module, evidence, name, size):
    module.require(Path(name).name == name and name.endswith(".png"), "Unsafe gallery capture path")
    path = evidence / name
    module.regular(path)
    with path.open("rb") as stream:
        header = stream.read(24)
    module.require(len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR"
                   and struct.unpack(">II", header[16:24]) == size and path.stat().st_size > 24,
                   "Creative Gallery framebuffer dimensions or PNG identity differ")
    return {"sha256": module.sha(path), "bytes": path.stat().st_size, "pixels": list(size)}


def verify_receipt(module, receipt, phase, evidence):
    expected = SPECIMENS if phase == "author" else ("continued-after-reopen",)
    module.require(receipt.get("failures") == [] and type(receipt.get("checks")) is int
                   and receipt["checks"] >= (238 if phase == "author" else 46)
                   and receipt.get("reopen") is (phase == "reopen")
                   and receipt.get("renderer") in ("opengl3", "opengl3_angle")
                   and isinstance(receipt.get("adapter"), str) and receipt["adapter"].strip(),
                   "Creative Gallery geometry, phase or actual renderer predicate failed")
    rows = receipt.get("specimens", [])
    module.require(isinstance(rows, list) and all(isinstance(row, dict) for row in rows)
                   and tuple(row.get("name") for row in rows) == expected,
                   "Creative Gallery original 18+1 specimen population differs")
    captures = {}
    for row in rows:
        module.require(module.positive(row.get("cells")) and type(row.get("authoritative_changed_cells")) is int
                       and 8 <= row["authoritative_changed_cells"] <= row["cells"]
                       and type(row.get("visible_samples")) is int and row["visible_samples"] >= 8
                       and module.positive(row.get("uploaded_revision")) and module.positive(row.get("uploaded_generation")),
                       "Creative Gallery native work or visible progress is incomplete")
        dimensions = re.fullmatch(r"\(([1-9][0-9]*), ([1-9][0-9]*)\)", str(row.get("framebuffer_size", "")))
        window = re.fullmatch(r"\(([1-9][0-9]*), ([1-9][0-9]*)\)", str(row.get("window_size", "")))
        module.require(dimensions is not None and window is not None,
                       "Creative Gallery framebuffer/window identity is absent")
        size = tuple(int(value) for value in dimensions.groups())
        for suffix in ("before", "preview", "applied"):
            filename = row["name"] + "-" + suffix + ".png"
            captures[filename] = png(module, evidence, filename, size)
        module.require(captures[row["name"] + "-before.png"]["sha256"] !=
                       captures[row["name"] + "-applied.png"]["sha256"],
                       "Creative Gallery before/applied images are identical")
    if phase == "author":
        captures["complete-gallery.png"] = png(module, evidence, "complete-gallery.png", size)
    return captures


def capture(name, process, output, root, before, writer=None):
    module = contracts(root)
    module.require(before.get("phase") == ROUTES[name], "Creative Gallery phase context differs")
    module.require(process.get("name") == name and process.get("role") == "case"
                   and process.get("status") == "passed" and process.get("returncode") == 0
                   and process.get("natural_completion") is True and process.get("requires_display") is True
                   and not process.get("skip_messages"), "Creative Gallery did not finish its actual graphical process naturally")
    command = process.get("command", [])
    module.require("--headless" not in command and "gl_compatibility" in command
                   and "res://tests/" + SCRIPT + ".gd" in command,
                   "Creative Gallery executed a different or headless fixture")
    current = source_identity(root, before["native_path"])
    module.require(module.canonical_sha(module.stable_identity(current)) == before["fingerprint"],
                   "Creative Gallery source/runtime changed during execution")
    from workbench_restart_context import engine_pid
    pid = engine_pid(process)
    identities = process.get("process_tree_resources", {}).get("process_identities", [])
    observed = [identity for identity in identities if len(identity) == 2 and identity[0] == pid]
    module.require(len(observed) == 1 and module.positive(pid), "Creative Gallery engine process was not independently observed")
    phase = ROUTES[name]
    directory = Path(before["user_directory"])
    if phase == "reopen":
        proof = verify_writer(module, writer, output, before["fingerprint"], directory)
        module.require(observed[0] != proof.get("engine_identity"), "Creative Gallery reopen reused the author process")
    evidence = (output / (name + "-artifacts")).resolve()
    log = (output / process["log"]).resolve()
    module.require(log.is_relative_to(output.resolve()) and module.sha(log) == process.get("log_sha256"),
                   "Creative Gallery process log custody differs")
    module.require(not any(marker in log.read_text(encoding="utf-8", errors="replace")
                           for marker in ("ERROR:", "Parse Error:", "Compile Error:", "Failed to load script")),
                   "Creative Gallery process emitted an engine/script error")
    receipt = module.terminal_marker(log, "CREATIVE_GALLERY ")
    captures = verify_receipt(module, receipt, phase, evidence)
    receipt_path = evidence / ("gallery-" + phase + ".json")
    module.require(not receipt_path.exists(), "Creative Gallery terminal receipt was reused")
    module.write_json(receipt_path, receipt)
    inputs = saved_inputs(module, directory)
    retained = {}
    for relative, filename in ((SAVE, "saved-start.json"), (WITNESS, "native-witness.bin")):
        path = evidence / filename
        module.require(not path.exists(), "Creative Gallery saved-input evidence was reused")
        shutil.copyfile(directory / relative, path)
        module.require(module.sha(path) == inputs[relative]["sha256"], "Creative Gallery input copy differs")
        retained[filename] = inputs[relative]
    return {"schema": "creative-gallery-broad-case-v1", "phase": phase, "status": "passed",
            "source_commit": current["source_commit"], "source_tree": current["source_tree"],
            "native_sha256": before["native_sha256"], "source_fingerprint": before["fingerprint"],
            "source_ledger": before["source_ledger"], "engine_identity": observed[0],
            "receipt": str(receipt_path), "receipt_sha256": module.sha(receipt_path),
            "saved_inputs": inputs, "retained_inputs": retained, "captures": captures,
            "source_and_runtime_unchanged": True}
