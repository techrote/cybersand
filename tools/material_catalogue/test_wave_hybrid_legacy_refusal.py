"""Exact append-only source custody; no native/runtime acceptance claim."""
import hashlib
import json
import subprocess
import unittest

import botanical_optimizations as optimization
import compatibility as guard


class LegacySaveRefusalRegistration(unittest.TestCase):
    def test_exact_legacy_refusal_after_90_records_and_ordered_drain_successors(self):
        self.assertEqual(len(optimization.TRANSITIONS), 94)
        self.assertEqual([row["mission"] for row in optimization.TRANSITIONS[90:]], [
            optimization.WAVE_HYBRID_LEGACY_REFUSAL_MISSION,
            optimization.WAVE_DISCHARGE_MISSION,
            optimization.WAVE_DISCHARGE_MISSION,
            optimization.WAVE_DISCHARGE_HASH_MISSION,
        ])
        prefix = json.dumps(optimization.TRANSITIONS[:90], sort_keys=True,
                            separators=(",", ":")).encode()
        self.assertEqual(hashlib.sha256(prefix).hexdigest(),
                         "9505ed7e18a6ab405fdb71b64a5e2c4d3785a4d2b138c89f7f64b60f075c3af6")
        self.assertEqual(optimization.TRANSITIONS[90], {
            "path": "native/src/world_pressure.inc",
            "source_commit": "ebfa7a87e34dfce701e5ee6df2b6506d11cb4ed2",
            "from_lf_sha256": "3d39f927e183c73cde70e1f379cf99615015573c901ecc74c03cd55f3e1b87f5",
            "to_lf_sha256": "c1218019f11f9529784a4d8691bcb921bfb922f652288347011169646108f3a5",
            "record": "docs/audits/2026-12-15-wave-hybrid-legacy-save-refusal-source-admission.md",
            "mission": "WAVE-HYBRID-LEGACY-SAVE-REFUSAL-006",
        })

    def test_committed_delta_is_exactly_the_two_line_pre_serialization_refusal(self):
        row = optimization.TRANSITIONS[90]
        def source(revision):
            return guard.lf(subprocess.check_output(
                ["git", "-C", str(guard.ROOT), "show", revision + ":" + row["path"]], timeout=120))
        before = source(row["source_commit"] + "^1")
        after = source(row["source_commit"])
        marker = b"std::vector<std::uint8_t> World::save_physical_state() const {\n"
        refusal = (b"    if (config_.wave_flow.enabled && config_.wave_flow.hybrid.enabled != 0)\n"
                   b"        throw std::logic_error(\"Wave Hybrid has no registered physical-state continuation\");\n")
        self.assertEqual(before.count(marker), 1)
        self.assertNotIn(refusal, before)
        self.assertEqual(after, before.replace(marker, marker + refusal))
        # A later refusal for multi-region coverage may stand before this one; serialization may not.
        head = source("HEAD")
        self.assertEqual((head.count(marker), head.count(refusal)), (1, 1))
        self.assertNotIn(b"return", head[head.index(marker) + len(marker):head.index(refusal)])
        self.assertEqual(guard.sha(before), row["from_lf_sha256"])
        self.assertEqual(guard.sha(after), row["to_lf_sha256"])


if __name__ == "__main__":
    unittest.main()
