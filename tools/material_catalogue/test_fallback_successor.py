"""Retained #823 fallback literals preserve the frozen132-row prefix; no physics claim."""
from __future__ import annotations
import copy
import json
from pathlib import Path
import tempfile
import unittest
import check_native_parity as parity

# Keep this 167-row fixture exact after later append-only catalogue missions.
# Current MEGAFLORA source has its own independent fixture and assertions.
RETAINED_SOURCE = "f0b331c7a04dcf0cb62b1583ffb54f3e61e5f0e4"

class FallbackSuccessorFacts(unittest.TestCase):
    def setUp(self):
        temporary=tempfile.TemporaryDirectory(prefix='fallback-successor-')
        self.addCleanup(temporary.cleanup)
        self.root=Path(temporary.name)
        for name in ('cell_world.gd','interaction_policy.gd','material_appearance_lut.gd'):
            relative=Path('godot/scripts')/name
            destination=self.root/relative
            destination.parent.mkdir(parents=True,exist_ok=True)
            destination.write_bytes(parity.compatibility._retained_file(parity.ROOT,RETAINED_SOURCE,relative.as_posix()))
        self.native=json.loads(parity.compatibility._retained_file(
            parity.ROOT,RETAINED_SOURCE,'materials/catalogue/catalogue.json'))['native']
        self.lock=parity.compatibility.read_lock(parity.ROOT/parity.compatibility.LOCK)

    def replace(self,name,before,after):
        path=self.root/'godot/scripts'/name
        source=path.read_text()
        self.assertIn(before,source)
        path.write_text(source.replace(before,after,1))

    def check(self):
        return parity._fallback(self.native,self.lock,self.root)

    def test_current167_rows_keep_old132_prefix_and_explicit_caps(self):
        result=self.check()
        self.assertEqual(result['retained_fallback_prefix_rows_equal'],132)
        self.assertEqual(result['palette_rgba8_rows_equal'],167)
        self.assertEqual(result['valid_identity_id_set_equal'],166)
        self.assertEqual(result['hard_surface_ids_equal'],118)
        self.assertEqual(result['granular_support_ids_equal'],13)
        self.assertEqual(result['retained_slush_density'],{'native':1080,'fallback':1100})
        self.assertFalse(result['godot_executed'])

    def test_inherited_granular_omission_is_detected(self):
        self.replace('interaction_policy.gd',', 134, 138, 139, 140:',':')
        with self.assertRaisesRegex(parity.ParityError,'fallback/granular-support'):
            self.check()

    def test_new_hard_surface_omission_is_detected(self):
        self.replace('cell_world.gd',', WICK_FIBRE, MEMORY_MESH, NUTRIENT_VEIN:',':')
        with self.assertRaisesRegex(parity.ParityError,'fallback/hard-surface'):
            self.check()

    def test_new_hard_solid_cannot_silently_gain_granular_flag(self):
        self.replace('interaction_policy.gd',', 134, 138, 139, 140:',', 134, 138, 139, 140, 162:')
        with self.assertRaisesRegex(parity.ParityError,'fallback/granular-support'):
            self.check()

    def test_retained_prefix_cannot_be_refreshed_to_match_native_and_fallback_drift(self):
        self.replace('interaction_policy.gd','2, 13, 14,','13, 14,')
        self.native=copy.deepcopy(self.native)
        self.native['capabilities'][2]['granular_support']=False
        with self.assertRaisesRegex(parity.ParityError,'fallback/retained-granular_support_ids'):
            self.check()

    def test_unallocated_identity_and_unsupported_expressions_fail_closed(self):
        for name,before,after,message in (
                ('cell_world.gd','const LAST_MATERIAL: int = 166','const LAST_MATERIAL: int = 167','identities'),
                ('cell_world.gd','material_id <= LAST_BUILDING_MATERIAL:','material_id <= LAST_MATERIAL:','capability expression'),
                ('material_appearance_lut.gd','0x70CBE1EE,','Color.RED,','palette expression')):
            with self.subTest(source=name,change=after):
                self.replace(name,before,after)
                with self.assertRaisesRegex(parity.ParityError,message):
                    self.check()
                self.replace(name,after,before)

if __name__=='__main__':
    unittest.main()
