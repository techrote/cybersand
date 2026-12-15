"""Run the complete retained Water graphical population in both broad suites."""
from __future__ import annotations

from dataclasses import replace
from pathlib import Path
import sys

import mainline_feature_context as cumulative

ROOT = Path(__file__).resolve().parents[2]
DIRECTORY = ROOT / "tools/water_dynamics"
if str(DIRECTORY) not in sys.path:
    sys.path.insert(0, str(DIRECTORY))
import application_contract as contract
if Path(contract.__file__).resolve() != DIRECTORY / "application_contract.py":
    raise RuntimeError("Foreign Water graphical receipt contract")

SCRIPT = "test_water_dynamics_graphical"
SCENES = contract.SCENES
ROUTES = {SCRIPT + "_" + scene.replace("-", "_"): scene for scene in SCENES}
GRAPHICAL_CASES = frozenset(ROUTES)
PAIRS = ()
DEPENDENCIES = {}


def registered(name: str) -> bool:
    return name in ROUTES


def expand_cases(cases):
    expanded = []
    for case in cases:
        if case.name != SCRIPT:
            expanded.append(case)
            continue
        for name in ROUTES:
            expanded.append(replace(case, name=name, requires_display=True,
                                    timeout=contract.GRAPHICAL_SECONDS, weight=max(case.weight, 120.0)))
    return expanded


def group_members(cases):
    return {}  # Every scene starts independently and runs the complete thirteen-profile population.


def failed_dependencies(name, results):
    return []


def prepare_contexts(cases, output: Path):
    selected = [case.name for case in cases if registered(case.name)]
    if not selected:
        return {}
    context = output.resolve() / "water-dynamics-context"
    context.mkdir(exist_ok=False)
    result = {}
    for name in selected:
        profile = context / name
        paths = {"APPDATA": profile / "roaming", "LOCALAPPDATA": profile / "local",
                 "XDG_DATA_HOME": profile / "data", "XDG_CONFIG_HOME": profile / "config",
                 "XDG_CACHE_HOME": profile / "cache"}
        for path in paths.values():
            path.mkdir(parents=True)
        result[name] = {key: str(path) for key, path in paths.items()}
    return result


def bind_suite_identity(contexts: dict, identity: dict):
    selected = [name for name in contexts if registered(name)]
    if not selected:
        return
    expected = {"WATER_DYNAMICS_EXPECTED_SOURCE": identity.get("source_commit", identity.get("source_sha")),
                "WATER_DYNAMICS_EXPECTED_TREE": identity.get("source_tree")}
    for label, field in (("NATIVE", "cybersand_runtime"), ("RAPIER", "rapier_runtime")):
        row = identity.get(field, {})
        expected["WATER_DYNAMICS_EXPECTED_" + label + "_PATH"] = row.get("path")
        expected["WATER_DYNAMICS_EXPECTED_" + label + "_SHA256"] = row.get("sha256")
    if any(not isinstance(value, str) or not value for value in expected.values()):
        raise RuntimeError("Water graphical cases require the broad suite's authenticated source/runtime identity")
    for name in selected:
        contexts[name].update(expected)


def source_identity(root: Path, native_path: str):
    return cumulative.source_identity(root, native_path)


def begin(name: str, env: dict, output: Path, root: Path, writer=None):
    module = cumulative.contracts(root)
    scene = ROUTES[name]
    evidence = (output / (name + "-artifacts")).resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    source_path = evidence / "context-source.json"
    module.require(not source_path.exists(), "Water graphical evidence directory was reused")
    native_path = "godot/addons/cybersand_native/bin/" + (
        "cybersand_native.windows.x86_64.dll" if sys.platform == "win32" else
        "libcybersand_native.linux.x86_64.so")
    source = source_identity(root, native_path)
    module.require(env.get("WATER_DYNAMICS_EXPECTED_SOURCE") == source["source_commit"]
                   and env.get("WATER_DYNAMICS_EXPECTED_TREE") == source["source_tree"]
                   and env.get("WATER_DYNAMICS_EXPECTED_NATIVE_PATH") == native_path
                   and env.get("WATER_DYNAMICS_EXPECTED_NATIVE_SHA256") == source["files_sha256"][native_path]
                   and env.get("WATER_DYNAMICS_EXPECTED_RAPIER_SHA256") == source["files_sha256"].get(
                       env.get("WATER_DYNAMICS_EXPECTED_RAPIER_PATH"), "missing"),
                   "Water observation differs from the broad suite's authenticated source/runtime pins")
    module.require(env.get("CYBERSAND_SOURCE_REVISION", source["source_commit"]) == source["source_commit"],
                   "Broad-suite source differs from the Water graphical fixture")
    module.require(all(env.get(key) and Path(env[key]).is_dir() and not any(Path(env[key]).iterdir())
                       for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")),
                   "Water graphical fixture lacks a fresh registered scene profile")
    frames = evidence / "frames"
    frames.mkdir(exist_ok=False)
    env.update(WATER_DYNAMICS_SCENE=scene, WATER_DYNAMICS_OUTPUT=str(frames),
               CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_SOURCE_TREE=source["source_tree"],
               CYBERSAND_TEST_ARTIFACT_DIR=str(evidence))
    module.write_json(source_path, source)
    return {"source": source, "source_ledger": str(source_path), "scene": scene,
            "frames": str(frames), "native_path": native_path,
            "native_sha256": source["files_sha256"][native_path],
            "fingerprint": module.canonical_sha(module.stable_identity(source))}


def capture(name: str, process: dict, output: Path, root: Path, before: dict, writer=None):
    module = cumulative.contracts(root)
    module.require(process.get("status") == "passed" and process.get("returncode") == 0
                   and process.get("natural_completion") is True and not process.get("skip_messages"),
                   "Water graphical process did not complete naturally")
    current = source_identity(root, before["native_path"])
    module.require(module.canonical_sha(module.stable_identity(current)) == before["fingerprint"],
                   "Water graphical source/runtime changed during execution")
    scene = ROUTES[name]
    evidence = (output / (name + "-artifacts")).resolve()
    frames = evidence / "frames"
    module.require(before["scene"] == scene and Path(before["frames"]) == frames,
                   "Water graphical scene context differs from registration")
    log = output / process["log"]
    receipt = contract.graphical_receipt(log.read_text(encoding="utf-8", errors="replace"), frames, scene)
    module.require(module.terminal_marker(log, contract.RESULT_MARKER) == receipt["footer"],
                   "Water graphical completion is not terminal")
    captures = receipt["captures"]
    receipt.update(schema="water-dynamics-broad-receipt-v1", source_commit=current["source_commit"],
                   source_tree=current["source_tree"], native_sha256=before["native_sha256"],
                   source_fingerprint=before["fingerprint"], captures=captures)
    receipt_path = evidence / "water-dynamics-graphical.json"
    module.write_json(receipt_path, receipt)
    return {"schema": "water-dynamics-broad-case-v1", "status": "passed", "scene": scene,
            "source_commit": current["source_commit"], "source_tree": current["source_tree"],
            "native_sha256": before["native_sha256"], "source_fingerprint": before["fingerprint"],
            "source_ledger": before["source_ledger"], "receipt": str(receipt_path),
            "receipt_sha256": module.sha(receipt_path), "captures": captures,
            "source_and_runtime_unchanged": True}
