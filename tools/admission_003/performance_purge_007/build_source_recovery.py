#!/usr/bin/env python3
"""Produce exact independently applicable binary patches and verify every target tree."""
from __future__ import annotations
import argparse, hashlib, json, os, re, subprocess, tempfile, zipfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]
REPORT_ROOT = "tools/admission_003/performance_purge_007/"
DOCUMENTS = [
 "CYBERSAND-007-PERFORMANCE-PURGE-REPORT.md",
 "CYBERSAND-007-FEATURE-DECISION-MATRIX.json",
 "CYBERSAND-007-PERFORMANCE-REGRESSION-MAP.json",
 "CYBERSAND-007-Recovery-Index.json",
 "CYBERSAND-007-INDEPENDENT-REVIEW.json",
 "CYBERSAND-007-EXECUTED-FOCUSED-EVIDENCE.json",
 "WINDOWS-PRODUCT-INDEX.json","README-OWNER.md",
 "CONSTRUCTOR-NATIVE-PRODUCER-DELIVERY.json",
 "WATER-TRANSITION-NATIVE-EQUIVALENCE.json",
 "WATERLAB-FAILURE-OPERANDS-007.json",
 "WATERLAB-CONSTRUCTOR-SOURCE-REVIEW-007.json",
 "MATURE-WINDOWS-ADVERSE-ADDENDUM-007.json",
 "USABLE-COPY-RESULTS-007.md","USABLE-COPY-RESULTS-007.json",
 "USABLE-COPY-RAW-POPULATION-007.json"]
def require(ok, message):
    if not ok:
        raise ValueError(message)
def git(*args, env=None):
    return subprocess.check_output(["git","-C",str(ROOT),*map(str,args)],
        env=env or os.environ, timeout=240)
