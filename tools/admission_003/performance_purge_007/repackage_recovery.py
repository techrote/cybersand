#!/usr/bin/env python3
"""Bounded launcher-only recovery of pinned checkpoint5 portable products."""
from __future__ import annotations
import copy,hashlib,json,os,pathlib,shutil,sys,urllib.request,zipfile
import independent_package_verifier as independent
from windows_recovery import SafeRedirect,safe_members,sha,write_json
HERE=pathlib.Path(__file__).resolve().parent
SPLIT={
"accepted-main":(16474786037,101380296,"a46e7803f4c4732d98f43add85e7cb909aa8ee4404998737b8ac8359d5adb063"),
"published-B":(16472529927,103602573,"81811efd2cbebe46e386f35f391331f411ad4a9ef31a869038abcc4c4080a66e"),
"selected-007":(16472654675,103643969,"9272e21598bb45054c5353bea3c1b3c529cda510451291fb0af11772729ba4da")}
DIAGNOSTICS=(16474651336,14497939,"7b6b1f00732bf0a98e657c36f905db7c2a57226a1e5fabf57db225da30a33223")
def acquire(pin,target):
    artifact,size,digest=pin
    req=urllib.request.Request(f"https://api.github.com/repos/techrote/cybersand/actions/artifacts/{artifact}/zip",headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],"Accept":"application/vnd.github+json","User-Agent":"cybersand007-bounded-launcher-recovery"})
    with urllib.request.build_opener(SafeRedirect).open(req,timeout=120) as response,target.open("xb") as out:shutil.copyfileobj(response,out)
    if target.stat().st_size!=size or sha(target)!=digest:raise ValueError("Pinned recovered artifact changed")
