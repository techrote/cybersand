"""Custody failures remain failures while their original bytes are retained."""
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
import package_rapier_adversarial as packet


class PacketTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.campaign = self.root / 'failed-physics'
        self.campaign.mkdir()
        for name in ('identity.json', 'policy.json', 'plan.json'):
            (self.campaign / name).write_text('{}\n')
        case = self.campaign / 'cases/case-0'
        case.mkdir(parents=True)
        self.original = b'original failure\x00\xff\n'
        (case / 'process.log').write_bytes(self.original)
        record = {'schema': 'cybersand.rapier-adversarial.campaign.v1', 'completed': True,
                  'requested_cases': 1, 'all_expectations_met': False, 'counts': {'FAIL': 1}, 'source_drift': [],
                  'results': [{'label': 'case-0', 'artifact_hashes': {'process.log': packet.sha(self.original)}}]}
        for key, name in [('identity_sha256', 'identity.json'), ('policy_sha256', 'policy.json'), ('plan_sha256', 'plan.json')]:
            record[key] = packet.sha((self.campaign / name).read_bytes())
        self.record = record
        self.write_record()

    def tearDown(self):
        self.temporary.cleanup()

    def write_record(self):
        (self.campaign / 'campaign.json').write_text(json.dumps(self.record))

    def make(self):
        return packet.package([self.campaign], [], self.root / 'evidence.zip')

    def test_failed_physics_is_valid_preserved_evidence(self):
        result = self.make()
        self.assertTrue(result['custody_valid'])
        with zipfile.ZipFile(result['path']) as archive:
            self.assertEqual(archive.read('campaigns/failed-physics/cases/case-0/process.log'), self.original)
            manifest = json.loads(archive.read('packet-manifest.json'))
            self.assertFalse(manifest['qualification_claim'])
            self.assertFalse(manifest['campaigns'][0]['physics_expectations_met'])

    def test_changed_receipt_is_preserved_but_not_trusted(self):
        (self.campaign / 'cases/case-0/process.log').write_text('altered')
        result = self.make()
        self.assertFalse(result['custody_valid'])
        self.assertTrue(result['archive_verified'])
        self.assertTrue((self.root / 'evidence.zip').is_file())

    def test_missing_original_is_not_recreated(self):
        (self.campaign / 'cases/case-0/process.log').unlink()
        result = self.make()
        self.assertFalse(result['custody_valid'])
        self.assertFalse((self.campaign / 'cases/case-0/process.log').exists())

    def test_incomplete_campaign_retains_partial_evidence(self):
        self.record['completed'] = False; self.write_record()
        result = self.make()
        self.assertFalse(result['custody_valid'])
        self.assertTrue(result['archive_verified'])

    def test_archive_corruption_cannot_pass_manifest(self):
        result = self.make()
        original = Path(result['path'])
        changed = self.root / 'changed.zip'
        with zipfile.ZipFile(original) as source, zipfile.ZipFile(changed, 'w') as target:
            for name in source.namelist():
                target.writestr(name, b'altered' if name.endswith('process.log') else source.read(name))
        self.assertFalse(packet.verify(changed)['archive_verified'])

    def test_output_cannot_overwrite_original_packet(self):
        self.make()
        with self.assertRaises(ValueError): self.make()

    def test_output_inside_input_is_refused(self):
        with self.assertRaises(ValueError):
            packet.package([self.campaign], [], self.campaign / 'recursive.zip')

    def test_reference_escape_is_custody_failure(self):
        self.record['results'][0]['artifact_hashes'] = {'../../../../outside': '0' * 64}
        self.write_record()
        self.assertFalse(self.make()['custody_valid'])

    def test_unlisted_archive_member_fails_verification(self):
        result = self.make()
        with zipfile.ZipFile(result['path'], 'a') as archive:
            archive.writestr('unlisted.txt', 'unlisted')
        self.assertFalse(packet.verify(result['path'])['archive_verified'])

    def test_legacy_policy_requires_exact_source_and_equal_values(self):
        original = self.root / 'source-policy.json'
        original.write_text('{"limit": 100, "name": "fixed"}\n')
        self.record['policy_sha256'] = packet.sha(original.read_bytes()); self.write_record()
        emitted = self.campaign / 'policy.json'
        emitted.write_text(json.dumps({'name': 'fixed', 'limit': 100}, indent=2, sort_keys=True))
        self.assertTrue(packet.inspect_campaign(self.campaign)['errors'])
        result = packet.package([self.campaign], [], self.root / 'legacy.zip', policy_sources=[original])
        self.assertTrue(result['custody_valid'])
        emitted.write_text(json.dumps({'name': 'fixed', 'limit': 101}))
        self.assertTrue(packet.inspect_campaign(self.campaign, [original])['errors'])

    def test_policy_source_with_wrong_hash_cannot_authorize_values(self):
        original = self.root / 'source-policy.json'; original.write_text('{ }')
        (self.campaign / 'policy.json').write_text('{\n}')
        self.assertTrue(packet.inspect_campaign(self.campaign, [original])['errors'])


if __name__ == '__main__':
    unittest.main()
