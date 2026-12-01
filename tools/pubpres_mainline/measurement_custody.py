"""Bind a raw gameplay capture to its application before selecting a measurement reader."""
from __future__ import annotations

import hashlib
import json
import re
import subprocess
from pathlib import Path

from measurement_observer import EvidenceError


def require(ok, message):
    if not ok:
        raise EvidenceError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def git_bytes(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def registered_sources(driver, candidate):
    registration = json.loads((driver / "tools/pubpres_mainline/performance-registration.json").read_bytes())
    require(re.fullmatch(r"[0-9a-f]{40}", candidate) and candidate not in
            (registration["accepted_main"], registration["owner_reference"]), "invalid or ambiguous candidate registration")
    return {"M": registration["accepted_main"], "P": registration["owner_reference"], "C": candidate}


def source_blob_digest(root, commit, relative):
    blob = git_bytes(root, "show", commit + ":" + relative)
    pointer = re.fullmatch(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize [0-9]+\n", blob)
    return pointer[1].decode() if pointer else sha(blob)


def admit_capture(receipt_path, *, role, registered, source_root, native_binary=None):
    """Verify an original trace and app/native resource identities before any arm reduction.

    A standalone focus uses the selected application's committed native LFS object.
    The comparative driver passes the hash from its independently verified native
    build manifest and exact-input binding. Both routes check the loaded-project
    resource hash recorded by the process.
    """
    require(role in registered, "unknown application role")
    commit = registered[role]
    tree = git_bytes(source_root, "rev-parse", "--verify", commit + "^{tree}").decode().strip()
    raw = receipt_path.read_bytes()
    data = json.loads(raw)
    identity = data.get("source_identity", {})
    require(identity.get("source_sha") == commit, "receipt source differs from registered application role")
    trace = receipt_path.with_name(receipt_path.stem + "-events.jsonl").read_bytes()
    require(sha(trace) == data.get("trace_sha256"), "raw event trace digest changed")
    rows = [json.loads(line) for line in trace.splitlines()]
    require(rows and rows[0].get("event") == "identity" and rows[0].get("source") == identity
            and rows[0].get("fixture") == data.get("fixture"), "trace and receipt source or fixture differ")
    files = identity.get("files", {})
    for relative in ("scripts/main.gd", "scripts/physical_actor_session.gd", "scripts/simulation_worker.gd",
                     "scripts/workbench_physics_bridge.gd", "scripts/rapier_physics_bridge.gd", "project.godot"):
        require(files.get("res://" + relative) == source_blob_digest(source_root, commit, "godot/" + relative),
                "observed application resource disagrees with selected source: " + relative)
    platform = data.get("platform")
    require(platform in ("Windows", "Linux"), "unknown observed platform")
    filename = "cybersand_native.windows.x86_64.dll" if platform == "Windows" else "libcybersand_native.linux.x86_64.so"
    relative = "addons/cybersand_native/bin/" + filename
    expected = native_binary or source_blob_digest(source_root, commit, "godot/" + relative)
    require(files.get("res://" + relative) == expected, "observed native resource differs from source-bound native binary")
    rapier = ("libgodot_rapier.windows.x86_64-pc-windows-msvc.dll" if platform == "Windows" else
              "libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")
    relative = "addons/godot-rapier2d/bin/" + rapier
    require(files.get("res://" + relative) == source_blob_digest(source_root, commit, "godot/" + relative), "Rapier runtime differs")
    custody = {"role":role, "application_commit":commit, "application_tree":tree, "native_sha256":expected,
               "rapier_sha256":files["res://" + relative], "engine_sha256":identity.get("engine_sha256"),
               "receipt_sha256":sha(raw), "trace_sha256":sha(trace)}
    return data, rows[1:], custody
