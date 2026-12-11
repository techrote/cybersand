#!/usr/bin/env python3
"""Build new exact seven-source kit004 from retained producers; no app execution."""
from __future__ import annotations
import argparse, hashlib, json, os, shutil, struct, subprocess, traceback, urllib.request, urllib.parse, zipfile
from pathlib import Path, PurePosixPath
from types import SimpleNamespace
import package_portable as pack
import bundle_comparison as bundle
import native_overlay

HERE=Path(__file__).resolve().parent
ORIGINAL_ARTIFACT=16473380349
ORIGINAL_SHA="cdf3f72ed976088263c5d1889192a1ba6f9745b90d49e91379f6c96398618b46"
ORIGINALS={
 "accepted-main":("b73858aef400460bd1b0a0b92390255b528c448dc5b5e638ccac47c986591f29","693f3b667957ab3f150b9852ff5db461f9c85acaf57a115f074f5f3ec1ee85b3",1606),
 "published-B":("3eb1f7dbdb181dcf1a448dd5ea108a62e89c7e1e48ca11605297c2b894b05646","64af26c184218e15f481814410cc42d4c79ae0455a3f7dd6d7b1feaeb39c4698",1910),
 "selected-007":("4f36154e39b34efca489192242af4789e74f9aa3043aac5a32ff8e351d13a1b7","f62464f1d239dcc52c27e9363ecd01618143fc9d881fda47afc7caf7fb368d1d",1920),
}
EXPECTED_SOURCES={"accepted-main":"05e8049054bc3b7ef8c87a809ffd1c57fcba972e","published-B":"cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f","donor-006a":"7b787afcce87a8c0570496ccb218a2238affdd0e","donor-006b":"940f9b4e5731da2df3831e94fc73f01db6d38406","donor-006c":"97ade22179d0e3bfbed51e735a467394b6e61ba2","selected-007":"cb372da107f94e37d151ad29543889fec035fc38","optional-abc":"92a0f370a2bfe0acd7121483c4a8293ee16a0110"}
NATIVE_PRODUCER=16425640956
NATIVE_ARCHIVE_SHA="92dd80caf90e9e14a266f01a5daa8b3351b77142d7a4baf8370576752d36978c"
PROFILE_KEYS={
 "rgba":"CYBERSAND_PALETTE_RGBA_CACHE","seed":"CYBERSAND_VAPOUR_SEED_SCAN",
 "padded":"CYBERSAND_RENDER_PADDED_COPY","water":"CYBERSAND_WATER_NEIGHBOUR_REUSE_006A",
 "upload":"CYBERSAND_EXACT_MATERIAL_UPLOAD","emission":"CYBERSAND_EXPERIMENTAL_EMISSION_REUSE",
 "diagnostic":"CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES",
}
def require(value,message):
    if not value:raise ValueError(message)
def safe_names(names):
    require(len(names)==len(set(names))==len({n.casefold() for n in names}),"Duplicate Windows archive names")
    for name in names:
        p=PurePosixPath(name)
        require(not p.is_absolute() and ".." not in p.parts and "\\" not in name
                and not any(c in name for c in ':*?"<>|') and str(p)==name.rstrip("/"),"Unsafe archive path: "+name)
def pe64(data,name):
    require(data[:2]==b"MZ" and len(data)>=64,"Missing PE image: "+name)
    offset=struct.unpack_from("<I",data,0x3c)[0]
    require(offset+6<=len(data) and data[offset:offset+4]==b"PE\0\0"
            and struct.unpack_from("<H",data,offset+4)[0]==0x8664,"Wrong Windows architecture: "+name)
class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        target=super().redirect_request(req,fp,code,msg,headers,newurl)
        if target is not None and urllib.parse.urlsplit(req.full_url).netloc!=urllib.parse.urlsplit(newurl).netloc:
            target.remove_header("Authorization")
        return target
