"""Complete append-only source custody for the demonstrated strict-loop fix."""
from __future__ import annotations

import hashlib
import json
import subprocess
import unittest

import botanical_optimizations as optimization
import botanical_successor
import compatibility as guard
import expansion_successor


class NativeWarningSource010ATests(unittest.TestCase):
    def test_all_86_prior_records_and_exact_single_successor_are_retained(self):
        self.assertEqual(len(optimization.TRANSITIONS[:90]), 90)
        prefix = json.dumps(optimization.TRANSITIONS[:86], sort_keys=True,
                            separators=(",", ":")).encode()
        self.assertEqual(hashlib.sha256(prefix).hexdigest(),
                         "0a08d24a9e68211dd5bf33182e7b37220379b9c78ed400ceef8ced8b0c9d354a")
        self.assertEqual(optimization.TRANSITIONS[86:87], ({
            "path": "native/src/world.cpp",
            "source_commit": "ae8c4270592be3157af1d0d78b543e71eb26a4e8",
            "from_lf_sha256": "0fc7f7d50468eb50f4c9142118897eea3ee6b9a5cf5f1c764304445f04d70572",
            "to_lf_sha256": "b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889",
            "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-strict-loop-source-admission.md",
            "mission": optimization.DEVELOPMENT_BASELINE_MISSION,
        },))
        # Authenticate the successor independently of the historical prefix.
        source_commit = "18acc5f91fa041535a58c5791b6ab36c5a58158e"
        record = "docs/audits/2026-12-13-wave-hybrid-005-source-admission.md"
        mission = optimization.WAVE_HYBRID_MISSION
        expected = (
            ("native/include/cybersand/world.hpp",
             "0601dd4969181e73124f68f08631fc44aab54b57c3a665d574d668d30e694703",
             "c35ca9241051ed2df7dbb7b24f6e2a67b128900aabba3a260a9b6260659c565c"),
            ("native/src/world.cpp",
             "b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889",
             "29e27b5e49eaca70a45ba0fc514a7e6cfcfcc7f9fa612fea44311d2dfbd7d1a8"),
            ("native/src/world_wave.inc",
             "fdc4cae0dd85011eb8846db17fd1cb3af88875b0e30828eddfa8f490319ed0e4",
             "e21fa25a0a1e7fbe1005d6077e81a38711c24d5d64183544b792986f2b844746"),
        )
        self.assertEqual(optimization.TRANSITIONS[87:90], tuple(
            dict(path=path, source_commit=source_commit, from_lf_sha256=before,
                 to_lf_sha256=after, record=record, mission=mission)
            for path, before, after in expected))
        self.assertEqual(optimization.MISSION_PATHS[mission],
                         frozenset(path for path, _, _ in expected))

    def test_committed_world_delta_is_exactly_two_const_reference_bindings(self):
        path = "native/src/world.cpp"
        def source(revision):
            return subprocess.check_output(
                ["git", "-C", str(guard.ROOT), "show", revision + ":" + path], timeout=120)
        before = source("83608c95362ca6bd174b482b0ef62c6ccf25acbb")
        after = source("ae8c4270592be3157af1d0d78b543e71eb26a4e8")
        old = b"for (const auto [index,id] : saved.occupied) {"
        new = b"for (const auto& [index,id] : saved.occupied) {"
        self.assertEqual(before.count(old), 2)
        self.assertEqual(before.count(new), 0)
        self.assertEqual(after, before.replace(old, new))
        self.assertEqual(hashlib.sha256(before).hexdigest(),
                         optimization.TRANSITIONS[86]["from_lf_sha256"])
        self.assertEqual(hashlib.sha256(after).hexdigest(),
                         optimization.TRANSITIONS[86]["to_lf_sha256"])
        # The historical two-replacement byte oracle remains pinned above.
        # Authenticate the full successor chain, including committed review
        # records, ordered ancestry, per-path hashes and current protected bytes.
        admitted = optimization.admitted(
            expansion_successor.predecessor_root(guard.ROOT), guard.ROOT, botanical_successor.SUCCESSOR, guard)
        self.assertEqual(admitted["source_commit"],
                         "b04e220de32c702150799740214baf2d2720a6ac")
        self.assertEqual(admitted["mission"], optimization.WAVE_DISCHARGE_HASH_MISSION)
        successor = optimization.TRANSITIONS[88]
        self.assertEqual(successor["path"], path)
        self.assertEqual(successor["from_lf_sha256"], guard.sha(after))
        current = guard.lf((expansion_successor.predecessor_root(guard.ROOT) / path).read_bytes())
        self.assertEqual(current, guard.lf(admitted["sources"][path]))
        self.assertEqual(current, guard.lf(source(successor["source_commit"])))
        self.assertEqual(guard.sha(current), successor["to_lf_sha256"])


    def test_discharge_appends_exact_two_paths_after_all_91_prior_records(self):
        prefix = json.dumps(optimization.TRANSITIONS[:91],sort_keys=True,separators=(",",":")).encode()
        self.assertEqual(hashlib.sha256(prefix).hexdigest(),"a8e5d1ab09281343be430439659fd3729fc978ae265c1eedc00d6c7b44a4d986")
        self.assertEqual(len(optimization.TRANSITIONS[:93]),93)
        mission = optimization.WAVE_DISCHARGE_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission],frozenset(("native/include/cybersand/world.hpp","native/src/world_wave.inc")))
        self.assertGreater(optimization.MISSION_ORDER[mission],optimization.MISSION_ORDER[optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION])
        for row in optimization.TRANSITIONS[91:93]:
            self.assertEqual(row["mission"],mission)
            self.assertEqual(row["source_commit"],"76cd2ad747058091cce469d36d73ba3c72c64f9b")
            self.assertEqual(row["record"],"docs/audits/2026-12-15-wave-discharge-005-source-admission.md")
            prior = next(r for r in reversed(optimization.TRANSITIONS[:91]) if r["path"]==row["path"])
            self.assertEqual(row["from_lf_sha256"],prior["to_lf_sha256"])
            self.assertEqual(guard.sha(guard._retained_file(guard.ROOT,row["source_commit"],row["path"])),row["to_lf_sha256"])


    def test_physical_hash_is_a_separate_exact_single_path_after_frozen_93(self):
        prefix=json.dumps(optimization.TRANSITIONS[:93],sort_keys=True,separators=(",",":")).encode()
        self.assertEqual(hashlib.sha256(prefix).hexdigest(),"d9eb5a26ce31dae8fe1e9ebb4c3baecde916988f2a64a89dc070e290f044a511")
        self.assertEqual(len(optimization.TRANSITIONS),94)
        mission=optimization.WAVE_DISCHARGE_HASH_MISSION
        self.assertEqual(optimization.MISSION_PATHS[mission],frozenset(("native/src/world_pressure.inc",)))
        self.assertGreater(optimization.MISSION_ORDER[mission],optimization.MISSION_ORDER[optimization.WAVE_DISCHARGE_MISSION])
        row=optimization.TRANSITIONS[93]
        self.assertEqual(row["mission"],mission)
        self.assertEqual(row["source_commit"],"b04e220de32c702150799740214baf2d2720a6ac")
        self.assertEqual(row["from_lf_sha256"],optimization.TRANSITIONS[90]["to_lf_sha256"])
        self.assertEqual(row["to_lf_sha256"],"7c856d51b1f52d239344f87dbd7ba5a3b157cba433ab3a40479abd2fa6a3a5fd")
        self.assertEqual(guard.sha(guard._retained_file(guard.ROOT,row["source_commit"],row["path"])),row["to_lf_sha256"])


if __name__ == "__main__":
    unittest.main()
