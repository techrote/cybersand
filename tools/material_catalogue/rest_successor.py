"""RESTING-WATER-26: Water at exact rest is left out of the Wave Flow solve, over the authenticated OBJECTSHARD-WORLD-25 source.

The predecessor is main's source after that change was merged. It is materialised from Git
and put through the OBJECTSHARD-WORLD-25 gate, and through that gate every earlier one, all
unchanged. This module then admits exactly the files named below, at exactly the bytes
reviewed. Every other protected input must still equal the predecessor's, so the
catalogue, the material identities, their capabilities, appearance sources and pair
rules cannot move here at all.

The pins say which bytes were reviewed. That the Water is the same is shown by the Wave
suites and the verifying build, not by this file. Execution evidence is separate.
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
import world_successor

MISSION = "RESTING-WATER-26"
PREDECESSOR = "69e12a7b99795f09a93ceb2f7376ed291e87e727"
RECORD = "docs/audits/2026-12-26-resting-water-26-source-transition.md"
SOURCE_COMMIT: str | None = "cc7d7216bca4f2093e862ff11faebc0ce7b4f07b"
# Written once, after the source commit exists. A later change needs its own successor.
CHANGED: dict = {
    "native/include/cybersand/world.hpp":
        "7fe2024e78322f47ca9d2dbef1ed2299c4230053656494dbc3913c4779a11f92",
    "native/src/world_wave.inc":
        "0bfa2aef72abc2f180af4f4bdd82f31e1005b560f1d11145d7c2b508e72a1e14",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("resting water: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-world-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Main's OBJECTSHARD-WORLD-25 source as files, for the gate and tests that belong to it. Treat it as read-only."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The whole-World gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return world_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard)
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = {**expansion_successor.SUCCESSOR["inputs_lf_sha256"], **collapse_successor.CHANGED,
              **world_successor.CHANGED}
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
