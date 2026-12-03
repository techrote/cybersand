#!/usr/bin/env python3
"""Transport already authenticated artifact bytes in bounded read-only log groups."""
from __future__ import annotations
import argparse,base64,hashlib,io,json,math,os,urllib.error,urllib.request,zipfile
API="https://api.github.com/repos/techrote/cybersand"
RUN,JOB,ATTEMPT=47036032864,144012333225,1
SOURCE="e49ce51c4b9d9832c38f85677f91e5d8461f7bd6"
REVIEW={"id":15685523237,"bytes":19555992,"sha256":"0f61e749ad5524d49d7c6366e84748d91d8ebd58ecb09a1a8779046396fc5d3b"}
ORIGINAL={"id":15683693800,"bytes":9971663,"sha256":"9103f7d4ab16436d6d2edce06c6d42d07df0fb8ab922fa2d9ab8e799020b22fa"}
def require(value,message):
    if not value: raise ValueError(message)
def sha(data): return hashlib.sha256(data).hexdigest()
def blob(data): return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def api(path):
    request=urllib.request.Request(API+path,headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],
        "Accept":"application/vnd.github+json","X-GitHub-Api-Version":"2022-11-28"})
    with urllib.request.urlopen(request,timeout=60) as response: return json.load(response)
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl): return None
def download():
    request=urllib.request.Request(API+f"/actions/artifacts/{REVIEW['id']}/zip",
        headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],"Accept":"application/vnd.github+json"})
    try: response=urllib.request.build_opener(NoRedirect()).open(request,timeout=60)
    except urllib.error.HTTPError as error:
        require(error.code in (301,302,303,307,308),"Artifact redirect failed")
        location=error.headers.get("Location","");require(location.startswith("https://"),"Invalid redirect")
        response=urllib.request.urlopen(location,timeout=60)
    with response:
        data=response.read(REVIEW["bytes"]+1)
    require(len(data)==REVIEW["bytes"] and sha(data)==REVIEW["sha256"],"Review artifact differs")
    return data
def emit(marker,value): print(marker+" "+json.dumps(value,separators=(",",":")),flush=True)
def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument("--group",type=int,choices=range(5),required=True)
    group=parser.parse_args().group
    run=api(f"/actions/runs/{RUN}");job=api(f"/actions/jobs/{JOB}");artifact=api(f"/actions/artifacts/{REVIEW['id']}")
    require(run["head_sha"]==SOURCE and run["run_attempt"]==ATTEMPT
        and run["status"]=="completed" and run["conclusion"]=="success","Review run did not pass")
    require(job["run_id"]==RUN and job["run_attempt"]==ATTEMPT and job["head_sha"]==SOURCE
        and job["name"]=="independent-review" and job["status"]=="completed"
        and job["conclusion"]=="success","Review job differs")
    require(artifact["id"]==REVIEW["id"] and artifact["size_in_bytes"]==REVIEW["bytes"]
        and artifact["digest"]=="sha256:"+REVIEW["sha256"] and artifact["expired"] is False
        and artifact["workflow_run"]["id"]==RUN and artifact["workflow_run"]["head_sha"]==SOURCE,
        "Review artifact custody differs")
    with zipfile.ZipFile(io.BytesIO(download())) as archived:
        names=[item.filename for item in archived.infolist() if not item.is_dir()]
        require(len(names)==len(set(names)),"Duplicate review payload")
        original=archived.read("original.zip");report=json.loads(archived.read("independent-review.json"))
        inventory=json.loads(archived.read("inventory.json"));parts=json.loads(archived.read("archive-parts.json"))
        proof=archived.read("evidence.tar.gz")
    require(len(original)==ORIGINAL["bytes"] and sha(original)==ORIGINAL["sha256"],"Original ZIP differs")
    require(report["status"]=="passed" and report["review_source"]==SOURCE
        and report["review_run_id"]==str(RUN) and report["review_run_attempt"]==str(ATTEMPT)
        and report["original_artifact_inventory_status"]=="failed"
        and report["original_archive_complete"] is False,"Review scope differs")
    require(parts["original_artifact"]==ORIGINAL and parts["original_bytes_recompressed"] is False
        and len(parts["parts"])==2,"Original parts manifest differs")
    require(len(proof)==inventory["bytes"] and sha(proof)==inventory["sha256"]
        and blob(proof)==inventory["git_blob_sha1"],"Proof identity differs")
    if group==0:
        emit("MRC_NATIVE_SEAM_REVIEW_JSON",report);emit("MRC_NATIVE_SEAM_PARTS_JSON",parts)
        emit("MRC_NATIVE_SEAM_INVENTORY_JSON",inventory)
        for index,start in enumerate(range(0,len(proof),24576)):
            emit("MRC_NATIVE_SEAM_PROOF_CHUNK",{"index":index,"data":base64.b64encode(proof[start:start+24576]).decode()})
    else:
        number=(group-1)//2;half=(group-1)%2;part=parts["parts"][number]
        require(part["path"]==f"original.zip.part{number+1:02d}" and part["offset"]==number*5_000_000,
            "Unexpected part order")
        data=original[part["offset"]:part["offset"]+part["bytes"]]
        require(len(data)==part["bytes"] and sha(data)==part["sha256"]
            and blob(data)==part["git_blob_sha1"] and part["chunks"]==math.ceil(len(data)/24576),
            "Original part identity differs")
        for index in range(half*102,min((half+1)*102,part["chunks"])):
            chunk=data[index*24576:(index+1)*24576]
            emit("MRC_NATIVE_SEAM_RAW_CHUNK",{"part":part["path"],"index":index,"data":base64.b64encode(chunk).decode()})
    emit("MRC_NATIVE_SEAM_EXPORT_JSON",{"schema":"cybersand.material-native-seam.bounded-export.v1",
        "status":"passed","group":group,"review_source":SOURCE,"review_run":RUN,"review_job":JOB,
        "review_artifact":REVIEW,"original_artifact":ORIGINAL,
        "export_source":os.environ["GITHUB_SHA"],"export_run":os.environ["GITHUB_RUN_ID"],
        "export_attempt":os.environ["GITHUB_RUN_ATTEMPT"],"native_execution_repeated":False,
        "scope":"Transport only; original strict inventory failure and reconstructed replay pass remain separate."})
if __name__=="__main__": main()
