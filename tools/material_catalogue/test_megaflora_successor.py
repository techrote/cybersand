"""Schema-4 custody over the unchanged #823 and #813 admission routes.

The fixtures are isolated Git histories. They prove append-only identity and
refusal, while compiled parity and runtime behaviour retain separate gates.
"""
from __future__ import annotations

import copy
import json
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch

import compatibility as guard
import native_capabilities
import test_laboratory_successor as laboratory_fixture

write = laboratory_fixture.write
git = laboratory_fixture.git
commit = laboratory_fixture.commit


def megaflora_sources(before: dict[str, bytes]) -> dict[str, bytes]:
    current = dict(before)
    document = json.loads(before["materials/catalogue/catalogue.json"])
    document["schema_version"] = 4
    native = document["native"]
    native["identity"]["allocated_slots"] = 186
    for index, name in enumerate(guard.MEGAFLORA_NAMES, 167):
        native["materials"].append(dict(
            native["materials"][0], id=index, name=name, state=1, density=600,
            rgba=[70, 130, 80, 255], movable=False, valid=True,
            current_rule_available=True, kernel=33, initial_state_a=224,
            initial_state_b=0, maximum_write_radius=1, density_motion=0,
            accepts_density_exchange=False, lateral_flow=0, viscosity_index=0))
        native["capabilities"][index].update(
            valid=True, current_rule=True, hard_surface=index in guard.MEGAFLORA_HARD_IDS,
            granular_support=False, free_leveling_liquid=False, pair_participant=False)
        native["appearance"][index]["visual_state_source"] = 2
    current["materials/catalogue/catalogue.json"] = json.dumps(document, indent=2).encode() + b"\n"
    current[guard.NATIVE_CAPABILITY_HEADER] = native_capabilities.render(document)

    header = before["native/include/cybersand/material.hpp"].decode()
    additions = "".join(f"    {''.join(word.title() for word in name.split('-'))} = {index},\n"
                        for index, name in enumerate(guard.MEGAFLORA_NAMES, 167))
    header = re.sub(r"(enum class Material : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n" + additions.rstrip() + match[2],
                    header, count=1, flags=re.S)
    header = re.sub(r"(enum class RuleKernel : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n    Megaflora," + match[2],
                    header, count=1, flags=re.S)
    header = header.replace("std::array<MaterialDefinition, 167>", "std::array<MaterialDefinition, 186>")
    descriptors = "".join(
        f'    {{"{name}", MaterialState::Solid, 600, {{70, 130, 80, 255}}, false, true, true,\n'
        '     RuleKernel::Megaflora, 224, 0, 1, DensityMotion::None, false, LateralFlowMode::None, 0},\n'
        for name in guard.MEGAFLORA_NAMES)
    header = re.sub(r"(kMaterialDefinitions\{\{.*?)(\n\}\};)",
                    lambda match: match[1] + "\n" + descriptors.rstrip() + match[2],
                    header, count=1, flags=re.S)
    header = header.replace("kLastMaterial = Material::NutrientVein;", "kLastMaterial = Material::LanternBloom;")
    current["native/include/cybersand/material.hpp"] = header.encode()
    for name in guard.MEGAFLORA_INPUTS - guard.LABORATORY_INPUTS:
        current[name] = b"// Synthetic custody fixture; native execution is not asserted.\n"

    world = guard.lf(before["native/src/world.cpp"]).decode()
    world = "".join(f'#include "cybersand/{name}"\n' for name in (
        "megaflora.hpp", "megaflora_woody.hpp", "megaflora_colonies.hpp", "megaflora_fungal.hpp")) + world
    world = world.replace("        case RuleKernel::Sand:\n",
                          "        case RuleKernel::Megaflora:\n        case RuleKernel::Sand:\n", 1)
    world = world.replace("    switch (kernel) {\n",
                          '    switch (kernel) {\n#include "world_megaflora.inc"\n', 1)
    world = world.replace("            const auto colour = MaterialRules::descriptor(material).rgba;\n",
                          "            auto colour = MaterialRules::descriptor(material).rgba;\n"
                          "            if (megaflora::is_flora(material)) {\n"
                          "                // Projection belongs only to the new byte-ID family.\n"
                          "            }\n", 1)
    current["native/src/world.cpp"] = world.encode()
    return current


