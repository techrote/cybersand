"""Adverse controls for the 235-slot source successor. They exercise refusal, not native behaviour."""
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import collapse_successor
import compatibility as guard
import expansion_successor as expansion

CATALOGUE, MATERIAL = "materials/catalogue/catalogue.json", "native/include/cybersand/material.hpp"


class AppendOnlyFacts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Compare both sides of the 198-to-235 transition at their own Git revisions.
        roots = (expansion.predecessor_root(guard.ROOT), collapse_successor.predecessor_root(guard.ROOT))
        cls.before, cls.after = (json.loads((r / CATALOGUE).read_text(encoding="utf-8")) for r in roots)
        cls.material = [(r / MATERIAL).read_bytes() for r in roots]

    def facts(self, after=None, material=None):
        return expansion.facts(self.before, self.after if after is None else after,
                               self.material[0], self.material[1] if material is None else material, guard)

    def test_roster_is_appended_and_nothing_older_moved(self):
        value = self.facts()
        self.assertEqual((value["retained_material_rows"], value["appended_ids"]), (198, list(range(198, 235))))
        self.assertEqual((value["additional_cell_bytes"], value["appended_kernels"]), (0, ["Expansion"]))

    def test_every_kind_of_older_change_is_refused(self):
        def rule(d): d["native"]["interactions"]["pairs"][3]["probability"] ^= 1
        def kernel(d): d["native"]["interactions"]["specialized"][4]["version"] = 2
        def second(d): d["native"]["interactions"]["specialized"].append(copy.deepcopy(expansion.KERNEL_RULE))
        def slots(d): d["native"]["identity"]["allocated_slots"] = 234
        cases = [lambda d, i=i: d["native"]["materials"][i].update(density=999) for i in (0, 3, 10, 131, 197)]
        cases += [lambda d, i=i: d["native"]["capabilities"][i].update(hard_surface=not d["native"]["capabilities"][i]["hard_surface"]) for i in (4, 197, 235)]
        cases += [lambda d: d["native"]["appearance"][62].update(visual_state_source=1), rule, kernel, second, slots,
                  lambda d: d["native"]["materials"][200].update(name="other"), lambda d: d["native"]["materials"].pop(),
                  lambda d: d["native"]["capabilities"][204].update(pair_participant=True), lambda d: d.update(scope="isolated-synthetic")]
        for index, change in enumerate(cases):
            with self.subTest(case=index), self.assertRaises(guard.CompatibilityError):
                document = copy.deepcopy(self.after); change(document); self.facts(document)

    def test_native_identity_prefix_is_exact(self):
        for prior, after in ((b"SlowMatch = 198", b"SlowMatch = 199"), (b"SwollenClay = 234", b"SwollenMud = 234")):
            self.assertEqual(self.material[1].count(prior), 1)
            with self.subTest(after=after), self.assertRaises(guard.CompatibilityError):
                self.facts(material=self.material[1].replace(prior, after))


class SourceBoundary(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="expansion-guard-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name in (*expansion.inputs(guard), str(guard.LOCK)):
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            # This boundary belongs to main's 235-slot source; the working tree has moved on.
            target.write_bytes((collapse_successor.predecessor_root(guard.ROOT) / name).read_bytes())
        self.route = copy.deepcopy(expansion.SUCCESSOR)
        patcher = patch.object(expansion, "SUCCESSOR", self.route)
        patcher.start(); self.addCleanup(patcher.stop)

    def check(self):
        lock = guard.read_lock(self.root / guard.LOCK)
        with guard._retained_history(guard.ROOT):
            targets = guard.admitted_transitions(lock, guard.REVIEWED_TRANSITIONS, guard.ROOT, as_of=guard.RENAISSANCE_PREDECESSOR)
            return expansion.check(self.root, lock, targets, guard.ROOT, guard)

    def refuse(self, message):
        with self.assertRaisesRegex(guard.CompatibilityError, message): self.check()

    def test_committed_source_passes_over_the_reauthenticated_predecessor(self):
        value = self.check()
        self.assertEqual(value["mission"], "MATERIAL-EXPANSION-23")
        self.assertEqual(value["prior_identity_successor"]["mission"], "MEGAFLORA-002")
        self.assertFalse(value["runtime_execution"])

    def test_any_protected_byte_missing_file_or_new_reader_is_refused(self):
        for name in ("native/src/world.cpp", "native/src/world_expansion_kernels.inc", "native/src/world_wave.inc", expansion.READERS[0]):
            path = self.root / name; original = path.read_bytes()
            path.write_bytes(original + b"\n// unreviewed\n")
            with self.subTest(name=name): self.refuse("unreviewed source-byte drift")
            path.write_bytes(original)
        (self.root / "native/extra.cpp").write_text('#include "cybersand/material_capabilities.hpp"\n')
        self.refuse("unadmitted capability consumer")
        (self.root / "native/extra.cpp").unlink()
        (self.root / "native/src/world_megaflora.inc").unlink()
        self.refuse("regular source required")

    def test_pins_and_checkpoint_cannot_be_forged(self):
        pins = self.route["inputs_lf_sha256"]
        original, commit = dict(pins), self.route["source_commit"]
        pins.pop("native/src/world.cpp"); self.refuse("input inventory")
        pins.update(original); pins["native/new.cpp"] = "0" * 64; self.refuse("input inventory")
        pins.pop("native/new.cpp"); pins["native/src/world.cpp"] = "0" * 64; self.refuse("source pin mismatch")
        pins.update(original)
        for value in (commit[:7], None, "0" * 40):
            self.route["source_commit"] = value; self.refuse("source|ancestry")
        self.route["source_commit"] = expansion.PREDECESSOR; self.refuse("source")
        with patch.object(expansion, "SUCCESSOR", None): self.refuse("missing complete")

    def test_an_unregistered_roster_size_has_no_route(self):
        path = self.root / CATALOGUE
        document = json.loads(path.read_text(encoding="utf-8"))
        document["native"]["identity"]["allocated_slots"] = 236
        path.write_text(json.dumps(document), encoding="utf-8"); self.refuse("drift")


if __name__ == "__main__":
    unittest.main()
