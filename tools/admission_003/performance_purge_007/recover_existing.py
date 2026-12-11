#!/usr/bin/env python3
"""Recover byte-identical existing products; integrity grants no launch acceptance."""
import hashlib,json,os,pathlib,shutil,stat,urllib.parse,urllib.request,zipfile
PINS={
"checkpoint4":{"artifact_id":16468069974,"run_id":48676269210,"bytes":552129770,"sha256":"131a0efd218c994d6d2ef6efcc6e36d262a610da782fe2a004abec5bf0215165","source":"5d0cf68a91ceae671802b2a01ed488e8e09d7577","packages":{
"accepted-main":[101380045,"5dba4668a2a8815220c8f246ae86947067de553028c2b4da93f158bb78c7931d"],
"published-B":[103602336,"b1b4afed374f89e804ff9416868b7f5691b250fc09649b7ea59344e6fdea7548"],
"selected-007":[103643724,"afcecc94c6c6806c0eebf0d1c82ac5e9299a6a730067d601dbba1ac2bb4cabf8"]}},
"checkpoint5":{"artifact_id":16473380349,"run_id":48679567466,"bytes":566635405,"sha256":"cdf3f72ed976088263c5d1889192a1ba6f9745b90d49e91379f6c96398618b46","source":"cb372da107f94e37d151ad29543889fec035fc38","packages":{
"accepted-main":[101380104,"b73858aef400460bd1b0a0b92390255b528c448dc5b5e638ccac47c986591f29"],
"published-B":[103602385,"3eb1f7dbdb181dcf1a448dd5ea108a62e89c7e1e48ca11605297c2b894b05646"],
"selected-007":[103643779,"4f36154e39b34efca489192242af4789e74f9aa3043aac5a32ff8e351d13a1b7"]}}}
class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        if urllib.parse.urlsplit(newurl).scheme!="https":raise ValueError("Non-HTTPS redirect")
        out=super().redirect_request(req,fp,code,msg,headers,newurl)
        if out is not None and urllib.parse.urlsplit(req.full_url).netloc!=urllib.parse.urlsplit(newurl).netloc:out.remove_header("Authorization")
        return out
def sha(path):
    with path.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def members(z):
    seen=set()
    for i in z.infolist():
        p=pathlib.PurePosixPath(i.filename);key=i.filename.rstrip("/").casefold()
        if not p.parts or p.is_absolute() or ".." in p.parts or "\\" in i.filename or ":" in i.filename or "\x00" in i.filename or key in seen or stat.S_ISLNK(i.external_attr>>16):raise ValueError("Unsafe or duplicate ZIP path: "+repr(i.filename))
        seen.add(key)
        yield i
def recover(label,pin):
    root=pathlib.Path("recovered")/label;root.mkdir(parents=True,exist_ok=False)
    outer=root/"original.zip"
    req=urllib.request.Request(f"https://api.github.com/repos/techrote/cybersand/actions/artifacts/{pin['artifact_id']}/zip",headers={"Authorization":"Bearer "+os.environ["GITHUB_TOKEN"],"Accept":"application/vnd.github+json","User-Agent":"cybersand007-windows-delivery-recovery"})
    with urllib.request.build_opener(Redirect).open(req,timeout=120) as response,outer.open("xb") as f:shutil.copyfileobj(response,f)
    if outer.stat().st_size!=pin["bytes"] or sha(outer)!=pin["sha256"]:raise ValueError("Original artifact identity mismatch")
    print("AUTHENTICATED_OUTER",label,pin["bytes"],pin["sha256"],flush=True)
    diag=root/"diagnostics";diag.mkdir()
    receipt={"schema":"cybersand.windows-delivery-recovery.existing-products.v1","checkpoint":label,"original_artifact":pin,"packages":[],"diagnostics":[],"launch_acceptance":False,"physical_acceptance":False,"merge_authorized":False}
    with zipfile.ZipFile(outer) as z:
        entries=list(members(z))
        for arm,(size,expected) in pin["packages"].items():
            filename=f"CYBERSAND-007-{arm}-Windows.zip"
            matches=[i for i in entries if pathlib.PurePosixPath(i.filename).name==filename]
            if len(matches)!=1 or matches[0].file_size!=size:raise ValueError("Product member/size mismatch: "+filename)
            target=root/"products"/arm/filename;target.parent.mkdir(parents=True)
            with z.open(matches[0]) as src,target.open("xb") as dst:shutil.copyfileobj(src,dst)
            actual=sha(target)
            if actual!=expected:raise ValueError("Product hash mismatch: "+filename)
            with zipfile.ZipFile(target) as inner:
                count=len(list(members(inner)))
                bad=inner.testzip()
                if bad:raise ValueError("Product CRC failure: "+bad)
            row={"arm":arm,"file":filename,"original_member":matches[0].filename,"bytes":size,"sha256":actual,"safe_unique_members":count,"crc":"PASS"}
            receipt["packages"].append(row);print("RECOVERED_PRODUCT",json.dumps(row),flush=True)
        for i in entries:
            p=pathlib.PurePosixPath(i.filename)
            if i.is_dir() or not (p.parts[0] in ("receipts","acquisition") or len(p.parts)==1) or p.suffix.lower() not in (".json",".log",".txt",".csv",".md",".png"):continue
            if i.file_size>33554432:raise ValueError("Unbounded diagnostic: "+i.filename)
            data=z.read(i);dest=diag/p;dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(data)
            receipt["diagnostics"].append({"path":i.filename,"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest()})
        execution=diag/"windows-execution.json"
        if not execution.is_file():raise ValueError("Original windows-execution receipt missing")
        print("ORIGINAL_EXECUTION_RECEIPT",label,execution.read_text(encoding="utf-8-sig"),flush=True)
        for f in sorted((diag/"receipts").rglob("*.log")):
            if f.stat().st_size<32768:print("ORIGINAL_DIAGNOSTIC",label,f.relative_to(diag),f.read_text(encoding="utf-8-sig",errors="replace"),flush=True)
    (diag/"recovery-receipt.json").write_text(json.dumps(receipt,indent=2)+"\n",encoding="utf-8")
    outer.unlink()
for label,pin in reversed(list(PINS.items())):recover(label,pin)