class MegafloraSuccessorGuards(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.laboratory = laboratory_fixture.LaboratorySuccessorGuards
        cls.laboratory.setUpClass()
        cls.old = cls.laboratory.old
        cls.temporary = tempfile.TemporaryDirectory(prefix="megaflora-successor-template-")
        cls.template = Path(cls.temporary.name) / "source"
        git(Path(cls.temporary.name), "clone", "--quiet", "--shared", str(cls.laboratory.template), str(cls.template))
        cls.predecessor = git(cls.template, "rev-parse", "HEAD").decode().strip()
        cls.before = {name: (cls.template / name).read_bytes() for name in guard.LABORATORY_INPUTS}
        cls.current = megaflora_sources(cls.before)
        for name, data in cls.current.items():
            write(cls.template, name, data)
        source = commit(cls.template, "synthetic megaflora source")
        cls.route = {"predecessor_commit": cls.predecessor, "source_commit": source,
                     "inputs_lf_sha256": {name: guard.sha(cls.current[name]) for name in guard.MEGAFLORA_INPUTS},
                     "record": "docs/audits/fixture-megaflora-successor.md",
                     "mission": "MEGAFLORA-001", "disposition": "Draft/HOLD"}
        cls.write_record(cls.template, cls.route)
        commit(cls.template, "synthetic megaflora admission record")

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()
        cls.laboratory.tearDownClass()

    @classmethod
    def write_record(cls, root: Path, route: dict):
        facts = [route["predecessor_commit"], route["source_commit"], route["mission"],
                 "Draft/HOLD", cls.laboratory.route["source_commit"]]
        for name, digest in route["inputs_lf_sha256"].items():
            facts.extend((name, digest))
            if name in cls.before:
                facts.append(guard.sha(cls.before[name]))
        write(root, route["record"], "\n".join(facts).encode())

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="megaflora-successor-case-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / "source"
        git(Path(temporary.name), "clone", "--quiet", "--shared", str(self.template), str(self.root))
        self.admission = copy.deepcopy(self.route)
        self.laboratory_admission = copy.deepcopy(self.laboratory.route)
        self.old_admission = copy.deepcopy(self.old.route)
        for name, value in (
                ("BASELINE", self.old.predecessor), ("RENAISSANCE_PREDECESSOR", self.old.predecessor),
                ("CATALOGUE_SUCCESSOR", self.old_admission), ("NATIVE_CAPABILITY_ROUTE", self.old.old_route),
                ("LABORATORY_PREDECESSOR", self.laboratory.predecessor),
                ("LABORATORY_SUCCESSOR", self.laboratory_admission),
                ("MEGAFLORA_PREDECESSOR", self.predecessor), ("MEGAFLORA_SUCCESSOR", self.admission)):
            patched = patch.object(guard, name, value)
            patched.start()
            self.addCleanup(patched.stop)

    def check(self):
        return guard.megaflora_catalogue_successor(self.root, self.old.lock, self.old.targets, self.root)

    def reject(self, message: str):
        with self.assertRaisesRegex(guard.CompatibilityError, message):
            self.check()

    def repin(self):
        self.admission["source_commit"] = commit(self.root, "coherent adversarial source")
        self.admission["inputs_lf_sha256"] = {name: guard.sha((self.root / name).read_bytes())
                                              for name in guard.MEGAFLORA_INPUTS}
        self.write_record(self.root, self.admission)
        commit(self.root, "coherent adversarial record")

    def change_catalogue(self, change):
        path = self.root / "materials/catalogue/catalogue.json"
        document = json.loads(path.read_bytes())
        change(document)
        path.write_text(json.dumps(document, indent=2) + "\n")
        (self.root / guard.NATIVE_CAPABILITY_HEADER).write_bytes(native_capabilities.render(document))
        self.repin()

    def test_authenticated_chain_preserves_both_predecessors_without_runtime_claim(self):
        result = self.check()
        self.assertEqual(result["appended_ids"], list(range(167, 186)))
        self.assertEqual(result["retained_material_rows"], 167)
        self.assertEqual(result["appended_kernels"], [33])
        self.assertEqual(result["input_count"], len(guard.MEGAFLORA_INPUTS))
        self.assertEqual(result["explicit_new_hard_surface_ids"], sorted(guard.MEGAFLORA_HARD_IDS))
        laboratory = result["prior_identity_successor"]
        self.assertEqual(laboratory["source_commit"], self.laboratory.route["source_commit"])
        self.assertEqual(laboratory["prior_identity_successor"]["source_commit"], self.old.route["source_commit"])
        self.assertFalse(result["runtime_execution"])
        self.assertFalse(laboratory["runtime_execution"])

    def test_pending_checkpoint_fails_closed(self):
        with patch.object(guard, "MEGAFLORA_SUCCESSOR", None):
            self.reject("no complete code-pinned identity checkpoint")

    def test_both_prior_checkpoints_are_reauthenticated(self):
        for admission in (self.laboratory_admission, self.old_admission):
            with self.subTest(source=admission["source_commit"]):
                name = "native/src/world_living_kernels.inc"
                digest = admission["inputs_lf_sha256"][name]
                admission["inputs_lf_sha256"][name] = "0" * 64
                self.reject("pin differs from retained source")
                admission["inputs_lf_sha256"][name] = digest

    def test_missing_prior_source_pin_is_refused(self):
        self.laboratory_admission.pop("source_commit")
        self.reject("earlier laboratory checkpoint is incomplete")

    def test_prior_record_must_remain_committed(self):
        (self.root / self.laboratory.route["record"]).unlink()
        commit(self.root, "remove laboratory admission")
        self.reject("cannot authenticate HEAD:")

    def test_predecessor_cannot_be_silently_replaced(self):
        self.admission["predecessor_commit"] = "f" * 40
        self.reject("predecessor must be the retained #823")

    def test_pending_abbreviated_or_same_commit_is_refused(self):
        for source in ("PENDING", "1234567", self.predecessor):
            with self.subTest(source=source):
                self.admission["source_commit"] = source
                self.reject("expected a full successor source commit")

    def test_unretained_source_is_refused(self):
        head = git(self.root, "rev-parse", "HEAD").decode().strip()
        git(self.root, "checkout", "--quiet", "-b", "unretained", self.predecessor)
        write(self.root, "unretained.txt", b"alternate history\n")
        self.admission["source_commit"] = commit(self.root, "unretained source")
        git(self.root, "checkout", "--quiet", "--detach", head)
        self.reject("must remain in HEAD ancestry")

    def test_exact_new_law_inventory_is_required(self):
        for name in guard.MEGAFLORA_INPUTS - guard.LABORATORY_INPUTS:
            with self.subTest(path=name):
                digest = self.admission["inputs_lf_sha256"].pop(name)
                self.reject("exact protected/generated source inventory")
                self.admission["inputs_lf_sha256"][name] = digest
        self.admission["inputs_lf_sha256"]["unlisted.cpp"] = "0" * 64
        self.reject("exact protected/generated source inventory")

    def test_mission_and_hold_disposition_cannot_change(self):
        for field, value in (("mission", "APPROVED"), ("disposition", "Merge")):
            original = self.admission[field]
            self.admission[field] = value
            self.reject("Draft/HOLD is the only admitted disposition")
            self.admission[field] = original

    def test_forged_current_pin_is_refused(self):
        self.admission["inputs_lf_sha256"]["native/src/world_megaflora.inc"] = "0" * 64
        self.reject("pin differs from retained source")

    def test_uncommitted_new_law_drift_is_refused(self):
        name = "native/include/cybersand/megaflora_fungal.hpp"
        (self.root / name).write_bytes((self.root / name).read_bytes() + b"// drift\n")
        self.reject("LF source-byte drift")

    def test_missing_or_symlink_source_is_refused(self):
        path = self.root / guard.NATIVE_CAPABILITY_HEADER
        data = path.read_bytes()
        path.unlink()
        self.reject("required regular source unavailable")
        target = self.root / "same-bytes.hpp"
        target.write_bytes(data)
        path.symlink_to(target)
        self.reject("required regular source unavailable")

    def test_lf_normalization_retains_identity(self):
        for name in guard.MEGAFLORA_INPUTS:
            path = self.root / name
            path.write_bytes(guard.lf(path.read_bytes()).replace(b"\n", b"\r\n"))
        self.assertEqual(self.check()["to_schema"], 4)

    def test_existing_material_descriptor_cannot_change_with_coherent_pins(self):
        self.change_catalogue(lambda d: d["native"]["materials"][166].update(density=1))
        self.reject("first 167 material IDs")

    def test_existing_or_unallocated_capabilities_cannot_change(self):
        for index in (150, 166, 186, 255):
            with self.subTest(index=index):
                current = dict(self.current)
                document = json.loads(current["materials/catalogue/catalogue.json"])
                row = document["native"]["capabilities"][index]
                row["hard_surface"] = not row["hard_surface"]
                current["materials/catalogue/catalogue.json"] = json.dumps(document).encode()
                with self.assertRaisesRegex(guard.CompatibilityError, "capabilities changes outside"):
                    guard.megaflora_successor_facts(self.before, current)

    def test_alias_and_reserved_slot_must_remain_exact(self):
        self.change_catalogue(lambda d: d["native"]["identity"].update(reserved_ids=[]))
        self.reject("Invalid10 and aliases are retained")

    def test_wrong_new_identity_kernel_radius_or_carrier_is_refused(self):
        for field, value in (("name", "copied-tree"), ("kernel", 32), ("maximum_write_radius", 2),
                             ("initial_state_a", 256), ("state", 2), ("movable", True),
                             ("initial_state_b", 1), ("density", True)):
            with self.subTest(field=field):
                current = dict(self.current)
                document = json.loads(current["materials/catalogue/catalogue.json"])
                document["native"]["materials"][167][field] = value
                current["materials/catalogue/catalogue.json"] = json.dumps(document).encode()
                with self.assertRaisesRegex(guard.CompatibilityError, "unauthorized appended descriptor|admitted carrier"):
                    guard.megaflora_successor_facts(self.before, current)

    def test_new_hard_surface_flags_are_explicit(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][173].update(hard_surface=True))
        self.reject("explicit nineteen-material allocation")

    def test_new_hard_solids_do_not_gain_granular_semantics(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][181].update(granular_support=True))
        self.reject("explicit nineteen-material allocation")

    def test_new_appearance_uses_existing_state_b(self):
        self.change_catalogue(lambda d: d["native"]["appearance"][185].update(visual_state_source=1))
        self.reject("existing StateB projection")

    def test_existing_interactions_cannot_change(self):
        self.change_catalogue(lambda d: d["native"]["interactions"]["pairs"].reverse())
        self.reject("56 compact pairs and 19 specialized")

    def test_old_control_laws_and_storage_cannot_change_even_with_coherent_pins(self):
        for name in ("native/src/world_living_kernels.inc", "native/src/material_renaissance002_living.inc",
                     "native/include/cybersand/precision_storage.hpp", "native/src/material_rules.cpp"):
            with self.subTest(path=name):
                current = dict(self.current)
                current[name] += b"// old-law drift\n"
                with self.assertRaisesRegex(guard.CompatibilityError, "retained storage/ordinal/law owner changed"):
                    guard.megaflora_successor_facts(self.before, current)

    def test_old_world_scheduling_cannot_change_with_coherent_pins(self):
        path = self.root / "native/src/world.cpp"
        path.write_bytes(path.read_bytes() + b"// old World drift\n")
        self.repin()
        self.reject("old World kernels and scheduling must remain byte-identical")

    def test_native_descriptor_carriers_cannot_change(self):
        path = self.root / "native/include/cybersand/material.hpp"
        path.write_bytes(path.read_bytes() + b"// changed old descriptor owner\n")
        self.repin()
        self.reject("old descriptor carriers and helpers must remain byte-identical")

    def test_extra_native_kernel_ordinal_is_refused(self):
        path = self.root / "native/include/cybersand/material.hpp"
        path.write_text(path.read_text().replace("    Megaflora,", "    Megaflora,\n    AnotherKernel,", 1))
        self.repin()
        self.reject("append only Megaflora")

    def test_native_new_kernel_cannot_disagree_with_authored_rows(self):
        path = self.root / "native/include/cybersand/material.hpp"
        path.write_text(path.read_text().replace("RuleKernel::Megaflora, 224", "RuleKernel::Water, 224", 1))
        self.repin()
        self.reject("native literal descriptors must match the nineteen authored rows")

    def test_new_record_must_be_committed(self):
        (self.root / self.admission["record"]).unlink()
        commit(self.root, "remove admission record")
        self.reject("cannot authenticate HEAD:")

    def test_stale_generated_mask_is_refused(self):
        path = self.root / guard.NATIVE_CAPABILITY_HEADER
        text = path.read_text()
        match = re.search(r"(kHardSurface\{\{.*?)(0x[0-9a-f]{16}ULL)", text, re.S)
        self.assertIsNotNone(match)
        path.write_text(text[:match.start(2)] + "0x0000000000000000ULL" + text[match.end(2):])
        self.repin()
        self.reject("generated hard_surface mask is stale or inferred")

    def test_second_capability_consumer_is_refused(self):
        write(self.root, "native/src/unreviewed.cpp", b'#include "cybersand/material_capabilities.hpp"\n')
        self.reject("unadmitted native capability consumer")


if __name__ == "__main__":
    unittest.main()
