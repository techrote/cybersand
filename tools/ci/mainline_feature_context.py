"""Register the ten-process protocol and retained-selection control in broad suites.

Expand the four graphical fixtures into their original arms/phases, retain
ordered author/reopen pairs, and reuse the dedicated campaign's strict reducers.
"""
from __future__ import annotations

from dataclasses import replace
import importlib
from pathlib import Path
import sys

ARMS = ("scalar", "native-single", "native-burst")
SCRIPTS = {"authoring": "test_mainline_feature_authoring",
           "water": "test_mainline_feature_water", "strata": "test_mainline_feature_strata_controls",
           "selection": "test_mainline_feature_water_selection"}
ROUTES = {
    **{SCRIPTS["authoring"] + "_" + arm.replace("-", "_") + "_" + phase:
       ("authoring", arm, phase) for arm in ARMS for phase in ("author", "reopen")},
    **{SCRIPTS["water"] + "_" + arm.replace("-", "_"):
       ("water", arm, "interaction") for arm in ARMS},
    SCRIPTS["strata"]: ("strata", "scalar", "interaction"),
    SCRIPTS["selection"]: ("selection", "native-burst", "interaction"),
}
GRAPHICAL_CASES = frozenset(ROUTES)
PAIRS = tuple(tuple(name for name, route in ROUTES.items()
                   if route[0] == "authoring" and route[1] == arm) for arm in ARMS)
DEPENDENCIES = {reopen: (author,) for author, reopen in PAIRS}


def registered(name: str) -> bool:
    return name in ROUTES


def expand_cases(cases):
    expanded = []
    for case in cases:
        kind = next((key for key, stem in SCRIPTS.items() if case.name == stem), None)
        if kind is None:
            expanded.append(case)
            continue
        for name, (route_kind, _arm, _phase) in ROUTES.items():
            if route_kind == kind:
                flags = case.flags + (("--", "--workbench") if kind in ("authoring", "selection") else ())
                # Observed Linux cases took roughly 35–101s. This provisional
                # 120s scheduling hint is not a Windows result or a watchdog.
                expanded.append(replace(case, name=name, flags=flags, requires_display=True,
                                        weight=max(case.weight, 120.0)))
    return expanded


def group_members(cases):
    present = {case.name for case in cases}
    groups = {}
    for pair in PAIRS:
        found = present.intersection(pair)
        if found and found != set(pair):
            raise RuntimeError("Incomplete mainline-feature author/reopen pair; missing=" + str(sorted(set(pair) - found)))
        for name in pair:
            groups[name] = pair
    return groups


def failed_dependencies(name, results):
    states = {row["name"]: row.get("status") for row in results if row.get("role") == "case"}
    return [producer for producer in DEPENDENCIES.get(name, ()) if states.get(producer) != "passed"]


def prepare_contexts(cases, output: Path):
    group_members(cases)
    selected = [case.name for case in cases if registered(case.name)]
    if not selected:
        return {}
    context = output.resolve() / "mainline-feature-context"
    context.mkdir(exist_ok=False)
    result = {}
    for name in selected:
        kind, arm, _phase = ROUTES[name]
        profile = context / ("authoring-" + arm if kind == "authoring" else name)
        paths = {"APPDATA": profile / "roaming", "LOCALAPPDATA": profile / "local",
                 "XDG_DATA_HOME": profile / "data", "XDG_CONFIG_HOME": profile / "config"}
        for path in paths.values():
            path.mkdir(parents=True, exist_ok=True)
        result[name] = {key: str(path) for key, path in paths.items()}
    return result


def contracts(root: Path):
    directory = root / "tools/mainline_feature"
    if str(directory) not in sys.path:
        sys.path.insert(0, str(directory))
    module = importlib.import_module("run_interactions")
    if Path(module.__file__).resolve() != directory / "run_interactions.py":
        raise RuntimeError("Foreign cumulative receipt reducer")
    if tuple(ROUTES.values()) != module.PLAN + (("selection", "native-burst", "interaction"),):
        raise RuntimeError("Broad-suite cumulative population differs from the dedicated campaign")
    return module


def source_identity(root: Path, native_path: str):
    from strata_generated_imports import is_generated_strata_import
    return contracts(root).source_identity(root, native_path, is_generated_strata_import)


