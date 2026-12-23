"""Adversarial schema-5 identity and exact-source boundary qualification.

These fixtures exercise custody and refusal. They do not assert native runtime
behaviour, which is tested separately by the source-matched native/application suites.
"""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import compatibility as guard
import botanical_successor as botanical
import botanical_optimizations
import expansion_successor
import mechanical_consumers


class BotanicalFacts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.before = {name: subprocess.check_output(["git", "show", botanical.PREDECESSOR + ":" + name], cwd=guard.ROOT)
                      for name in guard.MEGAFLORA_INPUTS}
        # This fixture owns the original schema-5 transition. Later exact native
        # optimisations have their own authenticated source/negative tests and
        # cannot rewrite these historical identity and law-boundary witnesses.
        cls.current = {name: subprocess.check_output(["git", "show", botanical.SUCCESSOR["source_commit"] + ":" + name], cwd=guard.ROOT)
                       for name in guard.MEGAFLORA_INPUTS}

    def test_frozen_schema5_append_only_semantics(self):
        value = botanical.facts(self.before, self.current, guard)
        self.assertEqual(value["retained_material_rows"], 186)
        self.assertEqual(value["appended_ids"], list(range(186, 198)))
        self.assertEqual(value["additional_cell_bytes"], 0)
        self.assertEqual(value["appended_kernels"], [])

    def catalogue_refusal(self, mutation):
        current = dict(self.current)
        document = json.loads(current["materials/catalogue/catalogue.json"])
        mutation(document)
        current["materials/catalogue/catalogue.json"] = json.dumps(document).encode()
        with self.assertRaises(guard.CompatibilityError): botanical.facts(self.before, current, guard)

    def test_coherent_old_material_edits_refused(self):
        for index in (0, 3, 10, 100, 132, 161, 167, 185):
            with self.subTest(index=index):
                self.catalogue_refusal(lambda d: d["native"]["materials"][index].update(density=999))

    def test_new_identity_cannot_buy_unbounded_or_free_growth(self):
        for field, value in (("name", "unreviewed"), ("kernel", 0), ("initial_state_a", 255),
                             ("maximum_write_radius", 2), ("movable", True), ("density", 999)):
            with self.subTest(field=field):
                self.catalogue_refusal(lambda d: d["native"]["materials"][186].update({field: value}))

    def test_invalid_hole_and_future_tail_remain_closed(self):
        for index in (10, 198, 255):
            with self.subTest(index=index):
                self.catalogue_refusal(lambda d: d["native"]["capabilities"][index].update(valid=True))

    def test_new_capability_is_exact(self):
        for field in ("hard_surface", "granular_support", "free_leveling_liquid", "pair_participant"):
            with self.subTest(field=field):
                self.catalogue_refusal(lambda d: d["native"]["capabilities"][186].update(
                    {field: not d["native"]["capabilities"][186][field]}))

    def test_legacy_laws_and_storage_cannot_be_repin_excuses(self):
        for path in ("native/include/cybersand/precision_storage.hpp", "native/src/material_rules.cpp",
                     "native/src/world_living_kernels.inc", "native/src/world_quantity.inc",
                     "native/src/world_inertial.inc", "native/src/world.cpp", "native/src/world_pressure.inc"):
            with self.subTest(path=path):
                changed = dict(self.current); changed[path] += b"\n// unrelated change\n"
                with self.assertRaises(guard.CompatibilityError): botanical.facts(self.before, changed, guard)

    def test_kernel_or_material_ordinal_change_refused(self):
        changed = dict(self.current)
        path = "native/include/cybersand/material.hpp"
        for prior, after in ((b"GiantRedwood = 186", b"GiantRedwood = 185"),
                             (b"    Megaflora,", b"    ExtraKernel,\n    Megaflora,")):
            self.assertIn(prior, changed[path])
            changed[path] = self.current[path].replace(prior, after, 1)
            with self.assertRaises(guard.CompatibilityError): botanical.facts(self.before, changed, guard)


