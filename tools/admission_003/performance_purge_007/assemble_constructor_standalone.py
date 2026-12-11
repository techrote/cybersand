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
from types import SimpleNamespace
import urllib.request
import zipfile

HERE=Path(__file__).resolve().parent
SOURCE="8eed45faa2033888e109a1a907e84950cec386f6"
TREE="9c38075f3ed762ff246de1948956bdb9801c70ed"
BASE="cb372da107f94e37d151ad29543889fec035fc38"
COMPILED="7e7eb82e0294cef0bb77d38a621ee171d1de5427"
RAPIER_SOURCE="ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"
RAPIER_RECORDED_APPLICATION="927cc44c46c9cfacd5017806d0f2bb51ea079a15"
RETAINED_NATIVE_SOURCE="5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
ORIGINAL_HELPERS="93861842884ccfdda9e0909109490258ad66dfea"
RECOVERY="483261d29f9e42524279567962a50fc8ce65e49d"
RECOVERY_BLOB="5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
ROOT="tools/admission_003/performance_purge_007/"
CARRIER={"id":16474547187,"bytes":99631566,
    "sha256":"b1942ef2edf373efc0873dc91d3ce5d7d3ae9a855379445252087e84e7d84a96"}
PACKAGE={"file":"CYBERSAND-007-selected-007-Windows.zip","bytes":99631376,
    "sha256":"b779ac805f5572be98b9268e2a8c47027f0ab2fbb1fb8c33ff959fef007d4ceb",
    "source":BASE,"tree":"9d606375f66f302450c3b725839c341a6dc55152"}
CARRIER_MANIFEST="c90a8ce0524c60fc413d8fe8921b693ea0a433d7db8de2f524377a41489b0ae7"
NATIVE="275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"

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