def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()
def write(path, value):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8",newline="\n")
def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--request",type=Path,required=True)
    ap.add_argument("--output",type=Path,required=True)
    a=ap.parse_args()
    request=json.loads(a.request.read_text(encoding="utf-8"))
    require(request["schema"]=="cybersand007.source-patch-recovery-request.v1"
        and request["merge_authorized"] is False and request["physical_acceptance"] is False
        and request["native_build"] is False and request["full_campaign"] is False,"Wrong recovery scope")
    base=request["base"]["source"]
    sources={base,request["documentation_source"],*(row["source"] for row in request["arms"])}
    require(all(re.fullmatch("[0-9a-f]{40}",s) for s in sources),"Exact source identities required")
    require(len({row["id"] for row in request["arms"]})==len(request["arms"])
        and all(re.fullmatch("[a-z0-9-]+",row["id"]) for row in request["arms"]),"Ambiguous recovery names")
    output=a.output.resolve()
    require(not output.exists(),"Preserve prior recovery outputs")
    output.mkdir(parents=True)
    stage=output/"source-recovery";stage.mkdir()
    report={"schema":"cybersand007.source-patch-recovery.v1","status":"FAIL",
        "scope":"Source recovery only; no application, numerical, performance or native build acceptance",
        "base":request["base"],"documentation_source":request["documentation_source"],
        "orchestration_source":os.environ.get("GITHUB_SHA"),"patches":[],
        "physical_acceptance":False,"merge_authorized":False}
    try:
        # Exact one-commit snapshots suffice: patches need the two full trees,
        # not an expanded historical checkout or arbitrary archive contents.
        git("-c","filter.lfs.required=false","fetch","--no-tags","--depth=1","origin",*sorted(sources))
        require(git("rev-parse",base+"^{tree}").decode().strip()==request["base"]["tree"],"Base tree mismatch")
        for arm in request["arms"]:
            source=arm["source"]
            tree=git("rev-parse",source+"^{tree}").decode().strip()
            require(not arm.get("tree") or tree==arm["tree"],"Target tree mismatch: "+arm["id"])
            patch=stage/"patches"/(arm["id"]+".patch")
            patch.parent.mkdir(exist_ok=True)
            with patch.open("xb") as stream:
                subprocess.run(["git","-C",str(ROOT),"diff","--binary","--full-index","--no-renames",
                    "--no-ext-diff","--no-textconv",base,source,"--"],check=True,timeout=240,stdout=stream)
            require(patch.stat().st_size<=64*1024*1024,"Source patch exceeds bounded64MiB: "+arm["id"])
            print("SOURCE_PATCH_BYTES",arm["id"],patch.stat().st_size,flush=True)
            with tempfile.TemporaryDirectory(prefix="cybersand007-patch-index-") as tmp:
                env={**os.environ,"GIT_INDEX_FILE":str(Path(tmp)/"index"),"GIT_LFS_SKIP_SMUDGE":"1"}
                git("read-tree",base,env=env)
                git("apply","--cached","--binary","--whitespace=nowarn",str(patch),env=env)
                reconstructed=git("write-tree",env=env).decode().strip()
            require(reconstructed==tree,"Recovery patch does not reconstruct exact target: "+arm["id"])
            report["patches"].append({**arm,"tree":tree,"patch":patch.relative_to(stage).as_posix(),
                "bytes":patch.stat().st_size,"sha256":digest(patch),
                "reconstructed_tree":reconstructed,"verification":"PASS"})
            print("SOURCE_PATCH_VERIFIED",arm["id"],source,tree,patch.stat().st_size,flush=True)
        for name in DOCUMENTS:
            path=stage/"checkpoint013"/name
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(git("show",request["documentation_source"]+":"+REPORT_ROOT+name))
        write(stage/"SOURCE-REQUEST.json",request)
        report["status"]="PASS"
        report["files"]={path.relative_to(stage).as_posix():{"bytes":path.stat().st_size,"sha256":digest(path)}
            for path in sorted(stage.rglob("*")) if path.is_file()}
        write(stage/"SOURCE-RECOVERY-RECEIPT.json",report)
        readme=(
          "# CyberSand007 checkpoint013 source recovery\n\n"
          "Experimental / Draft / HOLD. This archive contains source patches and the published checkpoint013 reports, not Windows executables.\n\n"
          "Every patch is independent and applies to published B "+base+". Do not stack them. "
          "Accepted main remains an exact source/portable reference; this archive does not include a giant reverse patch deleting B historical evidence. "
          "Use a fresh checkout or worktree at that exact base, then run "
          "git apply --index --binary patches/selected-c2.patch (substitute the chosen arm). "
          "Run git write-tree and compare with SOURCE-RECOVERY-RECEIPT.json. "
          "The hosted recovery job independently applied every patch to a fresh Git index and required the exact recorded target tree, including file modes.\n\n"
          "Selected C2 is the delivered CPU-copy candidate at checkpoint013. The combined Water transition is preserved as a pending isolated candidate; "
          "a patch existing does not imply its application controls or physical acceptance passed. "
          "Historical donors and the ABC integration remain separate alternatives. Original raw actor-copy populations are included; "
          "other raw hosted evidence and the Windows products are linked by the checkpoint indices and retain their stated expiry.\n\n"
          "Original earlier local alternatives remain in recovery004, whose exact URL and hashes are in SOURCE-REQUEST.json. "
          "No abbreviated local commit is represented as an authenticated public GitHub source. "
          "No original contract, adverse result, merge restriction or physical GPU requirement is waived.\n")
        (stage/"README.md").write_text(readme,encoding="utf-8",newline="\n")
        archive=output/"CYBERSAND-007-Checkpoint013-Source-Recovery.zip"
        with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
            for path in sorted(stage.rglob("*")):
                if path.is_file(): z.write(path,path.relative_to(stage).as_posix())
        with zipfile.ZipFile(archive) as z:
            require(z.testzip() is None,"Recovery archive CRC failed")
        report["archive"]={"file":archive.name,"bytes":archive.stat().st_size,"sha256":digest(archive)}
    except Exception as error:
        report["error"]=type(error).__name__+": "+str(error)
        report["status"]="FAIL"
    write(output/"SOURCE-RECOVERY-RESULT.json",report)
    print("SOURCE_RECOVERY_RESULT",json.dumps({k:report.get(k) for k in
        ("status","error","archive","documentation_source")}),flush=True)
    return 0 if report["status"]=="PASS" else 1
if __name__=="__main__":
    raise SystemExit(main())