class BotanicalSourceBoundary(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="botanical-guard-")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        for name in (guard.MEGAFLORA_INPUTS | {str(guard.LOCK), "native/include/cybersand/world.hpp", "native/src/world_wave.inc"}
                     | botanical_optimizations.ADDED_PATHS | mechanical_consumers.PATHS):
            target = self.root / name; target.parent.mkdir(parents=True, exist_ok=True)
            # This boundary belongs to the 198-slot source; the working tree has moved on.
            target.write_bytes((expansion_successor.predecessor_root(guard.ROOT) / name).read_bytes())
        self.route = copy.deepcopy(botanical.SUCCESSOR)
        self.patcher = patch.object(botanical, "SUCCESSOR", self.route)
        self.patcher.start(); self.addCleanup(self.patcher.stop)

    def check(self): return guard.check(self.root, baseline_repository=guard.ROOT)

    def refuse(self):
        with self.assertRaises(guard.CompatibilityError): self.check()

    def test_committed_source_and_all_predecessors_reauthenticate(self):
        value = self.check()
        self.assertIsInstance(value, dict)

    def test_pending_checkpoint_refused(self):
        with patch.object(botanical, "SUCCESSOR", None): self.refuse()

    def test_uncommitted_protected_source_drift_refused(self):
        path = self.root / "native/include/cybersand/megaflora.hpp"
        path.write_bytes(path.read_bytes() + b"\n// unreviewed state semantics\n")
        self.refuse()

    def test_pin_inventory_cannot_be_shortened_or_expanded(self):
        for operation in ("remove", "add"):
            with self.subTest(operation=operation), patch.object(botanical, "SUCCESSOR", copy.deepcopy(self.route)):
                pins = botanical.SUCCESSOR["inputs_lf_sha256"]
                if operation == "remove": pins.pop("native/src/world_megaflora.inc")
                else: pins["native/new-owner.cpp"] = "0" * 64
                self.refuse()

    def test_forged_retained_pin_and_abbreviated_source_refused(self):
        for field, value in (("source_commit", "19f98ff"), ("disposition", "Ready"),
                             ("record", "docs/audits/nonexistent-botanical-source.md")):
            with self.subTest(field=field), patch.object(botanical, "SUCCESSOR", copy.deepcopy(self.route)):
                botanical.SUCCESSOR[field] = value; self.refuse()
        self.route["inputs_lf_sha256"]["native/src/world_megaflora.inc"] = "0" * 64
        self.refuse()

    def test_new_capability_consumer_refused(self):
        (self.root / "native/extra.cpp").write_text('#include "cybersand/material_capabilities.hpp"\n')
        self.refuse()

    def test_each_recovered_reader_refuses_unregistered_drift(self):
        for name in mechanical_consumers.PATHS:
            with self.subTest(name=name):
                path = self.root / name
                before = path.read_bytes()
                path.write_bytes(before + b"\n// unreviewed descriptor policy\n")
                self.refuse()
                path.write_bytes(before)

    def test_each_recovered_reader_remains_required_and_regular(self):
        for name in mechanical_consumers.PATHS:
            with self.subTest(name=name):
                path = self.root / name
                before = path.read_bytes()
                path.unlink()
                self.refuse()
                path.symlink_to(guard.ROOT / name)
                self.refuse()
                path.unlink()
                path.write_bytes(before)

    def test_reader_registration_cannot_expand_or_repin(self):
        original = mechanical_consumers.REGISTRATION
        for field, value in (("source_commit", "743d80e"), ("disposition", "Ready"),
                             ("mission", "MEGAFLORA-002"),
                             ("record", "docs/audits/nonexistent-reader-record.md")):
            with self.subTest(field=field), patch.object(mechanical_consumers, "REGISTRATION", copy.deepcopy(original)):
                mechanical_consumers.REGISTRATION[field] = value
                self.refuse()
        for operation in ("remove", "add", "repin"):
            with self.subTest(operation=operation), patch.object(mechanical_consumers, "REGISTRATION", copy.deepcopy(original)):
                pins = mechanical_consumers.REGISTRATION["inputs_lf_sha256"]
                first = sorted(pins)[0]
                if operation == "remove": pins.pop(first)
                elif operation == "add": pins["native/new-reader.cpp"] = "0" * 64
                else: pins[first] = "0" * 64
                self.refuse()

    def test_symlinked_protected_input_refused(self):
        path = self.root / "native/include/cybersand/megaflora.hpp"
        original = path.with_name("unowned-copy.hpp"); path.rename(original); path.symlink_to(original.name)
        self.refuse()