def build(repo,output):
    repo=repo.resolve(strict=True);output=output.resolve()
    require(not output.exists(),"Preserve prior products; choose a fresh output")
    output.mkdir(parents=True)
    receipts=output/"receipts";receipts.mkdir()
    helper_dir=output/"pinned-helpers";helper_dir.mkdir()
    report={"schema":"cybersand007.fresh-constructor-standalone-construction.v1",
        "status":"FAIL","source":SOURCE,"tree":TREE,"compiled_source":COMPILED,
        "native_sha256":NATIVE,"native_build":False,"application_execution":False,
        "application_qualification":"Separate external controls required before recommendation",
        "physical_acceptance":False,"merge_authorized":False}
    def save():
        (receipts/"CONSTRUCTOR-CONSTRUCTION.json").write_text(
            json.dumps(report,sort_keys=True,indent=2,allow_nan=False)+"\n",encoding="utf-8")
    save()
    try:
        require(git(repo,"rev-parse","HEAD").decode().strip()==SOURCE and
                git(repo,"rev-parse","HEAD^{tree}").decode().strip()==TREE,
                "Exact combined application checkout required")
        for source in (BASE,COMPILED,RAPIER_SOURCE,RAPIER_RECORDED_APPLICATION,
                       RETAINED_NATIVE_SOURCE,ORIGINAL_HELPERS,RECOVERY):
            fetch(repo,source)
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
                inspection["archive_and_extracted_immutable_files"]==1926,
                "Original corrected carrier inventory differs")
        report["carrier"]={"artifact":CARRIER,"package":PACKAGE,"integrity":inspection}
        producer_zip=helper_dir/"native-constructor007-original.zip"
        acquire({"id":selection["producer_artifact"],"bytes":selection["archive_bytes"],
                 "sha256":selection["archive_sha256"]},producer_zip)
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
            profile["description"]="Exact fresh constructor application; "+name+" existing007 settings. C2, native constructor and owner handoff corrections remain active in both profiles."
            chosen.append(profile)
        profile_path=receipts/"CONSTRUCTOR-PROFILES.json"
        pack.write_json(profile_path,{"default_profile":"candidate","profiles":chosen})
        staged=output/"standalone"
        args=SimpleNamespace(repo=repo,source=SOURCE,arm="water-transition-007",
            native=producer/selection["native"]["file"],native_overlay="constructor007",
            rapier=carrier/pack.RAPIER,cli=carrier/pack.CLI,engine_package=inner,
            engine_notices=None,vc_runtime=None,hydrate_root=[carrier],profiles=profile_path,
            output=staged,zip=None)
        manifest=pack.make_package(args)
        runtime=manifest["runtime"]["native"]
        require(runtime["original_compiled_source"]==COMPILED and runtime["sha256"]==NATIVE
                and runtime["explicit_producer_overlay"]["complete_scope_input_count"]==163
                and runtime["explicit_producer_overlay"]["complete_scope_equivalent"] is True,
                "Fresh portable native identity differs")
        provenance=staged/"provenance"
        patch=provenance/"CONSTRUCTOR-APPLICATION-SOURCE-PATCH.diff"
        patch.write_bytes(git(repo,"diff","--binary","--full-index",BASE,SOURCE,"--"))
        source_record={"source":SOURCE,"tree":TREE,"base":BASE,"compiled_native_source":COMPILED,
            "compiled_native_tree":selection["compiled_tree"],"native_sha256":NATIVE,
            "changed_files":git(repo,"diff","--name-only",BASE,SOURCE,"--").decode().splitlines(),
            "source_patch_sha256":pack.sha(patch),"producer_run":selection["producer_run"],
            "producer_artifact":selection["producer_artifact"],
            "original_control_receipts":"Separate external qualification and portable execution artifacts",
            "constructor_corrections_in_all_profiles":True,"physical_acceptance":False,"merge_authorized":False}
        pack.write_json(provenance/"CONSTRUCTOR-APPLICATION-SOURCE.json",source_record)
        guide=(
            "# Separate Workbench and Water Lab transition candidate\n\n"
            "Experimental / Draft / HOLD. This archive is a separate application; sealed Kit004 and C2 are unchanged.\n\n"
            "Run 000PLAY.bat for ordinary Workbench play. 001CONFIGURE.bat selects existing candidate or literal settings. "
            "Both profiles include the C2 copy corrections, the fresh native constructor correction and the reviewed owner handoff correction. "
            "The literal profile does not revert those source changes. Use the separate original C2/Kit004 products as source references.\n\n"
            "002BENCHMARK.bat uses the original common observer. It does not select a Water Feel coverage/oriented benchmark; "
            "use the application’s original Water Lab controls for ordinary interaction. A separately bound Water Feel benchmark add-on has its own qualification.\n\n"
            "Exact application source "+SOURCE+", tree "+TREE+". Genuine native compiled source "+COMPILED+
            ", DLL SHA256 "+NATIVE+". The original producer archive, unchanged manifests/full163-input custody, "
            "original committed B pointer/provenance and complete application source patch are preserved under provenance/.\n\n"
            "The default retains selected CPU settings while optional graphics experiments remain OFF. "
            "Construction is not application execution or hardware acceptance. The separate delivery receipt identifies actual original controls "
            "and ordinary portable launches; do not infer these from the archive existing. No merge permission is granted.\n")
        guide_path=staged/"CONSTRUCTOR-OWNER-GUIDE.md";guide_path.write_text(guide,encoding="utf-8")
        for path in (patch,provenance/"CONSTRUCTOR-APPLICATION-SOURCE.json",guide_path):
            manifest["files_sha256"][path.relative_to(staged).as_posix()]=pack.sha(path)
        manifest["source_transformations"].append("Recoverable full combined source patch and explicit fresh constructor owner scope")
        pack.write_json(staged/"PACKAGE.json",manifest)
        (staged/"PACKAGE.sha256").write_text(pack.sha(staged/"PACKAGE.json")+"\n",encoding="ascii")
        product=output/"product";product.mkdir()
        archive_path=product/"CYBERSAND-007-Workbench-WaterLab-Candidate-Windows.zip"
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
        pack.write_json(product/"CONSTRUCTOR-PRODUCT.json",report)
    except Exception as error:
        report["error"]=type(error).__name__+": "+str(error)
    save()
    print("CONSTRUCTOR_PORTABLE_PRODUCT "+json.dumps({k:report.get(k) for k in
        ("status","error","archive","package_sha256","compiled_source","native_sha256","application_execution")}),flush=True)
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    return int(build(args.repo,args.output)["status"]!="PASS")

if __name__=="__main__":
    raise SystemExit(main())
