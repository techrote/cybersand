#!/usr/bin/env python3
"""Exact observer controls; synthetic fixtures are never execution proof."""
import copy, hashlib, importlib.util, json, os, subprocess, sys, tempfile, unittest
from pathlib import Path
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
HOOK=HERE/'megaflora_delivery_008_sitecustomize.py'
spec=importlib.util.spec_from_file_location('observer_under_test',HOOK)
subject=importlib.util.module_from_spec(spec);spec.loader.exec_module(subject)

class PrivateInterpreterContract(unittest.TestCase):
    def probe(self,name='audition_contract',changed=False):
        with tempfile.TemporaryDirectory(prefix='megaflora008-observer-') as temporary:
            path=Path(temporary);(path/'sitecustomize.py').write_bytes(HOOK.read_bytes())
            contract=path/subject.CONTRACT_PATH;contract.parent.mkdir(parents=True)
            frozen_root=Path(os.environ.get('MEGAFLORA_FROZEN_CONTRACT_CHECKOUT',str(ROOT)))
            original=subprocess.check_output(['git','-C',str(frozen_root),'show',
                '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11:'+subject.CONTRACT_PATH])
            self.assertEqual(hashlib.sha256(original).hexdigest(),subject.CONTRACT_SHA256)
            contract.write_bytes(original+(b'\n# changed\n' if changed else b''));before=contract.read_bytes()
            code=('import importlib.util,json;'+f's=importlib.util.spec_from_file_location({name!r},{str(contract)!r});'+
                  'm=importlib.util.module_from_spec(s);s.loader.exec_module(m);print(json.dumps(list(m.AUDITION_SCENES)))')
            result=subprocess.run([sys.executable,'-B','-c',code],env=dict(os.environ,PYTHONPATH=str(path),PYTHONDONTWRITEBYTECODE='1'),capture_output=True,text=True)
            self.assertEqual(contract.read_bytes(),before,'Frozen contract must never be rewritten')
            return result
    def test_both_original_packager_and_private_publication_imports_receive_exact48(self):
        for name in subject.OBSERVER_MODULES:
            with self.subTest(name=name):
                r=self.probe(name);self.assertEqual(r.returncode,0,r.stderr);self.assertEqual(json.loads(r.stdout),list(subject.EXTENDED))
        self.assertEqual(len(set(subject.EXTENDED)),41)
    def test_historical_fixture_and_unregistered_alias_keep_original_tuple(self):
        for name in ('unrelated_observer','material_renaissance_002.audition_contract'):
            with self.subTest(name=name):
                r=self.probe(name);self.assertEqual(r.returncode,0,r.stderr);self.assertEqual(json.loads(r.stdout),list(subject.ORIGINAL))
    def test_changed_original_file_refuses(self):
        r=self.probe(changed=True);self.assertNotEqual(r.returncode,0);self.assertIn('refused a changed original audition contract',r.stderr)

sys.path[:0]=[str(ROOT/'tools/ci'),str(ROOT/'tools')]
fs=importlib.util.spec_from_file_location('retained_audition_fixtures',ROOT/'tools/ci/test_material_audition_evidence.py')
fixtures=importlib.util.module_from_spec(fs);fs.loader.exec_module(fixtures)

class RetainedPredicateContract(unittest.TestCase):
    def setUp(self):
        self.fixture=fixtures.EvidenceTests();self.fixture.setUp()
        self.directory,self.candidate,self.report=self.fixture.evidence_fixture(subject.EXTENDED)
    def tearDown(self):self.fixture.tearDown()
    def verify(self):return fixtures.package.verified_execution(self.directory,self.candidate,graphical=True,additional_frames=subject.EXTENDED)
    def test_all48_pass_the_unchanged_original_validator(self):self.assertEqual(self.verify(),self.report)
    def update(self,case):
        log=self.directory/'test_material_audition.log';log.write_text('MATERIAL_AUDITION_RESULT '+json.dumps(case['completion'])+'\n')
        case['log_sha256']=fixtures.subject.sha(log)
        fixtures.subject.write(self.directory/'test_material_audition.receipt.json',{k:v for k,v in case.items() if k!='name'})
        fixtures.subject.write(self.directory/'frames/native-readback.json',case['completion']);self.fixture.refresh_inventory(self.directory,self.report)
    def test_every_original_and_living_frame_remains_mandatory(self):
        case=next(c for c in self.report['cases'] if c['name']=='test_material_audition');original=copy.deepcopy(case['completion'])
        for omitted in ('current-scene-density',subject.ORIGINAL[-1],subject.LIVING[-1]):
            with self.subTest(omitted=omitted):
                case['completion']=copy.deepcopy(original);case['completion']['frames']=[r for r in original['frames'] if r['name']!=omitted];self.update(case)
                with self.assertRaisesRegex(ValueError,'framebuffer evidence is incomplete'):self.verify()
    def test_duplicate_or_unregistered_additional_frame_refuses(self):
        case=next(c for c in self.report['cases'] if c['name']=='test_material_audition');original=copy.deepcopy(case['completion'])
        for name in (subject.LIVING[-1],'unregistered-scene'):
            with self.subTest(name=name):
                case['completion']=copy.deepcopy(original);case['completion']['frames'].append(dict(original['frames'][-1],name=name));self.update(case)
                with self.assertRaisesRegex(ValueError,'framebuffer evidence is incomplete'):self.verify()
    def test_changed_pixels_still_refuse(self):
        (self.directory/'frames'/(subject.LIVING[0]+'.png')).write_bytes(b'changed pixels')
        with self.assertRaisesRegex(ValueError,'Original Windows evidence changed'):self.verify()

if __name__=='__main__':unittest.main()
