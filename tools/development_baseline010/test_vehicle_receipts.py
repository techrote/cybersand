"""Refuse reduced vehicle observations and altered independent receipts."""
import copy
import json
from pathlib import Path
import tempfile
import unittest

import common as c

application = c.module("baseline010_vehicle_receipt_controls", Path(__file__).with_name("qualify_application.py"))


class VehicleReceiptControls(unittest.TestCase):
    def test_native_quantity_is_lossless_and_rejects_coercion(self):
        for value in (0, "0", 25921056, "25921056", (1 << 64) - 1, str((1 << 64) - 1)):
            self.assertEqual(application.water_quantity(value), int(value))
        for value in (True, False, None, 0.0, 25921056.0, -1, "-1", "+1", "01", " 1", "1 ",
                      "", "1.0", "1e3", "\u0661", 1 << 64, str(1 << 64)):
            with self.subTest(value=value), self.assertRaises(ValueError):
                application.water_quantity(value)

    def test_native_bilge_witness_requires_real_recovery_and_matching_file(self):
        script = "test_cumulative_vehicle_native_admission.gd"
        source, native = "a" * 40, "b" * 64
        report = {"ok": True, "source_revision": source, "native_sha256": native, "records": [
            {"phase": "unpaired-adjunct-refusal", "token": 17, "refused_quantity": 32,
             "reason": "requires paired native checkpoint"},
            {"phase": "paired-wet-restore", "quantity": 32, "external": "1000"},
            {"phase": "conservative-recovery", "native_steps": 8, "remaining_internal": 0,
             "recovered_external": 1032}]}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "observations" / application.VEHICLE_RECEIPTS[script]
            path.parent.mkdir()
            path.write_text(json.dumps(report))
            application.validate_vehicle_receipt(script, report, root, source, native)
            changed = copy.deepcopy(report)
            changed["records"][-1]["remaining_internal"] = 1
            with self.assertRaisesRegex(ValueError, "independent stored observation"):
                application.validate_vehicle_receipt(script, changed, root, source, native)
            path.write_text(json.dumps(changed))
            with self.assertRaisesRegex(ValueError, "recover all real Water"):
                application.validate_vehicle_receipt(script, changed, root, source, native)
            changed["records"][-1]["remaining_internal"] = 0
            changed["records"][-1]["recovered_external"] = 1033
            path.write_text(json.dumps(changed))
            with self.assertRaisesRegex(ValueError, "recover all real Water"):
                application.validate_vehicle_receipt(script, changed, root, source, native)

    def test_fast_lip_restore_must_preserve_full_applied_profile(self):
        script = "test_cumulative_vehicle_water_restore.gd"
        source, native = "a" * 40, "b" * 64
        historical = {"wave": True, "rounds": 3, "coast": 256, "throw_speed": 512,
                      "launch_budget": 1024, "parcel_capacity": 32768, "workers": 2}
        current = {"workers": 2, "construction": {"pressure_bulk_transport": True,
                   "pressure_bulk_ballistic_pour": 8, "pressure_bulk_inertia": True, "pressure_gas_cadence": 4}}
        report = {"ok": True, "source_revision": source, "native_sha256": native, "checks": 23, "records": [
            {"phase": "accepted-fast-lip", "native": historical},
            {"phase": "reset-selected-fast-lip", "native": historical},
            {"phase": "restore-start-fast-lip", "native": historical, "staged_rounds": 4},
            {"phase": "restore-start-b2-gas", "native": current, "accepted": current}]}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            path = root / "observations" / application.VEHICLE_RECEIPTS[script]
            path.parent.mkdir()
            path.write_text(json.dumps(report))
            application.validate_vehicle_receipt(script, report, root, source, native)
            for index in (0, 1, 2):
                changed = copy.deepcopy(report)
                changed["records"][index]["native"] = dict(historical, rounds=2)
                path.write_text(json.dumps(changed))
                with self.subTest(phase=index), self.assertRaises(ValueError):
                    application.validate_vehicle_receipt(script, changed, root, source, native)
            changed = copy.deepcopy(report)
            changed["source_revision"] = "c" * 40
            path.write_text(json.dumps(changed))
            with self.assertRaisesRegex(ValueError, "source or actual native binary"):
                application.validate_vehicle_receipt(script, changed, root, source, native)


if __name__ == "__main__":
    unittest.main()
