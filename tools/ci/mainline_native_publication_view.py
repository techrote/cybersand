"""Pure fresh-build native publication view with complete embedded source custody.

Call the existing full-bundle verifier first. This transformation preserves the
actual fresh build's complete manifest and receipts. It authenticates internal
consistency, not CI execution, loaded code, or physical owner acceptance.
"""
from __future__ import annotations

import copy
import hashlib
import json
import re
from pathlib import PurePosixPath

KIND = "source-matched-pubpres-mainline-draft-runtime"
BINDING_SCHEMA = "pubpres-native-identical-input-reuse-v1"
CUSTODY_SCHEMA = "mainline-fresh-build-manifest-custody-v1"
STATUSES = {"built-not-executed", "validated-development-runtime"}
MAX_NATIVE_INPUTS = 1024


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def canonical_bytes(value: object) -> bytes:
    return (json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + "\n").encode("utf-8")


def _hex(value: object, length: int) -> bool:
    return isinstance(value, str) and re.fullmatch(r"[0-9a-f]{" + str(length) + r"}", value) is not None


def _input_map(value: object, label: str, *, allow_scripts: bool) -> dict[str, str]:
    require(isinstance(value, dict) and bool(value), label + " must be a nonempty map")
    for path, digest in value.items():
        require(isinstance(path, str) and 0 < len(path) <= 256 and path != "."
                and not path.startswith("/") and ":" not in path and "\\" not in path
                and str(PurePosixPath(path)) == path and ".." not in PurePosixPath(path).parts
                and _hex(digest, 64), "Invalid " + label + " entry")
        require(allow_scripts or not path.endswith(".gd"), label + " promises a script")
    return value


def _full_manifest(raw: bytes) -> dict:
    require(isinstance(raw, bytes), "Original manifest must be exact bytes")
    try:
        value = json.loads(raw.decode("utf-8"))
        canonical = canonical_bytes(value)
    except (ValueError, TypeError, UnicodeError) as exc:
        raise ValueError("Malformed original full manifest") from exc
    require(isinstance(value, dict) and raw == canonical,
            "Original full manifest must use the publisher's exact canonical bytes")
    require("native_input_binding" not in value and "full_build_custody" not in value,
            "Expected original full build manifest, not an existing publication view")
    require(type(value.get("schema_version")) is int and value["schema_version"] == 1,
            "Unsupported full manifest schema")
    require(isinstance(value.get("platform"), str) and value["platform"] in {"linux", "windows"}
            and isinstance(value.get("status"), str) and value["status"] in STATUSES,
            "Unsupported full manifest platform or status")
    for key in ("source_commit", "source_tree", "build_commit"):
        require(_hex(value.get(key), 40), "Invalid fresh-build " + key)
    require(value["build_commit"] == value["source_commit"],
            "Fresh build and application source must be the same checkpoint")
    require(_hex(value.get("sha256"), 64) and type(value.get("size")) is int and value["size"] > 0,
            "Invalid fresh runtime identity")
    require(isinstance(value.get("artifact"), str) and bool(value["artifact"]),
            "Missing runtime artifact identity")
    require(isinstance(value.get("toolchain"), str) and bool(value["toolchain"]),
            "Missing original toolchain record")
    if value["status"] == "validated-development-runtime":
        require(_hex(value.get("validation_sha256"), 64), "Missing actual validation receipt identity")
    native = _input_map(value.get("source_inputs"), "native source inputs", allow_scripts=False)
    build = _input_map(value.get("build_inputs"), "full build inputs", allow_scripts=True)
    require(len(native) <= MAX_NATIVE_INPUTS, "Native source map exceeds observer schema capacity")
    for path in native.keys() & build.keys():
        require(native[path] == build[path], "Conflicting native/build input identity")
    return value


def make_native_publication_view(original_manifest_bytes: bytes) -> dict:
    """Project exact full-build bytes without changing their source or identities."""
    full = _full_manifest(original_manifest_bytes)
    complete = dict(full["source_inputs"])
    complete.update({path: digest for path, digest in full["build_inputs"].items()
                     if not path.endswith(".gd")})
    require(0 < len(complete) <= MAX_NATIVE_INPUTS,
            "Complete non-script build map exceeds existing observer schema capacity")
    digest = hashlib.sha256(original_manifest_bytes).hexdigest()
    identity = {key: full[key] for key in ("source_commit", "source_tree")}
    view = copy.deepcopy(full)
    del view["build_inputs"]
    view["kind"] = KIND
    view["native_input_binding"] = {
        "schema": BINDING_SCHEMA,
        "binary_sha256": full["sha256"],
        "dependency_builder_commit": full["build_commit"],
        "production_runtime_promotion": False,
        "original_manifest_sha256": digest,
        "original_build": dict(identity),
        "application": dict(identity),
        "build_inputs_sha256": dict(sorted(complete.items())),
        "scope": (
            "Fresh same-source native build publication view. The legacy schema name "
            "does not denote predecessor binary reuse. This map retains every native "
            "source and every non-GDScript full-ledger entry; the complete unmodified "
            "application/build ledger and original validation identity are embedded "
            "in full_build_custody and must be independently verified."
        ),
    }
    view["full_build_custody"] = {
        "schema": CUSTODY_SCHEMA,
        "manifest_sha256": digest,
        "manifest_size": len(original_manifest_bytes),
        "encoding": "UTF-8 JSON; indent=2; sorted keys; LF final newline",
        "manifest": copy.deepcopy(full),
    }
    return view


def verify_native_publication_view(view: dict, expected_original_bytes: bytes | None = None) -> dict:
    """Return full custody after exact view checks, additional to CI/binary checks."""
    require(isinstance(view, dict), "Publication view must be an object")
    custody = view.get("full_build_custody")
    require(isinstance(custody, dict) and isinstance(custody.get("manifest"), dict),
            "Missing complete embedded full build custody")
    raw = canonical_bytes(custody["manifest"])
    if expected_original_bytes is not None:
        require(isinstance(expected_original_bytes, bytes) and raw == expected_original_bytes,
                "Embedded full manifest differs from original bundle bytes")
    expected = make_native_publication_view(raw)
    require(canonical_bytes(view) == canonical_bytes(expected),
            "Publication view or embedded full custody was modified")
    return copy.deepcopy(custody["manifest"])
