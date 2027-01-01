#!/usr/bin/env python3
"""Run all ten cumulative graphical A–F processes with strict source custody.

Import the project first. Repository execution requires committed source.
This supplements donor gates and never grants toolchain/mainline admission.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import sys

import water_contract

ROOT = Path(__file__).resolve().parents[2]
ARMS = ("scalar", "native-single", "native-burst")
PLAN = tuple(("authoring", arm, phase) for arm in ARMS for phase in ("author", "reopen")) + \
    tuple(("water", arm, "interaction") for arm in ARMS) + (("strata", "scalar", "interaction"),)
SCRIPTS = {"authoring": "godot/tests/test_mainline_feature_authoring.gd",
           "water": "godot/tests/test_mainline_feature_water.gd",
           "strata": "godot/tests/test_mainline_feature_strata_controls.gd"}
MARKERS = {"authoring": "MAINLINE_FEATURE_AUTHORING ", "water": "MAINLINE_FEATURE_WATER ",
           "strata": "STRATA_WORKBENCH "}
PLANES = {"play", "scripted", "effects", "background"}
SOURCE_SCOPES = ("godot", "native", "tools", "third_party", "materials", "research", ".github")
HEX40, HEX64 = re.compile(r"[0-9a-f]{40}"), re.compile(r"[0-9a-f]{64}")
LFS = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")


class Unsupported(RuntimeError):
    pass


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def sha(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def canonical_sha(value) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def regular(path: Path) -> None:
    require(path.is_file() and path.resolve() == path.absolute(), "Missing or linked input: " + str(path))


def read_json(path: Path) -> dict:
    regular(path)
    value = json.loads(path.read_text(encoding="utf-8"))
    require(isinstance(value, dict), "Expected JSON object: " + str(path))
    return value


def write_json(path: Path, value) -> None:
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(root), *args], timeout=60, stderr=subprocess.PIPE)


def source_identity(root: Path, native_path: str, generated_import) -> dict:
    commit = git(root, "rev-parse", "HEAD").decode().strip()
    tree = git(root, "rev-parse", "HEAD^{tree}").decode().strip()
    require(HEX40.fullmatch(commit) and HEX40.fullmatch(tree), "Exact Git source/tree required")
    require(Path(git(root, "rev-parse", "--show-toplevel").decode().strip()).resolve() == root,
            "--project-root must be the repository root")
    tracked = {p for p in git(root, "ls-files", "-z").decode().split("\0") if p}
    changes = [p for p in git(root, "diff", "--name-only", "-z", "HEAD").decode().split("\0") if p]
    for name in changes:
        # The separately authenticated native candidate is the sole replacement.
        # Other materialized LFS files must match their committed bytes exactly.
        if name == native_path:
            continue
        pointer = LFS.fullmatch(git(root, "show", "HEAD:" + name))
        path = root / name
        require(pointer is not None and path.is_file() and not path.is_symlink()
                and sha(path) == pointer[1].decode() and path.stat().st_size == int(pointer[2]),
                "Commit source changes before execution: " + name)
    generated = {}
    additions = git(root, "ls-files", "--others", "--exclude-standard", "-z", "--", *SOURCE_SCOPES)
    for name in filter(None, additions.decode().split("\0")):
        path = root / name
        regular(path)
        uid = (name.endswith((".gd.uid", ".gdshader.uid", ".gdshaderinc.uid", ".gdextension.uid"))
               and name[:-4] in tracked and path.stat().st_size <= 64
               and re.fullmatch(rb"uid://[a-z0-9]{1,20}\r?\n?", path.read_bytes()) is not None)
        require(uid or generated_import(root, name), "Untracked execution input: " + name)
        generated[name] = sha(path)
    # An ignore rule cannot hide additional executable Godot source.
    for suffix in ("*.gd", "*.gdshader", "*.gdshaderinc", "*.tscn", "*.tres", "*.gdextension"):
        for path in (root / "godot").rglob(suffix):
            relative = path.relative_to(root).as_posix()
            if not relative.startswith("godot/.godot/"):
                require(relative in tracked, "Unrecorded Godot execution input: " + relative)
    inputs = {}
    for name in sorted(tracked):
        if "/" in name and not name.startswith(tuple(scope + "/" for scope in SOURCE_SCOPES)):
            continue
        if name.startswith("godot/.godot/"):
            continue
        path = root / name
        regular(path)
        inputs[name] = sha(path)
    require(all(name in inputs for name in SCRIPTS.values()), "All three committed cumulative witnesses are required")
    return {"source_commit": commit, "source_tree": tree, "files_sha256": inputs,
            "generated_metadata_sha256": generated}


def runtime_identity(root: Path, godot: Path, provenance: Path, native_paths, engine_pins) -> dict:
    target = "windows" if sys.platform == "win32" else "linux"
    native = "godot/addons/cybersand_native/bin/" + (
        "cybersand_native.windows.x86_64.dll" if target == "windows" else "libcybersand_native.linux.x86_64.so")
    rapier = "godot/addons/godot-rapier2d/bin/" + (
        "libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if target == "windows" else
        "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    manifest = read_json(provenance)
    candidate = manifest.get("schema") == "cybersand-mainline-native-candidate-v1"
    development = "schema" not in manifest and "native_sha256" in manifest and "scope" in manifest
    require(candidate or development, "Unsupported native provenance contract")
    require(HEX40.fullmatch(str(manifest.get("source_commit", "")))
            and HEX40.fullmatch(str(manifest.get("source_tree", ""))), "Native build source/tree missing")
    native_hash = manifest.get("sha256") if candidate else manifest.get("native_sha256")
    require(HEX64.fullmatch(str(native_hash)), "Native build digest missing")
    if candidate:
        require(manifest["source_commit"] == git(root, "rev-parse", "HEAD").decode().strip()
                and manifest["source_tree"] == git(root, "rev-parse", "HEAD^{tree}").decode().strip(),
                "Candidate provenance must identify the exact repository commit and tree")
        require(manifest.get("target") == target and manifest.get("artifact") == native
                and type(manifest.get("size")) is int and manifest["size"] > 0,
                "Candidate must explicitly identify platform, artifact and size")
        require(manifest.get("toolchain_lock_sha256") == sha(root / "third_party/native-toolchain.lock.json")
                and manifest.get("godot_cpp", {}).get("commit") == "101ae38034304346a46ea9ea84ae156d3e860496"
                and HEX64.fullmatch(str(manifest.get("compiler", {}).get("sha256", "")))
                and HEX64.fullmatch(str(manifest.get("godot_cpp", {}).get("static_library_sha256", "")))
                and manifest.get("production_promotion") is False,
                "Candidate dependency/toolchain custody is incomplete")
    require(manifest.get("artifact", native) == native and manifest.get("target", target) == target,
            "Native manifest targets another artifact or platform")
    inputs = manifest.get("source_inputs")
    expected_inputs = native_paths(root)
    # The original development ledger also retained the extension README.
    # Authenticate it too; do not weaken the complete native-input population.
    optional_development = {"godot/native_extension/README.md"} if development else set()
    require(isinstance(inputs, dict) and expected_inputs and expected_inputs <= set(inputs)
            and set(inputs) - expected_inputs <= optional_development,
            "Native provenance must cover every current native source/header exactly")
    for name, digest in inputs.items():
        path = root / name
        regular(path)
        require(hashlib.sha256(path.read_bytes().replace(b"\r\n", b"\n")).hexdigest() == digest,
                "Native input differs from its build: " + name)
    result = {"native_build": manifest, "native_provenance_path": str(provenance),
              "native_provenance_sha256": sha(provenance), "files": {},
              "provenance_kind": "candidate" if candidate else "development", "toolchain_qualification_claim": False}
    for name in (native, rapier):
        path = root / name
        regular(path)
        with path.open("rb") as stream:
            header = stream.read(4)
        require(header[:2] == b"MZ" if target == "windows" else header == b"\x7fELF",
                "Runtime is not a materialized platform binary: " + name)
        digest, size = sha(path), path.stat().st_size
        if name == native:
            require(digest == native_hash and size == manifest.get("size", size), "Native binary differs from its build")
        else:
            pointer = LFS.fullmatch(git(root, "show", "HEAD:" + name))
            require(pointer is not None and digest == pointer[1].decode() and size == int(pointer[2]),
                    "Rapier differs from the committed foundation selection")
        result["files"][name] = {"sha256": digest, "size": size}
    regular(godot)
    require(sha(godot) == engine_pins.GODOT_SHA256[sys.platform], "Godot executable differs from pinned 4.7")
    result["godot"] = {"path": str(godot), "sha256": sha(godot),
                       "version": read_json(root / "third_party/godot-runtime.lock.json")["godot_version"]}
    if target == "windows":
        require(godot.name.endswith("_console.exe"), "Use the pinned Windows console wrapper with owned cleanup")
        gui = godot.with_name(godot.name.removesuffix("_console.exe") + ".exe")
        regular(gui)
        require(sha(gui) == engine_pins.GODOT_GUI_SHA256, "Windows companion engine differs from pinned bytes")
        result["godot"]["companion"] = {"path": str(gui), "sha256": sha(gui)}
    result["native_path"], result["native_sha256"] = native, native_hash
    return result


def stable_identity(value: dict) -> dict:
    return {key: item for key, item in value.items() if key != "generated_metadata_sha256"}


def positive(value) -> bool:
    return type(value) is int and value > 0


def plane_hashes(value) -> None:
    require(isinstance(value, dict) and set(value) == PLANES
            and all(HEX64.fullmatch(str(digest)) for digest in value.values()), "Incomplete native plane readback")


def png(evidence: Path, name: str) -> dict:
    require(Path(name).name == name and name.endswith(".png"), "Unsafe or unexpected screenshot name")
    path = evidence / name
    regular(path)
    with path.open("rb") as stream:
        header = stream.read(24)
    require(len(header) == 24 and header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR"
            and struct.unpack(">II", header[16:24]) == (1920, 1080), "Missing 1920×1080 graphical capture: " + name)
    return {"sha256": sha(path), "bytes": path.stat().st_size, "pixels": [1920, 1080]}


def terminal_marker(log: Path, marker: str) -> dict:
    rows = [json.loads(line[len(marker):]) for line in log.read_text(encoding="utf-8", errors="replace").splitlines()
            if line.startswith(marker)]
    require(len(rows) == 1 and isinstance(rows[0], dict), "Missing or repeated terminal marker: " + marker)
    return rows[0]


def authoring_receipt(receipt, footer, phase, arm, source, runtime, evidence, prior=None) -> dict:
    require(receipt == footer, "Authoring stdout and persisted receipt disagree")
    require(receipt.get("schema") == "mainline-feature-authoring-v1" and receipt.get("phase") == phase
            and receipt.get("arm") == arm, "Wrong authoring population identity")
    require(receipt.get("source_revision") == source["source_commit"] and receipt.get("source_tree") == source["source_tree"]
            and receipt.get("native_sha256") == runtime["native_sha256"], "Wrong-source authoring receipt")
    minimum_checks = 552 if phase == "author" else 453
    require(receipt.get("completed") is True and receipt.get("failures") == [] and positive(receipt.get("checks"))
            and receipt["checks"] >= minimum_checks
            and receipt.get("natural_teardown_observed") is True, "Incomplete authoring or teardown")
    require(receipt.get("display") in ("X11", "Wayland", "Windows") and receipt.get("window") == [1920, 1080]
            and receipt.get("renderer") in ("opengl3", "opengl3_angle"), "Authoring did not execute Compatibility graphics")
    primary = receipt.get("primary_launch", {})
    require(primary.get("arguments") == ["--workbench"], "Authoring did not use the actual primary entry policy")
    water_contract.primary_defaults(primary.get("native_water"))
    teardown = receipt.get("teardown", {})
    require(teardown.get("native_world_count") == 0 and teardown.get("pending_native_world_count") == 0,
            "Authoring decorative owners did not retire")
    expected = ({"legacy-workbench": 1024, "legacy-eraser": 29, "strata-16384": 16384, "strata-taper": 595,
                 "post-water-lab-taper": 382}
                if phase == "author" else {"reopened-taper": 382})
    edits = receipt.get("edits", [])
    require(len(edits) == len(expected) and {row.get("label") for row in edits} == set(expected), "Incomplete edit population")
    captures = {}
    for row in edits:
        require(row.get("arm") == arm and row.get("applied") == expected[row["label"]]
                and row.get("visible_samples", 0) >= 8, "Dropped or invisible authoring work")
        require((row.get("native_slice_calls", 0) > 0) == (arm != "scalar"), "Wrong scalar/native authoring executor")
        for side in ("before", "after"):
            name = row["label"] + "-" + side + ".png"
            captures[name] = png(evidence, name)
    if phase == "author":
        witness = receipt.get("witness_A", {})
        require(witness.get("large_cells") == 16384 and witness.get("taper_preview_and_native_readback") is True
                and witness.get("history") is True, "Witness A is incomplete")
        legacy = receipt.get("witness_D", {})
        require(legacy.get("completed") is True and legacy.get("scalar_defaults_covered") == (arm == "scalar")
                and legacy.get("primary_defaults_checked") is True,
                "Witness D ordinary defaults not covered")
        saved = receipt.get("authored_save", {})
        plane_hashes(saved.get("hashes"))
        require(saved.get("source_revision") == source["source_commit"] and saved.get("arm") == arm
                and saved.get("process_id") == receipt.get("process_id") and HEX64.fullmatch(str(saved.get("save_sha256", ""))),
                "No source-bound authored save")
        profile = receipt.get("water_profile", {})
        material_routes = [row for row in receipt.get("option_routes", []) if row.get("label") in (
            "Pre-Lab ordinary material change", "Pre-Lab authored paint material")]
        require(len(material_routes) == 2 and all(row.get("mouse_route") == "global_input"
                and row.get("after") == row.get("wanted") and row.get("popup_visible") is False for row in material_routes),
                "Ordinary material dropdown must apply both real selections before Water Lab")
        selection = profile.get("pre_lab_selection", {})
        require(isinstance(selection, dict) and selection.get("tool_index") == 8
                and selection.get("material") == 31 and selection.get("picker_material") == 31
                and selection.get("radius") == 4 and selection.get("authored_radius") == 4
                and type(selection.get("authored_material")) is int
                and selection["authored_material"] in (2, 14, 29, 13, 19, 23, 25, 26, 27, 3, 58, 0, 8, 16, 12, 7, 9, 28),
                "Pre-Lab native paint selection or the legacy authored selector boundary is absent")
        require(profile.get("index") == 1 and profile.get("label") == "PF standard · calm reservoirs"
                and profile.get("staging_preserved_world") is True
                and profile.get("canvas_input_restored") is True
                and profile.get("post_lab_input_route") == "canvas_first_no_tool_reselection"
                and profile.get("canvas_selection") == selection
                and profile.get("policy_customization") == {"family": "pressure_flow_v1", "variant": "cached", "selector_index": 3}
                and profile.get("persistent") == saved.get("water_policy"), "Applied Water profile is absent from the saved-policy witness")
        before, _status, _options = water_contract.observed_water(profile.get("native_before"), expected_variant="cached_dormant")
        water_contract.standard_profile(profile.get("native_applied"), expected_variant="cached")
        water_contract.saved_policy(saved.get("water_policy"), profile.get("native_applied"), expected_variant="cached")
        after = profile["native_applied"]["policy"]
        require(before["envelope"] != after["envelope"] and before["policy_hash"] != after["policy_hash"],
                "Saved Water policy never changed from the fresh-process default")
    else:
        require(prior is not None, "Fresh reopen has no successful author process")
        witness = receipt.get("witness_F", {})
        plane_hashes(witness.get("exact_four_plane_hashes"))
        require(witness.get("fresh_process") is True and receipt.get("process_id") != prior.get("process_id")
                and witness.get("exact_four_plane_hashes") == prior["authored_save"]["hashes"]
                and witness.get("continued_edit") is True and positive(witness.get("continued_native_tick"))
                and type(witness.get("before_continuation_tick")) is int
                and witness["continued_native_tick"] > witness["before_continuation_tick"],
                "Witness F lacks fresh-process exact persistence, editing or actual progression")
        require(witness.get("water_policy") == prior["authored_save"].get("water_policy")
                and witness.get("session_construction_settings_persisted") is False,
                "Witness F must preserve the supported policy without claiming session tuning persistence")
        water_contract.saved_policy(witness.get("water_policy"), witness.get("native_water"), expected_variant="cached")
    return captures


def water_persistence_inventory(inventory):
    scope = inventory.get("persistence_scope")
    require(isinstance(scope, str) and all(text in scope for text in (
        "Wave/tuning/spill", "native workers", "PF 2048/Fast PF gas/bulk/pour/inertia",
        "including PF gas on/off", "Ballistic Water/Face release/IN signed/Fine cores",
        "live spray", "session-only; reapply after reopening", "applied material law",
        "rule radius", "starting normalization", "FreeMass files use this session's Wave selection.")),
        "Water authored-save scope is absent or obscures session-only controls")
    compact = inventory.get("compact_persistence_scope")
    require(isinstance(compact, dict) and compact.get("desktop") == [1024, 768],
            "Compact Water persistence scope was not exercised at 1024 by 768")
    window = re.fullmatch(r"\(([0-9]+), ([0-9]+)\)", str(compact.get("window", "")))
    coordinate = r"(-?[0-9]+(?:\.[0-9]+)?)"
    notice = re.fullmatch(r"\[P: \(" + coordinate + ", " + coordinate + r"\), S: \(" +
                          coordinate + ", " + coordinate + r"\)\]", str(compact.get("notice", "")))
    require(window is not None and notice is not None, "Compact Water geometry is missing or malformed")
    width, height = (int(value) for value in window.groups())
    x, y, notice_width, notice_height = (float(value) for value in notice.groups())
    require(0 < width <= 1024 and 0 < height <= 768 and x >= 0 and y >= 0
            and notice_width > 0 and notice_height > 0
            and x + notice_width <= width and y + notice_height <= height,
            "Compact Water persistence notice is clipped or outside its admitted window")


def water_control_inventory(inventory):
    # Preserve the original donor population and the exact admitted WaveFlow
    # extensions independently observed by the graphical control witness.
    expected = {"tabs": 5, "new_scenes": 11, "legacy_scenes": 4, "owner_scenes": 1,
                "hybrid_scenes": 1, "character_scenes": 6, "total_scenes": 23,
                "profiles": 14}
    require(all(type(inventory.get(key)) is int and inventory[key] == value
                for key, value in expected.items()), "Water controls were lost")


def water_receipt(receipt, footer, arm, source, runtime, evidence) -> dict:
    require(receipt.get("schema") == "mainline-feature-water-v1" and receipt.get("source") == source["source_commit"]
            and receipt.get("tree") == source["source_tree"] and receipt.get("native_sha256") == runtime["native_sha256"],
            "Wrong-source Water receipt")
    minimum_assertions = 239 if arm == "scalar" else 242
    require(receipt.get("display") in ("X11", "Wayland", "Windows") and type(receipt.get("failures")) is int
            and receipt["failures"] == 0 and positive(receipt.get("assertions"))
            and receipt["assertions"] >= minimum_assertions, "Water graphical execution failed or population reduced")
    expected = {"E_inventory", "B_native_water_paint", "B", "E_confirmation", "C_native_erase", "C_native_terrain", "C"}
    witnesses = receipt.get("witnesses", {})
    require(set(witnesses) == expected and set(footer.get("witnesses", [])) == expected
            and len(footer.get("witnesses", [])) == len(expected)
            and footer.get("failures") == 0 and footer.get("assertions") == receipt["assertions"],
            "Incomplete Water population or inconsistent footer")
    inventory = witnesses["E_inventory"]
    water_persistence_inventory(inventory)
    water_control_inventory(inventory)
    require(witnesses["E_confirmation"].get("cancel_preserved") is True
            and witnesses["E_confirmation"].get("stale_refused") is True, "Missing Water replacement guards")
    for name in ("B_native_water_paint", "C_native_erase", "C_native_terrain"):
        row = witnesses[name]["receipt"]
        require(row.get("status") == "completed" and positive(row.get("applied"))
                and (row.get("native_slice_calls", 0) > 0) == (arm != "scalar"), "Water edit executor/completion mismatch")
    for name in ("B", "C"):
        row = witnesses[name]
        require(str(row.get("water_quantity", "")) == str(row.get("native", {}).get("water_quantity", "missing"))
                and int(row.get("water_quantity", 0)) > 0, "Water quantity readback incomplete")
    require(witnesses["C"].get("native_slices") == ("0" if arm == "scalar" else "1")
            and witnesses["C"].get("native_burst") == ("1" if arm == "native-burst" else "0"), "Wrong Water execution arm")
    captures = receipt.get("captures", [])
    require(len(captures) == 4 and {row.get("name") for row in captures} ==
            {"E-wave-controls", "E-solver-controls", "B-strata-water", "C-water-editing"}, "Incomplete Water graphical captures")
    return {row["screenshot"]: png(evidence, row["screenshot"]) for row in captures}


def strata_receipt(receipt, footer, source, evidence) -> dict:
    require(receipt.get("schema") == "mainline-feature-strata-controls-v1"
            and receipt.get("source_revision") == source["source_commit"]
            and receipt.get("scene") == "mainline-feature-strata-controls" and receipt.get("phase") == "interaction",
            "Wrong-source Strata receipt")
    require(receipt.get("completed") is True and receipt.get("failures") == [] and positive(receipt.get("checks"))
            and receipt["checks"] >= 482 and not receipt.get("timeouts"), "Strata interaction did not complete")
    require(all(footer.get(key) == receipt.get(key) for key in ("checks", "failures", "scene", "phase")),
            "Strata persisted receipt and footer disagree")
    require(receipt.get("display_server") in ("X11", "Wayland", "Windows")
            and receipt.get("rendering_method") == "gl_compatibility", "Strata was not graphical Compatibility execution")
    plane_hashes(receipt.get("final_plane_hashes"))
    teardown = receipt.get("teardown", {})
    require(teardown.get("native_world_count") == 0 and teardown.get("pending_native_world_count") == 0,
            "Strata owners did not retire")
    labels = {"confirmed-gallery", "confirmed-native-district"}
    require(set(receipt.get("framebuffers", {})) == labels, "Incomplete Strata graphical evidence")
    return {label + ".png": png(evidence, label + ".png") for label in labels}


def support_modules(root: Path):
    """Use existing monitors authenticated against measured payload bytes."""
    sys.path.insert(0, str(ROOT / "tools/ci"))
    runner = importlib.import_module("run_godot_regressions")
    require(Path(runner.__file__).resolve() == ROOT / "tools/ci/run_godot_regressions.py", "Foreign process runner import")
    policy = importlib.import_module("execution_policy")
    environment = importlib.import_module("stress_physical_godot").case_environment
    for module in tuple(sys.modules.values()):
        filename = getattr(module, "__file__", None)
        if not filename:
            continue
        path = Path(filename).resolve()
        if path.is_relative_to(ROOT) and path.suffix == ".py":
            measured = root / path.relative_to(ROOT)
            regular(measured)
            require(sha(path) == sha(measured), "Measurement helper differs: " + str(path.relative_to(ROOT)))
    runner.ROOT = root
    policy.ROOT, policy.POLICY_PATH = root, root / "godot/tests/support/ci_execution_policy.json"
    return runner, policy, environment


def run_population(*, root: Path, godot: Path, output: Path, source: dict,
                   runtime: dict, verify_stable) -> dict:
    """Execute all ten cases after caller authentication, with mandatory custody.

    The repository CLI authenticates Git and native provenance. A portable
    verifier must independently authenticate archive, full immutable ledger,
    source and runtimes first. Its callback must revalidate that custody before
    and after each child and return one stable SHA-256. No dirty-source CLI bypass.
    """
    root, godot, output = root.resolve(), godot.resolve(), output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    require(not any(output.iterdir()), "Use a pristine interaction output directory")
    require(callable(verify_stable), "A source/runtime stability verifier is required")
    report = {"schema": "cybersand.mainline-feature-interactions.v1", "status": "running", "completed": False,
              "disposition": "Experimental / Draft / HOLD; no mainline or physical owner admission",
              "expected_graphical_processes": 10, "plan": [list(row) for row in PLAN], "results": [], "errors": [],
              "source_commit": source.get("source_commit"), "source_tree": source.get("source_tree")}
    path = output / "register.json"
    write_json(path, report)
    try:
        require(HEX40.fullmatch(str(source.get("source_commit", ""))) and HEX40.fullmatch(str(source.get("source_tree", "")))
                and HEX64.fullmatch(str(runtime.get("native_sha256", ""))), "Authenticated source/tree/native identity required")
        if sys.platform not in ("linux", "win32"):
            raise Unsupported("Only Linux and Windows graphical execution is supported")
        require(not any(output.is_relative_to(root / scope) for scope in SOURCE_SCOPES), "Evidence must be outside execution source directories")
        for script in SCRIPTS.values():
            regular(root / script)
        runner, policy, case_environment = support_modules(root)
        write_json(output / "source-inputs.json", source)
        write_json(output / "runtime-inputs.json", runtime)
        baseline = verify_stable()
        require(isinstance(baseline, str) and HEX64.fullmatch(baseline), "Custody callback must return a stable SHA-256")
        report.update(source_fingerprint=baseline, source_ledger_sha256=sha(output / "source-inputs.json"),
                      runtime_ledger_sha256=sha(output / "runtime-inputs.json"), execution_policy=policy.identity())
        build_source = runtime.get("native_build", {}).get("source_commit")
        if build_source:
            report["runtime_build_source_equivalent"] = build_source != source["source_commit"]
        authors = {}
        for kind, arm, phase in PLAN:
            label = "-".join((kind, arm, phase))
            require(verify_stable() == baseline, "Source/runtime changed before " + label)
            location = output / label
            location.mkdir()
            evidence = location / (label + "-artifacts")
            evidence.mkdir()
            userdata = output / "userdata" / ("authoring-" + arm if kind == "authoring" else label)
            env = case_environment(userdata)
            for key in list(env):
                if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "STRATA_")) and key != policy.SCALE_ENV:
                    del env[key]
            env.update(CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_SOURCE_TREE=source["source_tree"],
                       CYBERSAND_PAINT_NATIVE_SLICES="0" if arm == "scalar" else "1",
                       CYBERSAND_PAINT_NATIVE_BURST="1" if arm == "native-burst" else "0",
                       CYBERSAND_PAINT_HOTPATH_004="0", CYBERSAND_PAINT_CONTRACT_GATES="0", CYBERSAND_PAINT_CONTRACT_SAME_CYCLE="0",
                       FEATURE_AUTHORING_PHASE=phase, FEATURE_AUTHORING_ARM=arm, FEATURE_AUTHORING_EVIDENCE=str(evidence),
                       STRATA_EVIDENCE=str(evidence), STRATA_REPORT=str(evidence / "strata-controls.json"))
            flags = ("--script", "res://" + SCRIPTS[kind].removeprefix("godot/"))
            if kind == "authoring":
                flags += ("--", "--workbench")
            if sys.platform == "win32":
                flags = ("--rendering-driver", "opengl3_angle", *flags)
            allowance = max(480 if kind == "authoring" else 600, policy.watchdog_seconds("graphical_case_seconds"))
            case = runner.Case(label, flags, allowance, 60.0, requires_display=True)
            entry = {"label": label, "kind": kind, "arm": arm, "phase": phase, "status": "running",
                     "userdata": str(userdata), "evidence": str(evidence), "source_fingerprint": baseline,
                     "selectors": {key: value for key, value in env.items() if key.startswith("CYBERSAND_PAINT_")}}
            report["results"].append(entry)
            write_json(path, report)
            process, failed = runner.run_case(str(godot), case, location, "case", env=env, observe_process_tree=True)
            entry["process"] = process
            write_json(location / "process.json", process)
            try:
                require(not failed and process["status"] == "passed" and process["returncode"] == 0
                        and process["natural_completion"] is True and not process["skip_messages"], "Process did not pass with natural exit")
                footer = terminal_marker(location / process["log"], MARKERS[kind])
                receipt_path = evidence / ("authoring-" + phase + ".json" if kind == "authoring" else
                                           "mainline-feature-water.json" if kind == "water" else "strata-controls.json")
                receipt = read_json(receipt_path)
                if kind == "authoring":
                    captures = authoring_receipt(receipt, footer, phase, arm, source, runtime, evidence, authors.get(arm))
                    identities = process.get("process_tree_resources", {}).get("process_identities", [])
                    require(receipt.get("process_id") in [identity[0] for identity in identities],
                            "Reported engine PID was not observed in the launched process tree")
                    if phase == "author":
                        authors[arm] = receipt
                elif kind == "water":
                    captures = water_receipt(receipt, footer, arm, source, runtime, evidence)
                else:
                    captures = strata_receipt(receipt, footer, source, evidence)
                entry.update(status="passed", receipt=str(receipt_path), receipt_sha256=sha(receipt_path), captures=captures)
            except Exception as error:
                entry.update(status="failed", error=str(error))
                report["errors"].append(label + ": " + str(error))
            require(verify_stable() == baseline, "Source/runtime changed during " + label)
            entry["source_and_runtime_unchanged"] = True
            write_json(path, report)
        require(len(report["results"]) == 10 and all(row["status"] == "passed" for row in report["results"]),
                "The complete ten-process graphical population did not pass")
        report.update(status="passed", completed=True)
    except Unsupported as error:
        report.update(status="unsupported", unsupported_reason=str(error))
        report["errors"].append(str(error))
    except KeyboardInterrupt:
        report.update(status="interrupted")
        report["errors"].append("Campaign interrupted; completed cases do not qualify the remaining population")
    except Exception as error:
        report.update(status="failed")
        report["errors"].append(str(error))
    finally:
        report["unstarted"] = ["-".join(row) for row in PLAN[len(report["results"]):]]
        write_json(path, report)
    return report


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True, help="new evidence directory; never reuse a campaign")
    parser.add_argument("--project-root", type=Path, default=ROOT)
    parser.add_argument("--native-provenance", type=Path, required=True, help="original build source/input/hash manifest")
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.mainline-feature-interactions.v1", "status": "failed", "completed": False,
              "expected_graphical_processes": 10, "results": [], "errors": [], "unstarted": ["-".join(row) for row in PLAN]}
    try:
        root, godot, provenance = args.project_root.resolve(), args.godot.resolve(), args.native_provenance.resolve()
        if sys.platform not in ("linux", "win32"):
            raise Unsupported("Only Linux and Windows graphical execution is supported")
        if not (root / ".git").exists():
            raise Unsupported("Extracted package CLI identity is unsupported; the independent package verifier must authenticate its manifest and call run_population")
        support_modules(root)
        windows = importlib.import_module("run_windows_godot_regressions")
        pins = importlib.import_module("qualify_strata_workbench")
        generated = importlib.import_module("strata_generated_imports").is_generated_strata_import
        runtime = runtime_identity(root, godot, provenance, windows.native_input_paths, pins)
        source = source_identity(root, runtime["native_path"], generated)
        require(os.environ.get("GITHUB_SHA", source["source_commit"]) == source["source_commit"], "Checkout differs from workflow source")
        baseline = canonical_sha({"source": stable_identity(source), "runtime": runtime})

        def verify_stable():
            current = source_identity(root, runtime["native_path"], generated)
            active_runtime = runtime_identity(root, godot, provenance, windows.native_input_paths, pins)
            fingerprint = canonical_sha({"source": stable_identity(current), "runtime": active_runtime})
            require(fingerprint == baseline, "Campaign source or runtime bytes changed")
            return fingerprint

        report = run_population(root=root, godot=godot, output=output, source=source,
                                runtime=runtime, verify_stable=verify_stable)
    except Unsupported as error:
        report.update(status="unsupported", unsupported_reason=str(error))
        report["errors"].append(str(error))
    except Exception as error:
        report["errors"].append(str(error))
    write_json(output / "register.json", report)
    print("MAINLINE_FEATURE_INTERACTIONS " + json.dumps({"status": report["status"], "completed": report["completed"],
          "processes": len(report["results"]), "errors": report["errors"], "register": str(output / "register.json")}), flush=True)
    return 0 if report["status"] == "passed" else 2 if report["status"] == "unsupported" else 1


if __name__ == "__main__":
    raise SystemExit(main())
