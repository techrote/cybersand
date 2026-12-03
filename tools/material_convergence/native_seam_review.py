#!/usr/bin/env python3
"""Read-only Wave/epoch evidence replay with one authenticated source-file reconstruction."""
from __future__ import annotations
import base64, datetime, gzip, hashlib, io, json, math, os, re, stat, tarfile, traceback
import urllib.error, urllib.request, zipfile
from pathlib import Path, PurePosixPath

REPO="techrote/cybersand"
API="https://api.github.com/repos/"+REPO
OBSERVER="d77682ff7637257ec698882c88e736927c86a1bf"
RUN,ATTEMPT,JOB=47032230410,1,143999617835
ARTIFACT={"id":15683693800,"bytes":9971663,"sha256":"9103f7d4ab16436d6d2edce06c6d42d07df0fb8ab922fa2d9ab8e799020b22fa"}
SOURCES={"material":"6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b","composition":"0900f6088d95d213681f99d895604fb66e18e87b"}
FIXTURES=["native/tests/test_wave_mask_extremes.cpp","native/tests/test_epoch_wrap.cpp"]
CORE=["native/src/world.cpp","native/src/material_rules.cpp","native/src/scheduler_geometry.cpp","native/src/settled_world_discovery.cpp"]
DEFINES=["CYBERSAND_EPOCH_CLEAR_VERIFY","CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE","CYBERSAND_VERIFY_ACTIVITY_SUMMARIES",
"CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE","CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE","CYBERSAND_NATIVE_WORK_PROFILE",
"CYBERSAND_PHYSICAL_HASH_ORACLE","CYBERSAND_VERIFY_RESIDENT_ORDER"]
FLAGS=["-std=c++20","-O2","-pthread"]+["-D"+x for x in DEFINES]
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/"build/material-native-seam-review"
REPORT={"schema":"cybersand.material-native-seam.reconstructed-review.v1","status":"incomplete",
"original_observer":OBSERVER,"original_run_id":RUN,"original_run_attempt":ATTEMPT,"original_job_id":JOB,
"original_artifact":ARTIFACT,"sources":SOURCES,"native_execution_repeated":False,"performance_qualification":False,
"actual_worker_participation_measured":False,"exact_wave_live_state_continuation_claim":False,"physical_owner_acceptance":False}
EXTRA={}

def require(ok,message):
    if not ok: raise RuntimeError(message)
def sha(data): return hashlib.sha256(data).hexdigest()
def git_blob(data): return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def encoded(value): return (json.dumps(value,sort_keys=True,indent=2)+"\n").encode()
def write(name,value):
    p=OUT/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(encoded(value))
def api(path):
    req=urllib.request.Request(API+path,headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],
    "Accept":"application/vnd.github+json","X-GitHub-Api-Version":"2022-11-28","User-Agent":"cybersand-native-seam-review"})
    with urllib.request.urlopen(req,timeout=60) as response: return json.load(response)
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl): return None
def download(path):
    req=urllib.request.Request(API+f"/actions/artifacts/{ARTIFACT['id']}/zip",
    headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],"Accept":"application/vnd.github+json"})
    try: response=urllib.request.build_opener(NoRedirect()).open(req,timeout=60)
    except urllib.error.HTTPError as error:
        require(error.code in (301,302,303,307,308),"Artifact redirect failed")
        location=error.headers.get("Location","");require(location.startswith("https://"),"Invalid artifact redirect")
        response=urllib.request.urlopen(location,timeout=60) # No repository token is forwarded.
    count=0;digest=hashlib.sha256()
    with response,path.open("xb") as target:
        while block:=response.read(1024*1024):
            count+=len(block);require(count<=ARTIFACT["bytes"],"Artifact exceeded original size")
            target.write(block);digest.update(block)
    require(count==ARTIFACT["bytes"] and digest.hexdigest()==ARTIFACT["sha256"],"Original archive identity differs")