class DevelopmentMechanicalReaderBoundary(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="development-retained-readers-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name in (*mechanical_consumers.PATHS, guard.NATIVE_CAPABILITY_CONSUMER):
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes((expansion_successor.predecessor_root(guard.ROOT) / name).read_bytes())
        self.optimization = {
            "mission": botanical_optimizations.DEVELOPMENT_BASELINE_MISSION,
            "source_commit": "ae8c4270592be3157af1d0d78b543e71eb26a4e8",
            "base_source_commit": botanical_optimizations.BASE_SOURCE,
            "transitions": copy.deepcopy(list(botanical_optimizations.TRANSITIONS[:87])),
        }

    def check(self):
        context = botanical.retained_mechanical_context(self.optimization, guard.ROOT, guard)
        return mechanical_consumers.admitted(self.root, guard.ROOT, context, guard)

    def test_real_m5_source_remains_distinct_from_current_010a_source(self):
        original = copy.deepcopy(self.optimization)
        result = self.check()
        self.assertEqual(self.optimization, original)
        self.assertEqual(result["source_commit"], "743d80e1392d35f6c55c4155daf37fc72afe3ce5")
        self.assertEqual(result["mission"], mechanical_consumers.MISSION)
        self.assertEqual(result["disposition"], "Draft/HOLD")
        self.assertFalse(result["runtime_execution"])
        self.assertEqual(result["consumers"], sorted([
            guard.NATIVE_CAPABILITY_CONSUMER, *mechanical_consumers.PATHS]))

    def test_real_wave_hybrid_source_retains_m5_reader_identity(self):
        self.optimization.update(mission=botanical_optimizations.WAVE_HYBRID_MISSION,
            source_commit="18acc5f91fa041535a58c5791b6ab36c5a58158e",
            transitions=copy.deepcopy(list(botanical_optimizations.TRANSITIONS[:90])))
        self.assertEqual(self.check()["source_commit"], "743d80e1392d35f6c55c4155daf37fc72afe3ce5")
        self.optimization["transitions"].pop()
        with self.assertRaises(guard.CompatibilityError):
            self.check()

    def test_missing_corrupt_and_reordered_predecessor_is_refused(self):
        original = copy.deepcopy(self.optimization)
        mission = mechanical_consumers.MISSION
        for mutation in ("missing", "duplicate", "source", "order", "ancestry"):
            with self.subTest(mutation=mutation):
                self.optimization = copy.deepcopy(original)
                chain = self.optimization["transitions"]
                prior = [row for row in chain if row["mission"] == mission]
                if mutation == "missing":
                    self.optimization["transitions"] = [row for row in chain if row["mission"] != mission]
                elif mutation == "duplicate":
                    chain.append(copy.deepcopy(prior[0]))
                elif mutation == "source":
                    prior[0]["source_commit"] = botanical_optimizations.BASE_SOURCE
                elif mutation == "order":
                    self.optimization["transitions"] = [row for row in chain if row["mission"] != mission] + prior
                else:
                    self.optimization["source_commit"] = botanical_optimizations.BASE_SOURCE
                    chain[-1]["source_commit"] = botanical_optimizations.BASE_SOURCE
                with self.assertRaises(guard.CompatibilityError):
                    self.check()

    def test_legacy_refusal_preserves_both_original_hybrid_and_m5_reader_identities(self):
        self.optimization.update(mission=botanical_optimizations.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
            source_commit="ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2",
            transitions=copy.deepcopy(list(botanical_optimizations.TRANSITIONS[:91])))
        original = copy.deepcopy(self.optimization)
        result = self.check()
        self.assertEqual(self.optimization, original)
        self.assertEqual(result["source_commit"], "743d80e1392d35f6c55c4155daf37fc72afe3ce5")
        self.assertFalse(result["runtime_execution"])
        for mutation in ("missing", "duplicate", "path", "source", "hash", "hybrid-source", "order"):
            with self.subTest(mutation=mutation):
                self.optimization = copy.deepcopy(original)
                chain = self.optimization["transitions"]
                if mutation == "missing": chain.pop()
                elif mutation == "duplicate": chain.append(copy.deepcopy(chain[-1]))
                elif mutation == "path": chain[-1]["path"] = "native/src/world_wave.inc"
                elif mutation == "source": chain[-1]["source_commit"] = "18acc5f91fa041535a58c5791b6ab36c5a58158e"
                elif mutation == "hash": chain[-1]["to_lf_sha256"] = "0" * 64
                elif mutation == "hybrid-source": chain[87]["source_commit"] = original["source_commit"]
                else: chain[87], chain[90] = chain[90], chain[87]
                with self.assertRaises(guard.CompatibilityError): self.check()

    def test_discharge_retains_exact_hybrid_refusal_and_reader_chain(self):
        self.optimization.update(mission=botanical_optimizations.WAVE_DISCHARGE_MISSION,
            source_commit="76cd2ad747058091cce469d36d73ba3c72c64f9b",
            transitions=copy.deepcopy(list(botanical_optimizations.TRANSITIONS[:93])))
        original=copy.deepcopy(self.optimization)
        self.assertEqual(self.check()["source_commit"],"743d80e1392d35f6c55c4155daf37fc72afe3ce5")
        self.assertEqual(self.optimization,original)
        for mutation in ("missing","duplicate","path","source","hash","order","refusal-source","hybrid-source"):
            with self.subTest(mutation=mutation):
                self.optimization=copy.deepcopy(original)
                chain=self.optimization["transitions"]
                if mutation=="missing":chain.pop()
                elif mutation=="duplicate":chain.append(copy.deepcopy(chain[-1]))
                elif mutation=="path":chain[-1]["path"]="native/src/world.cpp"
                elif mutation=="source":chain[-1]["source_commit"]="ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2"
                elif mutation=="hash":chain[-1]["to_lf_sha256"]="0"*64
                elif mutation=="order":chain[90],chain[91]=chain[91],chain[90]
                elif mutation=="refusal-source":chain[90]["source_commit"]=original["source_commit"]
                else:chain[87]["source_commit"]=original["source_commit"]
                with self.assertRaises(guard.CompatibilityError):self.check()

    def test_discharge_hash_preserves_entire_reader_and_drain_chain(self):
        self.optimization.update(mission=botanical_optimizations.WAVE_DISCHARGE_HASH_MISSION,
            source_commit="b04e220de32c702150799740214baf2d2720a6ac",
            transitions=copy.deepcopy(list(botanical_optimizations.TRANSITIONS)))
        original=copy.deepcopy(self.optimization)
        self.assertEqual(self.check()["source_commit"],"743d80e1392d35f6c55c4155daf37fc72afe3ce5")
        self.assertEqual(self.optimization,original)
        for mutation in ("missing","duplicate","path","source","hash","drain-source","order"):
            with self.subTest(mutation=mutation):
                self.optimization=copy.deepcopy(original);chain=self.optimization["transitions"]
                if mutation=="missing":chain.pop()
                elif mutation=="duplicate":chain.append(copy.deepcopy(chain[-1]))
                elif mutation=="path":chain[-1]["path"]="native/src/world_wave.inc"
                elif mutation=="source":chain[-1]["source_commit"]="76cd2ad747058091cce469d36d73ba3c72c64f9b"
                elif mutation=="hash":chain[-1]["to_lf_sha256"]="0"*64
                elif mutation=="drain-source":chain[91]["source_commit"]=original["source_commit"]
                else:chain[92],chain[93]=chain[93],chain[92]
                with self.assertRaises(guard.CompatibilityError):self.check()

    def test_new_or_edited_capability_reader_still_refuses_under_010a(self):
        for name in mechanical_consumers.PATHS:
            with self.subTest(path=name):
                path = self.root / name
                original = path.read_bytes()
                path.write_bytes(original + b"\n// unreviewed capability reader\n")
                with self.assertRaisesRegex(guard.CompatibilityError, "unreviewed reader source-byte drift"):
                    self.check()
                path.write_bytes(original)
        (self.root / "native/extra.cpp").write_text('#include "cybersand/material_capabilities.hpp"\n')
        with self.assertRaisesRegex(guard.CompatibilityError, "missing or unadmitted capability consumer"):
            self.check()

    def test_stale_source_cannot_label_the_current_transition_tail(self):
        self.optimization["source_commit"] = "83608c95362ca6bd174b482b0ef62c6ccf25acbb"
        with self.assertRaisesRegex(guard.CompatibilityError,
                                   "retained M5 predecessor must precede the authenticated current source"):
            self.check()


if __name__ == "__main__": unittest.main()