def download(artifact,path,expected):
    token=os.environ.get("GITHUB_TOKEN","")
    require(bool(token),"Read-only artifact token missing")
    req=urllib.request.Request("https://api.github.com/repos/techrote/cybersand/actions/artifacts/"+str(artifact)+"/zip",
        headers={"Authorization":"Bearer "+token,"Accept":"application/vnd.github+json","User-Agent":"cybersand007-kit004"})
    with urllib.request.build_opener(Redirect).open(req,timeout=120) as response,path.open("xb") as target:
        shutil.copyfileobj(response,target,1024*1024)
    require(pack.sha(path)==expected,"Authenticated original archive changed")
def fetch(repo,source):
    result=subprocess.run(["git","-C",str(repo),"cat-file","-e",source+"^{commit}"],capture_output=True)
    if result.returncode:
        subprocess.run(["git","-C",str(repo),"fetch","--no-tags","--depth=1","origin",source],
            env={**os.environ,"GIT_LFS_SKIP_SMUDGE":"1"},check=True,timeout=240)
def profile(name,description,environment):
    return {"name":name,"description":description,"environment":environment}
def cadence(owner="normal"):
    return {"CYBERSAND_NATIVE_OWNER_POLICY":owner,"CYBERSAND_NATIVE_CADENCE_MODE":"published_poll",
            "CYBERSAND_NATIVE_STEP_QUIESCENCE":"0","CYBERSAND_NATIVE_STEP_STATUS":"literal"}
def graphics(cpu=False,union=False):
    return {PROFILE_KEYS[k]:("native" if cpu else "literal") if k=="seed" else
            ("bulk" if cpu else "literal") if k=="padded" else
            ("1" if union and k in ("rgba","water","upload","emission") else "0")
            for k in PROFILE_KEYS}
