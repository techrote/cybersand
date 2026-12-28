"""Authenticate protective shells, brine gaskets and electrical leads."""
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

import kiln_successor

MISSION = "ENVELOPE-STOCK-27"
PREDECESSOR = "bc6fda26caeb8a199f8fb8ba1d59a41336abee71"
RECORD = "docs/audits/2026-12-27-envelope-source-transition.md"
SOURCE_COMMIT = "8fe9a4352f845cd14d6c2d896694defacb753c61"
# The original 318-slot transition remains authenticated on its own bytes.
# Only World changed within that protected inventory for wide snapshot erases.
RENDER_COMMIT = "ca5de8f8325ef639f75c55eed85d3c29fc600eb7"
RENDER_RECORD = "docs/audits/2026-12-28-wide-empty-source-transition.md"
RENDER_WORLD = "2bae653b2b6322513981301fcd8208fa4a06ed554e2edb94214a71b6a680da9c"
RETAINED = 310
ALLOCATED = 318
NAMES = (
    "blast-laminate", "mesh-concrete", "ablative-tile", "brine-seal",
    "jacket-cable", "retained-glass", "bare-mesh", "cable-core",
)
CHANGED = {
    "docs/reference/liquid-policy-wire-vectors.json":
        "7fdead3ed71168a6b415016db16eaa3c1d5c5c17a7b6bcf6271bc4a07ca15eec",
    "docs/reference/liquid-solver-capability-matrix.json":
        "a555f328e1685912c926ef86a1dcbfce0345c763f0d3722083d9e190e9f0dfdb",
    "godot/scripts/cell_world.gd":
        "047fb72fc7e23f44d486920498d1ba4dbd8d1fbcef80ccad933c539ded7b85da",
    "godot/scripts/material_appearance_lut.gd":
        "e987fb682fe6b6577c3c41da3f4793eff28fbcfad19d77d90edcf937fc22347a",
    "godot/scripts/material_finish.gd":
        "4c792c536941172dd9096d0111bdafd9b9693b672e266ba1a171ff5167394f99",
    "godot/shaders/material_palette.gdshader":
        "05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1",
    "materials/catalogue/catalogue.json":
        "d8623ab015c6b4cddd8caae8a6d2654fb22db3a085b5e372230e7f8ecd727586",
    "native/include/cybersand/liquid_policy_catalogue.hpp":
        "3e6b4bc895d2961396a22844e1ca6d620b0d0591997857f40f3ffbab975362d4",
    "native/include/cybersand/material.hpp":
        "345fce1596bbf4bf87cd78fa756755cb1f5aa88f08747d304815af2c7a6aa6a2",
    "native/include/cybersand/material_appearance.hpp":
        "f37676e0cb3c7f81ec7051f932ae9a4f0441e6692b8642a54363ef20a13d5a53",
    "native/include/cybersand/material_capabilities.hpp":
        "ece42d0e6bcf5ab423982c97d5e9a4947e45cb5e6abb2ee1be1ce7fc69440c24",
    "native/include/cybersand/material_expansion.hpp":
        "1855286dc6c24f5707ae5799f7e5c5bc161ffb0724601bac1a4e90553bbbfecb",
    "native/include/cybersand/material_finish.hpp":
        "4c78a3ceda2f1889bc77ab13613dcfaa8985fbd1cc907a17eeab413f36e4df09",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "63b181c86258cbdb59b625e893ff36b6c1e049c3be3c855f43ebe219a15e823c",
    "native/src/world.cpp":
        "e8364ed467e7c740b85ce1f47f5f3fafcdc50f06e26a7269b7b17a16b4dfab73",
    "native/src/world_base_kernels.inc":
        "cd0c5c4452ef51bdf9d9d981e5ffd7ee96def6102de7007e479a58c648de5795",
    "native/src/world_expansion_kernels.inc":
        "a13c18ff8c57f73a82efdac26d6898d6b06035cf0fca842f6ce1e8fa3df24abe",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "a9ea4991267b63de68a7bd8e21a97b1c0a4cf659bafd5e1f66515478dd2af61f",
    "tools/material_catalogue/compiler.py":
        "1442d21e719c3efe64966ac1e18c4e74fe20083a0f756457959a37341ecf0214",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("building envelopes: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-kiln-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Retain the 310-slot checkpoint for its own gate and tests."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The kiln gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return kiln_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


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
              **workshop_successor.CHANGED, **kiln_successor.CHANGED}
    record = [MISSION, PREDECESSOR, commit, prior["source_commit"]]
    world = "native/src/world.cpp"
    require(world in CHANGED and guard._is_ancestor(repository, commit, RENDER_COMMIT)
            and guard._is_ancestor(repository, RENDER_COMMIT, "HEAD"), "wide erase source is outside the retained ancestry")
    require(guard.sha(guard._retained_file(repository, RENDER_COMMIT, world)) == RENDER_WORLD,
            "wide erase source pin mismatch")
    guard._successor_record(repository, RENDER_RECORD, [commit, RENDER_COMMIT, world, CHANGED[world], RENDER_WORLD])
    for name in sorted(names):
        digest = CHANGED.get(name, before[name])
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest), "full LF SHA-256 required: " + name)
        require(name not in CHANGED or digest != before[name], "named as changed but equal to the predecessor: " + name)
        require(guard.sha(guard._retained_file(repository, commit, name)) == digest, "reviewed source pin mismatch: " + name)
        path = root / name
        require(path.is_file() and not path.is_symlink(), "regular source required: " + name)
        expected = RENDER_WORLD if name == world else digest
        require(guard.sha(path.read_bytes()) == expected, "unreviewed source-byte drift: " + name)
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
            "wide_erase_transition": {"source_commit": RENDER_COMMIT, "record": RENDER_RECORD,
                                      "path": world, "from_lf_sha256": CHANGED[world], "to_lf_sha256": RENDER_WORLD},
            "changed_inputs": sorted(CHANGED), "predecessor_commit": PREDECESSOR, "source_commit": commit,
            "input_count": len(names), "record": RECORD, "mission": MISSION, "capability_readers": consumers,
            "disposition": "admitted source; execution evidence is separate", "runtime_execution": False,
            "prior_identity_successor": prior}
