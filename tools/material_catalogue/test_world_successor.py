"""Adverse controls for the OBJECTSHARD-WORLD-25 source successor. They exercise refusal, not native behaviour."""
import copy
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import collapse_successor
import compatibility as guard
import expansion_successor as expansion
import rest_successor
import world_successor as world

CATALOGUE = "materials/catalogue/catalogue.json"


class SourceBoundary(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="world-guard-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for name in (*expansion.inputs(guard), str(guard.LOCK)):
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            # This boundary belongs to the source merged with the breakable worlds; the working tree has moved on.
            target.write_bytes((rest_successor.predecessor_root(guard.ROOT) / name).read_bytes())
        self.changed = copy.deepcopy(world.CHANGED)
        patcher = patch.object(world, "CHANGED", self.changed)
        patcher.start(); self.addCleanup(patcher.stop)

    def check(self):
        lock = guard.read_lock(self.root / guard.LOCK)
        with guard._retained_history(guard.ROOT):
            targets = guard.admitted_transitions(lock, guard.REVIEWED_TRANSITIONS, guard.ROOT, as_of=guard.RENAISSANCE_PREDECESSOR)
            return world.check(self.root, lock, targets, guard.ROOT, guard)

    def refuse(self, message):
        with self.assertRaisesRegex(guard.CompatibilityError, message): self.check()

    def test_committed_source_passes_over_the_unchanged_collapse_gate(self):
        value = self.check()
        prior = value["prior_identity_successor"]
        self.assertEqual((value["mission"], prior["mission"], prior["prior_identity_successor"]["mission"]),
                         ("OBJECTSHARD-WORLD-25", "COLLAPSE-THEATRE-24", "MATERIAL-EXPANSION-23"))
        self.assertEqual((value["retained_material_rows"], value["appended_ids"], value["additional_cell_bytes"]), (235, [], 0))
        self.assertEqual(value["changed_inputs"], sorted(world.CHANGED))
        self.assertFalse(value["runtime_execution"])

    def test_the_predecessor_alone_is_no_longer_the_current_source(self):
        for name in self.changed:
            path = self.root / name; original = path.read_bytes()
            path.write_bytes((world.predecessor_root(guard.ROOT) / name).read_bytes())
            with self.subTest(name=name): self.refuse("unreviewed source-byte drift")
            path.write_bytes(original)

    def test_changed_and_unchanged_inputs_are_both_exact(self):
        for name in ("native/src/world.cpp", "native/src/world_wave.inc", CATALOGUE,
                     "native/include/cybersand/material.hpp", "native/src/world_expansion_kernels.inc", expansion.READERS[1]):
            path = self.root / name; original = path.read_bytes()
            path.write_bytes(original + b"\n")
            with self.subTest(name=name): self.refuse("unreviewed source-byte drift")
            path.write_bytes(original)
        (self.root / "native/extra.cpp").write_text('#include "cybersand/material_capabilities.hpp"\n')
        self.refuse("unadmitted capability consumer")
        (self.root / "native/extra.cpp").unlink()
        (self.root / "native/src/world_megaflora.inc").unlink()
        self.refuse("regular source required")

    def test_pins_and_checkpoint_cannot_be_forged(self):
        original, source = dict(self.changed), "native/src/world.cpp"
        self.changed[source] = "0" * 64; self.refuse("source pin mismatch")
        self.changed.update(original); self.changed["native/new.cpp"] = "0" * 64; self.refuse("protected inventory")
        self.changed.pop("native/new.cpp"); self.changed.pop(source); self.refuse("source pin mismatch")
        self.changed.update(original)
        self.changed[CATALOGUE] = expansion.SUCCESSOR["inputs_lf_sha256"][CATALOGUE]; self.refuse("equal to the predecessor")
        self.changed.pop(CATALOGUE)
        for value in (world.SOURCE_COMMIT[:7], None, "0" * 40, world.PREDECESSOR):
            with self.subTest(commit=value), patch.object(world, "SOURCE_COMMIT", value): self.refuse("source|ancestry")

    def test_the_record_must_name_every_change(self):
        with patch.object(world, "RECORD", collapse_successor.RECORD): self.refuse("committed record omits")


if __name__ == "__main__":
    unittest.main()
