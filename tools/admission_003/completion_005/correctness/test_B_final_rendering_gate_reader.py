#!/usr/bin/env python3
"""Adverse readback controls using authentic B logs; no application execution."""
import copy
import importlib.util
import json
from pathlib import Path
import unittest
import zipfile

ROOT=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('B_gate_reader',ROOT/'replay_B_final_rendering_gates.py')
reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
RESULTS=[]

def log(aid,needle):
    with zipfile.ZipFile(reader.archive_path(aid)) as z:
        names=[name for name in z.namelist() if name.endswith('/'+needle+'.log')]
        # Choose the complete population rather than its separate smoke process.
        names=[name for name in names if '-smoke/' not in name]
        if len(names)!=1:raise ValueError('Original log population differs')
        return z.read(names[0]).decode('utf-8')

def change(raw,prefix,mutate):
    out=[];changed=False
    for line in raw.splitlines():
        if line.startswith(prefix) and not changed:
            row=json.loads(line[len(prefix):]);mutate(row);line=prefix+json.dumps(row);changed=True
        out.append(line)
    if not changed:raise ValueError('Original mutation target missing')
    return '\n'.join(out)+'\n'

class LogDirectory:
    def __init__(self,raw):self.raw=raw
    def __truediv__(self,_):return self
    def read_text(self,**_):return self.raw

class OriginalReadbackAdversaries(unittest.TestCase):
    def rejected(self,name,call):
        try:value=call()
        except (ValueError,RuntimeError,KeyError,TypeError):value=False
        self.assertFalse(value,name);RESULTS.append({'control':name,'rejected':True})

    def test_original_marker_population(self):
        raw=log(16348126975,'probe_foundation_palette_sampling')
        with zipfile.ZipFile(reader.archive_path(16348126975)) as z:d=json.loads(z.read('diagnostics.json'))
        validate=lambda text:reader.presentation.sampling_complete(LogDirectory(text),False,
            d['standalone_inputs']['shaders/material_palette.gdshader'],d['candidate_bounded_sha256'],
            d['frozen_shaders']['P3_palette']['bounded_sha256'])
        self.assertTrue(validate(raw))
        marker='FOUNDATION_PALETTE_SAMPLING '
        footer=next(line for line in raw.splitlines() if line.startswith(marker))
        self.rejected('missing original sampling completion marker',lambda:validate('\n'.join(line for line in raw.splitlines() if not line.startswith(marker))))
        self.rejected('duplicated original sampling completion marker',lambda:validate(raw+'\n'+footer+'\n'))
        self.rejected('wrong original shader source',lambda:validate(change(raw,marker,lambda r:r.update(candidate_sha256='0'*64))))
        self.rejected('one incorrect original raw sampling comparison',lambda:validate(change(raw,'FOUNDATION_PALETTE_SAMPLING_ROW ',lambda r:r.update(exact=False))))

    def test_native_domain_population_and_backend(self):
        raw=log(16348308433,'test_palette_material_domain_render')
        validate=lambda text:reader.native_domain_rows(text,'test_palette_material_domain_render')
        self.assertEqual(len(validate(raw)['rows']),59)
        self.rejected('native GL result falsely relabeled ANGLE',lambda:validate(change(raw,'PALETTE_MATERIAL_DOMAIN_RENDER_RESULT ',lambda r:r.update(driver='opengl3_angle'))))
        self.rejected('native GL exact row altered',lambda:validate(change(raw,'PALETTE_MATERIAL_DOMAIN_RENDER_ROW ',lambda r:r.update(exact=False))))
        self.rejected('native GL adverse control lost',lambda:validate(change(raw,'PALETTE_MATERIAL_DOMAIN_RENDER_ROW ',lambda r:r.update(adverse_control_differs=False))))
        rows=[line for line in raw.splitlines() if line.startswith('PALETTE_MATERIAL_DOMAIN_RENDER_ROW ')]
        self.rejected('native GL duplicate raw row',lambda:validate(raw+'\n'+rows[0]+'\n'))

    def test_original_strict_106_predicates(self):
        with zipfile.ZipFile(reader.archive_path(16348866238)) as z:
            d=json.loads(z.read('experiment.json'));c=d['cases'][2]
            raw=z.read(c['name']+'/'+c['process']['log']).decode('utf-8')
        validate=lambda text:reader.fullhistory.validate(text,d['inputs'],False,False,False,d['expected_variant_sha256'])
        self.assertEqual(len(validate(raw)['rows']),48)
        row_prefix='FOUNDATION_FULL_HISTORY_ROW '
        first=next(line for line in raw.splitlines() if line.startswith(row_prefix))
        self.rejected('strict full-history raw row removed',lambda:validate('\n'.join(line for line in raw.splitlines() if line!=first)))
        self.rejected('strict full-history original numeric bound exceeded',lambda:validate(change(raw,row_prefix,lambda r:r['first_draw'].update(max_rgba8_code_delta=2))))
        self.rejected('strict full-history original adverse control lost',lambda:validate(change(raw,row_prefix,lambda r:r.update(adverse_control_differs=False))))

    def test_original_process_completion(self):
        with zipfile.ZipFile(reader.archive_path(16348126975)) as z:
            d=json.loads(z.read('diagnostics.json'));c=d['cases'][-1];pr=c['receipt'];raw=z.read(c['directory']+'/'+pr['log'])
        reader.process(pr,raw)
        for key,value,label in [('natural_completion',False,'premature/forced process termination'),
                                ('returncode',1,'nonzero original process exit'),
                                ('status','skipped','registered skip mistaken for pass')]:
            mutated=copy.deepcopy(pr);mutated[key]=value
            self.rejected(label,lambda m=mutated:reader.process(m,raw))
        self.rejected('raw process log corruption',lambda:reader.process(pr,raw+b'changed'))

if __name__=='__main__':
    suite=unittest.defaultTestLoader.loadTestsFromTestCase(OriginalReadbackAdversaries)
    result=unittest.TextTestRunner(verbosity=2).run(suite)
    receipt={'schema':'cybersand.completion005.B-rendering-crosswalk-reader-adversaries.v1',
        'passed':result.wasSuccessful(),'tests':result.testsRun,'adverse_controls':RESULTS,
        'reader_sha256':reader.sha(ROOT/'replay_B_final_rendering_gates.py'),
        'test_sha256':reader.sha(Path(__file__)),'application_execution':False}
    (ROOT/'B-final-numerical/reader-adverse-controls.json').write_text(json.dumps(receipt,sort_keys=True,indent=2)+'\n')
    raise SystemExit(0 if result.wasSuccessful() else 1)
