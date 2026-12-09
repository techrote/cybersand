"""Adverse custody tests only; no simulated application or physical acceptance."""
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest import mock
import zipfile

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('owner_batch_with_body', HERE / 'owner_batch_with_body.py')
owner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(owner)


class OwnerSupplementCustody(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        # Production run() canonicalizes kit/work before retention. Windows
        # tempfile may expose an 8.3 alias whose resolved child has a long name.
        self.root = Path(self.temp.name).resolve(strict=True)
        self.kit = self.root / 'kit with spaces'
        self.kit.mkdir()
        original = self.kit / 'original21'; original.mkdir()
        for name in owner.KIT_FILES:
            (original / name).write_text('{}\n')
        owner.write_json(original / 'owner-packet.json', {'source': '1' * 40, 'tree': '2' * 40})
        shutil.copyfile(HERE / 'owner_batch_with_body.py', self.kit / 'owner_batch_with_body.py')
        shutil.copyfile(HERE.parents[3] / owner.OWNER_PATH, self.kit / 'original-owner-batch.py')
        self.recipe = {'schema': owner.SCHEMA, 'application': {'source': '1' * 40, 'tree': '2' * 40},
                       'body_observer': owner.body_pin(), 'original_route_count': 21, 'body_route_count': 1,
                       'physical_acceptance': False, 'original_owner_sha256': owner.OWNER_SHA,
                       'original_kit_files': {name: owner.identity(original / name) for name in owner.KIT_FILES},
                       'wrapper_helper': owner.identity(self.kit / 'owner_batch_with_body.py')}
        self.seal()

    def tearDown(self):
        self.temp.cleanup()

    def seal(self):
        owner.write_json(self.kit / 'owner-supplement.json', self.recipe)
        script = owner.POWER.replace('__RECIPE_SHA256__', owner.digest(self.kit / 'owner-supplement.json')).replace(
            '__HELPER_SHA256__', owner.digest(self.kit / 'owner_batch_with_body.py'))
        (self.kit / 'Run-Owner-Batch.ps1').write_bytes(script.encode('utf-8'))
        owner.write_json(self.kit / 'BATCH-MANIFEST.json', {'files': {
            p.relative_to(self.kit).as_posix(): owner.identity(p) for p in self.kit.rglob('*')
            if p.is_file() and p.name != 'BATCH-MANIFEST.json'}})

    def test_relocatable_outer_integrity_from_unrelated_directory(self):
        # Synthetic inner files test only the outer transport boundary.
        # Preparation separately uses the real frozen original kit verifier.
        previous = Path.cwd()
        import os
        os.chdir(self.root)
        try:
            self.assertEqual(owner.verify_outer(self.kit)['application'], self.recipe['application'])
        finally:
            os.chdir(previous)

    def test_resealed_unknown_body_observer_is_rejected(self):
        self.recipe['body_observer']['source'] = 'a' * 40; self.seal()
        with self.assertRaisesRegex(ValueError, 'observer'):
            owner.verify_outer(self.kit)

    def test_resealed_changed_original_deadline_is_rejected(self):
        self.recipe['body_observer']['original_fixture_timeout_seconds'] = 1201; self.seal()
        with self.assertRaisesRegex(ValueError, 'observer'):
            owner.verify_outer(self.kit)

    def test_resealed_reduced_original_population_is_rejected(self):
        self.recipe['original_route_count'] = 20; self.seal()
        with self.assertRaisesRegex(ValueError, 'population'):
            owner.verify_outer(self.kit)

    def test_resealed_physical_pass_claim_is_rejected(self):
        self.recipe['physical_acceptance'] = True; self.seal()
        with self.assertRaisesRegex(ValueError, 'scope'):
            owner.verify_outer(self.kit)

    def test_original_source_mismatch_is_rejected(self):
        self.recipe['application']['source'] = 'b' * 40; self.seal()
        with self.assertRaisesRegex(ValueError, 'source mismatch'):
            owner.verify_outer(self.kit)

    def test_changed_original_file_is_rejected(self):
        (self.kit / 'original21/Run-Owner-Batch.ps1').write_text('exit 0\n')
        with self.assertRaisesRegex(ValueError, 'changed'):
            owner.verify_outer(self.kit)

    def test_missing_original_file_is_rejected(self):
        (self.kit / 'original21/recovery_acquire.py').unlink()
        with self.assertRaisesRegex(ValueError, 'shape'):
            owner.verify_outer(self.kit)

    def test_extra_original_file_is_rejected(self):
        (self.kit / 'original21/shortcut.ps1').write_text('exit 0\n')
        with self.assertRaisesRegex(ValueError, 'shape'):
            owner.verify_outer(self.kit)

    def test_changed_outer_helper_is_rejected(self):
        (self.kit / 'owner_batch_with_body.py').write_text('raise SystemExit(0)\n')
        with self.assertRaisesRegex(ValueError, 'changed'):
            owner.verify_outer(self.kit)

    def test_resealed_noncanonical_launcher_is_rejected(self):
        path = self.kit / 'Run-Owner-Batch.ps1'; path.write_text('exit 0\n')
        manifest = owner.strict_json(self.kit / 'BATCH-MANIFEST.json')
        manifest['files'][path.name] = owner.identity(path)
        owner.write_json(self.kit / 'BATCH-MANIFEST.json', manifest)
        with self.assertRaisesRegex(ValueError, 'launcher changed'):
            owner.verify_outer(self.kit)

    def test_linked_original_directory_is_rejected(self):
        original = self.kit / 'original21'; saved = self.root / 'saved'
        original.rename(saved)
        try:
            original.symlink_to(saved, target_is_directory=True)
        except OSError:
            self.skipTest('Host cannot create a symlink; no link-rejection execution credit')
        with self.assertRaisesRegex(ValueError, 'shape'):
            owner.verify_outer(self.kit)

    def test_resealed_platform_translated_launcher_is_rejected(self):
        path = self.kit / 'Run-Owner-Batch.ps1'
        path.write_bytes(path.read_bytes().replace(b'\n', b'\r\n'))
        manifest = owner.strict_json(self.kit / 'BATCH-MANIFEST.json')
        manifest['files'][path.name] = owner.identity(path)
        owner.write_json(self.kit / 'BATCH-MANIFEST.json', manifest)
        with self.assertRaisesRegex(ValueError, 'launcher changed'):
            owner.verify_outer(self.kit)

    def test_duplicate_and_nonfinite_json_are_rejected(self):
        path = self.root / 'invalid.json'
        for raw in ('{"source":1,"source":2}', '{"sample":NaN}'):
            path.write_text(raw)
            with self.assertRaises(ValueError):
                owner.strict_json(path)

    def test_safe_return_paths_reject_escape_and_windows_drive(self):
        for path in ('../secret', '/absolute', 'C:/secret', 'a\\secret', 'a//secret', './secret'):
            with self.subTest(path=path), self.assertRaises(ValueError):
                owner.safe_relative(path)

    def test_original_return_hash_drift_is_rejected(self):
        work = self.root / 'work'; (work / 'results').mkdir(parents=True)
        evidence = work / 'completion004-results'; evidence.mkdir()
        path = work / 'results/original.log'; path.write_text('actual failure\n')
        owner.write_json(work / 'results/RETURN-MANIFEST.json', {'original.log': {'bytes': 1, 'sha256': '0' * 64}})
        with self.assertRaisesRegex(ValueError, 'Original return evidence changed'):
            owner.retain_return(work, evidence, self.kit)

    def test_raw_failure_and_body_receipts_retained_without_profile_payload(self):
        work = self.root / 'work'; (work / 'results').mkdir(parents=True)
        original = work / 'results/failed.log'; original.write_text('original failure remains\n')
        owner.write_json(work / 'results/RETURN-MANIFEST.json', {'failed.log': owner.identity(original)})
        evidence = work / 'completion004-results'; (evidence / 'body23/profiles').mkdir(parents=True)
        (evidence / 'body23/profiles/private-cache.txt').write_text('not a return artifact')
        (evidence / 'body23/raw.log').write_text('original23 adverse readback\n')
        owner.write_json(evidence / 'batch-results.json', {'original21': {'returncode': 1}, 'physical_acceptance': False})
        result = owner.retain_return(work, evidence, self.kit)
        with zipfile.ZipFile(result['archive']) as archive:
            self.assertIn('results/failed.log', archive.namelist())
            self.assertIn('completion004-results/body23/raw.log', archive.namelist())
            self.assertFalse(any('/profiles/' in name for name in archive.namelist()))
            manifest = json.loads(archive.read('COMPLETION004-RETURN-MANIFEST.json'))
            for name, value in manifest['files'].items():
                data = archive.read(name)
                self.assertEqual(value, {'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})

    def test_early_original_failure_retains_partial_logs_and_dependency_custody(self):
        work = self.root / 'work'; (work / 'results').mkdir(parents=True)
        evidence = work / 'completion004-results'; evidence.mkdir()
        (work / 'results/partial.log').write_text('source changed; original batch incomplete\n')
        (work / 'acquisition').mkdir(); (work / 'acquisition/provider.json').write_text('{"verified":true}\n')
        (work / 'results-source-dependencies').mkdir()
        (work / 'results-source-dependencies/history.log').write_text('historical objects acquired\n')
        (evidence / 'original21-supervisor.log').write_text('original PowerShell refusal\n')
        result = owner.retain_return(work, evidence, self.kit)
        self.assertFalse((work / 'results/RETURN-MANIFEST.json').exists())
        with zipfile.ZipFile(result['archive']) as archive:
            for name in ('results/partial.log', 'acquisition/provider.json',
                         'results-source-dependencies/history.log', 'completion004-results/original21-supervisor.log'):
                self.assertIn(name, archive.namelist())
            partial = json.loads(archive.read('completion004-results/partial-original-return-inventory.json'))
            self.assertFalse(partial['original_manifest_present'])
            self.assertFalse(partial['original_batch_complete'])

    def test_changed_frozen_original_partial_reader_is_rejected(self):
        (self.kit / 'original-owner-batch.py').write_text('def return_manifest(output): return {}\n')
        with self.assertRaisesRegex(ValueError, 'Frozen original return inventory changed'):
            owner.original_return_inventory(self.kit, self.root)

    def test_wrong_source_body_receipt_is_rejected_before_reader(self):
        output = self.root / 'body'; output.mkdir()
        owner.write_json(output / 'original-body-controls.json', {'source': {'commit': 'a' * 40, 'tree': '2' * 40}})
        with mock.patch.object(owner, 'git', side_effect=[('1' * 40).encode()]), self.assertRaisesRegex(ValueError, 'source/observer'):
            owner.original_body_readback(self.root, output)

    def test_body_non_natural_completion_is_rejected_before_reader(self):
        output = self.root / 'body'; output.mkdir()
        owner.write_json(output / 'original-body-controls.json', {'source': {'commit': '1' * 40, 'tree': '2' * 40},
            'observer': {'source': owner.BODY_SOURCE, 'sha256': owner.BODY_SHA}, 'status': 'passed',
            'cases': [{'failed': False, 'process': {'natural_completion': True}},
                      {'failed': False, 'process': {'natural_completion': False}}]})
        with mock.patch.object(owner, 'git', side_effect=[('1' * 40).encode(), ('2' * 40).encode()]), self.assertRaisesRegex(ValueError, 'naturally complete'):
            owner.original_body_readback(self.root, output)

    def test_resealed_body_shader_and_variant_hashes_must_match_actual_source(self):
        output = self.root / 'body'; output.mkdir()
        palette = self.root / 'godot/shaders/material_palette.gdshader'
        palette.parent.mkdir(parents=True); palette.write_bytes(b'actual final palette\n')
        record = {'source': {'commit': '1' * 40, 'tree': '2' * 40},
            'observer': {'source': owner.BODY_SOURCE, 'sha256': owner.BODY_SHA}, 'status': 'passed',
            'cases': [{'failed': False, 'process': {'natural_completion': True}} for _ in range(2)],
            'shader_sha256': owner.digest(palette),
            'variant_sha256': hashlib.sha256(b'#define CYBER_BOUNDED_CROSSFADE\n' + palette.read_bytes()).hexdigest()}
        for field in ('shader_sha256', 'variant_sha256'):
            with self.subTest(field=field):
                altered = dict(record); altered[field] = '0' * 64
                owner.write_json(output / 'original-body-controls.json', altered)
                with mock.patch.object(owner, 'git', side_effect=[('1' * 40).encode(), ('2' * 40).encode()]), \
                        self.assertRaisesRegex(ValueError, 'actual final palette'):
                    owner.original_body_readback(self.root, output)


if __name__ == '__main__':
    unittest.main()
