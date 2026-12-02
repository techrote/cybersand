"""Append-only #807 admission controls with real, isolated Git ancestry.

This fixture exercises source custody and refusal, not native execution.
Compiled parity and runtime qualification remain separately required gates.
"""
from __future__ import annotations

import copy
import json
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import compatibility as guard
import native_capabilities


def git(root: Path, *args: str) -> bytes:
    result = subprocess.run(["git", "-C", str(root), *args], capture_output=True,
                            env=guard.git_environment(), timeout=30)
    if result.returncode:
        raise AssertionError(result.stderr.decode(errors="replace"))
    return result.stdout


def write(root: Path, name: str, data: bytes) -> None:
    destination = root / name
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(data)


def commit(root: Path, message: str) -> str:
    git(root, "add", ".")
    git(root, "-c", "user.name=Admission Fixture", "-c", "user.email=fixture@example.invalid",
        "commit", "--quiet", "-m", message)
    return git(root, "rev-parse", "HEAD").decode().strip()


def expanded_sources(before: dict[str, bytes]) -> dict[str, bytes]:
    current = dict(before)
    catalogue = json.loads(before["materials/catalogue/catalogue.json"])
    catalogue["schema_version"] = 2
    native = catalogue["native"]
    native["identity"]["allocated_slots"] = 161
    for index, name in enumerate(guard.RENAISSANCE_NAMES, 132):
        native["materials"].append(dict(native["materials"][0], id=index, name=name))
        native["capabilities"][index]["valid"] = True
        native["capabilities"][index]["current_rule"] = True
    current["materials/catalogue/catalogue.json"] = json.dumps(catalogue, indent=2).encode() + b"\n"
    current[guard.NATIVE_CAPABILITY_HEADER] = native_capabilities.render(catalogue)
    header = before["native/include/cybersand/material.hpp"].decode()
    additions = "".join(f"    {''.join(word.title() for word in name.split('-'))} = {index},\n"
                        for index, name in enumerate(guard.RENAISSANCE_NAMES, 132))
    header = re.sub(r"(enum class Material : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n" + additions.rstrip() + match[2], header, count=1, flags=re.S)
    header = re.sub(r"(enum class RuleKernel : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n    RenaissanceExotic,\n    LivingPlant,\n"
                    "    LivingSpore,\n    LivingCritter," + match[2], header, count=1, flags=re.S)
    header = header.replace("std::array<MaterialDefinition, 132>", "std::array<MaterialDefinition, 161>")
    descriptors = "".join(f'    {{"{name}", MaterialState::Empty, 0, {{8, 11, 18, 255}}, false, true, true,\n'
                          '     RuleKernel::None, 0, 0, 0, DensityMotion::None, false, LateralFlowMode::None, 0},\n'
                          for name in guard.RENAISSANCE_NAMES)
    header = re.sub(r"(kMaterialDefinitions\{\{.*?)(\n\}\};)",
                    lambda match: match[1] + "\n" + descriptors.rstrip() + match[2], header, count=1, flags=re.S)
    header = header.replace("kLastMaterial = Material::HeatShieldTile;", "kLastMaterial = Material::Coilviper;")
    current["native/include/cybersand/material.hpp"] = header.encode()
    for name in set(guard.SOURCE_ROLES) - set(guard.LEGACY_SOURCE_ROLES):
        current[name] = b"// Synthetic source-custody fixture; no runtime claim.\n"
    return current