def profiles_for(name,selected_profiles):
    if name=="selected-007":
        return {"default_profile":"candidate","profiles":selected_profiles}
    if name=="donor-006b":
        return {"default_profile":"normal","profiles":[
            profile("literal","Donor literal polling with original normal priority; optional Step quiescence OFF",cadence()),
            profile("normal","Genuine02ee native, normal owner priority, published polling",cadence()),
            profile("owner-plus-one","Genuine02ee native, scoped owner-plus-one priority, published polling",cadence("owner_plus_one"))]}
    if name=="donor-006c":
        return {"default_profile":"literal","profiles":[profile(n,d,{
            "CYBERSAND_EXACT_MATERIAL_UPLOAD":u,"CYBERSAND_EXPERIMENTAL_EMISSION_REUSE":e})
            for n,d,u,e in [("literal","Exact donor with both optional reuse mechanisms OFF","0","0"),
                ("upload","Exact upload reuse only","1","0"),("emission","HDR emission reuse only","0","1"),
                ("both","Both optional presentation mechanisms","1","1")]]}
    if name=="optional-abc":
        return {"default_profile":"normal","profiles":[
            profile("literal","Literal CPU/render paths, normal genuine02ee owner",graphics()|cadence()),
            profile("normal","CPU candidate, original B graphics, genuine02ee normal priority",graphics(True)|cadence()),
            profile("owner-plus-one","CPU candidate, original B graphics, genuine02ee scoped priority",graphics(True)|cadence("owner_plus_one")),
            profile("normal-render-union","All selected graphics alternatives with normal genuine02ee owner",graphics(True,True)|cadence()),
            profile("owner-plus-one-render-union","All selected graphics alternatives plus scoped genuine02ee priority",graphics(True,True)|cadence("owner_plus_one"))]}
    return {"default_profile":"literal","profiles":[profile("literal",
        "Exact delivered006A already contains Water-neighbour reuse; compare published-B to remove it"
        if name=="donor-006a" else "Original accepted source defaults",{})]}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,required=True);p.add_argument("--request",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args();repo=a.repo.resolve();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    receipts=out/"receipts";receipts.mkdir();inputs=out/"inputs";inputs.mkdir()
    report={"schema":"cybersand007.kit004.assembly.v1","status":"running","native_build":False,
        "application_execution":False,"physical_acceptance":False,"merge_authorized":False,
        "original_artifact":ORIGINAL_ARTIFACT,"original_artifact_sha256":ORIGINAL_SHA,"arms":[],"errors":[]}
    target=receipts/"ASSEMBLY.json"
    def save():pack.write_json(target,report)
    save()
    try:
        request=json.loads(a.request.read_text())
        require(request["schema"]=="cybersand007.comparison-kit004.v1"
                and {r["name"]:r["source"] for r in request["arms"]}==EXPECTED_SOURCES
                and len(request["arms"])==7,"Exact seven-source request changed")
        report["request"]=request;report["apparatus_source"]=pack.git(repo,"rev-parse","HEAD").decode().strip()
        report["apparatus_tree"]=pack.git(repo,"rev-parse","HEAD^{tree}").decode().strip()
        report["builder_sha256"]=pack.sha(Path(__file__))
        outer=inputs/"original005.zip";download(ORIGINAL_ARTIFACT,outer,ORIGINAL_SHA)
        originals={}
        with zipfile.ZipFile(outer) as original:
            for arm,(expected,manifest_sha,count) in ORIGINALS.items():
                inner=inputs/(arm+".zip")
                member="packages/CYBERSAND-007-"+arm+"-Windows.zip"
                require(original.namelist().count(member)==1,"Original package member ambiguous")
                with original.open(member) as src,inner.open("xb") as dst:shutil.copyfileobj(src,dst,1024*1024)
                require(pack.sha(inner)==expected,"Original inner package changed: "+arm)
                extracted=inputs/arm;extracted.mkdir()
                with zipfile.ZipFile(inner) as archive:
                    safe_names(archive.namelist())
                    raw=archive.read("PACKAGE.json")
                    require(hashlib.sha256(raw).hexdigest()==manifest_sha
                            and archive.read("PACKAGE.sha256").decode().strip()==manifest_sha,"Original package manifest changed")
                    manifest=json.loads(raw)
                    require(manifest["source_commit"]==EXPECTED_SOURCES[arm] and len(manifest["files_sha256"])==count,"Original source/inventory differs")
                    for name,digest in manifest["files_sha256"].items():
                        with archive.open(name) as stream:require(hashlib.file_digest(stream,"sha256").hexdigest()==digest,"Original input differs: "+name)
                    require(archive.testzip() is None,"Original ZIP CRC failure")
                    archive.extractall(extracted)
                originals[arm]={"root":extracted,"zip":inner,"manifest":manifest}
                pack.write_json(receipts/(arm+"-original.json"),{"archive_sha256":expected,
                    "manifest_sha256":manifest_sha,"immutable_files":count,"source":manifest["source_commit"],"tree":manifest["source_tree"]})
        producer=inputs/"producer006b.zip";download(NATIVE_PRODUCER,producer,NATIVE_ARCHIVE_SHA)
        native=inputs/"cybersand_native.006b.windows.x86_64.dll"
        with zipfile.ZipFile(producer) as archive:
            safe_names(archive.namelist());require(archive.testzip() is None,"006B producer ZIP CRC failure")
            for name,expected in {Path(pack.NATIVE).name:native_overlay.DLL,**native_overlay.FILES}.items():
                matches=[n for n in archive.namelist() if PurePosixPath(n).name==name]
                require(len(matches)==1,"006B original producer member absent or ambiguous: "+name)
                data=archive.read(matches[0]);require(hashlib.sha256(data).hexdigest()==expected,"006B producer member changed: "+name)
                if name==Path(pack.NATIVE).name:
                    require(len(data)==native_overlay.SIZE,"006B DLL size differs");pe64(data,name);native.write_bytes(data)
                else:require(data==(HERE/"native-overlay-006b"/name).read_bytes(),"Committed original producer record differs")
        pack.write_json(receipts/"006B-PRODUCER.json",{"artifact":NATIVE_PRODUCER,"run":48586115226,
            "archive_sha256":NATIVE_ARCHIVE_SHA,"dll_sha256":native_overlay.DLL,"compiled_source":native_overlay.SOURCE,
            "compiled_tree":native_overlay.TREE,"original_records_sha256":native_overlay.FILES})
        fetch(repo,native_overlay.SOURCE)
        stages=out/"stages";stages.mkdir()
        selected_profiles=json.loads((originals["selected-007"]["root"]/"profiles.json").read_text())
        spec={"arms":[],"physical_campaign":[]};profile_receipts={}
        for arm in request["arms"]:
            name,source=arm["name"],arm["source"];fetch(repo,source)
            require(pack.git(repo,"rev-parse",source+"^{tree}").decode().strip()==arm["tree"],"Selected source tree differs: "+name)
            original=originals["accepted-main" if arm["runtime"]=="main" else "published-B"]
            choices=profiles_for(name,selected_profiles);profile_receipts[name]=choices
            profile_path=receipts/(name+"-profiles.json");pack.write_json(profile_path,choices)
            args=SimpleNamespace(repo=repo,source=source,arm=name,output=stages/name,zip=None,
                native=native if arm["runtime"]=="006b" else original["root"]/pack.NATIVE,
                native_overlay="006b02ee" if arm["runtime"]=="006b" else None,
                rapier=original["root"]/pack.RAPIER,cli=original["root"]/pack.CLI,
                engine_package=originals["published-B"]["zip"],engine_notices=None,vc_runtime=None,
                hydrate_root=[v["root"] for v in originals.values()],profiles=profile_path)
            manifest=pack.make_package(args)
            if arm["runtime"]=="006b":
                overlay=manifest["runtime"]["native"]["explicit_producer_overlay"]
                require(overlay["complete_scope_input_count"]==167
                        and overlay["definition_equivalence"]["input_count"]==157
                        and overlay["compiled_source"]==native_overlay.SOURCE,"006B full source equivalence population differs")
            spec["arms"].append({"name":name,"label":arm["label"],"package":str(stages/name)})
            report["arms"].append({"name":name,"source":source,"tree":arm["tree"],
                "source_files":len(manifest["source_files"]),"immutable_files":len(manifest["files_sha256"]),
                "runtime":manifest["runtime"],"default_profile":manifest["default_profile"]})
            save();print("KIT004_ARM",json.dumps(report["arms"][-1]),flush=True)
        # Forward/reverse order is implemented by the unchanged comparison helper.
        spec["physical_campaign"]=[{"arm":arm,"profile":profile_name} for arm,profile_name in [
            ("accepted-main","literal"),("published-B","literal"),("selected-007","candidate"),
            ("selected-007","literal"),("donor-006a","literal"),("donor-006b","normal"),
            ("donor-006b","owner-plus-one"),("donor-006c","literal"),("donor-006c","upload"),
            ("donor-006c","emission"),("donor-006c","both"),("selected-007","render-union"),
            ("optional-abc","normal"),("optional-abc","owner-plus-one")]]
        spec_path=receipts/"BUILD-SPEC.json";pack.write_json(spec_path,spec)
        product=out/"product";product.mkdir()
        archive=product/"CYBERSAND-007-Exact-Source-Comparison-Kit-004.zip"
        bundle.build(SimpleNamespace(spec=spec_path,output=out/"bundle",zip=archive))
        from verify_comparison_004 import verify
        checked=verify(archive,request,profile_receipts)
        pack.write_json(receipts/"INDEPENDENT-READBACK.json",checked)
        pack.write_json(receipts/"PROFILE-INVENTORY.json",profile_receipts)
        pack.write_json(product/"KIT004.json",{"schema":"cybersand007.kit004.product.v1","file":archive.name,
            "bytes":archive.stat().st_size,"sha256":pack.sha(archive),"source_arms":request["arms"],
            "historical_union":request["historical_union"],"extended_fixture_support":False,
            "merge_authorized":False,"physical_acceptance":False,"application_execution":False,
            "readback":checked,"profiles":profile_receipts})
        (product/"SHA256SUMS.txt").write_text(pack.sha(archive)+"  "+archive.name+"\n")
        shutil.copyfile(HERE/"README-COMPARISON.md",product/"README-COMPARISON.md")
        report.update(status="passed",archive_sha256=pack.sha(archive),archive_bytes=archive.stat().st_size,
            independent_readback=checked)
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"],"a") as stream:stream.write("kit_sha="+pack.sha(archive)+"\n")
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error));traceback.print_exc()
    save();print("KIT004_RESULT",json.dumps({k:report.get(k) for k in ("status","archive_sha256","archive_bytes","errors")}),flush=True)
    return int(report["status"]!="passed")
if __name__=="__main__":raise SystemExit(main())
