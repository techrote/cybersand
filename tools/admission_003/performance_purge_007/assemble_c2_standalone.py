#!/usr/bin/env python3
"""Assemble the separate exact C2 candidate from existing authenticated bytes.

The caller owns the prerequisite original qualification and any later ordinary
launch. This driver never builds native code or changes sealed Kit004.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
from types import SimpleNamespace
import urllib.request
import zipfile

SOURCE = "95016ffcb4cb6315a30498928ff9cd7ee1645e35"
TREE = "dbf8919aa82bb04ae9a0c5b7e99236acf5950f46"
BASE = "cb372da107f94e37d151ad29543889fec035fc38"
HELPERS = "93861842884ccfdda9e0909109490258ad66dfea"
HELPER_TREE = "24b35701e297cb2e1240b85ab54a4e4af15c60c8"
RECOVERY = "483261d29f9e42524279567962a50fc8ce65e49d"
RECOVERY_BLOB = "5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
ROOT = "tools/admission_003/performance_purge_007/"
COMPILED_NATIVE = "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
NATIVE = "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
CARRIER = {"id":16474547187, "bytes":99631566,
           "sha256":"b1942ef2edf373efc0873dc91d3ce5d7d3ae9a855379445252087e84e7d84a96"}
PACKAGE = {"file":"CYBERSAND-007-selected-007-Windows.zip", "bytes":99631376,
           "sha256":"b779ac805f5572be98b9268e2a8c47027f0ab2fbb1fb8c33ff959fef007d4ceb",
           "source":BASE, "tree":"9d606375f66f302450c3b725839c341a6dc55152"}
CARRIER_MANIFEST = "c90a8ce0524c60fc413d8fe8921b693ea0a433d7db8de2f524377a41489b0ae7"
CHANGED = ["godot/scripts/physical_usable_runtime.gd", "godot/scripts/simulation_worker.gd",
           "godot/scripts/usable_runtime.gd"]

def require(value, message):
    if not value:
        raise ValueError(message)

def git(repo, *arguments):
    return subprocess.check_output(["git","-C",str(repo),*arguments],
        env={**os.environ,"GIT_LFS_SKIP_SMUDGE":"1"},timeout=180)

def load(name, path):
    spec = importlib.util.spec_from_file_location(name,path)
    require(spec is not None and spec.loader is not None,"Cannot import pinned helper")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module

def fetch(repo, source):
    if subprocess.run(["git","-C",str(repo),"cat-file","-e",source+"^{commit}"],
                      stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode:
        subprocess.run(["git","-C",str(repo),"-c","filter.lfs.required=false","fetch",
                        "--no-tags","--depth=1","origin",source],check=True,timeout=240)

def build(repo, output, lifecycle_receipt, main60_receipt):
    repo = repo.resolve(strict=True)
    output = output.resolve()
    require(not output.exists(),"Preserve old products; select a fresh output directory")
    output.mkdir(parents=True)
    receipts = output/"receipts"; receipts.mkdir()
    helper_dir = output/"pinned-helpers"; helper_dir.mkdir()
    report = {"schema":"cybersand007.c2-standalone-construction.v1", "status":"FAIL",
              "source":SOURCE,"tree":TREE,"base":BASE,"native_build":False,
              "application_execution":False,"physical_acceptance":False,"merge_authorized":False}
    report_path = receipts/"C2-CONSTRUCTION.json"
    def save():
        report_path.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    save()
    try:
        controls = {}
        for name, path in (("lifecycle", lifecycle_receipt), ("main60", main60_receipt)):
            path = path.resolve(strict=True)
            raw = path.read_bytes()
            value = json.loads(raw)
            require(value.get("status")=="passed" and value.get("source_runtime_unchanged") is True,
                    "Original focused control did not pass with unchanged custody: "+name)
            if name=="lifecycle":
                require(value.get("schema")=="cybersand007.usable-copy-run.v1" and
                        value.get("source")==SOURCE and value.get("source_tree")==TREE and
                        value.get("mode")=="lifecycle", "Wrong lifecycle control source or scope")
            else:
                require(value.get("schema")=="cybersand.performance-purge007.original-retained-control.v1" and
                        value.get("application_source")==SOURCE and value.get("case")=="main",
                        "Wrong original Main60 control source or scope")
            equivalence = value["before"]["native_equivalence"]
            require(equivalence.get("input_count")==163 and equivalence.get("equivalent") is True and
                    equivalence.get("application_tree")==TREE, "Focused control native-input custody differs: "+name)
            destination = receipts/("ORIGINAL-C2-"+name+".json")
            destination.write_bytes(raw)
            controls[name] = {"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
                              "source":SOURCE,"status":"passed","receipt":destination.name}
        report["original_prerequisite_controls"] = controls
        for source in (SOURCE,BASE,HELPERS,RECOVERY,COMPILED_NATIVE):
            fetch(repo,source)
        require(git(repo,"rev-parse",SOURCE+"^{tree}").decode().strip()==TREE,"C2 source tree differs")
        require(git(repo,"rev-parse",HELPERS+"^{tree}").decode().strip()==HELPER_TREE,"Delivery helper tree differs")
        changed = git(repo,"diff","--name-only",BASE,SOURCE,"--").decode().splitlines()
        require(changed==CHANGED,"C2 is not the exact three-file production change")
        helper_names = ["package_portable.py","Launch.ps1","README-OWNER.md","gameplay_probe.gd",
                        "collect_windows_metrics.ps1","native-inputs/"+NATIVE+".json"]
        for name in helper_names:
            path = helper_dir/name; path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(git(repo,"show",HELPERS+":"+ROOT+name))
        recovery_bytes = git(repo,"show",RECOVERY+":"+ROOT+"windows_recovery.py")
        require(hashlib.sha1(b"blob "+str(len(recovery_bytes)).encode()+b"\0"+recovery_bytes).hexdigest()==RECOVERY_BLOB,
                "Original executed recovery helper differs")
        recovery_path = helper_dir/"windows_recovery.py"; recovery_path.write_bytes(recovery_bytes)
        recovery = load("c2_original_recovery",recovery_path)
        pack = load("c2_original_packager",helper_dir/"package_portable.py")
        report["helpers"] = {"source":HELPERS,"tree":HELPER_TREE,"original_recovery_source":RECOVERY,
                             "files_sha256":{p.relative_to(helper_dir).as_posix():pack.sha(p)
                                             for p in helper_dir.rglob("*") if p.is_file() and "__pycache__" not in p.parts}}
        outer = output/"selected-carrier-artifact.zip"
        token = os.environ.get("GITHUB_TOKEN","")
        require(bool(token),"Read-only Actions artifact credential is unavailable")
        url = "https://api.github.com/repos/techrote/cybersand/actions/artifacts/"+str(CARRIER["id"])+"/zip"
        request = urllib.request.Request(url,headers={"Authorization":"Bearer "+token,
                  "Accept":"application/vnd.github+json","User-Agent":"cybersand007-c2-original-carrier"})
        with urllib.request.build_opener(recovery.SafeRedirect).open(request,timeout=120) as source, outer.open("xb") as target:
            shutil.copyfileobj(source,target)
        recovery.check_file(outer,CARRIER)
        inner = output/PACKAGE["file"]
        with zipfile.ZipFile(outer) as archive:
            recovery.safe_members(archive)
            files = [i.filename for i in archive.infolist() if not i.is_dir()]
            require(files==[PACKAGE["file"]],"Pinned corrected artifact member differs")
            require(archive.testzip() is None,"Carrier wrapper CRC failed")
            with archive.open(PACKAGE["file"]) as source, inner.open("xb") as target:
                shutil.copyfileobj(source,target)
        carrier = output/"carrier"
        manifest, inspected = recovery.inspect_package(inner,PACKAGE,carrier)
        require(inspected["manifest_sha256"]==CARRIER_MANIFEST and
                inspected["archive_and_extracted_immutable_files"]==1926,"Full corrected carrier identity differs")
        report["carrier"] = {"artifact":CARRIER,"package":PACKAGE,"integrity":inspected}
        producer_custody_path = helper_dir/("native-inputs/"+NATIVE+".json")
        producer_custody = json.loads(producer_custody_path.read_text())
        def raw_inputs(source):
            payload = git(repo,"archive",source,"--",*producer_custody["scopes"])
            ledger = {}
            with tarfile.open(fileobj=io.BytesIO(payload)) as archive:
                for entry in archive:
                    if entry.isfile():
                        ledger[entry.name] = {"sha256":hashlib.sha256(archive.extractfile(entry).read()).hexdigest(),
                                              "mode":entry.mode}
            return ledger
        application_inputs = raw_inputs(SOURCE)
        compiled_inputs = raw_inputs(COMPILED_NATIVE)
        require(len(application_inputs)==163 and application_inputs==compiled_inputs,
                "Complete raw 163-file/mode compiled-source equality failed")
        raw_custody = {"schema":"cybersand007.c2-raw-native-equivalence.v1",
            "application_source":SOURCE,"application_tree":TREE,"compiled_source":COMPILED_NATIVE,
            "compiled_tree":git(repo,"rev-parse",COMPILED_NATIVE+"^{tree}").decode().strip(),
            "native_sha256":NATIVE,"input_count":163,"equivalent":True,
            "ledger_sha256":hashlib.sha256(json.dumps(application_inputs,sort_keys=True).encode()).hexdigest(),
            "serialization":"json.dumps(path -> {sha256, mode}, sort_keys=True); mode is tar permission integer",
            "original_producer_custody_sha256":pack.sha(producer_custody_path),
            "scopes":producer_custody["scopes"],"inputs":application_inputs}
        pack.write_json(receipts/"C2-NATIVE-RAW-INPUTS.json",raw_custody)
        shutil.copyfile(producer_custody_path,receipts/"ORIGINAL-NATIVE-INPUT-CUSTODY.json")
        report["complete_raw_native_equivalence"] = raw_custody
        require(manifest["runtime"]["native"]["sha256"]==NATIVE,"Carrier genuine B native differs")
        profiles = json.loads((carrier/"profiles.json").read_text())
        chosen = []
        for name in ("literal","candidate"):
            matches = [p for p in profiles if p["name"]==name]
            require(len(matches)==1,"Original profile absent or ambiguous: "+name)
            profile = dict(matches[0])
            profile["description"] = ("Exact C2 source; "+name+" existing 007 settings. C2 structural copy corrections remain active; compare cb372 separately.")
            chosen.append(profile)
        profile_path = receipts/"C2-PROFILES.json"
        pack.write_json(profile_path,{"default_profile":"candidate","profiles":chosen})
        product = output/"product"; product.mkdir()
        staged = output/"C2-standalone"
        args = SimpleNamespace(repo=repo,source=SOURCE,arm="c2-007",native=carrier/pack.NATIVE,
            native_overlay=None,rapier=carrier/pack.RAPIER,cli=carrier/pack.CLI,
            engine_package=inner,engine_notices=None,vc_runtime=None,hydrate_root=[carrier],
            profiles=profile_path,output=staged,zip=None)
        result = pack.make_package(args)
        require(result["runtime"]["native"]["original_compiled_source"]=="5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
            and result["runtime"]["native"]["sha256"]==NATIVE
            and result["runtime"]["native"]["relevant_input_equivalence"]["input_count"]==163,
            "C2 complete original native custody differs")
        patch = git(repo,"diff","--binary","--full-index",BASE,SOURCE,"--")
        patch_path = staged/"provenance/C2-SOURCE-PATCH.diff"; patch_path.parent.mkdir(parents=True,exist_ok=True)
        patch_path.write_bytes(patch)
        copied_controls = []
        for record in controls.values():
            relative = "provenance/"+record["receipt"]
            shutil.copyfile(receipts/record["receipt"],staged/relative)
            copied_controls.append(relative)
        for name in ("C2-NATIVE-RAW-INPUTS.json","ORIGINAL-NATIVE-INPUT-CUSTODY.json"):
            shutil.copyfile(receipts/name,staged/("provenance/"+name))
            copied_controls.append("provenance/"+name)
        pack.write_json(staged/"provenance/C2-SOURCE.json",{"source":SOURCE,"tree":TREE,"base":BASE,
            "changed_files":CHANGED,"patch_sha256":pack.sha(patch_path),"original_native_source":"5feaf97c9bde0525b360bbb3f25a978d75aaddc6",
            "production_scope":"Three GDScript copy corrections; C2 code is present in every C2 profile",
            "qualification":"Original focused controls and later actual portable launch have separate receipts",
            "native_build":False,"physical_acceptance":False,"merge_authorized":False})
        guide = ("# Separate C2 copy candidate\n\nExperimental / Draft / HOLD. No admission or hardware performance acceptance.\n\n"
            "Run 000PLAY.bat for ordinary Workbench play. The default retains the selected CPU settings; graphics experiments are OFF. "
            "001CONFIGURE.bat selects candidate or literal existing settings. Both profiles contain the three C2 structural copy corrections. "
            "Use sealed Kit004 selected-007/candidate as the source reference for removing C2; the C2 literal profile does not revert these code changes.\n\n"
            "002BENCHMARK.bat retains full common-observer populations. Existing Water Lab and Workbench controls remain available. "
            "This package does not include the separate extended, Water Feel benchmark or per-upload diagnostic supplements.\n\n"
            "Exact source "+SOURCE+", tree "+TREE+". Genuine native build5feaf97c9bde0525b360bbb3f25a978d75aaddc6 remains unchanged. "
            "The full source patch and native/source custody are under provenance/ and PACKAGE.json. "
            "Portable construction itself is not application execution or gameplay performance evidence.\n")
        (staged/"C2-OWNER-GUIDE.md").write_text(guide,encoding="utf-8")
        for relative in ["provenance/C2-SOURCE-PATCH.diff","provenance/C2-SOURCE.json","C2-OWNER-GUIDE.md",*copied_controls]:
            result["files_sha256"][relative] = pack.sha(staged/relative)
        result["source_transformations"].append("Add recoverable exact C2 source patch, identity and explicit C2 owner scope")
        pack.write_json(staged/"PACKAGE.json",result)
        (staged/"PACKAGE.sha256").write_text(pack.sha(staged/"PACKAGE.json")+"\n",encoding="ascii")
        archive_path = product/"CYBERSAND-007-C2-Copy-Candidate-Windows.zip"
        with zipfile.ZipFile(archive_path,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as archive:
            for path in sorted(staged.rglob("*")):
                if path.is_file():
                    archive.write(path,path.relative_to(staged).as_posix())
        archive_record = {"file":archive_path.name,"bytes":archive_path.stat().st_size,"sha256":pack.sha(archive_path),
                          "source":SOURCE,"tree":TREE}
        _, readback = recovery.inspect_package(archive_path,archive_record,output/"readback")
        report.update(status="PASS",archive=archive_record,readback=readback,
                      runtime=result["runtime"],default_profile=result["default_profile"],
                      package_sha256=pack.sha(staged/"PACKAGE.json"),source_patch_sha256=pack.sha(patch_path))
        pack.write_json(product/"C2-PRODUCT.json",report)
    except Exception as error:
        report["error"] = type(error).__name__+": "+str(error)
    finally:
        save()
    print("C2_PRODUCT",json.dumps({k:report.get(k) for k in ("status","error","archive","package_sha256","native_build","application_execution")}),flush=True)
    return report

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--lifecycle-receipt",type=Path,required=True)
    parser.add_argument("--main60-receipt",type=Path,required=True)
    args = parser.parse_args()
    return int(build(args.repo,args.output,args.lifecycle_receipt,args.main60_receipt)["status"]!="PASS")

if __name__=="__main__":
    raise SystemExit(main())
