"""Schema-3 admission with both earlier checkpoints and real isolated Git history.

These tests prove custody and refusal. Native behaviour requires its own gates.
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
import test_catalogue_successor as predecessor_fixture

write = predecessor_fixture.write
git = predecessor_fixture.git
commit = predecessor_fixture.commit


def laboratory_sources(before: dict[str, bytes]) -> dict[str, bytes]:
    current = dict(before)
    document = json.loads(before["materials/catalogue/catalogue.json"])
    document["schema_version"] = 3
    native = document["native"]
    native["identity"]["allocated_slots"] = 167
    for index, name in enumerate(guard.LABORATORY_NAMES, 161):
        row = dict(native["materials"][0], id=index, name=name,
                   kernel=31 if index < 164 else 32, maximum_write_radius=1)
        native["materials"].append(row)
        native["capabilities"][index].update(valid=True, current_rule=True,
                                             hard_surface=index in (162, 165, 166),
                                             granular_support=False)
    current["materials/catalogue/catalogue.json"] = json.dumps(document, indent=2).encode() + b"\n"
    current[guard.NATIVE_CAPABILITY_HEADER] = native_capabilities.render(document)
    header = before["native/include/cybersand/material.hpp"].decode()
    additions = "".join(f"    {''.join(word.title() for word in name.split('-'))} = {index},\n"
                        for index, name in enumerate(guard.LABORATORY_NAMES, 161))
    header = re.sub(r"(enum class Material : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n" + additions.rstrip() + match[2], header, count=1, flags=re.S)
    header = re.sub(r"(enum class RuleKernel : std::uint8_t \{.*?)(\n\};)",
                    lambda match: match[1] + "\n    ArtisticMatter,\n    LivingLaboratory," + match[2],
                    header, count=1, flags=re.S)
    header = header.replace("std::array<MaterialDefinition, 161>", "std::array<MaterialDefinition, 167>")
    descriptors = "".join(f'    {{"{name}", MaterialState::Empty, 0, {{8, 11, 18, 255}}, false, true, true,\n'
                          f'     RuleKernel::{"ArtisticMatter" if index < 164 else "LivingLaboratory"}, '
                          '0, 0, 1, DensityMotion::None, false, LateralFlowMode::None, 0},\n'
                          for index, name in enumerate(guard.LABORATORY_NAMES, 161))
    header = re.sub(r"(kMaterialDefinitions\{\{.*?)(\n\}\};)",
                    lambda match: match[1] + "\n" + descriptors.rstrip() + match[2], header, count=1, flags=re.S)
    header = header.replace("kLastMaterial = Material::Coilviper;", "kLastMaterial = Material::NutrientVein;")
    current["native/include/cybersand/material.hpp"] = header.encode()
    for name in guard.LABORATORY_INPUTS - guard.RENAISSANCE_INPUTS:
        current[name] = b"// Synthetic custody fixture; native execution is not asserted.\n"
    return current


class LaboratorySuccessorGuards(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.old = predecessor_fixture.CatalogueSuccessorGuards
        cls.old.setUpClass()
        cls.temporary = tempfile.TemporaryDirectory(prefix="laboratory-successor-template-")
        cls.template = Path(cls.temporary.name) / "source"
        git(Path(cls.temporary.name), "clone", "--quiet", "--shared", str(cls.old.template), str(cls.template))
        cls.predecessor = git(cls.template, "rev-parse", "HEAD").decode().strip()
        cls.before = {name: (cls.template / name).read_bytes() for name in guard.RENAISSANCE_INPUTS}
        cls.current = laboratory_sources(cls.before)
        for name, data in cls.current.items():
            write(cls.template, name, data)
        source = commit(cls.template, "synthetic laboratory source")
        cls.route = {"predecessor_commit": cls.predecessor, "source_commit": source,
                     "inputs_lf_sha256": {name: guard.sha(cls.current[name]) for name in guard.LABORATORY_INPUTS},
                     "record": "docs/audits/fixture-laboratory-successor.md",
                     "mission": "MATERIAL-RENAISSANCE-002", "disposition": "Draft/HOLD"}
        cls.write_record(cls.template, cls.route)
        commit(cls.template, "synthetic laboratory admission record")

    @classmethod
    def tearDownClass(cls):
        cls.temporary.cleanup()
        cls.old.tearDownClass()

    @classmethod
    def write_record(cls, root: Path, route: dict):
        facts = [route["predecessor_commit"], route["source_commit"], route["mission"],
                 "Draft/HOLD", cls.old.route["source_commit"]]
        for name, digest in route["inputs_lf_sha256"].items():
            facts.extend((name, digest))
            if name in cls.before:
                facts.append(guard.sha(cls.before[name]))
        write(root, route["record"], "\n".join(facts).encode())

    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="laboratory-successor-case-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / "source"
        git(Path(temporary.name), "clone", "--quiet", "--shared", str(self.template), str(self.root))
        self.admission = copy.deepcopy(self.route)
        self.prior_admission = copy.deepcopy(self.old.route)
        for name, value in (("BASELINE", self.old.predecessor), ("RENAISSANCE_PREDECESSOR", self.old.predecessor),
                            ("CATALOGUE_SUCCESSOR", self.prior_admission), ("NATIVE_CAPABILITY_ROUTE", self.old.old_route),
                            ("LABORATORY_PREDECESSOR", self.predecessor), ("LABORATORY_SUCCESSOR", self.admission)):
            patched = patch.object(guard, name, value)
            patched.start()
            self.addCleanup(patched.stop)

    def check(self):
        return guard.laboratory_catalogue_successor(self.root, self.old.lock, self.old.targets, self.root)

    def reject(self, message: str):
        with self.assertRaisesRegex(guard.CompatibilityError, message):
            self.check()

    def repin(self):
        self.admission["source_commit"] = commit(self.root, "coherent adversarial source")
        self.admission["inputs_lf_sha256"] = {name: guard.sha((self.root / name).read_bytes()) for name in guard.LABORATORY_INPUTS}
        self.write_record(self.root, self.admission)
        commit(self.root, "coherent adversarial record")

    def change_catalogue(self, change):
        path = self.root / "materials/catalogue/catalogue.json"
        document = json.loads(path.read_bytes())
        change(document)
        path.write_text(json.dumps(document, indent=2) + "\n")
        (self.root / guard.NATIVE_CAPABILITY_HEADER).write_bytes(native_capabilities.render(document))
        self.repin()

    def test_authenticated_chain_preserves_prior_admission_and_makes_no_runtime_claim(self):
        result = self.check()
        self.assertEqual(result["appended_ids"], list(range(161, 167)))
        self.assertEqual(result["retained_material_rows"], 161)
        self.assertEqual(result["appended_kernels"], [31, 32])
        self.assertEqual(result["input_count"], len(guard.LABORATORY_INPUTS))
        self.assertEqual(result["prior_identity_successor"]["source_commit"], self.old.route["source_commit"])
        self.assertEqual(result["prior_identity_successor"]["appended_ids"], list(range(132, 161)))
        self.assertFalse(result["runtime_execution"])

    def test_pending_checkpoint_fails_closed(self):
        with patch.object(guard, "LABORATORY_SUCCESSOR", None):
            self.reject("no complete code-pinned identity checkpoint")

    def test_prior_checkpoint_is_reauthenticated(self):
        self.prior_admission["inputs_lf_sha256"]["native/src/world_living_kernels.inc"] = "0" * 64
        self.reject("pin differs from retained source")

    def test_missing_prior_source_pin_is_refused(self):
        self.prior_admission.pop("source_commit")
        self.reject("earlier catalogue checkpoint is incomplete")

    def test_prior_record_must_remain_committed(self):
        (self.root / self.old.route["record"]).unlink()
        commit(self.root, "remove prior admission")
        self.reject("cannot authenticate HEAD:")

    def test_predecessor_cannot_be_silently_replaced(self):
        self.admission["predecessor_commit"] = "f" * 40
        self.reject("predecessor must be the retained #813")

    def test_pending_abbreviated_or_same_commit_is_refused(self):
        for source in ("PENDING", "1234567", self.predecessor):
            with self.subTest(source=source):
                self.admission["source_commit"] = source
                self.reject("expected a full successor source commit")

    def test_unretained_source_is_refused(self):
        head = git(self.root, "rev-parse", "HEAD").decode().strip()
        git(self.root, "checkout", "--quiet", "-b", "unretained", self.predecessor)
        write(self.root, "unretained.txt", b"alternate history\n")
        source = commit(self.root, "unretained source")
        git(self.root, "checkout", "--quiet", "--detach", head)
        self.admission["source_commit"] = source
        self.reject("must remain in HEAD ancestry")

    def test_exact_new_law_inventory_is_required(self):
        for name in guard.LABORATORY_INPUTS - guard.RENAISSANCE_INPUTS:
            digest = self.admission["inputs_lf_sha256"].pop(name)
            self.reject("exact protected/generated source inventory")
            self.admission["inputs_lf_sha256"][name] = digest

    def test_uncommitted_new_law_drift_is_refused(self):
        name = "native/src/material_renaissance002_living.inc"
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
        for name in guard.LABORATORY_INPUTS:
            path = self.root / name
            path.write_bytes(guard.lf(path.read_bytes()).replace(b"\n", b"\r\n"))
        self.assertEqual(self.check()["to_schema"], 3)

    def test_existing_material_descriptor_cannot_change_even_with_coherent_pins(self):
        self.change_catalogue(lambda d: d["native"]["materials"][150].update(density=1))
        self.reject("first 161 material IDs")

    def test_existing_capability_cannot_change_even_with_coherent_pins(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][150].update(hard_surface=True))
        self.reject("capabilities changes outside")

    def test_unallocated_capability_cannot_be_granted(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][167].update(valid=True))
        self.reject("capabilities changes outside")

    def test_wrong_new_name_is_refused(self):
        self.change_catalogue(lambda d: d["native"]["materials"][161].update(name="renamed-copy"))
        self.reject("unauthorized appended descriptor")

    def test_wrong_kernel_and_excess_radius_are_refused(self):
        for field, value in (("kernel", 30), ("maximum_write_radius", 2)):
            with self.subTest(field=field):
                current = dict(self.current)
                document = json.loads(current["materials/catalogue/catalogue.json"])
                document["native"]["materials"][161][field] = value
                current["materials/catalogue/catalogue.json"] = json.dumps(document).encode()
                with self.assertRaisesRegex(guard.CompatibilityError, "unauthorized appended descriptor"):
                    guard.laboratory_successor_facts(self.before, current)

    def test_new_hard_surface_flags_are_explicit(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][163].update(hard_surface=True))
        self.reject("explicit six-material allocation")

    def test_new_hard_solid_does_not_gain_granular_semantics(self):
        self.change_catalogue(lambda d: d["native"]["capabilities"][162].update(granular_support=True))
        self.reject("explicit six-material allocation")

    def test_existing_interactions_cannot_change(self):
        self.change_catalogue(lambda d: d["native"]["interactions"]["pairs"].reverse())
        self.reject("56 compact pairs and 19 specialized")

    def test_existing_living_kernel_cannot_change(self):
        name = "native/src/world_living_kernels.inc"
        (self.root / name).write_bytes((self.root / name).read_bytes() + b"// coherent old-law drift\n")
        self.repin()
        self.reject("retained storage/ordinal/law owner changed")

    def test_existing_exotic_kernel_rejects_other_changes(self):
        name = "native/src/material_renaissance_exotic.inc"
        (self.root / name).write_bytes((self.root / name).read_bytes() + b"// unreviewed old-law drift\n")
        self.repin()
        self.reject("old exotic laws may only add the reviewed MemoryMesh charge predicate")

    def test_new_record_must_be_committed(self):
        (self.root / self.admission["record"]).unlink()
        commit(self.root, "remove admission record")
        self.reject("cannot authenticate HEAD:")

    def test_stale_generated_mask_is_refused(self):
        path = self.root / guard.NATIVE_CAPABILITY_HEADER
        path.write_text(path.read_text().replace("0x0000006400000000ULL", "0x0000000000000000ULL", 1))
        # Change one explicit generated word independently of the authored mask.
        if guard.lf(path.read_bytes()) == guard.lf(self.current[guard.NATIVE_CAPABILITY_HEADER]):
            text = path.read_text()
            match = re.search(r"(kHardSurface\{\{.*?)(0x[0-9a-f]{16}ULL)", text, re.S)
            self.assertIsNotNone(match)
            path.write_text(text[:match.start(2)] + "0x0000000000000000ULL" + text[match.end(2):])
        self.repin()
        self.reject("generated (hard_surface|granular_support) mask is stale or inferred")

    def test_second_capability_consumer_is_refused(self):
        write(self.root, "native/src/unreviewed.cpp", b'#include "cybersand/material_capabilities.hpp"\n')
        self.reject("unadmitted native capability consumer")


if __name__ == "__main__":
    unittest.main()
