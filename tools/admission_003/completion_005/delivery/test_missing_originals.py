import copy,unittest
import prepare_missing_originals as p
class ProviderControls(unittest.TestCase):
    def fixture(self):
        run={'id':p.RUN,'run_attempt':p.ATTEMPT,'head_sha':p.SOURCE,'head_branch':p.APPLICATION_BRANCH,
            'event':'workflow_dispatch','path':'.github/workflows/cumulative-foundation-001.yml','status':'in_progress','conclusion':None}
        job={'id':p.JOB,'run_id':p.RUN,'run_attempt':1,'name':'windows x86_64','status':'completed','conclusion':'success'}
        artifacts={k:{'id':v['id'],'name':v['name'],'size_in_bytes':v['bytes'],'digest':'sha256:'+v['sha256'],
            'expired':False,'workflow_run':{'id':p.RUN,'head_sha':p.SOURCE}} for k,v in p.ARTIFACTS.items()}
        return [run,copy.deepcopy(run),job,artifacts]
    def test_actual_producer_while_original_campaign_remains_partial(self):
        self.assertEqual(p.validate_provider(*self.fixture())['job']['id'],p.JOB)
    def test_wrong_original_run_identity(self):
        for index in (0,1):
            for key,value in [('id',1),('run_attempt',2),('head_sha',p.BASE),('head_branch','main'),('event','push'),('path','wrong.yml')]:
                rows=self.fixture();rows[index][key]=value
                with self.assertRaises(ValueError):p.validate_provider(*rows)
    def test_wrong_incomplete_or_failed_producer(self):
        for key,value in [('id',1),('run_id',1),('run_attempt',2),('name','foreign'),('status','in_progress'),('conclusion','failure')]:
            rows=self.fixture();rows[2][key]=value
            with self.assertRaises(ValueError):p.validate_provider(*rows)
    def test_artifact_identity_rejections(self):
        for kind in p.ARTIFACTS:
            for key,value in [('id',1),('name','foreign'),('size_in_bytes',1),('digest','sha256:'+'0'*64),('expired',True),('workflow_run',{'id':p.RUN,'head_sha':p.BASE})]:
                rows=self.fixture();rows[3][kind][key]=value
                with self.assertRaises(ValueError):p.validate_provider(*rows)
    def test_missing_and_extra_original_artifacts(self):
        rows=self.fixture();del rows[3]['native']
        with self.assertRaises(ValueError):p.validate_provider(*rows)
        rows=self.fixture();rows[3]['foreign']=rows[3]['native']
        with self.assertRaises(ValueError):p.validate_provider(*rows)
    def test_metadata_redirect_never_forwards_authorization(self):
        with self.assertRaises(ValueError):p.NoRedirect().redirect_request(None,None,None,None,None,None)
if __name__=='__main__':unittest.main()
