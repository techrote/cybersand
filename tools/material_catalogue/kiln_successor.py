"""Authenticate the kiln, wet recovery and repair stock additions."""
from __future__ import annotations

import functools
import io
from pathlib import Path
import re
import tarfile
import tempfile

import collapse_successor
import expansion_successor
import rest_successor
import world_successor

import district_successor

import workshop_successor

MISSION = "KILN-STOCK-27"
PREDECESSOR = "ce03dcca58ff126a5324865b70f36cecb2faac66"
RECORD = "docs/audits/2026-12-27-kiln-source-transition.md"
SOURCE_COMMIT = "9e24039d2cef3038988c1a757f4c75ca01c20a7e"
RETAINED = 302
ALLOCATED = 310
NAMES = (
    "fireclay", "kiln-shelf", "char-board", "drench-pad",
    "drain-cord", "slip-grout", "stitch-plate", "ash-cement",
)
CHANGED = {
    "docs/reference/liquid-policy-wire-vectors.json":
        "f61385dff4a0d2d8f5db4de826cf5a67cef85587032cc5ba6a8194be5fdf078a",
    "docs/reference/liquid-solver-capability-matrix.json":
        "5d6bbdad9876beda4a24a5ed3a7eef9991c216e2867e8f09371d1ef6a87680e4",
    "godot/scripts/cell_world.gd":
        "292fea3ca161225600abf56a56f48a48668f054488dd5036462890ebcd31d90a",
    "godot/scripts/material_appearance_lut.gd":
        "c4e7a2b62af8d60e0fe4b1248f54ac558e699e3cd7528daf1c2e43d97f5c4f08",
    "godot/shaders/material_palette.gdshader":
        "0e88704ac48d67117b6729de5ce113bdd08d3df89fc17d788a22902bf1a935d7",
    "materials/catalogue/catalogue.json":
        "24fb5a04c2499dd25695521e2962d811798b42225be943827f6f7080afe3b4f6",
    "native/include/cybersand/liquid_policy_catalogue.hpp":
        "01d1ba4c3dcc80ed50c372ee8dfe0c3d33be5aeeb19139283901f62296adaa68",
    "native/include/cybersand/material.hpp":
        "0c58372b33315b97b0f837b2cc4b16b5037c5c3ad5ec12a9b1866b71207f3f62",
    "native/include/cybersand/material_appearance.hpp":
        "dbddeb399d78181eb088494942d12b959fe5f0560aa3e07fe85ab4fd4fb9ea5d",
    "native/include/cybersand/material_capabilities.hpp":
        "3e6916df5f338820fbc484f459bc22642cb9cda47103297a1b4ea0bcd80c64b9",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "6ae17ffb61b0fe8cc4d99a2b90e16194b01da1d127f039fedca3cc5bbb0603b4",
    "native/src/world.cpp":
        "52e4ec181c09c723a1ade719d7eb12b3327a1c94a751ed608c02f46b4bf1a2b2",
    "native/src/world_base_kernels.inc":
        "885204f0df571afc98f028f74f337685cc8267bed792532c50eb46e3c18cee5f",
    "native/src/world_compound_kernels.inc":
        "8a169e3c56385b81791c560c8155fa7faefc45e256df89c3b2943ec30aa4867f",
    "native/src/world_expansion_kernels.inc":
        "e8f05da7c78b4e3badb44e068f26461f7e2d55d312432684c701c530a79c6c5b",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "854052c3491a68975a7cf932dfea265e80dae1c08f415ff09379a5d910dc9620",
    "tools/material_catalogue/compiler.py":
        "f313cf6464b3a606010c3a00dc3fb61d6cd804208e8cee829af0146d70d80cc2",
    "tools/material_catalogue/native_capabilities.py":
        "15755844228d7c724398b45288526448bf1646d1b977d1b3803381ad9b49ab45",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("kiln stock: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-workshop-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Retain the 302-slot checkpoint for its own gate and tests."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The workshop gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return workshop_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


def facts(before: dict, after: dict, material_before: bytes, material_after: bytes, guard) -> dict:
    require = functools.partial(_require, guard)
    old, new = before["native"], after["native"]
    require(before["schema_version"] == after["schema_version"] == 5 and before["scope"] == after["scope"]
            and set(old) == set(new), "catalogue schema and scope must be retained")
    require(new["identity"] == {**old["identity"], "allocated_slots": ALLOCATED},
            "only the slot count may change in the identity")
    require(len(old["materials"]) == RETAINED and len(new["materials"]) == ALLOCATED
            and new["materials"][:RETAINED] == old["materials"], "prior material descriptors changed")
    require([(row["id"], row["name"]) for row in new["materials"][RETAINED:]] == list(enumerate(NAMES, RETAINED)),
            "appended identities differ from the reviewed roster")
    caps, appearance = old["capabilities"].copy(), old["appearance"].copy()
    require(len(caps) == len(appearance) == 512, "both material pages required")
    for index in range(RETAINED, ALLOCATED):
        caps[index] = dict(id=index, valid=True, current_rule=True, hard_surface=True,
                           granular_support=False, free_leveling_liquid=False, pair_participant=False)
        appearance[index] = dict(id=index, visual_state_source=1)
    require(new["capabilities"] == caps, "unexpected capability change")
    require(new["appearance"] == appearance, "unexpected projected condition")
    require(new["interactions"] == old["interactions"], "retained pairs or coverage changed")
    prior = guard._material_enum(material_before, wide=True)
    current = guard._material_enum(material_after, wide=True)
    expected = [(name.title().replace("-", ""), str(i)) for i, name in enumerate(NAMES, RETAINED)]
    require(current == prior + expected, "native material prefix or ID assignment changed")
    for row in new["materials"][RETAINED:]:
        require(row["kernel"] == 34 and row["state"] == 1 and not row["movable"]
                and row["maximum_write_radius"] == 1, "unexpected stock rule or footprint")
    return dict(retained_material_rows=RETAINED, appended_ids=list(range(RETAINED, ALLOCATED)),
                appended_kernels=[], explicit_new_hard_surface_ids=list(range(RETAINED, ALLOCATED)),
                material_id_bits=16)


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard) | workshop_successor.ADDED
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = {**expansion_successor.SUCCESSOR["inputs_lf_sha256"], **collapse_successor.CHANGED,
              **world_successor.CHANGED, **rest_successor.CHANGED, **district_successor.CHANGED,
              **workshop_successor.CHANGED}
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
    source = predecessor_root(repository)
    catalogue, material = "materials/catalogue/catalogue.json", "native/include/cybersand/material.hpp"
    identity = facts(guard._catalogue_json((source / catalogue).read_bytes()),
                     guard._catalogue_json((root / catalogue).read_bytes()),
                     (source / material).read_bytes(), (root / material).read_bytes(), guard)
    return {**prior, **identity,
            "changed_inputs": sorted(CHANGED), "predecessor_commit": PREDECESSOR, "source_commit": commit,
            "input_count": len(names), "record": RECORD, "mission": MISSION, "capability_readers": consumers,
            "disposition": "admitted source; execution evidence is separate", "runtime_execution": False,
            "prior_identity_successor": prior}
