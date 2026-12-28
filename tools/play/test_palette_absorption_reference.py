#!/usr/bin/env python3
"""Adverse controls for the additional absorption reference and legacy custody."""
from __future__ import annotations

import hashlib
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import numpy as np

import palette_absorption_reference as reference
import palette_qualification_contract as contract


class ReferenceSource(unittest.TestCase):
    def original(self):
        return subprocess.check_output(['git', 'show', contract.BASELINE + ':' + contract.PALETTE], cwd=contract.ROOT)

    def test_original_and_independently_emitted_reference_are_both_sealed(self):
        original = self.original()
        generated = reference.reference_source(original)
        self.assertEqual(hashlib.sha256(original).hexdigest(), contract.BASELINE_SHADER)
        self.assertEqual(hashlib.sha256(generated).hexdigest(), reference.ABSORPTION_REFERENCE_SHA256)
        prior = reference.pre_district_source(original)
        self.assertEqual(hashlib.sha256(prior).hexdigest(), reference.PRE_DISTRICT_REFERENCE_SHA256)
        self.assertEqual(generated.count(b'admission_district_reference('), 2)
        self.assertNotEqual(original, generated)
        self.assertEqual(generated.count(b'admission_absorption_reference('), 2)
        self.assertEqual((generated.count(b'apply_burn(colour, id, '), generated.count(b'apply_burn(colour, material_id, ')), (16, 4))
        self.assertNotIn(b'apply_burn(colour, pixel', generated)
        self.assertEqual(generated.count(b'admission_stone_reference('), 2)

    def test_unknown_or_candidate_source_cannot_choose_the_reference(self):
        for changed in (self.original() + b'\n', (contract.ROOT / contract.PALETTE).read_bytes()):
            with self.assertRaisesRegex(ValueError, 'exact unchanged historical'):
                reference.reference_source(changed)

    def test_current_vapour_early_return_keeps_its_independent_original_body_seal(self):
        code = (contract.ROOT / contract.PALETTE).read_text()
        start = code.index('vec4 apply_vapour_trail(')
        first = code.index('{', start)
        depth, end = 1, first + 1
        while depth:
            if code[end] == '{': depth += 1
            elif code[end] == '}': depth -= 1
            end += 1
        self.assertEqual(hashlib.sha256(code[start:end].encode()).hexdigest(),
                         '043f93e97053786248192a08679c5aef10637980ac0368d4d61afcac645a18ff')
        self.assertEqual(code.count('apply_vapour_trail('), 3)


class OriginalRawDelta(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.left = Path(self.temp.name) / 'historical'; self.left.mkdir()
        self.right = Path(self.temp.name) / 'candidate'; self.right.mkdir()
        self.pixels = np.zeros((360, 640, 4), dtype='u1')
        (self.left / 'frame.raw').write_bytes(self.pixels.tobytes())
        for material_id in reference.MATERIALS:
            self.pixels[material_id // 16 * 40 + 4, material_id % 16 * 40 + 4, 0] = 1
        self.write()
        frame = {'index': 0, 'raw_filename': 'frame.raw', 'raw_format': 5}
        self.records = {self.left: {'shader_sha256': reference.BASELINE_SHA256, 'frames': [frame]},
                        self.right: {'shader_sha256': reference.CANDIDATE_SHA256, 'frames': [frame]}}
        mocked = patch('compare_pace003_palette_atlas.load', side_effect=lambda path: self.records[path])
        mocked.start(); self.addCleanup(mocked.stop)

    def write(self):
        (self.right / 'frame.raw').write_bytes(self.pixels.tobytes())

    def test_every_registered_delta_material_is_required(self):
        self.assertEqual(reference.verify_historical_delta(self.left, self.right)['material_ids'],
                         [2, 7, 8, 13, 14, 26, 29, 46, 47, *range(81, 98)])
        self.pixels[4, 2 * 40 + 4, 0] = 0; self.write()
        with self.assertRaisesRegex(ValueError, 'every absorbing, burning and broken material'):
            reference.verify_historical_delta(self.left, self.right)

    def test_one_changed_raw_byte_outside_delta_is_rejected(self):
        self.pixels[4, 40 + 4, 0] = 1; self.write()
        with self.assertRaisesRegex(ValueError, 'escaped admitted'):
            reference.verify_historical_delta(self.left, self.right)

    def test_reaction_candidate_uses_the_same_raw_delta_contract(self):
        self.records[self.right]['shader_sha256'] = reference.REACTION_CANDIDATE_SHA256
        self.assertEqual(reference.verify_historical_delta(self.left, self.right)['material_ids'],
                         list(reference.MATERIALS))
        self.pixels[4, 40 + 4, 0] = 1
        self.write()
        with self.assertRaisesRegex(ValueError, 'escaped admitted'):
            reference.verify_historical_delta(self.left, self.right)

    def test_unknown_source_cannot_claim_the_registered_delta(self):
        self.records[self.right]['shader_sha256'] = 'f' * 64
        with self.assertRaisesRegex(ValueError, 'shader identity'):
            reference.verify_historical_delta(self.left, self.right)

    def test_untinted_candidate_and_failed_reference_cannot_pass(self):
        controls = [(True, True), (False, False)]
        for historical_passed, expected_passed in controls:
            with patch('compare_pace003_palette_atlas.compare', side_effect=[
                {'passed': historical_passed}, {'passed': expected_passed}]), patch(
                'compare_pace003_palette_atlas.load', return_value={'shader_sha256': reference.ABSORPTION_REFERENCE_SHA256}):
                with self.assertRaisesRegex(ValueError, 'exact complete pixels'):
                    reference.compare(self.left, Path('reference'), self.right)


if __name__ == '__main__':
    unittest.main()
