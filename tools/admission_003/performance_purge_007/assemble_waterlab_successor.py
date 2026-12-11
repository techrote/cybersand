#!/usr/bin/env python3
"""Construct one separate fresh-native portable; no native build or app campaign.

Original C2/Kit004 archives remain unchanged. Application qualification and final
ordinary portable launches have separate receipts; construction is not admission.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import urllib.request
import zipfile

HERE=Path(__file__).resolve().parent
SOURCE="311da0ce40a1f18a0913cead9e554f1f259e0502"
TREE="40a3a1639493967862c950aaf5d8a23217368def"
BASE="8eed45faa2033888e109a1a907e84950cec386f6"
COMPILED="7e7eb82e0294cef0bb77d38a621ee171d1de5427"
RAPIER_SOURCE="ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
RAPIER_RECORDED_APPLICATION="927cc44c46c9cfacd5017806d0f2bb51ea079a15"
RETAINED_NATIVE_SOURCE="5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
ORIGINAL_HELPERS="93861842884ccfdda9e0909109490258ad66dfea"
RECOVERY="483261d29f9e42524279567962a50fc8ce65e49d"
RECOVERY_BLOB="5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
ROOT="tools/admission_003/performance_purge_007/"
CARRIER={"id":16484187542,"bytes":109986302,
    "sha256":"dd1f7f0fc713e3c0bb1497e2f1099e07da99f76aff11616a8bf069fe46501a39"}
PACKAGE={"file":"CYBERSAND-007-Workbench-WaterLab-Candidate-Windows.zip","bytes":109986080,
    "sha256":"e737eadc28ec42373fb333511e13c1713294f30eb83f3328467d0e0f751c18cd",
    "source":BASE,"tree":"9c38075f3ed762ff246de1948956bdb9801c70ed"}
CARRIER_MANIFEST="160e4b9fae2d0aad281439115c0584db650367240d2cc78a7c460a04694e50ef"
NATIVE="275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
CHANGED={
    "godot/scripts/simulation_worker.gd":"ab22c11d87f48c7aac584987ba4f24437450e7f2",
    "godot/tests/test_waterlab_owner_transition_007.gd":"b69e656e04bdd76e1b1c00f1dd81a96b4a50195b",
}

def require(value,message):
    if not value:
        raise ValueError(message)

def git(repo,*arguments):
    return subprocess.check_output(["git","-C",str(repo),*arguments],
        env={**os.environ,"GIT_LFS_SKIP_SMUDGE":"1"},timeout=180)

def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    require(spec is not None and spec.loader is not None,"Pinned helper absent")
    module=importlib.util.module_from_spec(spec);sys.modules[name]=module
    spec.loader.exec_module(module)
    return module

def fetch(repo,source):
    if subprocess.run(["git","-C",str(repo),"cat-file","-e",source+"^{commit}"],
            stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode:
        subprocess.run(["git","-C",str(repo),"-c","filter.lfs.required=false","fetch",
            "--no-tags","--depth=1","origin",source],check=True,timeout=240)

def build(repo,output,request):
    repo=repo.resolve(strict=True);output=output.resolve()
    fixed_request={"schema":"cybersand007.waterlab-successor-portable-request.v1",
        "id":"waterlab-successor-portable-001","source":SOURCE,"tree":TREE,
        "compiled_source":COMPILED,"carrier_artifact":16484187542,"native_build":False,
        "full_campaign":False,"public_waterlab_success_inferred":False,"merge_authorized":False}
    require(json.loads(Path(request).read_text(encoding="utf-8"))==fixed_request,
            "Fixed reviewed successor request differs")
    require(not output.exists(),"Preserve prior products; choose a fresh output")
    output.mkdir(parents=True)
    receipts=output/"receipts";receipts.mkdir()
    helper_dir=output/"pinned-helpers";helper_dir.mkdir()
    report={"schema":"cybersand007.waterlab-successor-standalone-construction.v1",
        "status":"FAIL","source":SOURCE,"tree":TREE,"compiled_source":COMPILED,
        "native_sha256":NATIVE,"native_build":False,"application_execution":False,
        "application_qualification":"Separate external controls required before recommendation",
        "physical_acceptance":False,"merge_authorized":False}
    def save():
        (receipts/"SUCCESSOR-CONSTRUCTION.json").write_text(
            json.dumps(report,sort_keys=True,indent=2,allow_nan=False)+"\n",encoding="utf-8")
    save()
    try:
        require(git(repo,"rev-parse","HEAD").decode().strip()==SOURCE and
                git(repo,"rev-parse","HEAD^{tree}").decode().strip()==TREE,
                "Exact combined application checkout required")
        for source in (BASE,COMPILED,RAPIER_SOURCE,RAPIER_RECORDED_APPLICATION,
                       RETAINED_NATIVE_SOURCE,ORIGINAL_HELPERS,RECOVERY):
            fetch(repo,source)
        require(git(repo,"rev-parse",BASE+"^{tree}").decode().strip()==PACKAGE["tree"],
                "Exact predecessor tree differs")
        changed=git(repo,"diff","--name-only","--no-renames",BASE,SOURCE,"--").decode().splitlines()
        require(sorted(changed)==sorted(CHANGED),"Successor must change exactly two reviewed source files")
        for name,blob in CHANGED.items():
            require(git(repo,"rev-parse",SOURCE+":"+name).decode().strip()==blob,
                    "Reviewed successor blob differs: "+name)
            require(git(repo,"ls-tree",SOURCE,"--",name).decode().startswith("100644 blob "),
                    "Unexpected source file mode")
        report["reviewed_source_delta"]={"base":BASE,"base_tree":PACKAGE["tree"],"source":SOURCE,
            "tree":TREE,"files":CHANGED,"exactly_two_files":True,
            "native_inputs_changed":False,"no_new_native_build":True}
        # Original helper bytes are read from immutable source. Only the reviewed
        # fresh-native packager/overlay and fixed new selection come from this job.
        helpers=["Launch.ps1","README-OWNER.md","gameplay_probe.gd","collect_windows_metrics.ps1"]
        for name in helpers:
            (helper_dir/name).write_bytes(git(repo,"show",ORIGINAL_HELPERS+":"+ROOT+name))
        for name in ("package_portable.py","constructor_native_overlay.py","constructor-producer-selection.json"):
            shutil.copyfile(HERE/name,helper_dir/name)
        original=git(repo,"show",RECOVERY+":"+ROOT+"windows_recovery.py")
        require(hashlib.sha1(b"blob "+str(len(original)).encode()+b"\0"+original).hexdigest()==RECOVERY_BLOB,
                "Original executed complete package reader differs")
        recovery_path=helper_dir/"windows_recovery.py";recovery_path.write_bytes(original)
        recovery=load("constructor007_original_recovery",recovery_path)
        sys.path.insert(0,str(helper_dir))
        pack=load("constructor007_packager",helper_dir/"package_portable.py")
        selection=json.loads((helper_dir/"constructor-producer-selection.json").read_text())
        require(selection["compiled_source"]==COMPILED and selection["native"]["sha256"]==NATIVE,
                "Wrong fixed fresh producer selection")
        report["helper_sources"]={"original":ORIGINAL_HELPERS,"recovery":RECOVERY,
            "orchestration_source":os.environ.get("GITHUB_SHA"),
            "files_sha256":{p.name:pack.sha(p) for p in helper_dir.iterdir() if p.is_file()}}
        def acquire(artifact,target):
            token=os.environ.get("GITHUB_TOKEN","")
            require(bool(token),"Read-only Actions artifact credential unavailable")
            request=urllib.request.Request(
                "https://api.github.com/repos/techrote/cybersand/actions/artifacts/"+str(artifact["id"])+"/zip",
                headers={"Authorization":"Bearer "+token,"Accept":"application/vnd.github+json",
                         "User-Agent":"cybersand007-fresh-native-portable"})
            with urllib.request.build_opener(recovery.SafeRedirect).open(request,timeout=120) as source,target.open("xb") as stream:
                shutil.copyfileobj(source,stream)
            recovery.check_file(target,artifact)
        outer=output/"selected-carrier-artifact.zip";acquire(CARRIER,outer)
        inner=output/PACKAGE["file"]
        with zipfile.ZipFile(outer) as archive:
            recovery.safe_members(archive)
            require([i.filename for i in archive.infolist() if not i.is_dir()]==[PACKAGE["file"]],
                    "Original corrected carrier member differs")
            require(archive.testzip() is None,"Carrier wrapper CRC differs")
            with archive.open(PACKAGE["file"]) as source,inner.open("xb") as destination:
                shutil.copyfileobj(source,destination)
        carrier=output/"carrier"
        carrier_manifest,inspection=recovery.inspect_package(inner,PACKAGE,carrier)
        require(inspection["manifest_sha256"]==CARRIER_MANIFEST and
                inspection["archive_and_extracted_immutable_files"]==1955,
                "Original corrected carrier inventory differs")
        report["carrier"]={"artifact":CARRIER,"package":PACKAGE,"integrity":inspection}
        producer_zip=helper_dir/"native-constructor007-original.zip"
        shutil.copyfile(carrier/"provenance/native-producer-original.zip",producer_zip)
        require(producer_zip.stat().st_size==selection["archive_bytes"]
                and pack.sha(producer_zip)==selection["archive_sha256"],
                "Unchanged original native producer archive in carrier differs")
        producer=helper_dir/"native-overlay-constructor007";producer.mkdir()
        with zipfile.ZipFile(producer_zip) as archive:
            members=recovery.safe_members(archive)
            for entry in members:
                name=entry.filename
                require(not entry.is_dir() and Path(name).name==name and ":" not in name
                        and "\\" not in name and not stat.S_ISLNK(entry.external_attr>>16),
                        "Unexpected original producer path")
                with archive.open(entry) as source,(producer/name).open("xb") as destination:
                    shutil.copyfileobj(source,destination)
            require(archive.testzip() is None,"Producer CRC failed")
        profiles=json.loads((carrier/"profiles.json").read_text())
        chosen=[]
        for name in ("literal","candidate"):
            matches=[p for p in profiles if p["name"]==name]
            require(len(matches)==1,"Original profile is absent or ambiguous")
            profile=dict(matches[0])
            profile["description"]="Exact Water Lab acknowledgement successor; "+name+" existing007 settings. C2, native constructor, owner handoff and common pause acknowledgement corrections remain active in both profiles."
            chosen.append(profile)
        profile_path=receipts/"SUCCESSOR-PROFILES.json"
        pack.write_json(profile_path,{"default_profile":"candidate","profiles":chosen})
        staged=output/"standalone"
        args=SimpleNamespace(repo=repo,source=SOURCE,arm="waterlab-candidate-002",
            native=producer/selection["native"]["file"],native_overlay="constructor007",
            rapier=carrier/pack.RAPIER,cli=carrier/pack.CLI,engine_package=inner,
            engine_notices=None,vc_runtime=None,hydrate_root=[carrier],profiles=profile_path,
            output=staged,zip=None)
        manifest=pack.make_package(args)
        payload_changes=sorted(name for name in set(carrier_manifest["source_files"])|set(manifest["source_files"])
                               if carrier_manifest["source_files"].get(name)!=manifest["source_files"].get(name))
        require(payload_changes==sorted(CHANGED),"Packaged source delta exceeds the two reviewed blobs")
        for name in CHANGED:
            require(manifest["source_files"][name]==hashlib.sha256(git(repo,"show",SOURCE+":"+name)).hexdigest(),
                    "Delivered successor source bytes differ: "+name)
        for name in (pack.NATIVE,pack.RAPIER,pack.CLI,*carrier_manifest["engine"]):
            require(pack.sha(staged/name)==pack.sha(carrier/name),"Protected runtime/engine bytes changed: "+name)
        report["packaged_source_delta"]=payload_changes
        runtime=manifest["runtime"]["native"]
        require(runtime["original_compiled_source"]==COMPILED and runtime["sha256"]==NATIVE
                and runtime["explicit_producer_overlay"]["complete_scope_input_count"]==163
                and runtime["explicit_producer_overlay"]["complete_scope_equivalent"] is True,
                "Fresh portable native identity differs")
        provenance=staged/"provenance"
        predecessor=provenance/"predecessor-8eed";predecessor.mkdir()
        for source_name,target_name in (
            ("PACKAGE.json","PACKAGE.json"),("PACKAGE.sha256","PACKAGE.sha256"),
            ("provenance/CONSTRUCTOR-APPLICATION-SOURCE.json","CONSTRUCTOR-APPLICATION-SOURCE.json"),
            ("provenance/CONSTRUCTOR-APPLICATION-SOURCE-PATCH.diff","CONSTRUCTOR-APPLICATION-SOURCE-PATCH.diff"),
            ("provenance/native-runtime-overlay.json","native-runtime-overlay.json"),
            ("CONSTRUCTOR-OWNER-GUIDE.md","CONSTRUCTOR-OWNER-GUIDE.md")):
            shutil.copyfile(carrier/source_name,predecessor/target_name)
        for path in predecessor.iterdir():
            manifest["files_sha256"][path.relative_to(staged).as_posix()]=pack.sha(path)
        predecessor_record={"artifact":CARRIER,"archive":PACKAGE,"manifest_sha256":CARRIER_MANIFEST,
            "scope":"Immutable prior ordinary-qualified product; failed public Water Feel campaign remains separately retained",
            "prior_public_application":{"run":48706916918,"artifact":16485171874,
                "sha256":"5574ab430d114ca217f29ce27927d60278cc10416dd24aac78290ce3c8975aa9",
                "receipt_sha256":"86bb35bef4d73df6e7e4d3ed6cbf4fbfa477b7f11f98660e0b77d4dfea186e3a",
                "overall_status":"failed"},
            "sealed_predecessor_modified":False}
        pack.write_json(predecessor/"CARRIER.json",predecessor_record)
        manifest["files_sha256"][(predecessor/"CARRIER.json").relative_to(staged).as_posix()]=pack.sha(predecessor/"CARRIER.json")
        patch=provenance/"WATERLAB-SUCCESSOR-SOURCE-PATCH.diff"
        patch.write_bytes(git(repo,"diff","--binary","--full-index","--no-renames",
                              "--no-ext-diff","--no-textconv",BASE,SOURCE,"--"))
        with tempfile.TemporaryDirectory(prefix="cybersand007-successor-index-") as temporary:
            patch_env={**os.environ,"GIT_INDEX_FILE":str(Path(temporary)/"index"),"GIT_LFS_SKIP_SMUDGE":"1"}
            for arguments in (("read-tree",BASE),("apply","--cached","--binary","--whitespace=nowarn",str(patch))):
                subprocess.run(["git","-C",str(repo),*arguments],env=patch_env,check=True,timeout=120)
            recovered=subprocess.check_output(["git","-C",str(repo),"write-tree"],env=patch_env,timeout=120).decode().strip()
        require(recovered==TREE,"Exact successor patch failed full-tree reconstruction")
        report["source_patch_reconstruction"]={"base":BASE,"expected_tree":TREE,"recovered_tree":recovered,"status":"PASS"}

        source_record={"source":SOURCE,"tree":TREE,"base":BASE,"compiled_native_source":COMPILED,
            "compiled_native_tree":selection["compiled_tree"],"native_sha256":NATIVE,
            "changed_files":git(repo,"diff","--name-only",BASE,SOURCE,"--").decode().splitlines(),
            "source_patch_sha256":pack.sha(patch),"producer_run":selection["producer_run"],
            "producer_artifact":selection["producer_artifact"],
            "original_control_receipts":"Separate external qualification and portable execution artifacts",
            "source_corrections_in_all_profiles":True,"physical_acceptance":False,"merge_authorized":False}
        pack.write_json(provenance/"WATERLAB-SUCCESSOR-SOURCE.json",source_record)
        guide=(
            "# Water Lab candidate revision 002\n\n"
            "Experimental / Draft / HOLD. This archive is a separately identified successor; sealed Kit004, C2 and the original8eed transition candidate are unchanged.\n\n"
            "Run 000PLAY.bat for ordinary Workbench play. 001CONFIGURE.bat selects existing candidate or literal settings. "
            "Both profiles include the C2 copy corrections, the retained native constructor correction, reviewed owner handoff and existing common pause acknowledgement publication. "
            "The literal profile does not revert those source changes. Use the separate original C2/Kit004 products as source references.\n\n"
            "002BENCHMARK.bat uses the original common observer. It does not select a Water Feel coverage/oriented benchmark; "
            "use the application’s original Water Lab controls for ordinary interaction. A separately bound Water Feel benchmark add-on has its own qualification.\n\n"
            "Exact application source "+SOURCE+", tree "+TREE+". Genuine native compiled source "+COMPILED+
            ", DLL SHA256 "+NATIVE+". The original producer archive, unchanged manifests/full163-input custody, "
            "original committed B pointer/provenance, prior8eed manifest and source patch, and exact two-file successor patch are preserved under provenance/.\n\n"
            "The default retains selected CPU settings while optional graphics experiments remain OFF. "
            "Construction is not application execution or hardware acceptance. The separate delivery receipt identifies actual original controls "
            "and ordinary portable launches; do not infer these from the archive existing. No merge permission is granted.\n")
        guide_path=staged/"WATERLAB-OWNER-GUIDE.md";guide_path.write_text(guide,encoding="utf-8")
        for path in (patch,provenance/"WATERLAB-SUCCESSOR-SOURCE.json",guide_path):
            manifest["files_sha256"][path.relative_to(staged).as_posix()]=pack.sha(path)
        manifest["source_transformations"].append("Recoverable exact two-file successor patch, retained8eed manifest/source provenance and unchanged genuine7e runtime")
        pack.write_json(staged/"PACKAGE.json",manifest)
        (staged/"PACKAGE.sha256").write_text(pack.sha(staged/"PACKAGE.json")+"\n",encoding="ascii")
        product=output/"product";product.mkdir()
        archive_path=product/"CYBERSAND-007-WaterLab-Candidate-002-Windows.zip"
        with zipfile.ZipFile(archive_path,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as archive:
            for path in sorted(staged.rglob("*")):
                if path.is_file():
                    archive.write(path,path.relative_to(staged).as_posix())
        arm={"file":archive_path.name,"bytes":archive_path.stat().st_size,"sha256":pack.sha(archive_path),
             "source":SOURCE,"tree":TREE}
        _,readback=recovery.inspect_package(archive_path,arm,output/"readback")
        report.update(status="PASS",archive=arm,readback=readback,runtime=manifest["runtime"],
            default_profile=manifest["default_profile"],package_sha256=pack.sha(staged/"PACKAGE.json"),
            source_patch_sha256=pack.sha(patch),producer_archive=selection)
        pack.write_json(product/"SUCCESSOR-PRODUCT.json",report)
    except Exception as error:
        report["error"]=type(error).__name__+": "+str(error)
    save()
    print("SUCCESSOR_PORTABLE_PRODUCT "+json.dumps({k:report.get(k) for k in
        ("status","error","archive","package_sha256","compiled_source","native_sha256","application_execution")}),flush=True)
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--request",type=Path,required=True)
    args=parser.parse_args()
    return int(build(args.repo,args.output,args.request)["status"]!="PASS")

if __name__=="__main__":
    raise SystemExit(main())
