#!/usr/bin/env python3
"""Guard the bounded policy transformation of an already verified payload."""
import copy
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest

HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('policy',HERE/'megaflora_policy1_008_package.py')
policy=importlib.util.module_from_spec(spec);spec.loader.exec_module(policy)

class PolicyStaging(unittest.TestCase):
    def setUp(self):
        self.request=json.loads((HERE/'megaflora_policy1_008_request.json').read_text())
    def test_wrong_frozen_source_is_refused(self):
        with self.assertRaisesRegex(ValueError,'another frozen source'):
            policy.validate_request(self.request,'0'*40)
    def test_unregistered_selector_or_nonce_is_refused(self):
        for key in ('presentation_policy','request_nonce'):
            changed=copy.deepcopy(self.request);changed[key]='different'
            with self.assertRaisesRegex(ValueError,'Unregistered'):policy.validate_request(changed,policy.SOURCE)
    def test_prequalification_promotion_is_refused(self):
        changed=copy.deepcopy(self.request);changed['selection_status']='SELECTED'
        with self.assertRaisesRegex(ValueError,'before proof'):policy.validate_request(changed,policy.SOURCE)
    def test_policy_staging_preserves_native_and_every_application_byte(self):
        root=Path(os.environ.get('MEGAFLORA_PACKAGE_TEST_CHECKOUT', HERE.parents[1]))
        frozen_main=policy.base.git(root,'show',policy.SOURCE+':'+policy.MAIN)
        with tempfile.TemporaryDirectory() as tmp:
            out=Path(tmp);(out/policy.MAIN).parent.mkdir(parents=True);(out/policy.MAIN).write_bytes(frozen_main)
            (out/'owner.ps1').write_bytes((HERE/'megaflora_007_owner.ps1').read_bytes())
            (out/'READ-ME.md').write_text('Retained base description\n')
            (out/'native-runtime-sentinel.bin').write_bytes(b'immutable runtime and payload sentinel\x00\x01')
            manifest={'source_commit':policy.SOURCE,'files_sha256':policy.base.inventory(out),'schema':2}
            policy.base.write(out/policy.base.MANIFEST,manifest)
            changed=policy.apply_policy(out,self.request,policy.SOURCE,'1'*40,['CYBERSAND_WORKBENCH_EMPTY_EFFECTS'])
            self.assertEqual({name for name,value in manifest['files_sha256'].items() if changed['files_sha256'][name]!=value},{'owner.ps1','READ-ME.md'})
            self.assertEqual(changed['presentation_policy']['environment'],{'CYBERSAND_WORKBENCH_EMPTY_EFFECTS':'1'})
            self.assertFalse(changed['presentation_policy']['watchdogs_changed'])
            changed['presentation_policy']['environment']['CYBERSAND_WORKBENCH_FLIGHT_PACING']='1'
            with self.assertRaisesRegex(ValueError,'Unregistered environment'):policy.verify_policy(out,changed)

if __name__=='__main__':unittest.main()
