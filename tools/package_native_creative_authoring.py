"""Build a self-contained, exact-source native Creative Workbench Windows ZIP.

Reuses the existing canonical Git archive and redistributable staging helpers.
The candidate DLL is source-built, never relabelled retained LFS bytes.
The archive is an experimental evaluator; independent extracted qualification
and physical owner acceptance remain separate from archive construction.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

import package_explore001_candidate as retained
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools/ci"))
import native_candidate_identity as native

GUIDE="docs/audits/native-creative-authoring-003/OWNER-WINDOWS.md"
LAUNCHER="tools/windows/Run-Creative-Evaluator.ps1"
MANIFEST="candidate-manifest.json"
GODOT_NOTICES={"LICENSE.txt":"b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
               "COPYRIGHT.txt":"cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"}

def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def git(*args):
    return subprocess.check_output(["git",*args],cwd=ROOT,text=True).strip()

def verify(root):
    identity=json.loads((root/MANIFEST).read_text(encoding="utf-8"))
    assert identity["schema"]=="native-creative-evaluator-v1"
    for name,digest in identity["files_sha256"].items():
        rel=Path(name)
        assert not rel.is_absolute() and ".." not in rel.parts and "\\" not in name and ":" not in name
        path=root/rel
        assert path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(root.resolve()),name
        assert sha(path)==digest,name
    return identity

def build(a):
    assert os.name=="nt","Windows source build consumer required"
    source=native.verify(ROOT,a.native_candidate)
    assert git("rev-parse","HEAD")==source["source_commit"]
    assert git("rev-parse","HEAD^{tree}")==source["source_tree"]
    subprocess.run(["git","diff","--exit-code","HEAD","--","godot/scripts","godot/tests","godot/native_extension","native",LAUNCHER,GUIDE],cwd=ROOT,check=True)
    console=a.engine.with_name("Godot_v4.7-stable_win64_console.exe")
    version=subprocess.check_output([str(console),"--version"],text=True,timeout=30).strip()
    assert version==retained.VERSION
    for name,digest in GODOT_NOTICES.items():
        assert sha(a.notices/name)==digest,name
    # Canonical Git tree only, with existing source-built DLL override.
    inputs=["godot","examples/worldgen","third_party/godot-runtime.lock.json","third_party/native-toolchain.lock.json",
            "third_party/rapier-bvh-build.lock.json","third_party/patches/rapier-0.35.1-cooperative-bvh-join.patch",
            "THIRD_PARTY_NOTICES.md","LICENSE_STATUS.md",GUIDE,LAUNCHER]
    archive=retained.committed_archive(inputs)
    root=a.output.resolve()
    root.mkdir(parents=True,exist_ok=False)
    retained.stage_project_archive(archive,a.native_candidate,root,ROOT)
    profiles=retained.stage_generator_profiles(root)
    for engine in (a.engine,console):
        shutil.copyfile(engine,root/engine.name)
    for name in GODOT_NOTICES:
        shutil.copyfile(a.notices/name,root/("Godot-"+name))
    vc=retained.stage_vc_runtime(a.vc_runtime,root)
    shutil.copyfile(a.native_candidate/native.NAME,root/"source-built-candidate-provenance.json")
    # Never present the historical manifest as the new DLL's provenance.
    old=root/"godot/addons/cybersand_native/runtime-provenance.json"
    if old.exists(): old.rename(old.with_name("retained-runtime-provenance.reference.json"))
    shutil.copyfile(root/GUIDE,root/"READ-ME.md")
    shutil.copyfile(root/LAUNCHER,root/"Run-Creative-Evaluator.ps1")
    # Include the actual source test receipts, with hashes in the inventory.
    proofs=root/"qualification"
    proofs.mkdir()
    for log in sorted(a.evidence.glob("*.json")):
        shutil.copyfile(log,proofs/log.name)
    for name,action,mode in [
        ("Open Creative Workbench.cmd","Open","burst"),("Open Scalar Control.cmd","Open","scalar"),
        ("Open Native Single.cmd","Open","single"),("Open Row Span Experiment.cmd","Open","span"),
        ("Run Creative Evaluation.cmd","Evaluate","burst"),("Run Gallery Qualification.cmd","Gallery","burst"),
        ("Verify Source and Runtime.cmd","Verify","burst")]:
        (root/name).write_text(
            '@echo off\nsetlocal\ncd /d "%~dp0"\n'
            'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Creative-Evaluator.ps1" '
            f'-Action {action} -Mode {mode} -ExpectedSource {source["source_commit"]}\n'
            'set "RESULT=%errorlevel%"\nif not "%RESULT%"=="0" echo Evaluation failed. See diagnostics.\nexit /b %RESULT%\n',
            encoding="utf-8",newline="\r\n")
    identity={"schema":"native-creative-evaluator-v1","source_commit":source["source_commit"],
              "source_tree":source["source_tree"],"godot_version":version,"native_sha256":sha(root/native.NATIVE),
              "rapier_sha256":sha(root/retained.RAPIER),"vc_runtime_sha256":vc,"generator_profiles":profiles,
              "status":"experimental Draft/HOLD; extracted qualification and physical acceptance separate",
              "files_sha256":{p.relative_to(root).as_posix():sha(p) for p in sorted(root.rglob("*")) if p.is_file()}}
    (root/MANIFEST).write_text(json.dumps(identity,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    verify(root)
    archive_path=root.with_suffix(".zip")
    with zipfile.ZipFile(archive_path,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for relative in sorted([*identity["files_sha256"],MANIFEST]):
            z.write(root/relative,relative)
    digest=sha(archive_path)
    archive_path.with_suffix(".zip.sha256").write_text(digest+"  "+archive_path.name+"\n",encoding="utf-8")
    print("CREATIVE_PORTABLE_ARCHIVE "+json.dumps({"source":identity["source_commit"],"tree":identity["source_tree"],
        "sha256":digest,"bytes":archive_path.stat().st_size,"native_sha256":identity["native_sha256"],
        "immutable_files":len(identity["files_sha256"])}))

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("command",choices=("build","verify"))
    p.add_argument("--output",type=Path,required=True)
    for flag in ("engine","notices","vc-runtime","native-candidate","evidence"):
        p.add_argument("--"+flag,type=Path)
    args=p.parse_args()
    if args.command=="build":
        build(args)
    else:
        print("CREATIVE_PACKAGE_VERIFY "+verify(args.output)["source_commit"])
