"""Adverse controls for the exact retained 009 material source packets.

These supplement the unchanged original endpoint and source-race controls.
They do not qualify an arbitrary fragment hash or modify production source.
"""
from __future__ import annotations

import copy
import hashlib
import itertools
import subprocess
import unittest

import lab
import collapse_successor
import district_successor
import rest_successor
import world_successor
import workshop_successor
import kiln_successor
import envelope_successor
import reaction_successor
import expansion_successor
import mechanical_consumers
import reaction_effects as effects


class RetainedSourcePackets010ATests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.paths = (effects.WORLD_SOURCE, effects.SHARED_PRELUDE, effects.SHARED_PAIR)
        cls.historical = {
            name: subprocess.check_output(
                ["git", "-C", str(lab.ROOT), "show",
                 "abdc119f935d2a0f36bbd5cb9b28710cada12366:" + name], timeout=120)
            for name in cls.paths
        }
        # The 009 packets live on main's 198-slot source; the working tree holds the expansion.
        cls.absorbed = {
            name: subprocess.check_output(
                ["git", "-C", str(lab.ROOT), "show", expansion_successor.PREDECESSOR + ":" + name], timeout=120)
            for name in cls.paths
        }
        cls.expanded = {
            name: subprocess.check_output(
                ["git", "-C", str(lab.ROOT), "show", workshop_successor.PREDECESSOR + ":" + name], timeout=120)
            for name in cls.paths
        }
        cls.widened = {
            name: subprocess.check_output(
                ["git", "-C", str(lab.ROOT), "show", reaction_successor.PREDECESSOR + ":" + name], timeout=120)
            for name in cls.paths
        }
        cls.current = {name: (lab.ROOT / name).read_bytes() for name in cls.paths}
        cls.packets = ((cls.historical, effects.LEGACY_APPLICATION, effects.EXTENDED_APPLICATION),
                       (cls.absorbed, effects.LEGACY_APPLICATION, effects.EXTENDED_APPLICATION),
                       (cls.expanded, effects.WETTING_APPLICATION, effects.EXTENDED_APPLICATION),
                       (cls.widened, effects.WORKSHOP_WETTING_APPLICATION, effects.EXTENDED_APPLICATION),
                       (cls.current, effects.REACTION_APPLICATION, effects.REACTION_EXTENDED_APPLICATION))

    def test_original_and_reviewed_009_pairs_keep_exact_identity(self):
        self.assertEqual(len(effects.REVIEWED_SHARED_FRAGMENT_PAIRS), 5)
        self.assertEqual(effects.SHARED_FRAGMENT_SHA256, {
            effects.SHARED_PRELUDE: "d3ddfa25d15377239c8ac8bfc7ab90f668a4728badfa9704ee110a3e1b588478",
            effects.SHARED_PAIR: "0aef8af2eb4ae09c1aea80fb2c0ac2102f3cca5ab2a887c1aa6ba9604128c9d5",
        })
        for source, expected in (
            (self.historical, effects.SHARED_FRAGMENT_SHA256),
            (self.absorbed, effects.ABSORPTION_SHARED_FRAGMENT_SHA256),
            (self.expanded, effects.EXPANSION_SHARED_FRAGMENT_SHA256),
            (self.widened, effects.WORKSHOP_SHARED_FRAGMENT_SHA256),
            (self.current, effects.REACTION_SHARED_FRAGMENT_SHA256),
        ):
            with self.subTest(expected=expected):
                actual = {name: hashlib.sha256(source[name].replace(b"\r\n", b"\n")).hexdigest()
                          for name in expected}
                self.assertEqual(actual, expected)
                self.assertEqual(set(expected), {effects.SHARED_PRELUDE, effects.SHARED_PAIR})

    def test_all_exact_pairs_preserve_the_original_external_adapter(self):
        for source, application, extension in self.packets:
            for newline in (b"\n", b"\r\n"):
                value = {name: data.replace(b"\r\n", b"\n").replace(b"\n", newline)
                         for name, data in source.items()}
                before = copy.deepcopy(value)
                transformed = effects.stage_world_sources(value)
                legacy = application.encode().replace(b"\n", newline)
                extended = extension.encode().replace(b"\n", newline)
                self.assertEqual(set(transformed), {effects.WORLD_SOURCE, effects.SHARED_PAIR})
                self.assertEqual(transformed[effects.SHARED_PAIR],
                                 value[effects.SHARED_PAIR].replace(legacy, extended + legacy, 1))
                self.assertEqual(transformed[effects.SHARED_PAIR].count(legacy), 1)
                self.assertEqual(transformed[effects.SHARED_PAIR].count(extended), 1)
                self.assertEqual(value, before)

    def test_mixed_fragments_are_refused(self):
        for name in (effects.SHARED_PRELUDE, effects.SHARED_PAIR):
            for base, other in itertools.permutations((self.historical, self.absorbed, self.expanded, self.widened, self.current), 2):
                if any(base[part] == other[part] for part in (effects.SHARED_PRELUDE, effects.SHARED_PAIR)):
                    continue  # the reaction stock left the prelude alone, so swapping one file is no mixture
                mixed = {**base, name: other[name]}
                with self.subTest(name=name), self.assertRaisesRegex(lab.LabError, "requires source review"):
                    effects.stage_world_sources(mixed)

    def test_drift_outside_the_replacement_block_is_refused_in_every_pair(self):
        for source in (self.historical, self.absorbed, self.expanded, self.widened, self.current):
            for name in (effects.SHARED_PRELUDE, effects.SHARED_PAIR):
                changed = {**source, name: source[name] + b"\n// unreviewed source drift\n"}
                with self.subTest(name=name), self.assertRaisesRegex(lab.LabError, "requires source review"):
                    effects.stage_world_sources(changed)

    def test_009_quench_stays_before_the_external_endpoint_adapter(self):
        pair = self.current[effects.SHARED_PAIR].replace(b"\r\n", b"\n")
        transformed = effects.stage_world_sources(self.current)[effects.SHARED_PAIR].replace(b"\r\n", b"\n")
        quench = b"if ((is_hot(material) && absorption_quenched(target, target_x, target_y)) ||"
        self.assertEqual(pair.count(quench), 1)
        self.assertEqual(transformed.count(quench), 1)
        self.assertLess(transformed.index(quench), transformed.index(effects.REACTION_EXTENDED_APPLICATION.encode()))
        self.assertEqual(transformed[:transformed.index(effects.REACTION_EXTENDED_APPLICATION.encode())],
                         pair[:pair.index(effects.REACTION_APPLICATION.encode())])

    def test_copied_custody_includes_exact_registered_m5_readers(self):
        self.assertEqual(mechanical_consumers.PATHS, frozenset((
            "native/include/cybersand/material_mechanical_compat.hpp",
            "native/tests/test_material_mechanical_descriptor.cpp",
        )))
        self.assertEqual(set(expansion_successor.READERS), set(mechanical_consumers.PATHS))
        source = lab._source_identity()["lf_sha256"]
        # Apply each reviewed transition in order. The last packet to
        # change a reader owns its pin, independent of the checkout.
        expected = dict(expansion_successor.SUCCESSOR["inputs_lf_sha256"])
        for packet in (collapse_successor, world_successor, rest_successor,
                       district_successor, workshop_successor, kiln_successor, envelope_successor, reaction_successor):
            expected.update(packet.CHANGED)
        for name in expansion_successor.READERS:
            with self.subTest(name=name):
                self.assertEqual(lab.SOURCE_FILES.count(name), 1)
                self.assertEqual(source[name], expected[name])


if __name__ == "__main__":
    unittest.main()
