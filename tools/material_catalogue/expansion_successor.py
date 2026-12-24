"""MATERIAL-EXPANSION-23: the 235-slot roster over the authenticated 198-slot one.

The predecessor is main's exact 198-slot source. It is materialised from Git and put
through every historical gate unchanged, so no earlier pin, law test or record is
relaxed or refreshed here. This module then admits one exact set of source bytes, and
only if the catalogue grew by appending: all 198 descriptors, their capabilities,
appearance sources and pair rules must be equal, and exactly one rule kernel is added.

The reaction quality pass and this expansion do change movement and reaction code for
existing materials. Those changes are named in the record; the pins say which bytes were
reviewed, not that behaviour is unchanged. Execution evidence is separate.
"""
from __future__ import annotations

import functools
import io
from pathlib import Path
import re
import tarfile
import tempfile

MISSION = "MATERIAL-EXPANSION-23"
PREDECESSOR = "7f34f8d926275ec1faac59af2bec31ccf77c2829"
RECORD = "docs/audits/2026-12-23-material-expansion-23-source-transition.md"
RETAINED, ALLOCATED = 198, 235
NAMES = tuple("""
slow-match quick-match swell-board fire-char peat-block smother-sand
hearthstone chill-stone fusible-plate fusible-beads powder-sieve gas-vent
glazed-lining soda-ash shatter-panel cullet rich-loam spent-loam
thirst-moss ember-bloom rust-lichen silkling silk desalt-reed
delay-cell pair-cell moist-cell thermo-cell load-cell glow-plug
shutter-cell shutter-slat auger-head signal-lamp charge-bank swell-clay
swollen-clay
""".split())
KERNEL_RULE = {"legacy_slot": 19, "id": "int.kernel.expansion.water-phase.v1", "channels": 5, "trigger": 1,
               "material": 204, "kernel": 34, "authority_path": "native/src/world_expansion_kernels.inc",
               "represented_semantics": "stored heat, stored cold and reeds converting Water, Steam, Ice and Brine",
               "revalidation_tags": 9, "version": 1, "supersedes": "",
               "tuning_pass_id": "int.pass.current-oracle"}
READERS = ("native/include/cybersand/material_mechanical_compat.hpp",
           "native/tests/test_material_mechanical_descriptor.cpp")
# Computation the earlier botanical chain already guarded, and the files this mission adds.
COMPUTATION = ("native/include/cybersand/world.hpp", "native/src/world_wave.inc",
               "native/include/cybersand/megaflora_work_census.hpp", "native/include/cybersand/native_work_profile.hpp",
               "native/include/cybersand/botanical_noop_cache.hpp", "native/src/world_pair_reaction.inc",
               "native/src/world_water_rule.inc", "native/src/world_rule_prelude.inc", "native/src/world_base_kernels.inc")
ADDED = ("native/include/cybersand/material_expansion.hpp", "native/include/cybersand/material_finish.hpp",
         "native/src/world_expansion_kernels.inc", "godot/scripts/material_finish.gd")
TREES = ("native", "godot/scripts", "godot/shaders", "materials/catalogue", "docs/reference",
         "tools/material_catalogue", "tools/lcb")
