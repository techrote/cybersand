"""Sealed diagnostic requests preserve exact application/workload boundaries."""
import copy,json,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
import run_mixed_pause_diagnostic as diagnostic

class RequestTests(unittest.TestCase):
    def test_fixed_application_workload_and_three_run_limit(self):
        driver=diagnostic.git('rev-parse','HEAD')
        record=diagnostic.request_record(driver,1)
        def git(*args):
            if args[:2]==('rev-parse','HEAD^'):return driver
            if args[:2]==('diff','--name-only'):return diagnostic.REQUEST
            if args[0]=='status':return ''
            raise AssertionError(args)
        for key,value in [('good',None),('application_commit','b'*40),('native_sha256','c'*64),('workers',1),('replicate',4),('duration_usec',60000000),('original_workload_sha256','d'*64)]:
            item=copy.deepcopy(record)
            if key!='good':item[key]=value
            with tempfile.TemporaryDirectory() as directory:
                root=Path(directory);(root/diagnostic.REQUEST).parent.mkdir(parents=True)
                (root/diagnostic.REQUEST).write_text(json.dumps(item))
                with patch.object(diagnostic,'ROOT',root),patch.object(diagnostic,'git',side_effect=git),patch.object(diagnostic,'request_record',side_effect=lambda driver,replicate:dict(record,driver_commit=driver,replicate=replicate)):
                    if key=='good':self.assertEqual(diagnostic.preflight(),record)
                    else:
                        with self.subTest(key=key),self.assertRaises(ValueError):diagnostic.preflight()
    def test_source_seal_refuses_uncommitted_line_endings(self):
        import hashlib
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);source=root/'observer.gd'
            with patch.object(diagnostic,'ROOT',root),patch.object(diagnostic.subprocess,'check_output',return_value=b'extends SceneTree\n'):
                source.write_bytes(b'extends SceneTree\r\n')
                with self.assertRaisesRegex(ValueError,'committed LF bytes'):
                    diagnostic.committed_digest('a'*40,'observer.gd')
                source.write_bytes(b'extends SceneTree\n')
                self.assertEqual(diagnostic.committed_digest('a'*40,'observer.gd'),hashlib.sha256(b'extends SceneTree\n').hexdigest())
if __name__=='__main__':unittest.main()
