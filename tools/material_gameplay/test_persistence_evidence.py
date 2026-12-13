"""Negative controls for the new paired authored-save evidence contract."""
import copy
import hashlib
from pathlib import Path
import tempfile
import unittest

from windows_evaluator import validate_persistence


class PersistenceEvidence(unittest.TestCase):
    def test_pair_and_refusals(self):
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)
            profile = root / "profile"
            profile.mkdir()
            evidence = root / "evidence"
            evidence.mkdir()
            actual = profile / "setup-mig002-qualification-quarry.json"
            actual.write_bytes(b'{"authored":"fixture bytes"}')
            digest = hashlib.sha256(actual.read_bytes()).hexdigest()
            obs = {"persistence_mode": "write", "save_name": "mig002-qualification-quarry",
                   "save_sha256": digest, "initial_shelf_sha256": "a" * 64,
                   "edited_shelf_sha256": "b" * 64, "restored_shelf_sha256": "a" * 64,
                   "native_region": [438, 330, 118, 5],
                   "save_preserved": True, "old_intervention_refused": True}
            record = {"checks": 20, "failures": [], "display": "X11", "observations": [obs]}
            producer = validate_persistence(record, profile, evidence, "write")
            reader = copy.deepcopy(record)
            reader["observations"][0]["persistence_mode"] = "reopen"
            self.assertEqual(validate_persistence(reader, profile, evidence, "reopen", producer)["save_sha256"], digest)
            for field, value in (("restored_shelf_sha256", "c" * 64),
                                 ("edited_shelf_sha256", "a" * 64),
                                 ("save_preserved", False),
                                 ("old_intervention_refused", False),
                                 ("save_sha256", "c" * 64)):
                with self.subTest(field=field):
                    bad = copy.deepcopy(reader)
                    bad["observations"][0][field] = value
                    with self.assertRaises(ValueError):
                        validate_persistence(bad, profile, evidence, "reopen", producer)
            with self.assertRaises(ValueError):
                validate_persistence(reader, profile, evidence, "reopen")
            with self.assertRaises(ValueError):
                validate_persistence({**record, "display": "headless"}, profile, evidence, "write")
            actual.write_bytes(b"changed actual bytes")
            with self.assertRaises(ValueError):
                validate_persistence(reader, profile, evidence, "reopen", producer)


if __name__ == "__main__":
    unittest.main()
