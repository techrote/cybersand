"""OBJECTSHARD-WORLD-25: the whole World can break, over the authenticated COLLAPSE-THEATRE-24 source.

The predecessor is main's source after that change was merged. It is materialised from Git
and put through the COLLAPSE-THEATRE-24 gate, and through that gate every earlier one, all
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

import collapse_successor
import expansion_successor

MISSION = "OBJECTSHARD-WORLD-25"
PREDECESSOR = "b7b9a0092d76926319fb8d2716094d4ab42ddc23"
RECORD = "docs/audits/2026-12-25-objectshard-world-25-source-transition.md"
SOURCE_COMMIT: str | None = "307a6f2a3539981536c77075bf301ea5d034d49e"
# Written once, after the source commit exists. A later change needs its own successor.
CHANGED: dict = {
    "native/include/cybersand/material_mechanical_compat.hpp":
        "0a71452598013b89f4632d5cc984184545b82132220908fa00808a1124606b66",
    "native/include/cybersand/world.hpp":
        "81db7555a8c059cad2eec1ca57837db8608dd67ccde7313a3fcc21403f013bd4",
    "native/src/world.cpp":
        "d7946d8fa0cb27b951593031b93d43d0a09ca9a0445a5e0079a4dab29e96fe2f",
    "native/src/world_wave.inc":
        "9750d63616a50a5a9df2f9099e4cdfbad0525b813c268c99a681ea3de5801d26",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "5737a385101d1648b4e48b9c0f4277ec0269226310c7d986b35c010c2561c8d7",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("objectshard world: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-collapse-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Main's COLLAPSE-THEATRE-24 source as files, for the gate and tests that belong to it. Treat it as read-only."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The collapse gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return collapse_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard)
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = {**expansion_successor.SUCCESSOR["inputs_lf_sha256"], **collapse_successor.CHANGED}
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
