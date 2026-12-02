"""Experiment assets remain source-bound through real shell installation/seals."""
from __future__ import annotations
import hashlib
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from browser_shell import UX_ASSETS
from payload_integrity import verify_payload
import test_web_delivery as delivery


class UXDeliveryTests(unittest.TestCase):
    # Reuse the original synthetic fixture; do not duplicate its test cases.
    setUp = delivery.WebDeliveryTests.setUp
    tearDown = delivery.WebDeliveryTests.tearDown
    seal = delivery.WebDeliveryTests.seal
    write_identities = delivery.WebDeliveryTests.write_identities
    add_shell = delivery.WebDeliveryTests.add_shell
    def add_lab(self):
        self.add_shell()
        inputs = {}
        for name in UX_ASSETS:
            data = ("synthetic-ux-fixture:" + name).encode()
            (self.export / name).write_bytes(data)
            inputs[name] = hashlib.sha256(data).hexdigest()
        self.identity['browser_shell']['ux_lab'] = {
            'schema':'cybersand-web-ux-assets-v1', 'enabled_by':'web_ux=1',
            'reference_size':[1280,800], 'service_worker':False,
            'inputs':inputs, 'assets':list(UX_ASSETS),
        }
        self.write_identities(); self.seal()

    def test_ux_complete_asset_set_is_admitted(self):
        self.add_lab()
        self.assertEqual(verify_payload(self.export), self.identity)

    def test_ux_resealed_different_module_is_refused(self):
        self.add_lab()
        (self.export/'ux_files.mjs').write_text('different version')
        self.seal()
        with self.assertRaisesRegex(ValueError, 'UX experiment asset'):
            verify_payload(self.export)

    def test_ux_resealed_missing_module_is_refused(self):
        self.add_lab()
        (self.export/'ux_display_input.css').unlink()
        self.seal()
        with self.assertRaisesRegex(ValueError, 'UX experiment asset'):
            verify_payload(self.export)

    def test_ux_malformed_or_changed_policy_refuses(self):
        self.add_lab()
        original = self.identity['browser_shell']['ux_lab']
        for field, value in (('assets', []), ('inputs', {}), ('service_worker', True),
                             ('enabled_by','always'), ('reference_size',[1920,1080]),
                             ('assets','|'.join(UX_ASSETS))):
            with self.subTest(field=field):
                self.identity['browser_shell']['ux_lab'] = {**original, field:value}
                self.write_identities(); self.seal()
                with self.assertRaisesRegex(ValueError, 'UX experiment identity'):
                    verify_payload(self.export)


if __name__ == '__main__': unittest.main()
