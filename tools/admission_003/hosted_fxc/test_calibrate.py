"""Synthetic files and fake child handles only: no compiler/network/engine."""
import contextlib
import datetime as dt
import gzip
import io
import json
import os
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile
import calibrate as c


def inputs():
    hlsl = b'@@ PIXEL OUTPUT @@'+b' '* (205071-18)
    pixel = b'DXBC'+b'X'*(589072-4)
    expanded = bytearray(818942)
    expanded[17035:17035+205071] = hlsl
    expanded[227854:227854+589072] = pixel
    compressed = gzip.compress(expanded)
    compressed += b'\0'*(124961-len(compressed))
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, 'w', zipfile.ZIP_DEFLATED) as z:z.writestr(c.PREFIX+'synthetic.cache', compressed)
    archive = stream.getvalue()
    metadata = {'id': c.ARTIFACT, 'name': 'rapier-production-independent-archive-review-47787045760-1',
                'size_in_bytes': len(archive), 'digest': 'sha256:'+c.digest(archive),
                'workflow_run': {'id': c.PRODUCER, 'head_sha': c.SOURCE}}
    pins = dict(ARCHIVE_BYTES=len(archive), ARCHIVE_SHA=c.digest(archive), CACHE_SHA=c.digest(compressed),
                EXPANDED_SHA=c.digest(expanded), HLSL_SHA=c.digest(hlsl), PIXEL_SHA=c.digest(pixel))
    return metadata, archive, hlsl, pixel, pins


def trial(compiler, pixel):
    rows = [dict(event='compiler_configuration', module=compiler, flags1_pinned_angle_default=49152, flags2=0,
                 entry='main', target='ps_5_0', loop_flatten_macro='1', template_bytes=205071),
            dict(event='phase_end', phase='D3DCompile', hresult=0, wall_seconds=1.2,
                 own_user_seconds=1.1, own_kernel_seconds=0.01),
            dict(event='binary_result', bytes=len(pixel), actual_retained_dxbc_byte_equal=True)]
    return rows