class CatalogueSuccessorGuards(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory(prefix="catalogue-successor-template-")
        cls.template = Path(cls.temporary.name)
        git(cls.template, "init", "--quiet")
        cls.before = {name: git(guard.ROOT, "show", f"{guard.RENAISSANCE_PREDECESSOR}:{name}")
                      for name in set(guard.LEGACY_SOURCE_ROLES) | guard.NATIVE_CAPABILITY_INPUTS}
        for name, data in cls.before.items():
            write(cls.template, name, data)
        cls.predecessor = commit(cls.template, "synthetic accepted predecessor")
        cls.lock = {"source_locks": [{"path": name, "lf_sha256": guard.sha(cls.before[name])}
                                    for name in guard.LEGACY_SOURCE_ROLES]}
        cls.targets = {guard.NATIVE_CAPABILITY_CONSUMER: guard.sha(cls.before[guard.NATIVE_CAPABILITY_CONSUMER])}
        cls.old_route = {"source_commit": cls.predecessor,
                         "inputs_lf_sha256": {name: guard.sha(cls.before[name]) for name in guard.NATIVE_CAPABILITY_INPUTS},
                         "consumer_lf_sha256": cls.targets[guard.NATIVE_CAPABILITY_CONSUMER],
                         "record": "docs/audits/fixture-old-capability.md", "issue": 353, "pr": 563}
        cls.current = expanded_sources(cls.before)
        for name, data in cls.current.items():
            write(cls.template, name, data)
        source = commit(cls.template, "synthetic append-only source")
        cls.route = {"predecessor_commit": cls.predecessor, "source_commit": source,
                     "inputs_lf_sha256": {name: guard.sha(cls.current[name]) for name in guard.RENAISSANCE_INPUTS},
                     "record": "docs/audits/fixture-catalogue-successor.md", "issue": 807, "disposition": "Draft/HOLD"}
        old_facts = [cls.predecessor, guard.NATIVE_CAPABILITY_CONSUMER, cls.old_route["consumer_lf_sha256"]]
        for name, digest in cls.old_route["inputs_lf_sha256"].items():
            old_facts.extend((name, digest))
        write(cls.template, cls.old_route["record"], "\n".join(old_facts).encode())
        cls.write_record(cls.template, cls.route)
        commit(cls.template, "synthetic committed admission records")

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()

    @classmethod
    def write_record(cls, root: Path, route: dict):
        facts = [route["predecessor_commit"], route["source_commit"], "807", "Draft/HOLD"]
        for name, digest in route["inputs_lf_sha256"].items():
            facts.extend((name, digest))
            if name in cls.before:
                facts.append(guard.sha(cls.before[name]))
        write(root, route["record"], "\n".join(facts).encode())

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="catalogue-successor-case-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / "source"
        git(Path(temporary.name), "clone", "--quiet", "--shared", str(self.template), str(self.root))
        self.admission = copy.deepcopy(self.route)
        for name, value in (("BASELINE", self.predecessor), ("RENAISSANCE_PREDECESSOR", self.predecessor),
                            ("CATALOGUE_SUCCESSOR", self.admission), ("NATIVE_CAPABILITY_ROUTE", self.old_route)):
            patched = patch.object(guard, name, value)
            patched.start()
            self.addCleanup(patched.stop)

    def check(self):
        return guard.catalogue_successor(self.root, self.lock, self.targets, self.root)

    def reject(self, message: str):
        with self.assertRaisesRegex(guard.CompatibilityError, message):
            self.check()

    def repin(self):
        self.admission["source_commit"] = commit(self.root, "coherent adversarial source")
        self.admission["inputs_lf_sha256"] = {name: guard.sha((self.root / name).read_bytes()) for name in guard.RENAISSANCE_INPUTS}
        self.write_record(self.root, self.admission)
        commit(self.root, "coherent adversarial record")

    def change_catalogue(self, change):
        path = self.root / "materials/catalogue/catalogue.json"
        data = json.loads(path.read_bytes())
        change(data)
        path.write_text(json.dumps(data, indent=2) + "\n")
        (self.root / guard.NATIVE_CAPABILITY_HEADER).write_bytes(native_capabilities.render(data))
        self.repin()

    def test_authenticated_append_only_source_passes_without_runtime_claim(self):
        result = self.check()
        self.assertEqual(result["appended_ids"], list(range(132, 161)))
        self.assertEqual(result["retained_material_rows"], 132)
        self.assertEqual(result["input_count"], len(guard.RENAISSANCE_INPUTS))
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])

    def test_missing_checkpoint_fails_closed(self):
        with patch.object(guard, "CATALOGUE_SUCCESSOR", None):
            self.reject("no complete code-pinned identity checkpoint")

    def test_predecessor_cannot_be_silently_replaced(self):
        self.admission["predecessor_commit"] = "f" * 40
        self.reject("predecessor must be the accepted main")

    def test_pending_abbreviated_or_same_commit_is_refused(self):
        for commit_id in ("PENDING", self.predecessor, "1234567"):
            with self.subTest(commit=commit_id):
                self.admission["source_commit"] = commit_id
                self.reject("expected a full successor source commit")

    def test_unretained_source_cannot_be_admitted_by_a_record(self):
        head = git(self.root, "rev-parse", "HEAD").decode().strip()
        git(self.root, "checkout", "--quiet", "-b", "unretained", self.predecessor)
        write(self.root, "unretained.txt", b"must not enter accepted history\n")
        unretained = commit(self.root, "unretained alternate source")
        git(self.root, "checkout", "--quiet", "--detach", head)
        self.admission["source_commit"] = unretained
        self.reject("must remain in HEAD ancestry")

    def test_exact_new_law_inventory_is_required(self):
        for name in set(guard.SOURCE_ROLES) - set(guard.LEGACY_SOURCE_ROLES):
            with self.subTest(path=name):
                digest = self.admission["inputs_lf_sha256"].pop(name)
                self.reject("exact protected/generated source inventory")
                self.admission["inputs_lf_sha256"][name] = digest
        self.admission["inputs_lf_sha256"]["unlisted.cpp"] = "0" * 64
        self.reject("exact protected/generated source inventory")

    def test_forged_current_pin_must_match_retained_source(self):
        self.admission["inputs_lf_sha256"]["native/src/world_living_kernels.inc"] = "0" * 64
        self.reject("pin differs from retained source")

    def test_uncommitted_follow_on_law_changes_are_refused(self):
        for name in ("native/src/world.cpp", "native/src/material_renaissance_exotic.inc",
                     "native/src/world_living_kernels.inc", "native/include/cybersand/material_audition.hpp"):
            with self.subTest(path=name):
                path = self.root / name
                data = path.read_bytes()
                path.write_bytes(data + b"// changed law\n")
                self.reject("LF source-byte drift")
                path.write_bytes(data)

    def test_missing_generated_source_and_symlink_are_refused(self):
        path = self.root / guard.NATIVE_CAPABILITY_HEADER
        data = path.read_bytes()
        path.unlink()
        self.reject("required regular source unavailable")
        target = self.root / "same-bytes.hpp"
        target.write_bytes(data)
        path.symlink_to(target)
        self.reject("required regular source unavailable")

    def test_lf_normalization_does_not_rebaseline(self):
        for name in guard.RENAISSANCE_INPUTS:
            path = self.root / name
            path.write_bytes(guard.lf(path.read_bytes()).replace(b"\n", b"\r\n"))
        self.assertEqual(self.check()["source_commit"], self.route["source_commit"])

    def test_record_must_be_committed_and_complete(self):
        self.admission["record"] = "docs/audits/not-committed.md"
        self.write_record(self.root, self.admission)
        self.reject("cannot authenticate HEAD:docs/audits/not-committed.md")

    def test_record_cannot_omit_the_predecessor_hash(self):
        path = self.root / self.admission["record"]
        digest = guard.sha(self.before["native/include/cybersand/material.hpp"])
        path.write_text(path.read_text().replace(digest, "omitted"))
        commit(self.root, "incomplete record")
        self.reject("committed record omits " + digest)

    def test_coherent_old_descriptor_change_is_refused(self):
        self.change_catalogue(lambda c: c["native"]["materials"][3].update(density=1001))
        self.reject("first 132 material IDs and complete descriptor rows")

    def test_invalid10_cannot_become_valid(self):
        self.change_catalogue(lambda c: c["native"]["identity"].update(reserved_ids=[]))
        self.reject("Invalid10 and aliases are retained")

    def test_new_id_name_cannot_claim_a_historical_proposal(self):
        self.change_catalogue(lambda c: c["native"]["materials"][132].update(name="stone-wall"))
        self.reject("unauthorized appended descriptor at ID 132")

    def test_write_radius_and_initial_state_are_bounded(self):
        self.change_catalogue(lambda c: c["native"]["materials"][132].update(maximum_write_radius=3))
        self.reject("maximum_write_radius exceeds its admitted carrier/radius")

    def test_boolean_does_not_alias_a_state_byte(self):
        self.change_catalogue(lambda c: c["native"]["materials"][132].update(initial_state_a=True))
        self.reject("initial_state_a exceeds its admitted carrier/radius")

    def test_pair_ordinal_reordering_is_refused_even_with_new_pins(self):
        self.change_catalogue(lambda c: c["native"]["interactions"]["pairs"].reverse())
        self.reject("all 56 compact pairs and 19 specialized records/ordinals")

    def test_specialized_semantics_cannot_change_in_this_successor(self):
        self.change_catalogue(lambda c: c["native"]["interactions"]["specialized"][0].update(kernel=30))
        self.reject("all 56 compact pairs and 19 specialized records/ordinals")

    def test_existing_capability_does_not_follow_a_new_phase(self):
        self.change_catalogue(lambda c: c["native"]["capabilities"][3].update(hard_surface=True))
        self.reject("capabilities changes outside IDs 132..160")

    def test_native_enum_carrier_widening_is_refused(self):
        path = self.root / "native/include/cybersand/material.hpp"
        path.write_bytes(path.read_bytes().replace(b"enum class Material : std::uint8_t", b"enum class Material : std::uint16_t"))
        self.repin()
        self.reject("Material must retain its uint8_t carrier")

    def test_native_descriptor_drift_cannot_hide_behind_unchanged_json(self):
        path = self.root / "native/include/cybersand/material.hpp"
        before = path.read_bytes()
        changed = before.replace(b'{"water", MaterialState::Liquid, 1\'000', b'{"water", MaterialState::Liquid, 1\'001')
        self.assertNotEqual(before, changed, "negative control must alter a native row")
        path.write_bytes(changed)
        self.repin()
        self.reject("native descriptors must retain the first 132 rows")

    def test_packed_storage_widening_is_refused(self):
        path = self.root / "native/include/cybersand/precision_storage.hpp"
        path.write_bytes(path.read_bytes() + b"// changed storage layout\n")
        self.repin()
        self.reject("retained storage/ordinal owner changed")

    def test_new_native_capability_consumer_is_refused(self):
        write(self.root, "native/src/unadmitted.inc", b'#include "cybersand/material_capabilities.hpp"\n')
        self.reject("unadmitted native capability consumer")

    def test_stale_generated_mask_is_refused_even_with_coherent_source_pins(self):
        path = self.root / guard.NATIVE_CAPABILITY_HEADER
        path.write_bytes(re.sub(rb"0x[0-9a-f]{16}ULL", b"0x0000000000000000ULL", path.read_bytes(), count=1))
        self.repin()
        self.reject("generated hard_surface mask is stale or inferred")


if __name__ == "__main__":
    unittest.main()
