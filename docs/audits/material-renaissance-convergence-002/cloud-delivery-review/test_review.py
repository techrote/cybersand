import hashlib, io, os, stat, tempfile, unittest, warnings, zipfile
from pathlib import Path
from unittest import mock
import urllib.error
import review

def registration():
    return {"schema":"cybersand.material-convergence.cloud-delivery-review.v1",
        "source_commit":review.SOURCE,"source_tree":review.TREE,"run_id":review.RUN,"run_attempt":1,
        "runtime_publication":False,"physical_owner_acceptance":False,"findings_git_blob":"3"*40,
        "artifacts":{key:{"id":i+1,"bytes":100,"sha256":"1"*64} for i,key in enumerate(review.JOBS)}}

def producers(key, expected):
    identity,name,kind=review.JOBS[key]
    job={"id":identity,"name":name,"run_id":review.RUN,"head_sha":review.SOURCE,
         "run_attempt":1,"status":"completed","conclusion":"success"}
    artifact={"id":expected["id"],"name":f"megaflora-performance-001-{kind}-{review.SOURCE}-{review.RUN}-1",
        "size_in_bytes":expected["bytes"],"digest":"sha256:"+expected["sha256"],"expired":False,
        "workflow_run":{"id":review.RUN,"head_sha":review.SOURCE}}
    return artifact,job

class Response(io.BytesIO):
    status=200

class Tests(unittest.TestCase):
    def test_complete_source(self):
        review.validate_registration(registration())
        for key,expected in registration()["artifacts"].items():
            review.validate_producer(key,expected,*producers(key,expected))

    def test_registration_refusals(self):
        for field,wrong in (("source_commit","0"*40),("source_tree","0"*40),("run_id",123),
                ("run_attempt",2),("runtime_publication",True),("physical_owner_acceptance",True)):
            value=registration();value[field]=wrong
            with self.assertRaises(ValueError):review.validate_registration(value)
        for variant in ("missing","alias","large"):
            value=registration()
            if variant=="missing":value["artifacts"].pop("windows-legacy")
            if variant=="alias":value["artifacts"]["linux-app"]["id"]=value["artifacts"]["windows-app"]["id"]
            if variant=="large":value["artifacts"]["linux-app"]["bytes"]=512*1024*1024+1
            with self.assertRaises(ValueError):review.validate_registration(value)

    def test_partial_platform_scope_is_explicit_and_complete(self):
        value=registration();value["platforms"]=["linux"]
        value["artifacts"]={key:row for key,row in value["artifacts"].items() if key.startswith("linux-")}
        review.validate_registration(value)
        value["platforms"]=["linux","windows"]
        with self.assertRaises(ValueError):review.validate_registration(value)

    def test_producer_refusals(self):
        key="windows-app";expected=registration()["artifacts"][key]
        for field,wrong in (("id",123),("name","other"),("run_id",123),("head_sha","0"*40),
                ("run_attempt",2),("status","in_progress"),("conclusion","failure"),("conclusion","skipped")):
            artifact,job=producers(key,expected);job[field]=wrong
            with self.assertRaises(ValueError):review.validate_producer(key,expected,artifact,job)
        for field,wrong in (("id",123),("name","other"),("size_in_bytes",99),("digest","sha256:"+"2"*64),("expired",True)):
            artifact,job=producers(key,expected);artifact[field]=wrong
            with self.assertRaises(ValueError):review.validate_producer(key,expected,artifact,job)
        artifact,job=producers(key,expected);artifact["workflow_run"]["head_sha"]="0"*40
        with self.assertRaises(ValueError):review.validate_producer(key,expected,artifact,job)


    def test_unsafe_zip_refusal(self):
        for name in ("/absolute","../parent","a/../b","a\\b","C:drive","a/./b","a//b"):
            stream=io.BytesIO()
            with zipfile.ZipFile(stream,"w") as z:z.writestr(name,b"retained")
            with zipfile.ZipFile(io.BytesIO(stream.getvalue())) as z,self.assertRaises(ValueError):review.validate_members(z)
        for variant in ("duplicate","symlink"):
            stream=io.BytesIO()
            with warnings.catch_warnings(),zipfile.ZipFile(stream,"w") as z:
                warnings.simplefilter("ignore",UserWarning)
                if variant=="duplicate":
                    z.writestr("same",b"first");z.writestr("same",b"second")
                else:
                    info=zipfile.ZipInfo("link");info.create_system=3;info.external_attr=(stat.S_IFLNK|0o777)<<16
                    z.writestr(info,b"target")
            with zipfile.ZipFile(io.BytesIO(stream.getvalue())) as z,self.assertRaises(ValueError):review.validate_members(z)

    def download(self, delivered, expected, directory):
        opener=mock.Mock()
        opener.open.side_effect=urllib.error.HTTPError("https://api.github.com/example",302,"Found",
            {"Location":"https://objects.invalid/original"},None)
        def object_response(request,timeout):
            self.assertEqual(request.full_url,"https://objects.invalid/original")
            self.assertIsNone(request.get_header("Authorization"))
            return Response(delivered)
        with mock.patch.dict(os.environ,{"GITHUB_TOKEN":"test-token-only"}), \
             mock.patch.object(review.urllib.request,"build_opener",return_value=opener), \
             mock.patch.object(review.urllib.request,"urlopen",side_effect=object_response):
            result=review.download(expected,Path(directory)/"original.zip")
        self.assertEqual(opener.open.call_args.args[0].get_header("Authorization"),"Bearer test-token-only")
        return result

    def test_complete_download_without_cross_host_bearer(self):
        raw=b"complete immutable original"
        expected={"id":1,"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest()}
        with tempfile.TemporaryDirectory() as d:self.assertTrue(self.download(raw,expected,d)["full_original_zip_rehashed"])

    def test_download_byte_refusals(self):
        raw=b"complete immutable original"
        expected={"id":1,"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest()}
        for mutated in (raw[:-1],raw+b"x",b"x"+raw[1:]):
            with tempfile.TemporaryDirectory() as d,self.assertRaises(ValueError):self.download(mutated,expected,d)

    def test_safe_zip_inventory(self):
        raw=b'{"source":"frozen"}'
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);p=root/"original.zip"
            with zipfile.ZipFile(p,"w") as z:z.writestr("nested/receipt.json",raw)
            actual=review.extract_and_inventory(p,root/"fresh extraction")
            self.assertEqual(actual,[{"path":"nested/receipt.json","bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest()}])

if __name__=="__main__":unittest.main()
