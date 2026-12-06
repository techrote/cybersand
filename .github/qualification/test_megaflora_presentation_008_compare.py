import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('presentation',Path(__file__).with_name('megaflora_presentation_008_compare.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class RefusalGuards(unittest.TestCase):
    def test_windows_environment_case_and_inherited_selectors(self):
        for key in ('SYSTEMROOT', 'SystemRoot'):
            with self.subTest(key=key), patch.dict(m.os.environ, {
                    key: 'C:/Windows', 'Path': 'compiler/bin',
                    'CyBeRsAnD_UNREGISTERED': '1', 'Megaflora_UNREGISTERED': '1'}, clear=True):
                value=m.clean_environment(Path('private-profile'),1)
                self.assertEqual(value['SYSTEMROOT'],'C:/Windows')
                self.assertNotIn('compiler/bin',value['PATH'])
                self.assertNotIn('CYBERSAND_UNREGISTERED',value)
                self.assertNotIn('MEGAFLORA_UNREGISTERED',value)
                self.assertEqual(value['CYBERSAND_WORKBENCH_EMPTY_EFFECTS'],'1')
        with patch.dict(m.os.environ,{},clear=True),self.assertRaisesRegex(ValueError,'system directory missing'):
            m.clean_environment(Path('private-profile'),1)
    def fixture(self):
        return {'ok':True,'native_backend':True,'display':'Windows','failures':[],
            'source_identity':{'source_sha':m.SOURCE,'native_sha256':m.NATIVE,'expected_native_sha256':m.NATIVE},
            'workbench_frame_observations':[{'scene':m.SCENE,'completed_window':True,
                'target_semantic_ticks':4096,'semantic_ticks':4097,'historical_deadline_seconds':1200,
                'elapsed_seconds':1325.284222,'historical_deadline_passed':False}],
            'frames':[{}],'comparison_frames':[{}],
            'landscapes':[{'authored_save_reopen':True,'ordinary_workbench':True,
                'ordinary_eraser_cut':{'after_material':0,'undo_restored_material':True},
                'post_reopen_evolution':{'requested_ticks':128,'first_tick':0,'last_tick':130,
                    'elapsed_seconds':42,'biological_population_changed':True}}]}
    def test_adverse_control_is_retained_not_relabelled(self):
        self.assertFalse(m.review_window(self.fixture())['historical_deadline_passed'])
        changed=self.fixture();changed['workbench_frame_observations'][0]['historical_deadline_passed']=True
        with self.assertRaisesRegex(ValueError,'outcome inconsistent'):m.review_window(changed)
    def test_source_headless_reopen_and_population_refusals(self):
        for name,value in [('display','headless'),('native_backend',False),('ok',False)]:
            changed=self.fixture();changed[name]=value
            with self.subTest(name=name),self.assertRaises(ValueError):m.review_window(changed)
        for field,value in [('target_semantic_ticks',1024),('semantic_ticks',4095),('historical_deadline_seconds',1800),('completed_window',False)]:
            changed=self.fixture();changed['workbench_frame_observations'][0][field]=value
            with self.subTest(field=field),self.assertRaises(ValueError):m.review_window(changed)
        changed=self.fixture();changed['source_identity']['native_sha256']='0'*64
        with self.assertRaises(ValueError):m.review_window(changed)
        changed=self.fixture();changed['landscapes'][0]['post_reopen_evolution']['biological_population_changed']=False
        with self.assertRaises(ValueError):m.review_window(changed)
    def test_headless_pixel_skip_cannot_pass(self):
        with tempfile.TemporaryDirectory() as tmp:
            log=Path(tmp)/'log';log.write_text('MATERIAL_PRESENTATION_RENDER: skipped (headless)')
            with self.assertRaisesRegex(ValueError,'actual-pixel'):m.review_pixels(log,tmp)
if __name__=='__main__':unittest.main()