def immutable_file(ref,path):
    value=api("/contents/"+path+"?ref="+ref)
    require(value.get("encoding")=="base64","Immutable Git file is incomplete")
    data=base64.b64decode(value["content"])
    require(git_blob(data)==value["sha"],"Immutable Git blob differs")
    return data,value["sha"]
def native_tree(ref):
    commit=api("/git/commits/"+ref);require(commit["sha"]==ref,"Commit differs")
    root=api("/git/trees/"+commit["tree"]["sha"]);require(root.get("truncated") is False,"Root tree truncated")
    matches=[x for x in root["tree"] if x["path"]=="native" and x["type"]=="tree"]
    require(len(matches)==1,"Native subtree missing")
    tree=api("/git/trees/"+matches[0]["sha"]+"?recursive=1")
    require(tree.get("truncated") is False,"Native tree truncated")
    entries={}
    for row in tree["tree"]:
        if row["type"]=="tree": continue
        require(row["type"]=="blob" and row["mode"] in ("100644","100755"),"Unexpected source object")
        entries["native/"+row["path"]]=row
    return commit["tree"]["sha"],matches[0]["sha"],entries
def trace(data,ticks,columns):
    require(data.endswith(b"\n"),"Trace final newline missing")
    lines=data.decode("ascii").splitlines();require(len(lines)==ticks,"Trace row count differs")
    for number,line in enumerate(lines,1):
        fields=line.split(" ")
        require(len(fields)==columns and fields[0]==str(number),"Trace sequence differs")
        require(all(re.fullmatch(r"[0-9a-f]{16}",x) for x in fields[1:]),"Trace hash syntax differs")
    return {"rows":ticks,"sha256":sha(data),"first":lines[0],"last":lines[-1]}
def process(row,name,argv,timeout,cwd,read):
    require(row["name"]==name and row["argv"]==argv,"Process command differs")
    require(row["cwd"]==str(cwd) and row["timeout_seconds"]==timeout,"Process scope differs")
    require(row.get("natural_exit") is True and type(row.get("returncode")) is int and row["returncode"]==0
    and row.get("termination_kind")=="exited" and row.get("signal_number") is None and not row.get("timed_out")
    and "exception" not in row,"Process was not a natural successful exit")
    elapsed=row.get("elapsed_wall_seconds_not_a_performance_measure")
    require(isinstance(elapsed,(int,float)) and math.isfinite(elapsed) and elapsed>=0,"Invalid diagnostic duration")
    streams=[]
    for label in ("stdout","stderr"):
        namepath="logs/"+name+"."+label;data=read(namepath)
        require(row[label]=={"path":namepath,"bytes":len(data),"sha256":sha(data)},"Process log identity differs")
        streams.append(data)
    return streams
def refusal(name,call,expected):
    try: call()
    except RuntimeError as error:
        require(expected in str(error),"Negative control failed for unrelated reason")
        return {"name":name,"status":"passed","refusal":str(error)}
    raise RuntimeError("Negative control accepted: "+name)

MISSING_WORKFLOW="observer/.github/workflows/material-native-seam-trace.yml"
MISSING_BLOB="8e2470e473934abffa8d7c89b053cfdf6d1cceba"
UPLOAD_FIX="d43d23257342ff3f7892448b62b74b11671fffff"
REFUSALS_EVIDENCE="9bee0d2d85d24f49fdf1097faefb59048f3445ef"

def reconstruction_difference(actual,inventory):
    difference={"missing":sorted(set(inventory)-actual),
                "unlisted":sorted(actual-set(inventory)-{"payload-inventory.json"})}
    require(difference=={"missing":[MISSING_WORKFLOW],"unlisted":[]},
            "Reconstruction is limited to the one authenticated hidden workflow")
    return difference

