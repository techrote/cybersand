"""Separate source-exact local reconnaissance from pinned runtime admission.

The production native-candidate verifier is unchanged and remains the only
route that can mark the native toolchain qualified. Reconnaissance can execute
numerical diagnostics, but never acquires publication or delivery eligibility.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
import native_runtime
import run_candidate_adversarial as admission


def reconnaissance(root, path, target):
    manifest = admission.strict_json(path)
    admission.require(manifest.get("schema") == "cybersand.mechanical-005.native-local-reconnaissance.v1"
        and manifest.get("production_runtime_admissible") is False
        and manifest.get("accepted_runtime_publication") is False
        and manifest.get("owner_physical_acceptance") is False, "Local diagnostic manifest cannot grant runtime admission")
    source, tree, inputs = native_runtime.native_candidate_identity.source(root)
    build = manifest.get("source_commit", "")
    admission.require(bool(admission.SHA1.fullmatch(build)) and admission.git(root, "rev-parse", build + "^{tree}") == manifest.get("source_tree"),
                      "Diagnostic native build source/tree identity mismatch")
    admission.require(manifest.get("source_inputs") == inputs, "Diagnostic native source inputs differ")
    for relative, expected in inputs.items():
        admission.require(admission.sha(admission.blob(root, build, relative).replace(b"\r\n", b"\n")) == expected,
                          "Diagnostic native source commit differs: " + relative)
    admission.require(manifest.get("build_inputs") == native_runtime.inputs(root, build) == native_runtime.inputs(root, source),
                      "Diagnostic native build tooling differs")
    for relative, expected in manifest["build_inputs"].items():
        admission.require(admission.digest(root / relative) == expected, "Uncommitted diagnostic build input: " + relative)
    toolchain = manifest.get("toolchain", {})
    admission.require(toolchain.get("platform") == target and toolchain.get("toolchain_drift") is True
        and toolchain.get("godot_cpp_commit") == "101ae38034304346a46ea9ea84ae156d3e860496"
        and isinstance(toolchain.get("compiler"), str) and toolchain["compiler"].strip()
        and re.fullmatch("[0-9a-f]{64}", toolchain.get("godot_cpp_library_sha256", "")),
        "Diagnostic compiler drift/dependency identity must be explicit")
    admission.require(manifest.get("artifact") == native_runtime.NAMES[target], "Diagnostic native platform/artifact differs")
    library = path.parent / manifest["artifact"]
    admission.require(admission.digest(library) == manifest.get("sha256") and library.stat().st_size == manifest.get("size"),
                      "Diagnostic native bytes differ from recorded build")
    native_runtime.verify_executable(library, target)
    admission.require(manifest.get("build_receipt", {}).get("binary_sha256") == manifest["sha256"],
                      "Diagnostic build receipt does not bind executable bytes")
    return {"manifest": manifest, "manifest_sha256": admission.digest(path), "library": str(library),
            "candidate_source": source, "candidate_tree": tree, "source_inputs_match": True,
            "runtime_path": "addons/cybersand_native/bin/" + library.name,
            "runtime_sha256": manifest["sha256"], "runtime_size": manifest["size"],
            "production_toolchain_qualified": False, "accepted_runtime_publication": False,
            "runtime_admission": "DIAGNOSTIC_ONLY_UNPINNED_COMPILER"}


def verify(root, pinned, diagnostic, target):
    admission.require((pinned is None) != (diagnostic is None), "Choose precisely one native runtime evidence class")
    if diagnostic is not None:
        return reconnaissance(root, diagnostic.resolve(), target)
    result = native_runtime.verify(root, pinned.resolve(), target)
    result["production_toolchain_qualified"] = True
    result["runtime_admission"] = "PINNED_SOURCE_MATCHED_CANDIDATE"
    return result
