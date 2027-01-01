"""Authenticate the reaction stock: a crust on quenched lava, clad and hot stock, and stock that shows acid marks."""
from __future__ import annotations

import functools
import io
from pathlib import Path
import re
import tarfile
import tempfile

import collapse_successor
import district_successor
import envelope_successor
import expansion_successor
import kiln_successor
import rest_successor
import workshop_successor
import world_successor

MISSION = "REACTION-STOCK-28"
PREDECESSOR = "8287268b6e340929f6e9ea5436d61ca5c0335ec4"
RECORD = "docs/audits/2026-12-28-reaction-source-transition.md"
SOURCE_COMMIT = "1b86e63cb6f4fe1278e17d024ed3e7fa47301675"
# Same 329-slot catalogue through the World source transitions. Each
# checkpoint is required, with the working tree pinned to the final set.
DESTRUCTION_MISSION = "DESTRUCTION-AT-SCALE-29"
DESTRUCTION_PREDECESSOR = "90865a18453dbf673bcbad8b73d8614c198dbb8f"
DESTRUCTION_COMMIT = "c52a8c5b285fb2e25c0f47cd4328d9da7e442c51"
DESTRUCTION_RECORD = "docs/audits/2026-12-29-destruction-source-transition.md"
DESTRUCTION_CHANGED = {
    "native/include/cybersand/world.hpp":
        "23806f0d873d3d14a1c059feb61eff704e0dcadac6c801910a1dddbe24a7f863",
    "native/src/world.cpp":
        "907318882968d5cf395a408e89842020b0e7e6d43cc2f138d0afd9842f07462e",
}
BUSY_MISSION = "BUSY-WORLDS-30"
BUSY_PREDECESSOR = "d27811353e2aeb5f4c91e14baecaa2c5e9ce5152"
BUSY_COMMIT = "95c608deea7308ab6745e7c029e50e959ca5b18d"
BUSY_RECORD = "docs/audits/2026-12-29-busy-worlds-source-transition.md"
BUSY_CHANGED = {
    "native/include/cybersand/world.hpp":
        "d43a71b1b17621ef880893bff188d00f16f256d17fbed61d7829a08e062bb419",
    "native/src/world.cpp":
        "99fadfc95a0d2204ddcaf0f83897da4d0187d631b68cea827c51b501ac3b1141",
    "native/src/world_wave.inc":
        "7d8747d829003fb79aa40944a4c71c280ec7811109408045422107985214e371",
}
ACTIVE_WATER_MISSION = "ACTIVE-WATER-31"
ACTIVE_WATER_PREDECESSOR = "98c070a980d5950445de7af10e5ea04156b5b797"
ACTIVE_WATER_COMMIT = "0385934c3c984ee6dd81476985c96ac4a74ce219"
ACTIVE_WATER_RECORD = "docs/audits/2026-12-29-active-water-source-transition.md"
ACTIVE_WATER_CHANGED = {
    "native/src/world_wave.inc":
        "91b1129038b96806c28b8a7c9483ebf4fc4974e304b33b271ea38cf64506cf3d",
}
SURFACE_MISSION = "COLD-SURFACES-32"
SURFACE_PREDECESSOR = "ec751d464bb3d5a5ee25d2cf76c77e1e1d58015f"
SURFACE_COMMIT = "122e011916072f9d6ba2db3342da888a02a69f45"
SURFACE_RECORD = "docs/audits/2026-12-29-cold-surfaces-source-transition.md"
SURFACE_CHANGED = {
    "native/src/world.cpp":
        "d1d319a52c951b4708d58dc0d9c850f094826b864d046e298db48bbc759146de",
}
STRUCTURES_MISSION = "STRUCTURES-33"
STRUCTURES_PREDECESSOR = "99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b"
STRUCTURES_COMMIT = "73a0aa23717697b9c990a59bb28c3f759c475632"
STRUCTURES_RECORD = "docs/audits/2026-12-29-structures-source-transition.md"
STRUCTURES_CHANGED = {
    "native/include/cybersand/world.hpp":
        "7eb4842a8c4f332d33a2f6ce3537a8aedbfac3f549eb1b74ee11ebabbb1eefa9",
    "native/src/world.cpp":
        "27978d9342f693b5350ac5890f47856605dbd046093d6d73c2048adc0db2ac1d",
    "native/src/world_wave.inc":
        "17b83a0db3c0633f78d72a17689e7db7477b29dc37f0d230676da10e002cd999",
}
WAVEFLOW_MISSION = "WAVEFLOW-RENAISSANCE-II"
WAVEFLOW_PREDECESSOR = "e05f658fb41845a35e2cb6573b4443c8fce071ca"
WAVEFLOW_COMMIT = "4d5a328d37b0eb4cff44d0e429c2fec233ed45e0"
WAVEFLOW_RECORD = "docs/audits/2027-01-01-waveflow-ii-source-transition.md"
WAVEFLOW_CHANGED = {
    "native/include/cybersand/world.hpp":
        "5c5b1a8ce189b55d8a8f13c257d8f1254b1eadfd12482b7e940f7b8ce918458e",
    "native/src/world.cpp":
        "b4fbd2d6b04d6af76266af8ffe98a8981daf21a08e2fef5a00cda6ea311b5d8d",
    "native/src/world_pressure.inc":
        "ebd66e77faeb93e091d093dbd804611864598fb3bf6e918b3fb3e1e5e227eccc",
    "native/src/world_wave.inc":
        "62c6424130273896a30fb0699e184461bd90e7cea94d8af42d40894998f5c68d",
}
WAVEFLOW_CI_MISSION = "WAVEFLOW-RENAISSANCE-II-CI-CORRECTION"
WAVEFLOW_CI_PREDECESSOR = "4a6d3c045e570b9972474db670b111896aa04aec"
WAVEFLOW_CI_COMMIT = "2be1e9ea5caf904c08cad388a2452a66e3ace871"
WAVEFLOW_CI_CHANGED = {
    "native/src/world_wave.inc":
        "7f2afff94f57d69dceee5aed09701aa97fdd0923c80787c851363eb43b3da88d",
}
RETAINED = 318
ALLOCATED = 329
NAMES = (
    "lava-crust", "cladding-panel", "cladding-core", "ladle-lining", "enamel-steel", "condenser-fin",
    "lagged-pipe", "powered-louvre", "shade-glass", "sentry-plate", "sentry-tripped",
)
# Stock without a rule of its own that Acid marks before it takes it. State A now reaches the picture.
MARKED = (31, 35, 40, 41, 42, 43, 48, 49, 50, 55, 57, 58, 61, 62, 63, 64, 68, 70, 72, 104, 120, 121)
OLD_PAIR, NEW_PAIR = "int.pair.lava-water.quench.v1", "int.pair.lava-water.crust.v2"
CHANGED = {
    "docs/reference/liquid-policy-wire-vectors.json":
        "4299a014f1fe56366f9564a9b9cb45a1f895838e2b50c495a31d4f55350fb62e",
    "docs/reference/liquid-solver-capability-matrix.json":
        "f66b636d21619c03948b93687f81e63a5739d3bc0a1b96a87e66d4afebcf1fc8",
    "godot/scripts/cell_world.gd":
        "08fa9a9824551173d404fb26ed1dcb62541bae05eeef66349db64a9b26cba496",
    "godot/scripts/material_appearance_lut.gd":
        "01f881b180a0f3733600a1b7ff352ae3a299d88a0be115b4a2319264905da84b",
    "godot/scripts/material_finish.gd":
        "129ff38a11c0824a9e5ac4520a73a44111839711e11ba591bb7d334f352e7e74",
    "godot/shaders/material_palette.gdshader":
        "b642c0cad45649f5717975d4874ca3adb8eec50658f0b0d865b9208accfe8476",
    "materials/catalogue/catalogue.json":
        "1a3e82b934d95d62b20e950faf153fcb41e6715fea60d860b54f46b39334fb39",
    "native/include/cybersand/interaction_rules.hpp":
        "2ed15859d4a97d8188d997551288968f41c8854bffc8f126a024f7fd791be0f5",
    "native/include/cybersand/liquid_policy_catalogue.hpp":
        "390fd47163f29403ca04d902eccdd2b5b5c07afaa6be3cba61f7dc6826154983",
    "native/include/cybersand/material.hpp":
        "e716ed3198672dcbecbe57e7bc24511b93cf609398c6c2cacb65c21eac2ee4a8",
    "native/include/cybersand/material_appearance.hpp":
        "7468d266dc082450263ee9cc932f119cb523c85dbedc924f0607a5e2f42652b4",
    "native/include/cybersand/material_capabilities.hpp":
        "7631d6f8f40d0684fe4b372d1fb8b07cabe7ab81aa9e66f0e94cc1ce756c4f10",
    "native/include/cybersand/material_expansion.hpp":
        "8118faff358cf8668e25d9ed07edd939faadee812376fc479e6f72790b65a4e7",
    "native/include/cybersand/material_finish.hpp":
        "ea0e58f16dfbbf833218a06405253f5c8f775b51650f40bf6bd48169ea163303",
    "native/include/cybersand/material_mechanical_compat.hpp":
        "9fbd0cebc1c77f60b3477f7b473c388d9930eaf7ecec1cdfd45ce82d11855ccb",
    "native/include/cybersand/world.hpp":
        "b3c5ee7269fd6ad3c9370857cde9cb4fd86a7843e2305bf9cf81c6cccaa41896",
    "native/src/world.cpp":
        "565291843ac2d5e024940bfbb6bb5c4a30a640d8c5b2ad402b1293a6fd319cd1",
    "native/src/world_base_kernels.inc":
        "ce0c89481c2f5dca90ec9bbfb07b938bff1a22e50520d5bbac3d6dec58aa5d8e",
    "native/src/world_compound_kernels.inc":
        "ed00ad62610627140ca39ef74a401fcd61cf2de56e1797000136278dbdbf0885",
    "native/src/world_expansion_kernels.inc":
        "ddf5bdf992e1b153896eecb8c9472bfdf3d5c720ce273939d7d8c73291032693",
    "native/src/world_pair_reaction.inc":
        "163aa09ce8604fabfb4097e2f4f94f116a8680aab254ebd2838d76052d2c40aa",
    "native/src/world_quantity.inc":
        "c83c691ae83ee9b2a7a622d031430d2cd982c7bce75d130800d66767fb80be6d",
    "native/tests/test_material_mechanical_descriptor.cpp":
        "35fa8fb7f3e9984fadf1938dbf09148bb1ab1dffc9c4191b31a8361ac96139bc",
    "tools/material_catalogue/compiler.py":
        "cb70e9f076a7169bdb3695739ab30af58e4daf8402eadbb3568970c17fb1b34c",
}


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("reaction stock: " + why)


