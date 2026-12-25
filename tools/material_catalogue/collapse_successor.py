"""COLLAPSE-THEATRE-24: changed laws and looks over the authenticated 235-slot source.

The predecessor is main's exact 235-slot source. It is materialised from Git and put
through the MATERIAL-EXPANSION-23 gate, and through that gate every earlier one, all
unchanged. This module then admits exactly the files named below, at exactly the bytes
reviewed. Every other protected input must still equal the predecessor's, so the
catalogue, the material identities, their capabilities, appearance sources and pair
rules cannot move here at all.

The pins say which bytes were reviewed, not that behaviour is unchanged: the record
names what does change. Execution evidence is separate.
"""
from __future__ import annotations

import functools
import io
from pathlib import Path
import re
import tarfile
import tempfile

import expansion_successor

MISSION = "COLLAPSE-THEATRE-24"
PREDECESSOR = "9d186e783008304e1f98d405c36815d993c1ede7"
RECORD = "docs/audits/2026-12-24-collapse-theatre-24-source-transition.md"
SOURCE_COMMIT: str | None = "14f2192c0d41a9001534be802b640bfa5833a113"
# Written once, after the source commit exists. A later change needs its own successor.
CHANGED: dict = {
    "godot/scripts/material_finish.gd":
        "37a7997144e2ab75879351a10c2dbe5f7640931928e0a2eb22146a12968ecce9",
    "godot/shaders/material_palette.gdshader":
        "a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63",
    "native/include/cybersand/material_finish.hpp":
        "636ce971b935c34e88903b9de726f983332fd7249f5524eab46d2e30e12478e3",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "d0912982e67ec5b04d83d15d686d051971f3b68042ceecb4083c8aaf1dd1e374",
    "native/include/cybersand/world.hpp":
        "0435ce79dc2df485d19491141174304096d4d636f95151bc44d5ea98e6b41c9c",
    "native/src/world.cpp":
        "67f784ef2234ffaed06de87821dbb097e5e81b63f25bb82170971c688e93f91b",
    "native/src/world_base_kernels.inc":
        "2fedfe1fee53eff676ee01b4fc1c51450d0659d2b8cf3e105ad99c163930520a",
    "native/src/world_wave.inc":
        "96b6d17ee3e9381d59e884588f764eb4d3fd51c1a3f5a9f2a5ca7fed82b92dc8",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("collapse theatre: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-235-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Main's 235-slot source as files, for the gate and tests that belong to it. Treat it as read-only."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The expansion gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return expansion_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard)
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = expansion_successor.SUCCESSOR["inputs_lf_sha256"]
    record = [MISSION, PREDECESSOR, commit, prior["source_commit"]]
    for name in sorted(names):
        digest = CHANGED.get(name, before[name])
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest), "full LF SHA-256 required: " + name)
        require(name not in CHANGED or digest != before[name], "named as changed but equal to the predecessor: " + name)
        require(guard.sha(guard._retained_file(repository, commit, name)) == digest, "reviewed source pin mismatch: " + name)
        path = root / name
        require(path.is_file() and not path.is_symlink(), "regular source required: " + name)
        require(guard.sha(path.read_bytes()) == digest, "unreviewed source-byte drift: " + name)
        if name in CHANGED:
            record.extend((name, before[name], digest))
    guard._successor_record(repository, RECORD, record)
    consumers = guard.native_capability_consumers(root)
    require(consumers == sorted((guard.NATIVE_CAPABILITY_CONSUMER, *expansion_successor.READERS)),
            "missing or unadmitted capability consumer")
    return {**prior, "retained_material_rows": expansion_successor.ALLOCATED, "appended_ids": [], "appended_kernels": [],
            "changed_inputs": sorted(CHANGED), "predecessor_commit": PREDECESSOR, "source_commit": commit,
            "input_count": len(names), "record": RECORD, "mission": MISSION, "capability_readers": consumers,
            "disposition": "admitted source; execution evidence is separate", "runtime_execution": False,
            "prior_identity_successor": prior}
