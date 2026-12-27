"""Append the three district materials to the authenticated resting Water source.

Authenticate the predecessor and every reviewed byte before checking the additional
slot and condition contracts. Execution evidence is collected independently.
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
import rest_successor
import world_successor

MISSION = "MATERIAL-DISTRICT-27"
PREDECESSOR = "c0ed236f13f2a3c8a82919b768d1503ab98529d8"
RECORD = "docs/audits/2026-12-27-material-district-source-transition.md"
SOURCE_COMMIT = "d45fac6f61da1d3a2acc720bb920fcbb5503ddd3"
RETAINED = 235
ALLOCATED = 238
NAMES = ("alloy-filings", "trellis-bud", "latch-relay")
CHANGED = {
    "docs/reference/liquid-policy-wire-vectors.json":
        "dc6b5573c387d75c2499c8fc83664daa40a51fa1361d13eec26523a7818532a3",
    "docs/reference/liquid-solver-capability-matrix.json":
        "f3aa588221433ce7999824047ce75a61e417a06ec351c17a8844c7ad2ac85225",
    "godot/scripts/cell_world.gd":
        "f0f2c9ce888874df09d1df3d09c0563783131cd1d9e36ab7a0e7570517ff226f",
    "godot/scripts/interaction_policy.gd":
        "aa8593a15e8226ccfd6255f5026bb85499cd59b714794cac6036a2893aa50fa1",
    "godot/scripts/material_appearance_lut.gd":
        "18fa1c9cc1d59c8e382eb6bcb23c5bbffb8522ef922e939af287d32e5eb9d3cc",
    "godot/scripts/material_finish.gd":
        "cbc1f2208d06e128bedbe26863757f90ef10b0d0957a51328b5d7dc35901a7d9",
    "godot/shaders/material_palette.gdshader":
        "1532068688ffbfa7a63a4d36eaac12db8a41a337d335f5f27b58806bafa38e95",
    "materials/catalogue/catalogue.json":
        "a73c6643456f7a4581f6d13fa39c14ea2aaa153264ad3385b80703a6ae54feae",
    "native/include/cybersand/liquid_policy_catalogue.hpp":
        "a554bf288d022e2ad81b696c50924f55afaece729ad1ae4ace5c24b0c56319df",
    "native/include/cybersand/material.hpp":
        "de65278aaed8b6849388f272b2768b8e77b0298af0da08efc83751b4c78da422",
    "native/include/cybersand/material_appearance.hpp":
        "eed7639cd0389a3925afcecb44c76647351eb97ffb1f1770000c05053c9d705d",
    "native/include/cybersand/material_capabilities.hpp":
        "6c313b66397318c6e7f128fabc961aad8432f374d4ac69bc8d9a55d8d20ec3ee",
    "native/include/cybersand/material_expansion.hpp":
        "28dd68e10b8db58440b5c1e8387274de11d22352a7155c3c2ad0d16ea0540d8d",
    "native/include/cybersand/material_finish.hpp":
        "8187a61c7ac7d35b25c1dbdc639de1f282645143886031c33b3296f986a3db89",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "e6f6d5e70a8c334fb7e95b1cfdfca9f41ae438ab543d6f88047992766d3e9429",
    "native/src/material_renaissance_exotic.inc":
        "d690299e6cd60115ca3eb5e4b8eb7467e71ad4b0f0ebeab93f7d0a2a580c1077",
    "native/src/world.cpp":
        "5b01668c89cb0c84862d467e5b4238c8ab48a249530742cc2fa143f08be84578",
    "native/src/world_base_kernels.inc":
        "46bee7fc71aa3830ea8089ced6f5e6b65541a0d2f1d3050a523df060b5c888dd",
    "native/src/world_expansion_kernels.inc":
        "93108af573b0adf8828d8eb22aac8e74a09db7652706fe4a9852ad0c8aa0355a",
    "native/src/world_living_kernels.inc":
        "a264a46eb311e172710f26a068aec43ddebf83486a7a5b63efb639943158a70d",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "8070899404d416b1ec41b057cb99a54003ec5bd8a2dad27e0b30bfb73e3919d9",
    "tools/material_catalogue/compiler.py":
        "2c38c018a56de24216449ecee2f87922b00c4d2c8a39997142776687c68e4de0",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("district materials: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-rest-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """The Workbench prerequisite's RESTING-WATER-26 source as files, for the gate and tests that belong to it. Treat it as read-only."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The resting Water gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return rest_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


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
    caps = list(old["capabilities"])
    for index in range(RETAINED, ALLOCATED):
        caps[index] = {**caps[index], "valid": True, "current_rule": True, "hard_surface": index != 235,
                       "granular_support": index == 235}
    require(new["capabilities"] == caps, "unexpected capability change")
    appearance = list(old["appearance"])
    for index in (8, 29, 134, 213, 235, 236, 237):
        appearance[index] = {"id": index, "visual_state_source": 2 if index == 236 else 1}
    require(new["appearance"] == appearance, "unexpected projected condition")
    require(new["interactions"] == old["interactions"], "retained pair rules or coverage changed")
    prior, current = guard._material_enum(material_before), guard._material_enum(material_after)
    require(current == [*prior, ("AlloyFilings", "235"), ("TrellisBud", "236"), ("LatchRelay", "237")],
            "native material prefix changed")
    return dict(retained_material_rows=RETAINED, appended_ids=list(range(RETAINED, ALLOCATED)),
                appended_kernels=[], explicit_new_hard_surface_ids=[236, 237])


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
              **world_successor.CHANGED, **rest_successor.CHANGED}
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