# Written once, after the source commit exists. There is no refresh or working-tree admission.
SUCCESSOR: dict | None = {
    "source_commit": "079250cdd60e9a80f3bdf7321abdf33cb72f33b0",
    "inputs_lf_sha256": {
        "docs/reference/liquid-policy-wire-vectors.json":
            "ae1da2ce9a532b4ed49ee6ff87a9a1f8cae0d5880e647e82a34595ddc03ce22a",
        "docs/reference/liquid-run-receipt-vectors.json":
            "5c07d0fe8d79bcbfbc76bfc3b7675926ebc3860cb3a062147559e4487cb6c0a8",
        "docs/reference/liquid-solver-capability-matrix.json":
            "bf50d2cbe39d0ff76fb392242848b2dc13072e8d62e78a5cdb4c968ac0707e7c",
        "docs/reference/water-normalization-vectors.json":
            "ec6541c726b534a016dba5fd9d5eb22bf2a2ff07d9da9ed4ca802fbb9f1d8c17",
        "godot/scripts/cell_world.gd":
            "a2dfe0f0dc813421ac6868b9e8390d80c5121c8d81e446ab26d1f667e35f2343",
        "godot/scripts/interaction_policy.gd":
            "6448ce26bad0d2312970be06a4a2a3d952ae23ba7a9e62a4e04dee6309da9e4e",
        "godot/scripts/material_appearance_lut.gd":
            "5fdb40b8ee37163ca143b0cf39ccbe5596cedde9e0cf152e1f7392a62f3bce9a",
        "godot/scripts/material_finish.gd":
            "01212d2d1b701e044c354461f6cf9633714cccecedf442ba45f3363975ea6386",
        "godot/scripts/transport_profiles.gd":
            "ca36baa34c14cf4d95519cf7b7bc9b46dc9f794bf1882110eae5e7353b4c9b21",
        "godot/shaders/material_palette.gdshader":
            "a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63",
        "materials/catalogue/catalogue.json":
            "06336fdcbc8d25d442e07cfab4c24566ae84b077cc69c4cfb23014a960dbb1b9",
        "native/include/cybersand/botanical_noop_cache.hpp":
            "4c01cd94b23fee9f69a6f06aa606ea53a62f30e60b1a49e2bbb1d8b1513ee939",
        "native/include/cybersand/interaction_rules.hpp":
            "8ff3245a08d7ceea1b1f60026c5a6999fc62880174a3e2604108a00c74265d2e",
        "native/include/cybersand/liquid_policy_catalogue.hpp":
            "8c97056a0aea1a3358c56448d47ec0f358b88112cc1d93a4448ef488b82da730",
        "native/include/cybersand/liquid_solver_policy.hpp":
            "c1f2e6b19ad57313eb1c5dd1a4ad56501140d4574f15b26463b4fb513a53827e",
        "native/include/cybersand/material.hpp":
            "9898e4082df0194ac9ba9552b42f9b40bca041273c334eeac60272240ba9e322",
        "native/include/cybersand/material_appearance.hpp":
            "2b1b0d9b6810e2175afc426a4d95e230ed682c92561233072cd97f04387d20c2",
        "native/include/cybersand/material_audition.hpp":
            "5377b662cb43788fa614f2097a09639717130648c371428969806fee2b2ea2a3",
        "native/include/cybersand/material_capabilities.hpp":
            "d67d295c61795731a852c3e994b66cfdbbf9ae886d316953b2eb38042363dd22",
        "native/include/cybersand/material_expansion.hpp":
            "4d226c2e2d886592b709ca38373d31bd8d3079a2af16bc90a27b5fb7eb95f10c",
        "native/include/cybersand/material_finish.hpp":
            "d78ce0c3b05faa61182915b1d280e29e5d2aec3b5af59ee92c54fa53ee892ebd",
        "native/include/cybersand/material_mechanical_compat.hpp":
            "a9c1b310c42663d0e42fe32f4aad68905be7ff479d95b8c519b1cd2979f65cd2",
        "native/include/cybersand/material_rules.hpp":
            "175b44abd8585b909cb1a85f31b0ba810cf2f7050898bf8b6006a8cc17577362",
        "native/include/cybersand/megaflora.hpp":
            "c190b1863b23a008c151064d9dc221358351fcb0b8ead9ff3a162ffb77e3dafc",
        "native/include/cybersand/megaflora_colonies.hpp":
            "4ec85227d49118dee5659be907062f0ebae6c61d5e85ac3bcadd0a63254e374b",
        "native/include/cybersand/megaflora_fungal.hpp":
            "e3cfbb8b2984504e535df343c815c7edf06b23290f14cf1d98afd8008bbae604",
        "native/include/cybersand/megaflora_woody.hpp":
            "ba10bd1c14243b6cfaa59ddd562b6a7399bca52fa851303349c0ee6f8059f469",
        "native/include/cybersand/megaflora_work_census.hpp":
            "0161b028a47038e08b8c9300486459977dced1f122ea0d2adfe297a16b59a558",
        "native/include/cybersand/native_work_profile.hpp":
            "68257ed730aacf62a5fbab6b475ff2b1935db3c7b08ada173b609d8abfa24441",
        "native/include/cybersand/precision_storage.hpp":
            "3da2668e977d917603ab00cd3ba0bb41c832b6baafc93ae78f9a1faf73c3d0be",
        "native/include/cybersand/quantity_ledger.hpp":
            "b0b7420fff4be27de929420db4ffb70032809a74b6026223c74945f9f911653d",
        "native/include/cybersand/transport_policy.hpp":
            "5943ae6a9479813768d1a62f54895e468288fc19ccb9c2f4b29f4a13aa41dd29",
        "native/include/cybersand/water_experiment_policy.hpp":
            "60b6ef5e611ba39eb0d6220115eb2f0662bc58e02b56c0966a239e30ad57dfaf",
        "native/include/cybersand/world.hpp":
            "95e810fe645c8390e8a34e382735810617b5db3b7ecb3db06829e3d1585709a2",
        "native/src/material_renaissance002_artistic.inc":
            "62471bf24efd1cc12c3de8c7b1a9bd19c894bb526efaa42495eda2e1cd94977a",
        "native/src/material_renaissance002_living.inc":
            "365451ddfdb3e3f80436ea9d523bb52f9f40ba7f921096fea46d32e816258b53",
        "native/src/material_renaissance_exotic.inc":
            "ce472c30b51fa0b0c0de031b4532e0a5240c662ef557cee786da8600689e61ef",
        "native/src/material_rules.cpp":
            "94928fa8f16010efaa3326750a3e951101e6905f3eafe8f99c0935ab33f0de8d",
        "native/src/world.cpp":
            "f2a9a766af9f7b559dcddb58c084cb79b0a448575a0e4543b9bc252bdcbc184c",
        "native/src/world_base_kernels.inc":
            "3b8883510d5c765eadc698c08f99f69a4b89a29a31afa6f79a31697d0893a1bd",
        "native/src/world_expansion_kernels.inc":
            "20e5dca121f87cc2e8b14c2e71e03532f46bf346b39e0b1ad6b70f16ff1a11a7",
        "native/src/world_inertial.inc":
            "1f45bca862309f5892ebd3416358fce5b8d7967f9448bf1593e25dacaa65a231",
        "native/src/world_living_kernels.inc":
            "be44a30c93ce89813d1f14624d9ff3267fd1e08904ed0762f4f8e646bcc841ea",
        "native/src/world_megaflora.inc":
            "e101034d3416dd35bd504633cd3e0ea807cfae5a3377120d5dc6b2ce96933f12",
        "native/src/world_pair_reaction.inc":
            "0e351adb636cc4b16870b67ea9f15170ea6354bc9287cbf4471c8c4e4643dd35",
        "native/src/world_pressure.inc":
            "f04837f48a483ed6a52909af88fa264de29a7da9866b118b6d55f16978c7fa7f",
        "native/src/world_quantity.inc":
            "e77b1fcfefbc6c75f6ede95dbeb05e3c86847120f2781f39f119fa89cd7e1b4c",
        "native/src/world_rule_prelude.inc":
            "9b1b895f9461423341d7191a3a106cb96b45647b126f5668885e26adc080eb39",
        "native/src/world_water_rule.inc":
            "e47cd4e9c6afd995909f9cc3490e63020984ab6ba766defc98f930787fa2cd70",
        "native/src/world_wave.inc":
            "5b9e681a41debafea48fdef628d06ccd93b51ba95466a8221c3c2844b3de8d29",
        "native/tests/test_material_mechanical_descriptor.cpp":
            "6283714dce3e15cc1f6133a32fb93487a89b13fa1545091778c80e8cb043e469",
        "tools/lcb/derive_capability_matrix.py":
            "8ccea6c3bca94116e1714fd4a2ae0b3bbef046e604c4ffe734bca46c54b5d5ea",
        "tools/lcb/native_policy_artifacts.py":
            "1eba32bb3e3e80a4d6cb62219287421abee454b32865cde183bd2d451523c230",
        "tools/lcb/policy_contract.py":
            "8f4f716e1765567d9bc7f3e5be30f9f23178fa96bc9c77023fc2fb852e791f98",
        "tools/material_catalogue/compiler.py":
            "b74b5a069af17a0f8634c487142ffa5252f76e03f4d1be2817a6b8d5c4fc6480",
        "tools/material_catalogue/native_capabilities.py":
            "1b20bd467e62e5f64c293ee7cb3f087c3d386a577a62a3bd669fbf857d8a3ccf",
    },
}