def reconstruct(original):
    directory=OUT/"separately-reconstructed-evidence"
    directory.mkdir(exist_ok=False)
    target=directory/"reconstructed.zip"
    with zipfile.ZipFile(original) as archived:
        infos={}
        for item in archived.infolist():
            path=PurePosixPath(item.filename)
            require(not path.is_absolute() and ".." not in path.parts and "\\" not in item.filename
            and ":" not in item.filename and not stat.S_ISLNK(item.external_attr>>16),"Unsafe original ZIP member")
            if item.is_dir(): continue
            require(str(path)==item.filename and item.filename not in infos,"Duplicate original ZIP member")
            require(item.file_size<=64*1024**2,"Oversized original member")
            infos[item.filename]=item
        require(len(infos)<=10000 and sum(x.file_size for x in infos.values())<=512*1024**2,"Unbounded original ZIP")
        inventory=json.loads(archived.read("payload-inventory.json"))
        difference=reconstruction_difference(set(infos),inventory)
        REPORT["original_inventory_difference"]=difference
        REPORT["original_artifact_inventory_status"]="failed"
        REPORT["original_archive_complete"]=False
        REPORT["prior_refusal_evidence"]={"commit":REFUSALS_EVIDENCE,
        "runs":[47034629529,47034891547],"disposition":"Original strict refusals remain failed"}
        data,blob=immutable_file(OBSERVER,".github/workflows/material-native-seam-trace.yml")
        require(blob==MISSING_BLOB,"Unexpected reconstruction Git object")
        require(inventory[MISSING_WORKFLOW]=={"bytes":len(data),"sha256":sha(data)},
                "Reconstruction bytes differ from the original inventoried bytes")
        with zipfile.ZipFile(target,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as corrected:
            for name,item in infos.items():
                corrected.writestr(item,archived.read(name))
            item=zipfile.ZipInfo(MISSING_WORKFLOW,date_time=(1980,1,1,0,0,0))
            item.external_attr=0o100644<<16;item.compress_type=zipfile.ZIP_DEFLATED
            corrected.writestr(item,data)
        EXTRA["review/restored-observer-workflow.yml"]=data
        existing="sources/material/native/src/world.cpp"
        require(existing in infos,"Missing existing native source for refusal control")
        REPORT["reconstruction_refusal_controls"]=[
        refusal("another missing native source",lambda:reconstruction_difference(set(infos)-{existing},inventory),
                "limited to the one authenticated"),
        refusal("unlisted original payload",lambda:reconstruction_difference(set(infos)|{"unlisted.bin"},inventory),
                "limited to the one authenticated")]
    require(sha(original.read_bytes())==ARTIFACT["sha256"],"Original ZIP changed during reconstruction")
    fixed,fix_blob=immutable_file(UPLOAD_FIX,".github/workflows/material-native-seam-trace.yml")
    added=b"          include-hidden-files: true\n"
    require(fixed.count(added)==1 and fixed.replace(added,b"")==data,"Future producer fix changed more than hidden-file admission")
    REPORT["future_upload_correction"]={"commit":UPLOAD_FIX,"git_blob":fix_blob,"sha256":sha(fixed),
    "scope":"One-line include-hidden-files setting for the isolated inventoried output",
    "executed":False,"original_producer_retroactively_passed":False}
    EXTRA["review/future-upload-correction.yml"]=fixed
    reconstruction={"schema":"cybersand.material-native-seam.exact-source-reconstruction.v1",
    "original_artifact":ARTIFACT,"original_inventory_status":"failed","original_inventory_difference":difference,
    "restored_files":[{"path":MISSING_WORKFLOW,"source_commit":OBSERVER,"git_blob":blob,
    "bytes":len(data),"sha256":sha(data),"matches_original_inventory":True}],
    "reconstructed_archive":str(target.relative_to(OUT)),"reconstructed_bytes":target.stat().st_size,
    "reconstructed_sha256":sha(target.read_bytes()),"original_zip_unchanged":True,
    "native_execution_repeated":False}
    write("reconstruction.json",reconstruction);EXTRA["review/reconstruction.json"]=encoded(reconstruction)
    REPORT["reconstruction"]=reconstruction
    return target

def main():
    OUT.mkdir(parents=True,exist_ok=False)
    REPORT.update(review_source=os.environ["GITHUB_SHA"],review_run_id=os.environ["GITHUB_RUN_ID"],
                  review_run_attempt=os.environ["GITHUB_RUN_ATTEMPT"])
    run=api(f"/actions/runs/{RUN}");job=api(f"/actions/jobs/{JOB}");artifact=api(f"/actions/artifacts/{ARTIFACT['id']}")
    require(run["head_sha"]==OBSERVER and run["run_attempt"]==ATTEMPT and
    run["path"]==".github/workflows/material-native-seam-trace.yml" and run["status"]=="completed"
    and run["conclusion"]=="success","Original observer did not pass")
    require(job["run_id"]==RUN and job["run_attempt"]==ATTEMPT and job["head_sha"]==OBSERVER
    and job["name"]=="trace-comparison" and job["status"]=="completed" and job["conclusion"]=="success","Original job differs")
    require(artifact["id"]==ARTIFACT["id"] and artifact["size_in_bytes"]==ARTIFACT["bytes"]
    and artifact["digest"]=="sha256:"+ARTIFACT["sha256"] and artifact["expired"] is False
    and artifact["name"]==f"material-native-seam-traces-{RUN}-{ATTEMPT}"
    and artifact["workflow_run"]["id"]==RUN and artifact["workflow_run"]["head_sha"]==OBSERVER,"Original artifact custody differs")
    metadata={"run":run,"job":job,"artifact":artifact}
    write("provider-metadata.json",metadata);EXTRA["review/provider-metadata.json"]=encoded(metadata)
    original=OUT/"original.zip";download(original)
    reconstructed=reconstruct(original)
    with zipfile.ZipFile(reconstructed) as zipped:
        members={}
        for info in zipped.infolist():
            path=PurePosixPath(info.filename)
            require(not path.is_absolute() and ".." not in path.parts and "\\" not in info.filename
            and ":" not in info.filename and not stat.S_ISLNK(info.external_attr>>16),"Unsafe ZIP member")
            if info.is_dir(): continue
            require(str(path)==info.filename and info.filename not in members,"Duplicate or aliased ZIP member")
            require(info.file_size<=64*1024**2,"Oversized ZIP member")
            members[info.filename]=info
        require(len(members)<=10000 and sum(i.file_size for i in members.values())<=512*1024**2,"Unbounded artifact")
        def read(name):
            require(name in members,"Missing original member: "+name)
            return zipped.read(name)
        inventory=json.loads(read("payload-inventory.json"))
        difference={"missing":sorted(set(inventory)-set(members)),
        "unlisted":sorted(set(members)-set(inventory)-{"payload-inventory.json"})}
        REPORT["reconstructed_inventory_difference"]=difference
        require(not difference["missing"] and not difference["unlisted"],
        "Complete reconstructed inventory differs: "+json.dumps(difference,sort_keys=True))
        logical=0
        for name,row in inventory.items():
            with zipped.open(name) as stream: digest=hashlib.file_digest(stream,"sha256").hexdigest()
            require(row=={"bytes":members[name].file_size,"sha256":digest},"Original payload differs: "+name)
            logical+=members[name].file_size
        REPORT["complete_reconstructed_evidence"]={"archive":str(reconstructed.relative_to(OUT)),
        "bytes":reconstructed.stat().st_size,"sha256":sha(reconstructed.read_bytes()),
        "members":len(members),"declared_members":len(inventory),
        "logical_payload_bytes":logical,"every_reconstructed_member_rehashed":True}
        observed=json.loads(read("report.json"))
        require(observed["status"]=="passed" and observed["sources"]==SOURCES
        and observed["fixture_ref"]==SOURCES["composition"] and observed["observer_source"]==OBSERVER,"Report source differs")
        for key in ("actual_worker_participation_measured","performance_qualification","desktop_qualification",
                    "exact_wave_live_state_continuation_claim"):
            require(observed[key] is False,"Original scope changed: "+key)
        require(observed["configured_workers"]==[1,4] and observed["verification_defines"]==DEFINES,"Configuration changed")
        require(observed["github"]["GITHUB_RUN_ID"]==str(RUN) and observed["github"]["GITHUB_RUN_ATTEMPT"]==str(ATTEMPT)
        and observed["github"]["GITHUB_SHA"]==OBSERVER and observed["github"]["RUNNER_OS"]=="Linux","Execution identity differs")
        require(observed["observer_tree"]==api("/git/commits/"+OBSERVER)["tree"]["sha"],"Observer tree differs")
        for path in ("tools/material_convergence/native_seam_trace.py",".github/workflows/material-native-seam-trace.yml"):
            data,blob=immutable_file(OBSERVER,path)
            require(read("observer/"+path)==data,"Original observer bytes differ")
            EXTRA["original/observer/"+path]=data
        REPORT["source_checks"]={}
        for role,ref in SOURCES.items():
            tree,native,entries=native_tree(ref);declared=json.loads(read(role+"-native-inputs.json"))
            require(set(declared)==set(entries),"Native input inventory differs")
            actual={}
            for path,row in entries.items():
                data=read("sources/"+role+"/"+path)
                require(git_blob(data)==row["sha"],"Native Git blob differs: "+path)
                actual[path]={"git_blob":row["sha"],"mode":row["mode"],"bytes":len(data),"sha256":sha(data)}
            require(actual==declared,"Native SHA-256 ledger differs")
            build=observed["builds"][role]
            require(build["source"]==ref and build["tree"]==tree and build["native_tree"]==native
            and build["native_input_count"]==len(entries),"Build source identity differs")
            REPORT["source_checks"][role]={"commit":ref,"tree":tree,"native_tree":native,
            "native_files":len(entries),"all_git_blobs_and_sha256_verified":True}
            EXTRA["original/"+role+"-native-inputs.json"]=read(role+"-native-inputs.json")
        for path in FIXTURES:
            data,blob=immutable_file(SOURCES["composition"],path)
            require(read("fixtures/"+PurePosixPath(path).name)==data and
            observed["fixtures"][path]=={"source":SOURCES["composition"],"git_blob":blob,"sha256":sha(data),"bytes":len(data)},
            "Original fixture differs")
            EXTRA["original/fixtures/"+PurePosixPath(path).name]=data
        REPORT["fixtures"]=observed["fixtures"]
        process_rows=observed["processes"];processes={row["name"]:row for row in process_rows}
        require(len(processes)==len(process_rows),"Duplicate original process")
        original_root=PurePosixPath(process_rows[0]["cwd"]);require(original_root.is_absolute(),"Working directory is relative")
        original_out=original_root/"build/material-native-seams"
        expected={"compiler-version":(["g++","--version"],300),"cpu":(["lscpu"],300)}
        binaries={}
        for role,ref in SOURCES.items():
            source=original_out/"sources"/role;build=original_out/"binaries"/role
            expected["fetch-"+role]=(["git","fetch","--no-tags","--depth=1","origin",ref],300)
            expected["archive-"+role]=(["git","archive","--format=tar","--output="+str(original_out/(role+"-native.tar")),ref,"native"],300)
            objects=[]
            for path in CORE:
                obj=build/(PurePosixPath(path).stem+".o")
                expected["compile-"+role+"-"+PurePosixPath(path).stem]=(
                ["g++",*FLAGS,"-I",str(source/"native/include"),"-c",str(source/path),"-o",str(obj)],300)
                require(str(obj.relative_to(original_out)) in members,"Missing original core object");objects.append(str(obj))
            for path in FIXTURES:
                stem=PurePosixPath(path).stem;binary=build/stem
                expected["link-"+role+"-"+stem]=(["g++",*FLAGS,"-I",str(source/"native/include"),
                str(original_out/"fixtures"/PurePosixPath(path).name),*objects,"-o",str(binary)],300)
                relative=str(binary.relative_to(original_out));data=read(relative)
                require(data.startswith(b"\x7fELF"),"Original binary is not ELF")
                entry={"path":relative,"sha256":sha(data),"bytes":len(data)}
                require(observed["builds"][role]["binaries"][stem]==entry,"Binary identity differs")
                binaries[role+"/"+stem]=entry
        cases=[("wave-w"+str(w),"test_wave_mask_extremes",["120",str(w)],120,3,b"failed high=0 low=0\n") for w in (1,4)]
        cases += [("epoch-"+mode+"-w"+str(w),"test_epoch_wrap",["800",str(w),mode],800,2,b"failed=0\n")
        for mode in ("dense","sparse","small","none") for w in (1,4)]
        for role in SOURCES:
            for name,executable,args,ticks,columns,stderr in cases:
                expected["run-"+role+"-"+name]=([str(original_out/binaries[role+"/"+executable]["path"]),*args],240)
        require(set(expected)==set(processes) and len(processes)==38,"Complete original process roster differs")
        output={}
        for name,(argv,timeout) in expected.items():
            output[name]=process(processes[name],name,argv,timeout,original_root,read)
        REPORT["compiler"]=output["compiler-version"][0].decode().splitlines()[0]
        REPORT["binaries"]=binaries;traces={};REPORT["raw_traces"]={}
        for role in SOURCES:
            for name,executable,args,ticks,columns,stderr in cases:
                stdout,actual_stderr=output["run-"+role+"-"+name]
                require(actual_stderr==stderr,"Native stderr differs")
                REPORT["raw_traces"][role+"/"+name]=trace(stdout,ticks,columns);traces[(role,name)]=stdout
        comparisons=[]
        for name,_,_,ticks,_,_ in cases:
            left,right=traces[("material",name)],traces[("composition",name)]
            require(left==right,"Cross-source physical-hash trace differs")
            comparisons.append({"kind":"cross_source","case":name,"rows":ticks,"sha256":sha(left)})
        for role in SOURCES:
            for prefix,ticks in [("wave",120)]+[("epoch-"+m,800) for m in ("dense","sparse","small","none")]:
                left,right=traces[(role,prefix+"-w1")],traces[(role,prefix+"-w4")]
                require(left==right,"Configured-worker physical-hash trace differs")
                comparisons.append({"kind":"configured_worker","role":role,"case":prefix,"rows":ticks,"sha256":sha(left)})
        require(observed["comparisons"]==comparisons and observed["native_processes"]==20
        and observed["cross_source_pairs"]==10 and observed["configured_worker_pairs"]==10
        and observed["physical_hash_trace_rows_per_role"]==6640,"Original reduction differs from independent replay")
        base=traces[("material","wave-w1")];lines=base.splitlines(keepends=True)
        native=processes["run-material-wave-w1"];argv,timeout=expected["run-material-wave-w1"]
        changed_command=dict(native,argv=["unrelated-binary",*argv[1:]])
        signalled=dict(native,returncode=-9,natural_exit=True)
        REPORT["negative_controls"]=[
        refusal("missing trace row",lambda:trace(b"".join(lines[:-1]),120,3),"Trace row count"),
        refusal("duplicate trace row",lambda:trace(lines[0]+lines[0]+b"".join(lines[2:]),120,3),"Trace sequence"),
        refusal("malformed hash",lambda:trace(base.replace(b" ",b" Z",1),120,3),"Trace hash"),
        refusal("changed executed binary",lambda:process(changed_command,native["name"],argv,timeout,original_root,read),"Process command"),
        refusal("signal presented as natural exit",lambda:process(signalled,native["name"],argv,timeout,original_root,read),"natural successful")]
        REPORT.update(status="passed",native_processes=20,cross_source_pairs=10,configured_worker_pairs=10,
        physical_hash_trace_rows_per_role=6640,raw_trace_rows=13280,
        all_process_logs_and_binary_command_bindings_verified=True,
        observed_at_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
        scope="Independent strict replay of separately reconstructed original native evidence, with exactly one omitted observer workflow restored from its immutable original Git object and inventoried SHA. Original ZIP completeness remains failed. Original Wave extreme-coordinate and epoch physical-hash traces, configured workers 1/4; no new native execution, literal CYPS equivalence, timing admission, actual worker participation or exact Wave live-state continuation claim.")
        for name in members:
            if name.startswith("logs/") or name in ("report.json","payload-inventory.json"):
                EXTRA["original/"+name]=read(name)
    write("independent-review.json",REPORT);EXTRA["review/independent-review.json"]=encoded(REPORT)
    for path in ("tools/material_convergence/native_seam_review.py",".github/workflows/material-native-seam-review.yml"):
        data=(ROOT/path).read_bytes();exact,blob=immutable_file(os.environ["GITHUB_SHA"],path)
        require(data==exact,"Independent observer checkout changed");EXTRA["review/observer/"+path]=data
    part_manifest={"original_artifact":ARTIFACT,"parts":[],"original_bytes_recompressed":False,
                   "original_observer":OBSERVER,"run_id":RUN,"run_attempt":ATTEMPT}
    for number,offset in enumerate(range(0,ARTIFACT["bytes"],5_000_000),1):
        with original.open("rb") as stream: stream.seek(offset);data=stream.read(5_000_000)
        part={"path":f"original.zip.part{number:02d}","offset":offset,"bytes":len(data),
        "sha256":sha(data),"git_blob_sha1":git_blob(data),"chunks":math.ceil(len(data)/24576)}
        part_manifest["parts"].append(part)
        for index,start in enumerate(range(0,len(data),24576)):
            print("MRC_NATIVE_SEAM_RAW_CHUNK "+json.dumps({"part":part["path"],"index":index,
            "data":base64.b64encode(data[start:start+24576]).decode()},separators=(",",":")),flush=True)
    write("archive-parts.json",part_manifest);EXTRA["review/archive-parts.json"]=encoded(part_manifest)
    buffer=io.BytesIO()
    with tarfile.open(fileobj=buffer,mode="w") as package:
        for name,data in sorted(EXTRA.items()):
            item=tarfile.TarInfo(name);item.size=len(data);item.mode=0o644;item.mtime=0
            package.addfile(item,io.BytesIO(data))
    proof=gzip.compress(buffer.getvalue(),compresslevel=9,mtime=0)
    (OUT/"evidence.tar.gz").write_bytes(proof)
    inventory={"archive":"evidence.tar.gz","bytes":len(proof),"sha256":sha(proof),
    "git_blob_sha1":git_blob(proof),
    "records":[{"path":name,"bytes":len(data),"sha256":sha(data)} for name,data in sorted(EXTRA.items())]}
    write("inventory.json",inventory)
    print("MRC_NATIVE_SEAM_REVIEW_JSON "+json.dumps(REPORT,separators=(",",":")),flush=True)
    print("MRC_NATIVE_SEAM_PARTS_JSON "+json.dumps(part_manifest,separators=(",",":")),flush=True)
    print("MRC_NATIVE_SEAM_INVENTORY_JSON "+json.dumps(inventory,separators=(",",":")),flush=True)
    for index,start in enumerate(range(0,len(proof),24576)):
        print("MRC_NATIVE_SEAM_PROOF_CHUNK "+json.dumps({"index":index,
        "data":base64.b64encode(proof[start:start+24576]).decode()},separators=(",",":")),flush=True)

if __name__=="__main__":
    try: main()
    except BaseException as error:
        REPORT.update(status="failed",error_type=type(error).__name__,error=str(error),traceback=traceback.format_exc())
        OUT.mkdir(parents=True,exist_ok=True);write("independent-review.json",REPORT)
        print("MRC_NATIVE_SEAM_REVIEW_JSON "+json.dumps(REPORT,separators=(",",":")),flush=True)
        raise
