#!/usr/bin/env python3
"""Explicitly join a GDS-only application to the unchanged genuine 02ee DLL.

The existing producer verifier runs against a separate clean 02ee checkout.
Its manifest is never edited and its source guard is never relaxed. A separate
exact input-equality proof authorizes the same binary in the new application.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
from pathlib import Path
import sys

COMPILED_SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
COMPILED_TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
NATIVE_SHA256 = "f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad"
TOOLS = "tools/admission_003/native_cadence_006b"
BUILD_SUPPORT = (
    "third_party/native-toolchain.lock.json", "tools/build_native_extension_windows.sh",
    "tools/ci/native_build_configuration.py", "godot/third_party/rapier2d.lock.json",
    "godot/addons/cybersand_native/cybersand_native.gdextension",
    "godot/addons/godot-rapier2d/godot-rapier2d.gdextension",
    "godot/addons/godot-rapier2d/runtime-provenance.windows.json",
)


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def load_module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def application_tools(root):
    root = root.resolve()
    sys.path.insert(0, str(root / TOOLS))
    qualification = load_module(root / TOOLS / "qualification_application.py", "_006b_quiescence_original_selector")
    fixed = load_module(root / TOOLS / "run_production_policy_abba.py", "_006b_quiescence_application_tools")
    require(qualification.ROOT == fixed.ROOT == root and qualification.runner is fixed.runner
            and qualification.windows is fixed.windows, "Application helpers escaped clean application checkout")
    return qualification, fixed


def authenticate(qualification, fixed, producer_root, candidate, application_source):
    producer_root, candidate = producer_root.resolve(), candidate.resolve()
    application_root = fixed.ROOT
    require(producer_root != application_root, "Producer and new application require separate checkouts")
    windows = qualification.windows
    source = fixed.source_identity(application_source)
    require(windows.git(producer_root, "rev-parse", "HEAD").decode().strip() == COMPILED_SOURCE
            and windows.git(producer_root, "rev-parse", "HEAD^{tree}").decode().strip() == COMPILED_TREE,
            "Original native producer source is not frozen02ee")
    verifier = Path(windows.__file__).resolve()
    relative = verifier.relative_to(application_root).as_posix()
    expected_verifier = windows.git(producer_root, "show", "HEAD:" + relative)
    require(verifier.read_bytes() == expected_verifier, "Original strict Windows runtime verifier changed")
    identity_path = application_root / "tools/ci/native_candidate_identity.py"
    require(identity_path.read_bytes() == windows.git(producer_root, "show", "HEAD:tools/ci/native_candidate_identity.py"),
            "Original strict native candidate verifier changed")
    # This unchanged verifier continues to require manifest source/tree ==02ee.
    runtime = windows.verify_retained_runtime(producer_root, native_candidate=candidate)
    require(runtime["runtime_source_commit"] == runtime["runtime_build_commit"] == COMPILED_SOURCE
            and runtime["cybersand_runtime"]["sha256"] == NATIVE_SHA256,
            "Different genuine compiled runtime")
    import native_candidate_identity
    require(Path(native_candidate_identity.__file__).resolve() == identity_path, "Native verifier import escaped application")
    current_commit, current_tree, inputs = native_candidate_identity.source(application_root)
    require(current_commit == source["commit"] and current_tree == source["tree"]
            and len(inputs) == 157 and inputs == runtime["native_source_inputs"],
            "Current application changes the genuine157 compiled input population")
    support = {}
    for name in BUILD_SUPPORT:
        original = windows.git(producer_root, "show", "HEAD:" + name)
        current = application_root / name
        require(current.read_bytes() == original, "Native/dependency support changed: " + name)
        support[name] = sha(current)
    for name, key in ((windows.NATIVE, "cybersand_runtime"), (windows.RAPIER, "rapier_runtime")):
        path = application_root / name
        require(path.is_file() and path.stat().st_size == runtime[key]["size"]
                and sha(path) == runtime[key]["sha256"] and path.read_bytes().startswith(b"MZ"),
                "Actual new-application binary differs from independently verified producer")
        require(windows.git(application_root, "show", "HEAD:" + name)
                == windows.git(producer_root, "show", "HEAD:" + name), "Canonical runtime pointer changed")
    return {"schema": "cybersand.006b.identical-native-input-reuse.v1", "application_source": source,
        "compiled_source": COMPILED_SOURCE, "compiled_tree": COMPILED_TREE,
        "original_verified_runtime": runtime, "exact_compiled_input_count": 157,
        "exact_compiled_inputs": inputs, "unchanged_build_and_dependency_support": support,
        "original_runtime_verifier_sha256": sha(verifier), "original_candidate_verifier_sha256": sha(identity_path),
        "candidate_provenance_sha256": sha(candidate / "candidate-provenance.json"),
        "manifest_rewritten": False, "new_native_build_claimed": False,
        "scope": "Original strict verifier on sealed02ee; separate exact157-input and actual binary equality on the new GDS application"}