def inputs(guard) -> frozenset:
    return frozenset((*guard.MEGAFLORA_INPUTS, *COMPUTATION, *ADDED, *READERS))


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("material expansion: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-198-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """The 198-slot source as files, for the gates and tests that belong to it. Treat it as read-only."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """Every retained gate, on the predecessor's own bytes."""
    import botanical_successor
    import compatibility as guard
    root = predecessor_root(repository)
    return botanical_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


def facts(before: dict, after: dict, material_before: bytes, material_after: bytes, guard) -> dict:
    """Append-only, by comparison of the two complete catalogues."""
    require = functools.partial(_require, guard)
    require(before["schema_version"] == after["schema_version"] == 5 and before["scope"] == after["scope"],
            "catalogue schema and scope must be retained")
    old, new = before["native"], after["native"]
    require(set(old) == set(new) and new["identity"] == {**old["identity"], "allocated_slots": ALLOCATED},
            "only the slot count may change in the identity")
    require(len(old["materials"]) == RETAINED and len(new["materials"]) == ALLOCATED
            and new["materials"][:RETAINED] == old["materials"], "all 198 prior descriptors must remain unchanged")
    require([(row["id"], row["name"]) for row in new["materials"][RETAINED:]] == list(enumerate(NAMES, RETAINED)),
            "appended identities differ from the reviewed roster")
    for section in ("capabilities", "appearance"):
        require(len(new[section]) == 256 and new[section][:RETAINED] == old[section][:RETAINED]
                and new[section][ALLOCATED:] == old[section][ALLOCATED:], "metadata outside the new identities: " + section)
    require(all(new["capabilities"][i]["valid"] and not new["capabilities"][i]["pair_participant"]
                for i in range(RETAINED, ALLOCATED)), "new identities must be valid and stay out of the pair table")
    laws, grown = dict(old["interactions"]), dict(new["interactions"])
    before_rules, after_rules = laws.pop("specialized"), grown.pop("specialized")
    require(laws == grown, "retained pair rules, families or coverage changed")
    require(after_rules == [*before_rules, KERNEL_RULE], "exactly one reviewed kernel rule may be appended")
    prior, current = guard._material_enum(material_before), guard._material_enum(material_after)
    require(current == [*prior, *(("".join(word.capitalize() for word in name.split("-")), str(index))
                                  for index, name in enumerate(NAMES, RETAINED))], "native identity prefix changed")
    return dict(from_schema=5, to_schema=5, retained_material_rows=RETAINED, appended_ids=list(range(RETAINED, ALLOCATED)),
                appended_kernels=["Expansion"], invalid_id=10, existing_cell_bytes=8, additional_cell_bytes=0,
                retained_pair_rules_changed=0, explicit_new_hard_surface_ids=[
                    i for i in range(RETAINED, ALLOCATED) if new["capabilities"][i]["hard_surface"]])


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    route = SUCCESSOR
    require(isinstance(route, dict) and set(route) == {"source_commit", "inputs_lf_sha256"},
            "missing complete explicit source checkpoint")
    commit, pins = route["source_commit"], route["inputs_lf_sha256"]
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(pins, dict) and set(pins) == inputs(guard), "exact protected input inventory required")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    record, current = [MISSION, PREDECESSOR, commit, prior["source_commit"]], {}
    for name, digest in sorted(pins.items()):
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest), "full LF SHA-256 required: " + name)
        require(guard.sha(guard._retained_file(repository, commit, name)) == digest, "reviewed source pin mismatch: " + name)
        path = root / name
        require(path.is_file() and not path.is_symlink(), "regular source required: " + name)
        current[name] = path.read_bytes()
        require(guard.sha(current[name]) == digest, "unreviewed source-byte drift: " + name)
        record.extend((name, digest))
    guard._successor_record(repository, RECORD, record)
    catalogue, material = "materials/catalogue/catalogue.json", "native/include/cybersand/material.hpp"
    after = guard._catalogue_json(current[catalogue])
    identity = facts(guard._catalogue_json(guard._retained_file(repository, PREDECESSOR, catalogue)), after,
                     guard._retained_file(repository, PREDECESSOR, material), current[material], guard)
    consumers = guard.native_capability_consumers(root)
    require(consumers == sorted((guard.NATIVE_CAPABILITY_CONSUMER, *READERS)), "missing or unadmitted capability consumer")
    generated = guard.lf(current[guard.NATIVE_CAPABILITY_HEADER]).decode()
    for field, symbol in (("hard_surface", "kHardSurface"), ("granular_support", "kGranularSupport")):
        words = [0] * 4
        for row in after["native"]["capabilities"]:
            if row[field]:
                words[row["id"] >> 6] |= 1 << (row["id"] & 63)
        match = re.search(rf"\b{symbol}\s*\{{\{{(.*?)\}}\}};", generated, re.S)
        require(match is not None and [int(word, 16) for word in re.findall(r"0x([0-9a-fA-F]{16})ULL", match[1])] == words,
                "stale generated " + field)
    return {**identity, "predecessor_commit": PREDECESSOR, "source_commit": commit, "input_count": len(pins),
            "record": RECORD, "mission": MISSION, "disposition": "admitted source; execution evidence is separate",
            "capability_readers": consumers, "runtime_execution": False, "prior_identity_successor": prior}
