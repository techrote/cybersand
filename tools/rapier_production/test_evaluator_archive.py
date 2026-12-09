#!/usr/bin/env python3
"""Synthetic archive custody controls; these do not execute or qualify Windows."""
import copy
import hashlib
import json
from pathlib import Path
import struct
import tempfile
import unittest
import warnings
import zipfile
import zlib
import review_evaluator as review


def encoded(value):
    return (json.dumps(value, sort_keys=True) + '\n').encode()


def sha(data):
    return hashlib.sha256(data).hexdigest()


class EvaluatorCustody(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.archive = Path(self.temporary.name) / 'fixture.zip'
        self.source, self.tree = '1' * 40, '2' * 40
        self.qualification = {'source': self.source, 'ok': True, 'complete': True,
            'complete_case_registry': True, 'immutable_project_unchanged': True, 'host': 'Windows-test',
            'rows': [{'label': label, 'status': 'pass'} for label in ['import'] + [row[0] for row in review.application.CASES]]}
        self.payload = {'hosted-qualification.json': encoded(self.qualification)}
        runtime = {}
        for kind, name in [('rapier', 'backend-build.json'), ('native', 'native-candidate.json')]:
            library = 'addons/' + kind + '/fixture.dll'
            self.payload['godot/' + library] = ('synthetic nonexecutable ' + kind).encode()
            original = {'synthetic_fixture': kind}
            self.payload[name] = encoded(original)
            runtime[kind] = {'manifest': original, 'manifest_sha256': sha(self.payload[name]),
                'runtime_path': library, 'runtime_sha256': sha(self.payload['godot/' + library]),
                'candidate_source': self.source, 'candidate_tree': self.tree,
                'accepted_runtime_publication': False}
        self.manifest = {'schema': review.artifact.SCHEMA,
            'production_schema': 'cybersand.rapier-production.windows-evaluator.v1',
            'source_commit': self.source, 'source_tree': self.tree, 'disposition': 'Draft/HOLD',
            'owner_physical_acceptance': False, 'runtime': runtime}

    def write(self, duplicate=None):
        self.manifest['files_sha256'] = {name: sha(data) for name, data in self.payload.items()}
        self.manifest['qualification_sha256'] = sha(self.payload['hosted-qualification.json'])
        manifest = encoded(self.manifest)
        with zipfile.ZipFile(self.archive, 'w') as bundle:
            for name, data in self.payload.items():
                bundle.writestr(name, data)
            bundle.writestr(review.artifact.MANIFEST, manifest)
            bundle.writestr(review.artifact.SEAL, sha(manifest) + '\n')
            if duplicate:
                with warnings.catch_warnings():
                    warnings.simplefilter('ignore', UserWarning)
                    bundle.writestr(duplicate, self.payload[duplicate])
        return {'schema': 'cybersand.rapier-production.evaluator-delivery.v1', 'ok': True,
                'source': self.source, 'tree': self.tree, 'owner_physical_acceptance': False,
                'disposition': 'Draft/HOLD', 'zip': self.archive.name, 'sha256': review.admission.digest(self.archive),
                'bytes': self.archive.stat().st_size, 'manifest_sha256': sha(manifest)}

    def test_exact_custody_accepts_nonexecuted_fixture(self):
        manifest = review.validate_archive(self.archive, self.write(), self.source, self.tree)
        self.assertEqual(manifest['source_tree'], self.tree)

    def test_cumulative_profile_requires_sealed_ordinary_launcher(self):
        self.manifest.update(delivery_profile='cumulative-mechanical',
                             primary_launcher='Open Cumulative Workbench.cmd', primary_scene='res://main.tscn')
        self.payload['Open Cumulative Workbench.cmd'] = b'synthetic nonexecutable launcher'
        delivery = self.write()
        with self.assertRaisesRegex(ValueError, 'Delivery profile'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)
        delivery['delivery_profile'] = 'cumulative-mechanical'
        review.validate_archive(self.archive, delivery, self.source, self.tree)
        self.manifest['primary_scene'] = 'res://rapier_synthesis.tscn'
        delivery = self.write()
        delivery['delivery_profile'] = 'cumulative-mechanical'
        with self.assertRaisesRegex(ValueError, 'ordinary Workbench'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_wrong_source_or_tree_refused(self):
        delivery = self.write()
        for source, tree in [('3' * 40, self.tree), (self.source, '4' * 40)]:
            with self.subTest(source=source, tree=tree), self.assertRaisesRegex(ValueError, 'Delivery receipt identity'):
                review.validate_archive(self.archive, delivery, source, tree)

    def test_duplicate_archive_member_refused_even_with_new_zip_digest(self):
        delivery = self.write('hosted-qualification.json')
        with self.assertRaisesRegex(ValueError, 'Duplicate evaluator ZIP entry'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_aggregate_pass_does_not_hide_missing_or_failed_process(self):
        original = copy.deepcopy(self.qualification)
        for treatment in ['missing', 'failed', 'duplicate']:
            changed = copy.deepcopy(original)
            if treatment == 'missing':
                changed['rows'].pop()
            elif treatment == 'failed':
                changed['rows'][-1]['status'] = 'fail'
            else:
                changed['rows'][-1] = dict(changed['rows'][0])
            self.payload['hosted-qualification.json'] = encoded(changed)
            delivery = self.write()
            with self.subTest(treatment=treatment), self.assertRaisesRegex(ValueError, 'application qualification rows'):
                review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_resealed_wrong_runtime_identity_refused(self):
        self.manifest['runtime']['native']['runtime_sha256'] = '0' * 64
        delivery = self.write()
        with self.assertRaisesRegex(ValueError, 'Delivered runtime differs'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_resealed_wrong_original_build_record_refused(self):
        self.payload['native-candidate.json'] = encoded({'synthetic_fixture': 'different source'})
        delivery = self.write()
        with self.assertRaisesRegex(ValueError, 'Packaged build record differs'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)


class ConsumerGraphicalCustody(unittest.TestCase):
    """Encoded capture controls only; they do not claim graphical execution."""
    CAPTURE_IDS = ['fall-contact-fragments', 'actual-acid-fragments', 'actual-lava-ignition']
    CAPTURE_PREFIX, CAPTURE_FIELD = 'object-shard-', 'case'
    @staticmethod
    def png(width=1920, height=1080):
        def chunk(kind, data):
            return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data) & 0xffffffff)
        return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
                + chunk(b'IDAT', zlib.compress((b'\x00' + b'\x00' * (width * 4)) * height)) + chunk(b'IEND', b''))

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.images = self.root / 'images'
        self.images.mkdir()
        self.expected = list(self.CAPTURE_IDS)
        self.prefix, self.field = self.CAPTURE_PREFIX, self.CAPTURE_FIELD
        self.terminal = {'ok': True, 'failures': [], 'platform': 'Windows', 'display': 'Windows',
                         'renderer': 'gl_compatibility', 'captures': []}
        image = self.png()
        for identity in self.expected:
            path = self.images / (self.prefix + identity + '.png')
            path.write_bytes(image)
            self.terminal['captures'].append({self.field: identity, 'saved': True, 'path': str(path), 'width': 1920, 'height': 1080})

    def verify(self):
        return review.verify_consumer_captures(self.terminal, self.images, self.field, self.prefix, self.expected)

    def test_complete_capture_set_reads_actual_encoded_dimensions_and_hashes(self):
        rows = self.verify()
        self.assertEqual(len(rows), len(self.expected))
        for name, value in rows.items():
            self.assertEqual((value['width'], value['height']), (1920, 1080))
            self.assertEqual(value['sha256'], sha((self.images / name).read_bytes()))

    def test_headless_or_other_renderer_cannot_claim_graphical_acceptance(self):
        for key, wrong in [('display', 'headless'), ('renderer', 'forward_plus'), ('platform', 'Linux'), ('ok', False)]:
            previous = self.terminal[key]
            self.terminal[key] = wrong
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, 'Windows Compatibility'):
                self.verify()
            self.terminal[key] = previous

    def test_missing_or_duplicate_specimen_refused_despite_success_terminal(self):
        original = copy.deepcopy(self.terminal['captures'])
        for changed in [original[:-1], [original[0]] * len(original)]:
            self.terminal['captures'] = changed
            with self.assertRaisesRegex(ValueError, 'omitted, duplicated or replaced'):
                self.verify()

    def test_encoded_wrong_size_cannot_rely_on_reported_dimensions(self):
        Path(self.terminal['captures'][0]['path']).write_bytes(self.png(1280, 720))
        with self.assertRaisesRegex(ValueError, '1920x1080'):
            self.verify()

    def test_truncation_crc_change_and_trailing_bytes_refused(self):
        path = Path(self.terminal['captures'][0]['path'])
        original = path.read_bytes()
        changed = bytearray(original)
        changed[16] ^= 1
        for treatment in [original[:-8], bytes(changed), original + b'not PNG']:
            path.write_bytes(treatment)
            with self.assertRaisesRegex(ValueError, 'PNG'):
                self.verify()

    def test_capture_outside_fresh_evidence_directory_refused(self):
        row = self.terminal['captures'][0]
        other = self.root / Path(row['path']).name
        other.write_bytes(Path(row['path']).read_bytes())
        row['path'] = str(other)
        with self.assertRaisesRegex(ValueError, 'outside its fresh evidence directory'):
            self.verify()

    def test_stale_extra_capture_refused(self):
        (self.images / 'old.png').write_bytes(self.png())
        with self.assertRaisesRegex(ValueError, 'Unexpected or stale'):
            self.verify()


class CumulativeGraphicalCustody(ConsumerGraphicalCustody):
    """The unchanged shipped cumulative fixture uses full IDs as PNG stems."""
    CAPTURE_IDS = ['cumulative-mechanical-authoring', 'cumulative-mechanical-fragments']
    CAPTURE_PREFIX, CAPTURE_FIELD = '', 'specimen'

    def verify(self):
        return review.verify_cumulative_captures(self.terminal, self.images)

    def test_abbreviated_or_double_prefixed_specimen_ids_are_refused(self):
        original = copy.deepcopy(self.terminal['captures'])
        for prefix in ('', 'cumulative-mechanical-cumulative-mechanical-'):
            self.terminal['captures'] = copy.deepcopy(original)
            for row in self.terminal['captures']:
                row['specimen'] = prefix + row['specimen'].removeprefix('cumulative-mechanical-')
            with self.subTest(prefix=prefix), self.assertRaisesRegex(ValueError, 'omitted, duplicated or replaced'):
                self.verify()


if __name__ == '__main__':
    unittest.main()