@functools.lru_cache(maxsize=4)
def _extracted(repository: Path):
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *expansion_successor.TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    directory = tempfile.TemporaryDirectory(prefix="catalogue-retained-envelope-")   # lives as long as this process
    with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
        bundle.extractall(directory.name, filter="data")
    return directory


def predecessor_root(repository: Path) -> Path:
    """Retain the 318-slot main checkpoint for its own gate and tests."""
    return Path(_extracted(repository).name)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """The envelope gate, unchanged, on the predecessor's own bytes."""
    import compatibility as guard
    root = predecessor_root(repository)
    return envelope_successor.check(root, guard.read_lock(root / guard.LOCK), dict(targets), repository, guard)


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
        appearance[index] = dict(id=index, visual_state_source=2 if index == RETAINED else 1)   # the crust shows its heat
    for index in MARKED:
        require(old["appearance"][index] == dict(id=index, visual_state_source=0)
                and old["materials"][index]["kernel"] == 0, "only stock without a rule or a shown state may gain acid marks")
        appearance[index] = dict(id=index, visual_state_source=1)
    require(new["capabilities"] == caps, "unexpected capability change")
    require(new["appearance"] == appearance, "unexpected projected condition")
    # One pair takes a new product under a new name that says which rule it replaces. Its slot, partners,
    # chances and second product stay.
    pairs = [dict(row) for row in old["interactions"]["pairs"]]
    require(pairs[0]["id"] == OLD_PAIR and pairs[0]["first_product"] == 13 and pairs[0]["version"] == 1,
            "predecessor quench pair differs")
    pairs[0].update(id=NEW_PAIR, first_product=RETAINED, supersedes=OLD_PAIR, version=2)
    require(new["interactions"] == {**old["interactions"], "pairs": pairs}, "retained pairs or coverage changed")
    prior = guard._material_enum(material_before, wide=True)
    current = guard._material_enum(material_after, wide=True)
    expected = [(name.title().replace("-", ""), str(i)) for i, name in enumerate(NAMES, RETAINED)]
    require(current == prior + expected, "native material prefix or ID assignment changed")
    for row in new["materials"][RETAINED:]:
        require(row["kernel"] == 34 and row["state"] == 1 and not row["movable"]
                and row["maximum_write_radius"] == 1, "unexpected stock rule or footprint")
    return dict(retained_material_rows=RETAINED, appended_ids=list(range(RETAINED, ALLOCATED)),
                appended_kernels=[], explicit_new_hard_surface_ids=list(range(RETAINED, ALLOCATED)),
                acid_marked_ids=list(MARKED), superseded_pairs={OLD_PAIR: NEW_PAIR}, material_id_bits=16)