class Tests(unittest.TestCase):
    def test_inert_default_and_missing_execution_parameters(self):
        with patch.object(c, 'execute', side_effect=AssertionError('No execution')), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(c.main([]), 0)
            with self.assertRaises(ValueError):c.main(['--execute'])

    def test_exact_payload_authentication_and_bounds(self):
        metadata, archive, hlsl, pixel, pins = inputs()
        with patch.multiple(c, **pins):
            actual_hlsl, actual_pixel, proof = c.authenticate(metadata, archive)
            self.assertEqual((actual_hlsl, actual_pixel), (hlsl, pixel));self.assertTrue(proof['zip_crc_checked'])
            with self.assertRaises(ValueError):c.authenticate(metadata, archive+b'changed')
            with patch.object(c, 'HLSL_SHA', '0'*64):
                with self.assertRaises(ValueError):c.authenticate(metadata, archive)

    def test_api_refusals_precede_any_zip_parse(self):
        metadata, archive, _h, _p, pins = inputs()
        for scope in ('source', 'run', 'id'):
            bad = json.loads(json.dumps(metadata))
            if scope=='source':bad['workflow_run']['head_sha']='0'*40
            elif scope=='run':bad['workflow_run']['id']+=1
            else:bad['id']+=1
            with patch.multiple(c, **pins), patch.object(c.zipfile, 'ZipFile', side_effect=AssertionError('No unauthenticated parse')):
                with self.assertRaises(ValueError):c.authenticate(bad, archive)

    def test_crc_failure_precedes_any_cache_payload_read(self):
        metadata,archive,_h,_p,pins=inputs()
        with patch.multiple(c,**pins),patch.object(c.zipfile,'ZipFile') as factory:
            bundle=factory.return_value.__enter__.return_value
            bundle.infolist.return_value=[SimpleNamespace(filename=c.PREFIX+'synthetic.cache',file_size=124961)]
            bundle.testzip.return_value='synthetic-corrupt-member'
            with self.assertRaisesRegex(ValueError,'CRC'):c.authenticate(metadata,archive)
            bundle.read.assert_not_called()

    def test_seven_profiles_unique_no_git_flags_or_auth_leak(self):
        with tempfile.TemporaryDirectory() as d:
            base = {'PATH':'retained','GIT_INDEX_FILE':'owner','CL':'override','GH_TOKEN':'secret'}
            a=c.clean_environment(base,Path(d)/'a');b=c.clean_environment(base,Path(d)/'b')
            self.assertEqual(len({a[k] for k in c.PROFILE_KEYS}),7)
            self.assertFalse({a[k] for k in c.PROFILE_KEYS}&{b[k] for k in c.PROFILE_KEYS})
            self.assertNotIn('GH_TOKEN',a);self.assertNotIn('GIT_INDEX_FILE',a);self.assertNotIn('CL',a)
            self.assertEqual(base['GH_TOKEN'],'secret')
            with self.assertRaises(ValueError):c.clean_environment(base,Path(d)/'a')

    def test_actual_path_flags_phase_and_byte_identity(self):
        pixel=b'DXBC'+b'x'*(589072-4);compiler=str(Path('system32/compiler.dll').absolute())
        with patch.object(c,'PIXEL_SHA',c.digest(pixel)):
            rows=trial(compiler,pixel)
            self.assertTrue(c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in rows),pixel,compiler)['byte_identity'])
            for change in ('module','flags','phase','hresult','nan','bytes'):
                altered=trial(compiler,pixel)
                if change=='module':altered[0]['module']='another.dll'
                elif change=='flags':altered[0]['flags1_pinned_angle_default']=0
                elif change=='phase':altered[1]['phase']='WARP'
                elif change=='hresult':altered[1]['hresult']=-1
                elif change=='nan':altered[1]['wall_seconds']=float('nan')
                else:altered[2]['actual_retained_dxbc_byte_equal']=False
                with self.assertRaises(ValueError):c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in altered),pixel,compiler)
            with self.assertRaises(ValueError):c.validate_trial(b'\n'.join(json.dumps(r).encode() for r in rows),pixel[:-1]+b'z',compiler)

    def test_two_children_literal_ceiling_and_identity_failure_stops(self):
        _m,_a,hlsl,pixel,pins=inputs()
        with tempfile.TemporaryDirectory() as d:
            public=Path(d);(public/'input.hlsl').write_bytes(hlsl);(public/'expected.dxbc').write_bytes(pixel)
            exe=public/'synthetic.exe';exe.write_bytes(b'not executable');compiler=str(public/'system32.dll');calls=[]
            def fake(command,*,timeout,output):
                calls.append((command,timeout));Path(command[4]).write_bytes(pixel)
                output.write_bytes(b'\n'.join(json.dumps(r).encode() for r in trial(compiler,pixel)))
            deadline=dt.datetime.now(dt.timezone.utc)+dt.timedelta(minutes=10)
            with patch.multiple(c,**{k:v for k,v in pins.items() if k in ('HLSL_SHA','PIXEL_SHA')}):
                results=[];c.compile_trials(SimpleNamespace(run=fake),exe,public,compiler,c.sha(exe),deadline,results)
                self.assertEqual(len(results),2);self.assertEqual([t for _,t in calls],[180,180])
                calls.clear()
                def fail(*args,**kw):calls.append(1);raise ValueError('Synthetic first-child failure')
                with self.assertRaises(ValueError):c.compile_trials(SimpleNamespace(run=fail),exe,public,compiler,c.sha(exe),deadline,[])
                self.assertEqual(len(calls),1)
                with self.assertRaises(ValueError):c.compile_trials(SimpleNamespace(run=fail),exe,public,compiler,c.sha(exe),dt.datetime.now(dt.timezone.utc)+dt.timedelta(seconds=300),[])

    def test_preserved_compile_body_and_no_device_entrypoint(self):
        code=(c.HERE/'probe.cpp').read_bytes()
        self.assertEqual(c.digest(code),c.PROBE_SHA)
        self.assertNotIn(b'D3D11CreateDevice',code);self.assertNotIn(b'int warp(',code)
        self.assertIn(b'D3DCOMPILE_OPTIMIZATION_LEVEL2',code)
        self.assertIn(b'ANGLE_ENABLE_LOOP_FLATTEN',code)

    def test_duplicate_and_nonfinite_json_are_refused(self):
        for raw in (b'{"a":1,"a":2}',b'{"a":NaN}'):
            with self.assertRaises(ValueError):c.decode(raw)


if __name__=='__main__':unittest.main()
