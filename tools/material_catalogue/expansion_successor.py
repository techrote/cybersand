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
SUCCESSOR: dict | None = None


def inputs(guard) -> frozenset:
    return frozenset((*guard.MEGAFLORA_INPUTS, *COMPUTATION, *ADDED, *READERS))


def _require(guard, ok, why):
    if not ok:
        raise guard.CompatibilityError("material expansion: " + why)


@functools.lru_cache(maxsize=4)
def _prior(repository: Path, head: str, targets: tuple) -> dict:
    """Every retained gate, on the predecessor's own bytes."""
    import botanical_successor
    import compatibility as guard
    archive = guard._git(repository, "archive", "--format=tar", PREDECESSOR, "--", *TREES)
    _require(guard, archive.returncode == 0, "predecessor source is unavailable: " + guard._stderr(archive))
    with tempfile.TemporaryDirectory(prefix="catalogue-retained-198-") as directory:
        root = Path(directory)
        with tarfile.open(fileobj=io.BytesIO(archive.stdout)) as bundle:
            bundle.extractall(root, filter="data")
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
