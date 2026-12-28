"""Current receipt positives and frozen historical/refusal boundaries."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import liquid_run_receipt_contract as contract


class LiquidReceiptSuccessor(unittest.TestCase):
    def test_historical_bytes_and_measured_provenance_remain_frozen(self):
        self.assertEqual(contract.historical_errors(), [])
        self.assertEqual(contract.PHYSICAL_FACTS["captured_date"], "2026-10-25")
        self.assertEqual(contract.PHYSICAL_FACTS["platform"], "Windows x86_64")
        self.assertEqual(len(contract.LIQUIDS), 11)
        for relative, digest in contract.HISTORICAL_ARTIFACT_SHA256.items():
            self.assertEqual(hashlib.sha256((contract.ROOT / relative).read_bytes()).hexdigest(), digest)
        for relative, digest in contract.RENAISSANCE_ARTIFACT_SHA256.items():
            self.assertEqual(hashlib.sha256((contract.ROOT / relative).read_bytes()).hexdigest(), digest)
        for relative, digest in contract.LABORATORY_ARTIFACT_SHA256.items():
            self.assertEqual(hashlib.sha256((contract.ROOT / relative).read_bytes()).hexdigest(), digest)
        for relative, digest in contract.MEGAFLORA_ARTIFACT_SHA256.items():
            self.assertEqual(hashlib.sha256((contract.ROOT / relative).read_bytes()).hexdigest(), digest)
        self.assertEqual(len(contract.RENAISSANCE_LIQUIDS), 15)
        self.assertEqual(contract.RENAISSANCE_PHYSICAL_FACTS["hashes"]["empty"], 13301273069652934230)
        self.assertEqual(len(contract.LABORATORY_LIQUIDS), 16)
        self.assertEqual(contract.LABORATORY_PHYSICAL_FACTS["hashes"]["empty"], 9384576763624273445)
        self.assertEqual(contract.LABORATORY_VECTORS.read_text(),
                         contract.render_laboratory(contract.LABORATORY_IDENTITY)[0])
        self.assertEqual(contract.LABORATORY_NATIVE.read_text(),
                         contract.render_laboratory(contract.LABORATORY_IDENTITY)[1])
        self.assertEqual(contract.MEGAFLORA_PHYSICAL_FACTS["hashes"]["empty"], 9135981191628452532)
        self.assertEqual(contract.MEGAFLORA_PHYSICAL_FACTS["captured_date"], "2026-12-01")
        self.assertEqual(contract.MEGAFLORA_VECTORS.read_text(),
                         contract.render_megaflora(contract.MEGAFLORA_IDENTITY)[0])
        self.assertEqual(contract.MEGAFLORA_NATIVE.read_text(),
                         contract.render_megaflora(contract.MEGAFLORA_IDENTITY)[1])

        expansion = contract.render_expansion23(contract.EXPANSION23_IDENTITY)
        self.assertEqual(contract.EXPANSION23_VECTORS.read_text(), expansion[0])
        self.assertEqual(contract.EXPANSION23_NATIVE.read_text(), expansion[1])
        self.assertEqual(json.loads(expansion[0])["schema"], 6)
        self.assertEqual(json.loads(expansion[0])["generation"], "MATERIAL-EXPANSION-23")
        self.assertEqual(contract.EXPANSION23_PHYSICAL_FACTS["platform"], "Linux x86_64")

    def test_cannot_reuse_measured_state_after_an_identity_change(self):
        for field in ("catalogue_digest", "capability_matrix_digest"):
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "measure the current fixtures"):
                contract.render_current({**contract.current_identities(), field: "0" * 64})

    def test_current_artifacts_bind_explicit_successor_and_unchanged_transport(self):
        identity = contract.current_identities()
        expected = contract.render_current(identity)
        self.assertEqual(contract.CURRENT_VECTORS.read_text(), expected[0])
        self.assertEqual(contract.CURRENT_NATIVE.read_text(), expected[1])
        document = json.loads(expected[0])
        self.assertEqual(document["generation"], "REACTION-STOCK-28")
        self.assertEqual(document["schema"], 10)
        envelope = contract.render_envelope27(contract.ENVELOPE27_IDENTITY)
        self.assertEqual(contract.ENVELOPE27_VECTORS.read_text(), envelope[0])
        self.assertEqual(contract.ENVELOPE27_NATIVE.read_text(), envelope[1])
        self.assertEqual(json.loads(envelope[0])["generation"], "ENVELOPE-STOCK-27")
        self.assertEqual(json.loads(envelope[0])["schema"], 9)
        self.assertEqual(document["envelope27_artifact_sha256"], contract.ENVELOPE27_ARTIFACT_SHA256)
        kiln = contract.render_kiln27(contract.KILN27_IDENTITY)
        self.assertEqual(contract.KILN27_VECTORS.read_text(), kiln[0])
        self.assertEqual(contract.KILN27_NATIVE.read_text(), kiln[1])
        self.assertEqual(json.loads(kiln[0])["generation"], "KILN-STOCK-27")
        self.assertEqual(json.loads(kiln[0])["schema"], 8)
        self.assertEqual(document["kiln27_artifact_sha256"], contract.KILN27_ARTIFACT_SHA256)
        self.assertEqual(document["fixture_inputs"]["quantity_shape"], [1, 6, 56, 20, 512])
        district = contract.render_district27(contract.DISTRICT27_IDENTITY)
        self.assertEqual(contract.DISTRICT27_VECTORS.read_text(), district[0])
        self.assertEqual(contract.DISTRICT27_NATIVE.read_text(), district[1])
        self.assertEqual(json.loads(district[0])["generation"], "MATERIAL-DISTRICT-27")
        self.assertEqual(json.loads(district[0])["schema"], 7)
        self.assertEqual(document["district27_artifact_sha256"], contract.DISTRICT27_ARTIFACT_SHA256)
        for name, value in contract.CURRENT_PHYSICAL_FACTS["hashes"].items():
            self.assertNotEqual(value, contract.DISTRICT27_PHYSICAL_FACTS["hashes"][name])
            self.assertNotEqual(value, contract.KILN27_PHYSICAL_FACTS["hashes"][name])
            self.assertNotEqual(value, contract.ENVELOPE27_PHYSICAL_FACTS["hashes"][name])
        self.assertEqual(document["expansion23_artifact_sha256"], contract.EXPANSION23_ARTIFACT_SHA256)
        self.assertEqual(document["laboratory_artifact_sha256"], contract.LABORATORY_ARTIFACT_SHA256)
        self.assertEqual(document["megaflora_artifact_sha256"], contract.MEGAFLORA_ARTIFACT_SHA256)
        self.assertEqual(document["megaflora2_artifact_sha256"], contract.MEGAFLORA2_ARTIFACT_SHA256)
        self.assertEqual(contract.MEGAFLORA2_VECTORS.read_text(), contract.render_megaflora2(contract.MEGAFLORA2_IDENTITY)[0])
        self.assertEqual(contract.MEGAFLORA2_NATIVE.read_text(), contract.render_megaflora2(contract.MEGAFLORA2_IDENTITY)[1])
        self.assertEqual(contract.CURRENT_LIQUIDS, contract.LABORATORY_LIQUIDS)
        self.assertEqual(document["fixture_inputs"]["liquids"][-5:], [[135, 2], [142, 2], [144, 2], [149, 2], [161, 2]])
        self.assertEqual(document["fixture_inputs"]["config"]["transport"]["materials"], 81)
        self.assertEqual(len(contract.policy_request(identity, liquids=contract.CURRENT_LIQUIDS)), 70)
        self.assertEqual(contract.CURRENT_PHYSICAL_FACTS["platform"], "Windows x86_64")
        for name in contract.CASES:
            self.assertNotEqual(contract.canonical(name, contract.HISTORICAL_IDENTITY),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))
            self.assertNotEqual(contract.canonical(name, contract.RENAISSANCE_IDENTITY,
                                                   contract.RENAISSANCE_LIQUIDS, contract.RENAISSANCE_PHYSICAL_FACTS),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))
            self.assertNotEqual(contract.canonical(name, contract.LABORATORY_IDENTITY,
                                                   contract.LABORATORY_LIQUIDS, contract.LABORATORY_PHYSICAL_FACTS),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))
            self.assertNotEqual(contract.canonical(name, contract.MEGAFLORA_IDENTITY,
                                                   contract.MEGAFLORA_LIQUIDS, contract.MEGAFLORA_PHYSICAL_FACTS),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))

            self.assertNotEqual(contract.canonical(name, contract.DISTRICT27_IDENTITY,
                                                   contract.DISTRICT27_LIQUIDS, contract.DISTRICT27_PHYSICAL_FACTS),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))
            self.assertNotEqual(contract.canonical(name, contract.EXPANSION23_IDENTITY,
                                                   contract.EXPANSION23_LIQUIDS, contract.EXPANSION23_PHYSICAL_FACTS),
                                contract.canonical(name, identity, contract.CURRENT_LIQUIDS,
                                                   contract.CURRENT_PHYSICAL_FACTS))

    def write_vectors(self, directory, identity, liquids, facts):
        for name in contract.CASES:
            (directory / (name + ".bin")).write_bytes(contract.canonical(name, identity, liquids, facts))

    def test_full_byte_comparison_refuses_historical_corrupt_and_incomplete_sets(self):
        identity = contract.current_identities()
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            check = lambda: contract.native_directory_error(directory, identity,
                contract.CURRENT_LIQUIDS, contract.CURRENT_PHYSICAL_FACTS)
            self.write_vectors(directory, identity, contract.CURRENT_LIQUIDS, contract.CURRENT_PHYSICAL_FACTS)
            self.assertIsNone(check())
            self.write_vectors(directory, contract.HISTORICAL_IDENTITY, contract.LIQUIDS, contract.PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            self.write_vectors(directory, contract.LABORATORY_IDENTITY,
                               contract.LABORATORY_LIQUIDS, contract.LABORATORY_PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            self.write_vectors(directory, contract.MEGAFLORA_IDENTITY,
                               contract.MEGAFLORA_LIQUIDS, contract.MEGAFLORA_PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            self.write_vectors(directory, contract.DISTRICT27_IDENTITY,
                               contract.DISTRICT27_LIQUIDS, contract.DISTRICT27_PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            self.write_vectors(directory, contract.EXPANSION23_IDENTITY,
                               contract.EXPANSION23_LIQUIDS, contract.EXPANSION23_PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            self.write_vectors(directory, identity, contract.CURRENT_LIQUIDS, contract.CURRENT_PHYSICAL_FACTS)
            target = directory / (contract.CASES[0] + ".bin")
            altered = bytearray(target.read_bytes())
            altered[len(altered) // 2] ^= 1
            target.write_bytes(altered)
            self.assertIn("complete bytes differ", check())
            target.unlink()
            self.assertEqual(check(), "native receipt fixture inventory mismatch")

    def test_missing_current_assignment_and_wrong_measured_fact_cannot_match(self):
        identity = contract.current_identities()
        with tempfile.TemporaryDirectory() as temporary:
            directory = Path(temporary)
            check = lambda: contract.native_directory_error(directory, identity,
                contract.CURRENT_LIQUIDS, contract.CURRENT_PHYSICAL_FACTS)
            self.write_vectors(directory, identity, contract.LIQUIDS, contract.CURRENT_PHYSICAL_FACTS)
            self.assertIn("complete bytes differ", check())
            # Even the tick-zero empty fixture carries both full tables in
            # the receipt. Merely changing the policy digest is insufficient.
            self.write_vectors(directory, identity, contract.CURRENT_LIQUIDS,
                               {**contract.CURRENT_PHYSICAL_FACTS, "material_slots": 256})
            self.assertIn("complete bytes differ", check())
            changed = copy.deepcopy(contract.CURRENT_PHYSICAL_FACTS)
            changed["hashes"]["empty"] ^= 1
            self.write_vectors(directory, identity, contract.CURRENT_LIQUIDS, changed)
            self.assertIn("complete bytes differ", check())


if __name__ == "__main__":
    unittest.main()
