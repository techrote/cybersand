"""Explicit development publication paths; no arbitrary branch or path override."""
from __future__ import annotations

CLOSURE_REF = "refs/heads/integration/material-renaissance-performance-closure-004"
NATIVE_PATHS = frozenset((
    "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/cybersand_native/runtime-provenance.linux.json",
    "godot/addons/cybersand_native/runtime-provenance.json",
))
RECIPROCAL_RUNTIMES = {
    "linux": "godot/tools/gentek_reciprocal",
    "windows": "godot/tools/gentek_reciprocal.exe",
}
RECIPROCAL_BINDINGS = {
    "linux": "godot/tools/swarm004-runtime.linux.json",
    "windows": "godot/tools/swarm004-runtime.windows.json",
}
RECIPROCAL_PATHS = frozenset((*RECIPROCAL_RUNTIMES.values(), *RECIPROCAL_BINDINGS.values()))


def paths(reference: str | None) -> frozenset[str]:
    # The original route remains exactly four paths. Only the named successor
    # can renew its existing source-dependent CLI, after its additional gates.
    return NATIVE_PATHS | RECIPROCAL_PATHS if reference == CLOSURE_REF else NATIVE_PATHS
