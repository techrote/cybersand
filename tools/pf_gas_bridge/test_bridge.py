"""Adversarial controls for the narrowly registered physical-stream bridge."""
import hashlib
import itertools
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bridge import (DOMAIN, LEDGER_ROW, LEDGER_ROW_BYTES, canonical_policy, compare_stream, compare_work,
                    fnv, instrument_world, select_domain, verify_policy)
from literal_report import write_literal_report


class BridgeTests(unittest.TestCase):
    def setUp(self):
        self.old = hashlib.sha256(canonical_policy(role="historical", gas=0, variant=0)).digest()
        self.new = hashlib.sha256(canonical_policy(role="candidate", gas=0, variant=0)).digest()
        self.prefix = DOMAIN + struct.pack("<I", 2)
        self.prefix += bytes(5958 - len(self.prefix))
        self.left = self.prefix + self.old + b"authority\0\xff"
        self.right = self.grow(self.prefix + self.new + b"authority\0\xff")

    @staticmethod
    def grow(stream, row=bytes(LEDGER_ROW_BYTES)):
        return stream[:LEDGER_ROW] + row + stream[LEDGER_ROW:]

    def compare(self, left=None, right=None, left_hash=None, right_hash=None):
        left = self.left if left is None else left
        right = self.right if right is None else right
        return compare_stream(left, right, self.old, self.new,
                              fnv(left) if left_hash is None else left_hash,
                              fnv(right) if right_hash is None else right_hash)

    def test_only_registered_policy_field_can_differ(self):
        self.assertEqual(self.compare()["policy_offset"], 5958)
        self.assertEqual(fnv(b"abc"), 16242233503745875709)

    def test_non_policy_change_is_refused(self):
        with self.assertRaisesRegex(ValueError, "non-policy physical byte"):
            self.compare(right=self.right[:-1] + b"x")

    def test_truncation_duplicate_policy_and_unknown_offset_refuse(self):
        with self.assertRaisesRegex(ValueError, "length"):
            self.compare(right=self.right[:-1])
        with self.assertRaisesRegex(ValueError, "unique"):
            self.compare(left=self.left + self.old, right=self.right + self.new)
        with self.assertRaisesRegex(ValueError, "offset"):
            self.compare(left=self.prefix + b"x" + self.old,
                         right=self.grow(self.prefix + b"x" + self.new))

    def test_appended_ledger_row_must_be_present_and_zero(self):
        plain = self.prefix + self.new + b"authority\0\xff"
        with self.assertRaisesRegex(ValueError, "length"):
            self.compare(right=plain)
        with self.assertRaisesRegex(ValueError, "ledger row"):
            self.compare(right=self.grow(plain, bytes(LEDGER_ROW_BYTES - 1) + b"x"))

    def test_wrong_hash_or_domain_refuses(self):
        with self.assertRaisesRegex(ValueError, "actual physical hash"):
            self.compare(left_hash=0)
        with self.assertRaisesRegex(ValueError, "domain"):
            self.compare(left=b"X" + self.left[1:])

    def test_every_registered_policy_is_independent_and_exact(self):
        identities = set()
        for role in ("historical", "pre", "candidate"):
            for gas in (0, 1):
                for variant in (0, 1, 2):
                    raw = canonical_policy(role=role, gas=gas, variant=variant)
                    digest = hashlib.sha256(raw).hexdigest()
                    record = {"policy_bytes": raw.hex(), "policy_hash": digest,
                              "hash_version": 2, "hashes": [1] * 40}
                    self.assertEqual(verify_policy(record, role=role,
                                                   gas=gas, variant=variant).hex(), digest)
                    identities.add(digest)
                    record["policy_bytes"] = (raw[:-1] + b"x").hex()
                    with self.assertRaisesRegex(ValueError, "unregistered canonical"):
                        verify_policy(record, role=role, gas=gas, variant=variant)
        self.assertEqual(len(identities), 18)

    def test_work_comparison_never_ignores_counts(self):
        record = {key: 1 for key in ("hash_version", "gas_seed_cells", "gas_bfs_cells", "gas_relabel_cells")}
        compare_work(record, record.copy())
        for key in record:
            changed = dict(record, **{key: 2})
            with self.assertRaisesRegex(ValueError, "work comparison"):
                compare_work(record, changed)

    def test_observer_requires_exact_single_serial_sink(self):
        target = "void hash_byte(std::uint64_t& hash, std::uint8_t byte) noexcept {"
        self.assertIn("std::fputc", instrument_world(target + "}"))
        for source in ("", target + target):
            with self.assertRaisesRegex(ValueError, "target changed"):
                instrument_world(source)

    def test_source_domain_selection_has_no_branch_or_unknown_fallback(self):
        for historical, domain in ((True, "historical"), (False, "expanded")):
            raw = canonical_policy(role="historical" if historical else "candidate", gas=0, variant=0)
            count = 11 if historical else 16
            rows = [struct.unpack("<HBB", raw[86+i*4:90+i*4]) for i in range(count)]
            header = ("kCatalogueDigest{" + ",".join(f"0x{x:02x}" for x in raw[20:52]) + "};\n" +
                      "kCapabilityMatrixDigest{" + ",".join(f"0x{x:02x}" for x in raw[52:84]) + "};\n" +
                      f"kMaterialDescriptorCount = {132 if historical else 235};\n" +
                      f"array<LiquidRow, {count}> kLiquidRows{{\n" +
                      "\n".join(f'{{{material}, {1 if material == 3 else family}, "name"' for material, family, _ in rows))
            self.assertEqual(select_domain(header), domain)
            for changed in (header.replace("0x", "0xff,0x", 1), header.replace("{3, 1,", "{3, 2,"),
                            header + '\n{999, 2, "unknown"'):
                with self.assertRaisesRegex(ValueError, "unregistered"):
                    select_domain(changed)

    def test_literal_failure_receipt_requires_complete_original_inventory(self):
        rows = []
        for gas, variant, workers, mask, repetition in itertools.product((0, 1), (0, 1, 2), (1, 4), (0, 1), range(3)):
            records = {}
            for label in ("historical", "pre", "candidate"):
                historical = label == "historical"
                policy = canonical_policy(role=label, gas=gas, variant=variant)
                records[label] = {"policy_bytes": policy.hex(), "policy_hash": hashlib.sha256(policy).hexdigest(),
                    "gas": gas, "variant": variant, "workers": workers, "mask": mask, "repetition": repetition,
                    "hash_version": 2, "initial_hash": 3 if historical else 4,
                    "hashes": [1 if historical else 2] * 40,
                    "gas_seed_cells": 0, "gas_bfs_cells": 0, "gas_relabel_cells": 0}
            rows.append(json.dumps({"case": dict(gas=gas, variant=variant, workers=workers,
                                                mask=mask, repetition=repetition), "records": records}))
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            path = root / "records.jsonl"
            path.write_text("\n".join(rows), encoding="utf-8")
            report = write_literal_report(root)
            self.assertEqual(report["literal_cases"], 72)
            self.assertEqual(report["historical_literal_status"], "FAIL")
            self.assertEqual(len(report["refusals"]), 72)
            self.assertEqual(report["refusals"][0]["first_differing_tick"], 0)
            for invalid, message in ((rows[:-1], "incomplete"), (rows + rows[:1], "duplicate")):
                path.write_text("\n".join(invalid), encoding="utf-8")
                with self.assertRaisesRegex(ValueError, message):
                    write_literal_report(root)


if __name__ == "__main__":
    unittest.main()