def predecessor_hashes() -> dict:
    return {**expansion_successor.SUCCESSOR["inputs_lf_sha256"], **collapse_successor.CHANGED,
            **world_successor.CHANGED, **rest_successor.CHANGED, **district_successor.CHANGED,
            **workshop_successor.CHANGED, **kiln_successor.CHANGED, **envelope_successor.CHANGED,
            "native/src/world.cpp": envelope_successor.RENDER_WORLD}


def check(root: Path, lock: dict, targets: dict, repository: Path, guard) -> dict:
    require = functools.partial(_require, guard)
    commit, names = SOURCE_COMMIT, expansion_successor.inputs(guard) | workshop_successor.ADDED
    require(isinstance(commit, str) and re.fullmatch(r"[0-9a-f]{40}", commit), "full source identity required")
    require(guard._is_ancestor(repository, PREDECESSOR, commit) and guard._is_ancestor(repository, commit, "HEAD"),
            "source checkpoint is outside the retained ancestry")
    require(isinstance(CHANGED, dict) and CHANGED and set(CHANGED) <= names, "changes must stay inside the protected inventory")
    head = guard._git(repository, "rev-parse", "HEAD").stdout.decode().strip()
    prior = _prior(repository, head, tuple(sorted(targets.items())))
    before = predecessor_hashes()
    record = [MISSION, PREDECESSOR, commit, prior["source_commit"], OLD_PAIR, NEW_PAIR]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (DESTRUCTION_PREDECESSOR, DESTRUCTION_COMMIT))
            and guard._is_ancestor(repository, commit, DESTRUCTION_PREDECESSOR)
            and guard._is_ancestor(repository, DESTRUCTION_PREDECESSOR, DESTRUCTION_COMMIT)
            and guard._is_ancestor(repository, DESTRUCTION_COMMIT, head), "destruction source outside retained ancestry")
    require(set(DESTRUCTION_CHANGED) == {"native/include/cybersand/world.hpp", "native/src/world.cpp"}
            and DESTRUCTION_CHANGED.keys() <= names, "destruction transition requires the World header and source")
    destruction_record = [DESTRUCTION_MISSION, commit, DESTRUCTION_PREDECESSOR, DESTRUCTION_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision) for revision in (BUSY_PREDECESSOR, BUSY_COMMIT))
            and guard._is_ancestor(repository, DESTRUCTION_COMMIT, BUSY_PREDECESSOR)
            and guard._is_ancestor(repository, BUSY_PREDECESSOR, BUSY_COMMIT)
            and guard._is_ancestor(repository, BUSY_COMMIT, head), "busy worlds source outside retained ancestry")
    require(set(BUSY_CHANGED) == set(DESTRUCTION_CHANGED) | {"native/src/world_wave.inc"}
            and BUSY_CHANGED.keys() <= names, "busy worlds requires the World header, source and Wave implementation")
    busy_record = [BUSY_MISSION, DESTRUCTION_COMMIT, BUSY_PREDECESSOR, BUSY_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (ACTIVE_WATER_PREDECESSOR, ACTIVE_WATER_COMMIT))
            and guard._is_ancestor(repository, BUSY_COMMIT, ACTIVE_WATER_PREDECESSOR)
            and guard._is_ancestor(repository, ACTIVE_WATER_PREDECESSOR, ACTIVE_WATER_COMMIT)
            and guard._is_ancestor(repository, ACTIVE_WATER_COMMIT, head), "active water source outside retained ancestry")
    require(set(ACTIVE_WATER_CHANGED) == {"native/src/world_wave.inc"}
            and ACTIVE_WATER_CHANGED.keys() <= names, "active water may change only the Wave implementation")
    water_record = [ACTIVE_WATER_MISSION, BUSY_COMMIT, ACTIVE_WATER_PREDECESSOR, ACTIVE_WATER_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (SURFACE_PREDECESSOR, SURFACE_COMMIT))
            and guard._is_ancestor(repository, ACTIVE_WATER_COMMIT, SURFACE_PREDECESSOR)
            and guard._is_ancestor(repository, SURFACE_PREDECESSOR, SURFACE_COMMIT)
            and guard._is_ancestor(repository, SURFACE_COMMIT, head), "cold surfaces source outside retained ancestry")
    require(set(SURFACE_CHANGED) == {"native/src/world.cpp"}
            and SURFACE_CHANGED.keys() <= names, "cold surfaces may change only the World implementation")
    surface_record = [SURFACE_MISSION, ACTIVE_WATER_COMMIT, SURFACE_PREDECESSOR, SURFACE_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (STRUCTURES_PREDECESSOR, STRUCTURES_COMMIT))
            and guard._is_ancestor(repository, SURFACE_COMMIT, STRUCTURES_PREDECESSOR)
            and guard._is_ancestor(repository, STRUCTURES_PREDECESSOR, STRUCTURES_COMMIT)
            and guard._is_ancestor(repository, STRUCTURES_COMMIT, head), "structures source outside retained ancestry")
    require(set(STRUCTURES_CHANGED) == {"native/include/cybersand/world.hpp", "native/src/world.cpp", "native/src/world_wave.inc"}
            and STRUCTURES_CHANGED.keys() <= names, "structures requires the World header, source and Wave implementation")
    structures_record = [STRUCTURES_MISSION, SURFACE_COMMIT, STRUCTURES_PREDECESSOR, STRUCTURES_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (WAVEFLOW_PREDECESSOR, WAVEFLOW_COMMIT))
            and guard._is_ancestor(repository, STRUCTURES_COMMIT, WAVEFLOW_PREDECESSOR)
            and guard._is_ancestor(repository, WAVEFLOW_PREDECESSOR, WAVEFLOW_COMMIT)
            and guard._is_ancestor(repository, WAVEFLOW_COMMIT, head), "WaveFlow source outside retained ancestry")
    require(set(WAVEFLOW_CHANGED) == {"native/include/cybersand/world.hpp", "native/src/world.cpp",
                                      "native/src/world_pressure.inc", "native/src/world_wave.inc"}
            and WAVEFLOW_CHANGED.keys() <= names, "WaveFlow requires exactly four protected World inputs")
    wave_record = [WAVEFLOW_MISSION, STRUCTURES_COMMIT, WAVEFLOW_PREDECESSOR, WAVEFLOW_COMMIT]
    require(all(re.fullmatch(r"[0-9a-f]{40}", revision)
                for revision in (WAVEFLOW_CI_PREDECESSOR, WAVEFLOW_CI_COMMIT))
            and guard._is_ancestor(repository, WAVEFLOW_COMMIT, WAVEFLOW_CI_PREDECESSOR)
            and guard._is_ancestor(repository, WAVEFLOW_CI_PREDECESSOR, WAVEFLOW_CI_COMMIT)
            and guard._is_ancestor(repository, WAVEFLOW_CI_COMMIT, head), "WaveFlow CI correction outside retained ancestry")
    require(set(WAVEFLOW_CI_CHANGED) == {"native/src/world_wave.inc"}
            and WAVEFLOW_CI_CHANGED.keys() <= names, "WaveFlow CI correction may change only the Wave implementation")
    wave_ci_record = [WAVEFLOW_CI_MISSION, WAVEFLOW_COMMIT, WAVEFLOW_CI_PREDECESSOR, WAVEFLOW_CI_COMMIT]
    for name in sorted(names):
        digest = CHANGED.get(name, before[name])
        require(isinstance(digest, str) and re.fullmatch(r"[0-9a-f]{64}", digest), "full LF SHA-256 required: " + name)
        require(name not in CHANGED or digest != before[name], "named as changed but equal to the predecessor: " + name)
        require(guard.sha(guard._retained_file(repository, commit, name)) == digest, "reviewed source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, DESTRUCTION_PREDECESSOR, name)) == digest,
                "destruction predecessor mismatch: " + name)
        expected = DESTRUCTION_CHANGED.get(name, digest)
        if name in DESTRUCTION_CHANGED:
            require(expected != digest, "destruction source unchanged: " + name)
            destruction_record.extend((name, digest, expected))
        require(guard.sha(guard._retained_file(repository, DESTRUCTION_COMMIT, name)) == expected,
                "destruction source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, BUSY_PREDECESSOR, name)) == expected,
                "busy worlds predecessor mismatch: " + name)
        current = BUSY_CHANGED.get(name, expected)
        if name in BUSY_CHANGED:
            require(current != expected, "busy worlds source unchanged: " + name)
            busy_record.extend((name, expected, current))
        require(guard.sha(guard._retained_file(repository, BUSY_COMMIT, name)) == current,
                "busy worlds source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, ACTIVE_WATER_PREDECESSOR, name)) == current,
                "active water predecessor mismatch: " + name)
        accepted = ACTIVE_WATER_CHANGED.get(name, current)
        if name in ACTIVE_WATER_CHANGED:
            require(accepted != current, "active water source unchanged: " + name)
            water_record.extend((name, current, accepted))
        require(guard.sha(guard._retained_file(repository, ACTIVE_WATER_COMMIT, name)) == accepted,
                "active water source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, SURFACE_PREDECESSOR, name)) == accepted,
                "cold surfaces predecessor mismatch: " + name)
        final = SURFACE_CHANGED.get(name, accepted)
        if name in SURFACE_CHANGED:
            require(final != accepted, "cold surfaces source unchanged: " + name)
            surface_record.extend((name, accepted, final))
        require(guard.sha(guard._retained_file(repository, SURFACE_COMMIT, name)) == final,
                "cold surfaces source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, STRUCTURES_PREDECESSOR, name)) == final,
                "structures predecessor mismatch: " + name)
        reviewed = STRUCTURES_CHANGED.get(name, final)
        if name in STRUCTURES_CHANGED:
            require(reviewed != final, "structures source unchanged: " + name)
            structures_record.extend((name, final, reviewed))
        require(guard.sha(guard._retained_file(repository, STRUCTURES_COMMIT, name)) == reviewed,
                "structures source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, WAVEFLOW_PREDECESSOR, name)) == reviewed,
                "WaveFlow predecessor mismatch: " + name)
        candidate = WAVEFLOW_CHANGED.get(name, reviewed)
        if name in WAVEFLOW_CHANGED:
            require(candidate != reviewed, "WaveFlow source unchanged: " + name)
            wave_record.extend((name, reviewed, candidate))
        require(guard.sha(guard._retained_file(repository, WAVEFLOW_COMMIT, name)) == candidate,
                "WaveFlow source pin mismatch: " + name)
        require(guard.sha(guard._retained_file(repository, WAVEFLOW_CI_PREDECESSOR, name)) == candidate,
                "WaveFlow CI predecessor mismatch: " + name)
        corrected = WAVEFLOW_CI_CHANGED.get(name, candidate)
        if name in WAVEFLOW_CI_CHANGED:
            require(corrected != candidate, "WaveFlow CI source unchanged: " + name)
            wave_ci_record.extend((name, candidate, corrected))
        require(guard.sha(guard._retained_file(repository, WAVEFLOW_CI_COMMIT, name)) == corrected,
                "WaveFlow CI source pin mismatch: " + name)
        path = root / name
        require(path.is_file() and not path.is_symlink(), "regular source required: " + name)
        require(guard.sha(path.read_bytes()) == corrected, "unreviewed source-byte drift: " + name)
        if name in CHANGED:
            record.extend((name, before[name], digest))
    guard._successor_record(repository, RECORD, record)
    guard._successor_record(repository, DESTRUCTION_RECORD, destruction_record)
    guard._successor_record(repository, BUSY_RECORD, busy_record)
    guard._successor_record(repository, ACTIVE_WATER_RECORD, water_record)
    guard._successor_record(repository, SURFACE_RECORD, surface_record)
    guard._successor_record(repository, STRUCTURES_RECORD, structures_record)
    guard._successor_record(repository, WAVEFLOW_RECORD, wave_record)
    guard._successor_record(repository, WAVEFLOW_RECORD, wave_ci_record)
    consumers = guard.native_capability_consumers(root)
    require(consumers == sorted((guard.NATIVE_CAPABILITY_CONSUMER, *expansion_successor.READERS)),
            "missing or unadmitted capability consumer")
    source = predecessor_root(repository)
    catalogue, material = "materials/catalogue/catalogue.json", "native/include/cybersand/material.hpp"
    identity = facts(guard._catalogue_json((source / catalogue).read_bytes()),
                     guard._catalogue_json((root / catalogue).read_bytes()),
                     (source / material).read_bytes(), (root / material).read_bytes(), guard)
    return {**prior, **identity,
            "waveflow_ci_transition": {"mission": WAVEFLOW_CI_MISSION, "record": WAVEFLOW_RECORD,
                                       "predecessor_commit": WAVEFLOW_CI_PREDECESSOR,
                                       "source_commit": WAVEFLOW_CI_COMMIT,
                                       "changed_inputs": sorted(WAVEFLOW_CI_CHANGED)},
            "waveflow_transition": {"mission": WAVEFLOW_MISSION, "record": WAVEFLOW_RECORD,
                                    "predecessor_commit": WAVEFLOW_PREDECESSOR,
                                    "source_commit": WAVEFLOW_COMMIT,
                                    "changed_inputs": sorted(WAVEFLOW_CHANGED)},
            "structures_transition": {"mission": STRUCTURES_MISSION, "record": STRUCTURES_RECORD,
                                      "predecessor_commit": STRUCTURES_PREDECESSOR,
                                      "source_commit": STRUCTURES_COMMIT,
                                      "changed_inputs": sorted(STRUCTURES_CHANGED)},
            "cold_surfaces_transition": {"mission": SURFACE_MISSION, "record": SURFACE_RECORD,
                                         "predecessor_commit": SURFACE_PREDECESSOR,
                                         "source_commit": SURFACE_COMMIT,
                                         "changed_inputs": sorted(SURFACE_CHANGED)},
            "active_water_transition": {"mission": ACTIVE_WATER_MISSION, "record": ACTIVE_WATER_RECORD,
                                        "predecessor_commit": ACTIVE_WATER_PREDECESSOR,
                                        "source_commit": ACTIVE_WATER_COMMIT,
                                        "changed_inputs": sorted(ACTIVE_WATER_CHANGED)},
            "busy_worlds_transition": {"mission": BUSY_MISSION, "record": BUSY_RECORD,
                                       "predecessor_commit": BUSY_PREDECESSOR, "source_commit": BUSY_COMMIT,
                                       "changed_inputs": sorted(BUSY_CHANGED)},
            "destruction_transition": {"mission": DESTRUCTION_MISSION, "record": DESTRUCTION_RECORD,
                                       "predecessor_commit": DESTRUCTION_PREDECESSOR, "source_commit": DESTRUCTION_COMMIT,
                                       "changed_inputs": sorted(DESTRUCTION_CHANGED)},
            "changed_inputs": sorted(CHANGED), "predecessor_commit": PREDECESSOR, "source_commit": commit,
            "input_count": len(names), "record": RECORD, "mission": MISSION, "capability_readers": consumers,
            "disposition": "admitted source; execution evidence is separate", "runtime_execution": False,
            "prior_identity_successor": prior}
