"""Authenticate the first two pages of real, separately named workshop stocks."""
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

MISSION = "MATERIAL-WORKSHOP-27"
PREDECESSOR = "f2d3b4a9e05e8ab3f50208b3fb6817a74a7b6b4b"
RECORD = "docs/audits/2026-12-27-material-workshop-source-transition.md"
SOURCE_COMMIT = "b3112cd67cd237c7aa0ba9dc99f00b7c24b8ac37"
RETAINED = 238
ALLOCATED = 302
ADDED = frozenset(("native/src/world_compound_kernels.inc",))
NAMES = (
    "lime-mortar", "kiln-brick", "tempered-pane", "quench-tile", "felt-board", "pitch-pine",
    "fire-door", "salt-plaster", "dock-moss", "salt-vine", "ash-fern", "lantern-cap",
    "spark-fuse", "float-switch", "smoke-eye", "trip-bolt", "hydraulic-lime", "sand-cast",
    "boiler-scale", "ceramic-fibre", "bitumen-roll", "straw-bale", "frost-block", "cast-wax",
    "foam-concrete", "tempering-clay", "oilcloth", "sea-cement", "slag-glass", "copper-laminate",
    "bloom-steel", "shock-grout", "smoke-baffle", "steam-trap", "salt-screen", "cullet-chute",
    "filings-grate", "oil-wick", "ember-screen", "soot-bed", "reed-knot", "salt-fan",
    "brick-ivy", "cinder-cup", "rust-root", "silk-pod", "salt-bladder", "ash-mat",
    "oil-float", "brine-probe", "frost-stat", "steam-bell", "glass-counter", "ore-pickup",
    "root-tap", "flue-stat", "diode-plate", "fork-relay", "coincidence-gate", "odd-gate",
    "seal-relay", "tick-relay", "drop-glass", "flood-patch",
)
CHANGED = {
    "docs/reference/liquid-policy-wire-vectors.json":
        "91c3ecd8ec706804479fbfa1b3e01afc2baa6e3958f7323f2c99fd0b895fcc5f",
    "docs/reference/liquid-solver-capability-matrix.json":
        "330c38fc4db61612f089271e9886fec9e7d2d7d636857c4514916cf24ba9a8af",
    "godot/scripts/cell_world.gd":
        "32ed8c262e76e471f41b653c2b401284936b6c751d58ac972121b96302815716",
    "godot/scripts/material_appearance_lut.gd":
        "8c82f253390df16a57192e69529d5e8e3f8ba80699295890082c5f1183b6e828",
    "godot/scripts/material_finish.gd":
        "01347c7faa85ca33570674d163bb9351eb8c5d7f9687abb0450395a507cde39c",
    "godot/shaders/material_palette.gdshader":
        "ec2587867c5b3d59bd40b17a7acee39169228e65a442ec72fcd36421c11fd460",
    "materials/catalogue/catalogue.json":
        "6bae66ae6f051d26476caf64fef4018ea51ff6d6d3c477dd947fe7adb958be6d",
    "native/include/cybersand/interaction_rules.hpp":
        "d62aef5ea7d9dd06b74e90a009d50a6f9a882e13067d13723d875c349ac690e7",
    "native/include/cybersand/liquid_policy_catalogue.hpp":
        "d097204545a770a4e572205ded8c9a95d9074d1e7322c6f6184891215df03a45",
    "native/include/cybersand/material.hpp":
        "b5515365e76e79101ad17fbfbd9077ad6f449c7acf157f03c90b6ecef1890acf",
    "native/include/cybersand/material_appearance.hpp":
        "77cc09e4532f8cb7c585a8dd2e5ffc7fd8f25a047cbc1053f862f933cdb11bd8",
    "native/include/cybersand/material_capabilities.hpp":
        "69006d5153acd29eb490e9a22a3a811f5df3e8dc202bd24e1d4811ada51a6e08",
    "native/include/cybersand/material_expansion.hpp":
        "ac8adfe1e4089fc1e9650cc26f955b637f7ca60169ca63a7ea59157416073d04",
    "native/include/cybersand/material_finish.hpp":
        "e00a0e3a2873f4402acb22f227be19e9962787eae58742483ed7baac1a3c7c27",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "1fd06d7ee863db3c3b84ad87a06e6389a6f7cb6a3da6ebe6df482a2b8ee5a36f",
    "native/include/cybersand/megaflora.hpp":
        "39b1355cc3ceccef5489febeecd7cb132d846aa332b23d90f95dca857264144c",
    "native/include/cybersand/quantity_ledger.hpp":
        "e4b41a60d067caff645d6c67cb4e979d347fc0fd3aae3de832e9d817569059ea",
    "native/include/cybersand/transport_policy.hpp":
        "6a3e1eeb01a98d1e6dc137676505e5d4522e7fc34192c416f6596964706bc69f",
    "native/include/cybersand/world.hpp":
        "01d3237ca1152ad0beaa53bfc04bc7716362e35a7abb6772e5464a23f46ad1b4",
    "native/src/material_renaissance002_living.inc":
        "ee87d7dcacb44fcb7782173897f6f137d357989f665d6760401fade84dc20fcf",
    "native/src/material_renaissance_exotic.inc":
        "6e331253336e3c4c22b89ac68fa8364c9ca197738299445418d26d13eac37f8d",
    "native/src/material_rules.cpp":
        "19f39bda60590d2dcc52ff8318da303ceab818f85d66ffe18b4b64f895e082b4",
    "native/src/world.cpp":
        "8eac921be42265764dc8950633e7cd8205ca5d0217da4157cd1ab6badc9f62a3",
    "native/src/world_base_kernels.inc":
        "0da7ee5431e386960914215ca0db691a0b65ec9d56f47171b60dfe0fe92f4944",
    "native/src/world_compound_kernels.inc":
        "04839157bc2596fe6242690877ae9fd95e176bbff83536dcd7dbdf24c4c02ad6",
    "native/src/world_expansion_kernels.inc":
        "5068d71e01bfaba80136b0fad25c0b65ebd6df9d556ede0bb7c60dd352758fe6",
    "native/src/world_pair_reaction.inc":
        "6d4939e80348ec2a9fd1a40149e4434a85c3fb53deb67c4b5a9f63a9d04ad678",
    "native/src/world_pressure.inc":
        "e096a62478bedf391db02604030c1f652a32fb4ef20b149372c050976e9e4199",
    "native/src/world_quantity.inc":
        "7009033531b003f8214e4ea6bbcb4d2083d722064bdf98451c3467349e8f8fed",
    "native/src/world_rule_prelude.inc":
        "2105edd9002d783ed1fcfdea05362c72d41f18e29d0e3549a8018280f0a70e62",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "988d97eee835b4717e73917b072160b343a8c79b23877415e6fd9b0d534d8db8",
    "tools/lcb/derive_capability_matrix.py":
        "d9a04448d43cf9de320bda66ace4410d614a1e327171ac1d42014ab1c0cb3bd1",
    "tools/material_catalogue/compiler.py":
        "2cc600f72d04e991056060b120e473f82e7bf3f5297f8d02e327e7d4177a00b1",
    "tools/material_catalogue/native_capabilities.py":
        "68cff7c8911055d957d6fa8f7029ea077acdfe701cdcc375638e26712c1bee25",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("workshop stock: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-district-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Retain the 238-slot checkpoint for its own gate and tests."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The district gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return district_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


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
    # Ordinary construction and circuit carriers are fixed surfaces.
    # The twelve plants occupy cells but never support a detached structure.
    hard = []
    caps, appearance = old["capabilities"][:RETAINED], old["appearance"][:RETAINED]
    require(len(old["capabilities"]) == len(old["appearance"]) == 256, "district page missing")
    for index in range(RETAINED, 512):
        active = index < ALLOCATED
        solid = active and not (246 <= index <= 249 or 278 <= index <= 285)
        if solid:
            hard.append(index)
        caps.append(dict(id=index, valid=active, current_rule=active, hard_surface=solid,
                         granular_support=False, free_leveling_liquid=False, pair_participant=False))
        visual = 2 if index in (242, 243) or 246 <= index <= 253 else int(active)
        appearance.append(dict(id=index, visual_state_source=visual))
    require(new["capabilities"] == caps, "unexpected capability change")
    require(new["appearance"] == appearance, "unexpected projected condition")
    require(new["interactions"] == old["interactions"], "retained pairs or coverage changed")
    prior, current = guard._material_enum(material_before), guard._material_enum(material_after, wide=True)
    expected = [(name.title().replace("-", ""), str(i)) for i, name in enumerate(NAMES, RETAINED)]
    require(current == prior + expected, "native material prefix or ID assignment changed")
    for i, row in enumerate(new["materials"][RETAINED:], RETAINED):
        require(row["kernel"] == (6 if i in (242, 243) else 34) and row["state"] == 1
                and not row["movable"] and row["maximum_write_radius"] == 1,
                "unexpected stock rule or footprint")
    return dict(retained_material_rows=RETAINED, appended_ids=list(range(RETAINED, ALLOCATED)),
                appended_kernels=[], explicit_new_hard_surface_ids=hard, material_id_bits=16)


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard) | ADDED
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = {**expansion_successor.SUCCESSOR["inputs_lf_sha256"], **collapse_successor.CHANGED,
              **world_successor.CHANGED, **rest_successor.CHANGED, **district_successor.CHANGED,
              **{name: "new input" for name in ADDED}}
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