def bind_suite_identity(contexts: dict, identity: dict):
    """Carry the parent's authenticated pins, never a replacement observation."""
    selected = [name for name in contexts if registered(name)]
    if not selected:
        return
    expected = {"MAINLINE_FEATURE_EXPECTED_SOURCE": identity.get("source_commit", identity.get("source_sha")),
                "MAINLINE_FEATURE_EXPECTED_TREE": identity.get("source_tree")}
    for label, field in (("NATIVE", "cybersand_runtime"), ("RAPIER", "rapier_runtime")):
        row = identity.get(field, {})
        expected["MAINLINE_FEATURE_EXPECTED_" + label + "_PATH"] = row.get("path")
        expected["MAINLINE_FEATURE_EXPECTED_" + label + "_SHA256"] = row.get("sha256")
    if any(not isinstance(value, str) or not value for value in expected.values()):
        raise RuntimeError("Cumulative cases require the broad suite's authenticated source/runtime identity")
    for name in selected:
        contexts[name].update(expected)


def begin(name: str, env: dict, output: Path, root: Path):
    """Bind each real child to committed inputs and its isolated profile."""
    module = contracts(root)
    kind, arm, phase = ROUTES[name]
    evidence = (output / (name + "-artifacts")).resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    source_path = evidence / "context-source.json"
    module.require(not source_path.exists(), "Cumulative case evidence directory was reused")
    native_path = "godot/addons/cybersand_native/bin/" + (
        "cybersand_native.windows.x86_64.dll" if sys.platform == "win32" else
        "libcybersand_native.linux.x86_64.so")
    source = source_identity(root, native_path)
    module.require(env.get("MAINLINE_FEATURE_EXPECTED_SOURCE") == source["source_commit"]
                   and env.get("MAINLINE_FEATURE_EXPECTED_TREE") == source["source_tree"]
                   and env.get("MAINLINE_FEATURE_EXPECTED_NATIVE_PATH") == native_path
                   and env.get("MAINLINE_FEATURE_EXPECTED_NATIVE_SHA256") == source["files_sha256"][native_path]
                   and env.get("MAINLINE_FEATURE_EXPECTED_RAPIER_SHA256") == source["files_sha256"].get(
                       env.get("MAINLINE_FEATURE_EXPECTED_RAPIER_PATH"), "missing"),
                   "Cumulative observation differs from the broad suite's authenticated source/runtime pins")
    module.require(env.get("CYBERSAND_SOURCE_REVISION", source["source_commit"]) == source["source_commit"],
                   "Broad-suite source differs from the cumulative fixture")
    module.require(all(env.get(key) and Path(env[key]).is_dir()
                       for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME")),
                   "Cumulative fixture lacks its fresh registered profile")
    import execution_policy
    for key in list(env):
        if key.startswith(("CYBERSAND_", "FEATURE_AUTHORING_", "STRATA_")) and key != execution_policy.SCALE_ENV:
            del env[key]
    env.update(CYBERSAND_SOURCE_REVISION=source["source_commit"], CYBERSAND_SOURCE_TREE=source["source_tree"],
               CYBERSAND_TEST_ARTIFACT_DIR=str(evidence),
               CYBERSAND_PAINT_NATIVE_SLICES="0" if arm == "scalar" else "1",
               CYBERSAND_PAINT_NATIVE_BURST="1" if arm == "native-burst" else "0",
               CYBERSAND_PAINT_HOTPATH_004="0", CYBERSAND_PAINT_CONTRACT_GATES="0",
               CYBERSAND_PAINT_CONTRACT_SAME_CYCLE="0", FEATURE_AUTHORING_PHASE=phase,
               FEATURE_AUTHORING_ARM=arm, FEATURE_AUTHORING_EVIDENCE=str(evidence),
               STRATA_EVIDENCE=str(evidence), STRATA_REPORT=str(evidence / "strata-controls.json"))
    module.write_json(source_path, source)
    return {"source": source, "source_ledger": str(source_path),
            "native_path": native_path, "native_sha256": source["files_sha256"][native_path],
            "fingerprint": module.canonical_sha(module.stable_identity(source))}


def capture(name: str, process: dict, output: Path, root: Path, before: dict, writer=None):
    """Reuse all original readback predicates after an observed natural exit."""
    module = contracts(root)
    module.require(process.get("status") == "passed" and process.get("returncode") == 0
                   and process.get("natural_completion") is True and not process.get("skip_messages"),
                   "Cumulative process did not complete naturally")
    current = source_identity(root, before["native_path"])
    module.require(module.canonical_sha(module.stable_identity(current)) == before["fingerprint"],
                   "Cumulative case source/runtime changed during execution")
    kind, arm, phase = ROUTES[name]
    evidence = (output / (name + "-artifacts")).resolve()
    marker = "MAINLINE_FEATURE_WATER_SELECTION " if kind == "selection" else module.MARKERS[kind]
    footer = module.terminal_marker(output / process["log"], marker)
    receipt_path = evidence / ("authoring-" + phase + ".json" if kind == "authoring" else
                               "mainline-feature-water.json" if kind == "water" else
                               "mainline-feature-water-selection.json" if kind == "selection" else "strata-controls.json")
    receipt = module.read_json(receipt_path)
    source, runtime = before["source"], {"native_sha256": before["native_sha256"]}
    if kind == "authoring":
        prior = None
        if phase == "reopen":
            module.require(isinstance(writer, dict) and writer.get("status") == "passed"
                           and writer.get("name") == DEPENDENCIES[name][0], "Fresh reopen lacks a successful author process")
            proof = writer.get("mainline_feature", {})
            module.require(proof.get("source_fingerprint") == before["fingerprint"],
                           "Author/reopen source or runtime fingerprints differ")
            path = Path(proof.get("receipt", ""))
            expected = (output / (writer["name"] + "-artifacts") / "authoring-author.json").resolve()
            module.require(path == expected and module.sha(path) == proof.get("receipt_sha256"),
                           "Author process receipt changed or has an unrelated path")
            prior = module.read_json(path)
        captures = module.authoring_receipt(receipt, footer, phase, arm, source, runtime, evidence, prior)
        observed = process.get("process_tree_resources", {}).get("process_identities", [])
        module.require(receipt.get("process_id") in [identity[0] for identity in observed],
                       "Reported engine PID was not observed in the launched process tree")
    elif kind == "water":
        captures = module.water_receipt(receipt, footer, arm, source, runtime, evidence)
    elif kind == "selection":
        captures = selection_receipt(module, receipt, footer, source, runtime, evidence)
    else:
        captures = module.strata_receipt(receipt, footer, source, evidence)
    return {"schema": "mainline-feature-broad-case-v1", "route": [kind, arm, phase],
            "status": "passed", "source_commit": source["source_commit"], "source_tree": source["source_tree"],
            "native_sha256": before["native_sha256"], "source_fingerprint": before["fingerprint"],
            "source_ledger": before["source_ledger"], "receipt": str(receipt_path),
            "receipt_sha256": module.sha(receipt_path), "captures": captures,
            "source_and_runtime_unchanged": True}


def selection_receipt(module, receipt, footer, source, runtime, evidence):
    """Retain the additional control's Apply/refusal/fresh Restore/Load boundaries."""
    module.require(receipt.get("schema") == "mainline-feature-water-selection-v1"
                   and receipt.get("source") == source["source_commit"] and receipt.get("tree") == source["source_tree"]
                   and receipt.get("native_sha256") == runtime["native_sha256"], "Wrong-source native paint selection control")
    module.require(type(receipt.get("assertions")) is int and receipt["assertions"] >= 69
                   and receipt.get("failures") == 0 and footer.get("assertions") == receipt["assertions"]
                   and footer.get("failures") == 0 and receipt.get("display") in ("X11", "Wayland", "Windows"),
                   "Incomplete graphical native selection control")
    names = {"before", "retained", "refused", "restored", "loaded"}
    states = receipt.get("selections", {})
    module.require(set(states) == names and len(footer.get("selections", [])) == 5
                   and set(footer["selections"]) == names, "Native selection control dropped a boundary")
    authored = states["before"].get("authored")
    module.require(type(authored) is int and authored != 31, "Native-only material must challenge the legacy authored boundary")
    for name in names:
        row = states[name]
        expected = authored if name in ("restored", "loaded") else 31
        module.require(row.get("authored") == authored and row.get("editor") == expected
                       and row.get("picker") == expected and module.positive(row.get("generation")),
                       "Native paint choice or authored selection changed at " + name)
    module.require(states["retained"]["generation"] > states["before"]["generation"]
                   and states["refused"]["generation"] == states["retained"]["generation"]
                   and states["restored"]["generation"] > states["retained"]["generation"]
                   and states["loaded"]["generation"] > states["restored"]["generation"]
                   and states["refused"].get("policy") == states["retained"].get("policy")
                   and states["loaded"].get("policy") == states["before"].get("policy"),
                   "Native selection owner/refusal or saved-policy boundary differs")
    captures = receipt.get("captures", [])
    module.require(len(captures) == 1 and captures[0].get("name") == "retained-selection-fresh-load",
                   "Native selection graphical evidence is incomplete")
    return {captures[0]["screenshot"]: module.png(evidence, captures[0]["screenshot"])}
