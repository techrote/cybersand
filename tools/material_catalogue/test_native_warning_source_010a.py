"""Complete append-only source custody for the demonstrated strict-loop fix."""
from __future__ import annotations

import hashlib
import json
import subprocess
import unittest

import botanical_optimizations as optimization
import compatibility as guard


class NativeWarningSource010ATests(unittest.TestCase):
    def test_all_86_prior_records_and_exact_single_successor_are_retained(self):
        # Freeze the complete 010A prefix; later named admissions have their own
        # exact source, mission-order and scope guards.
        retained = tuple(entry for entry in optimization.TRANSITIONS
                         if optimization.MISSION_ORDER[entry["mission"]] <=
                         optimization.MISSION_ORDER[optimization.DEVELOPMENT_BASELINE_MISSION])
        self.assertEqual(len(retained), 87)
        self.assertEqual(optimization.TRANSITIONS[:87], retained)
        prefix = json.dumps(retained[:86], sort_keys=True,
                            separators=(",", ":")).encode()
        self.assertEqual(hashlib.sha256(prefix).hexdigest(),
                         "0a08d24a9e68211dd5bf33182e7b37220379b9c78ed400ceef8ced8b0c9d354a")
        self.assertEqual(retained[86:], ({
            "path": "native/src/world.cpp",
            "source_commit": "ae8c4270592be3157af1d0d78b543e71eb26a4e8",
            "from_lf_sha256": "0fc7f7d50468eb50f4c9142118897eea3ee6b9a5cf5f1c764304445f04d70572",
            "to_lf_sha256": "b8ae8a8c963af75e27fddf23953ac464b5ff45fc49623fdb1ea242940e5c1889",
            "record": "docs/audits/cumulative-feature-reconciliation-009/development-baseline-010a-strict-loop-source-admission.md",
            "mission": optimization.DEVELOPMENT_BASELINE_MISSION,
        },))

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
        self.assertEqual((guard.ROOT / path).read_bytes().replace(b"\r\n", b"\n"), after)


if __name__ == "__main__":
    unittest.main()