def encode(value):return (json.dumps(value,indent=2,sort_keys=True)+"\n").encode("utf-8")
def package(arm,config,root):
    original=config["arms"][arm]
    area=root/arm;area.mkdir()
    outer=area/"original-artifact.zip";acquire(SPLIT[arm],outer)
    archive=area/original["file"]
    with zipfile.ZipFile(outer) as z:
        members=safe_members(z)
        if len(members)!=1 or members[0].filename!=original["file"]:raise ValueError("Standalone artifact membership changed")
        with z.open(members[0]) as src,archive.open("xb") as dst:shutil.copyfileobj(src,dst)
    if archive.stat().st_size!=original["bytes"] or sha(archive)!=original["sha256"]:raise ValueError("Original inner identity changed")
    before=independent.verify(archive)
    write_json(area/"original-independent-verification.json",before)
    if not before["pass"]:raise ValueError("Independent original package check failed: "+arm)
    with zipfile.ZipFile(archive) as z:
        source_bytes=z.read("PACKAGE.json")
        source_manifest=json.loads(source_bytes)
        manifest=json.loads(source_bytes)
        additions={
            "Launch.ps1":(HERE/"Launch.ps1").read_bytes(),
            "README-OWNER.md":(HERE/"README-OWNER.md").read_bytes(),
            "WINDOWS-DELIVERY-RECOVERY-OWNER-GUIDE.md":(HERE/"WINDOWS-DELIVERY-RECOVERY-OWNER-GUIDE.md").read_bytes(),
            "provenance/delivery-recovery/original-PACKAGE.json":source_bytes,
            "provenance/delivery-recovery/original-PACKAGE.sha256":z.read("PACKAGE.sha256"),
            "provenance/delivery-recovery/original-Launch.ps1":z.read("Launch.ps1"),
            "provenance/delivery-recovery/original-README-OWNER.md":z.read("README-OWNER.md"),
        }
        correction={"schema":"cybersand.windows-delivery-recovery.launcher-only.v1",
                    "original_archive":original,"original_relay_artifact":SPLIT[arm][0],
                    "original_manifest_sha256":hashlib.sha256(source_bytes).hexdigest(),
                    "tooling_source":os.environ["GITHUB_SHA"],"recovery_script_sha256":sha(pathlib.Path(__file__)),
                    "production_source_and_runtime_unchanged":True,"merge_authorized":False,
                    "changes":[{"path":name,"before_sha256":source_manifest["files_sha256"].get(name),
                                "after_sha256":hashlib.sha256(data).hexdigest()} for name,data in additions.items()]}
        additions["provenance/delivery-recovery/correction.json"]=encode(correction)
        manifest["delivery_recovery"]=correction
        manifest["source_transformations"].append("Launcher-only recovery: explicit Windows PowerShell JSON profile enumeration, owner benchmark default six, corrected owner guide; all application/runtime bytes unchanged.")
        for name,data in additions.items():
            if name in source_manifest["source_files"]:raise ValueError("Recovery would change production source: "+name)
            manifest["files_sha256"][name]=hashlib.sha256(data).hexdigest()
        additions["PACKAGE.json"]=encode(manifest)
        additions["PACKAGE.sha256"]=(hashlib.sha256(additions["PACKAGE.json"]).hexdigest()+"\n").encode("ascii")
        product=root/"products"/arm/original["file"];product.parent.mkdir(parents=True)
        with zipfile.ZipFile(product,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as out:
            for item in z.infolist():
                if item.filename in additions:continue
                with z.open(item) as src,out.open(copy.copy(item),"w",force_zip64=True) as dst:shutil.copyfileobj(src,dst)
            for name,data in additions.items():
                entry=zipfile.ZipInfo(name,(2026,12,11,0,0,0));entry.compress_type=zipfile.ZIP_DEFLATED;entry.external_attr=0o100644<<16
                out.writestr(entry,data,compresslevel=3)
        with zipfile.ZipFile(product) as out:
            changed=[]
            for name in z.namelist():
                if name in additions:continue
                with z.open(name) as a,out.open(name) as b:
                    if independent.sha_stream(a)!=independent.sha_stream(b):changed.append(name)
            if changed:raise ValueError("Unrequested bytes changed: "+repr(changed))
        after=independent.verify(product)
        write_json(area/"corrected-independent-verification.json",after)
        if not after["pass"]:raise ValueError("Independent corrected package check failed: "+arm)
        row={"arm":arm,"source":manifest["source_commit"],"tree":manifest["source_tree"],
             "bytes":product.stat().st_size,"sha256":sha(product),"file":product.name,
             "old_bytes":original["bytes"],"old_sha256":original["sha256"],
             "unchanged_original_members":len(z.namelist())-len(set(z.namelist())&set(additions)),
             "allowed_helper_changes":sorted(additions),"original_and_corrected_complete_integrity":"PASS",
             "ordinary_windows_launch":"NOT RUN","physical_owner_performance":"NOT RUN","merge_authorized":False}
        write_json(area/"correction-receipt.json",row);print(json.dumps(row),flush=True)
        config["arms"][arm]["bytes"]=row["bytes"];config["arms"][arm]["sha256"]=row["sha256"]
        config["arms"][arm]["tree"]=manifest["source_tree"]
    archive.unlink();outer.unlink()
def main():
    root=pathlib.Path("recovery-products");root.mkdir(exist_ok=False)
    config=json.loads(pathlib.Path(".github/windows-delivery-recovery-007-request.json").read_text())
    for arm in config["arms"]:package(arm,config,root)
    config["request_id"]="launcher-only-recovery-001-independent-ordinary-launch"
    config["parent_recovery_source"]=os.environ["GITHUB_SHA"]
    config["acquisition_scope"]="Already authenticated corrected products downloaded from same-run product artifacts; original artifact provenance retained."
    support=root/"support";support.mkdir()
    write_json(support/"recovery-request.json",config)
    diagnostic=root/"original-diagnostics.zip";acquire(DIAGNOSTICS,diagnostic)
    with zipfile.ZipFile(diagnostic) as z:
        safe_members(z)
        matches=[n for n in z.namelist() if "checkpoint5/" in n and n.endswith("/resolved-request.json")]
        if len(matches)!=1:raise ValueError("Unique original resolved request missing")
        (support/"original-resolved-request.json").write_bytes(z.read(matches[0]))
        for name in z.namelist():
            if "checkpoint5/" in name and name.endswith("/windows-execution.json"):(support/"original-windows-execution.json").write_bytes(z.read(name))
    diagnostic.unlink()
    (support/"WINDOWS-DELIVERY-RECOVERY-OWNER-GUIDE.md").write_bytes((HERE/"WINDOWS-DELIVERY-RECOVERY-OWNER-GUIDE.md").read_bytes())
    for arm in config["arms"]:
        for name in ("original-independent-verification.json","corrected-independent-verification.json","correction-receipt.json"):
            target=support/arm/name;target.parent.mkdir(exist_ok=True)
            shutil.copyfile(root/arm/name,target)
if __name__=="__main__":main()
