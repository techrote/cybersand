#!/usr/bin/env python3
"""Build a sealed Windows research instrument from accepted app bytes."""
from __future__ import annotations
import argparse, hashlib, json, shutil, subprocess, zipfile
from pathlib import Path
BASE="2e8d81dd9510657e537e52a6e9e493e9576bf89c"
NATIVE="godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"
RAPIER="godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll"
PINS={NATIVE:"0fa95cd8b99501b8f428e659d9ec679fce33e969531b50a74b3d4a58df6ba4e8",
RAPIER:"b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7",
"Godot_v4.7-stable_win64_console.exe":"d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
"Godot_v4.7-stable_win64.exe":"b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8"}
NOTICES={"LICENSE.txt":"b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
"COPYRIGHT.txt":"cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d"}
MANIFEST="RR002-RESEARCH-PACKAGE.json"

def sha(path):
 h=hashlib.sha256()
 with Path(path).open("rb") as f:
  for b in iter(lambda:f.read(1048576),b""):h.update(b)
 return h.hexdigest()
def git(root,*args):return subprocess.check_output(["git","-C",str(root),*args])
def require(value,message):
 if not value:raise ValueError(message)
def write(path,data):
 path.parent.mkdir(parents=True,exist_ok=True)
 path.write_bytes(data if isinstance(data,bytes) else data.encode("utf-8"))
def verify(folder):
 r=json.loads((folder/MANIFEST).read_text())
 require(r["schema"]=="rr002-windows-research-package-v1","Unknown package")
 require(r["application_source"]==BASE and r["disposition"]=="Draft/HOLD" and not r["production_qualified"],"Changed source/disposition")
 for name,digest in r["files_sha256"].items():
  require(".." not in Path(name).parts and not Path(name).is_absolute(),"Unsafe entry")
  require(sha(folder/name)==digest,"Changed package input: "+name)
 return r

def build(a):
 source=a.source.resolve();out=a.out.resolve()
 require(not out.exists(),"Package output must be new")
 head=git(source,"rev-parse","HEAD").decode().strip()
 for name,digest in PINS.items():require(sha(source/name if "/" in name else a.engine/name)==digest,"Pinned bytes differ: "+name)
 for name,digest in NOTICES.items():require(sha(a.notices/name)==digest,"Godot notice differs")
 vc=json.loads((a.vc_runtime/"vc-runtime-provenance.json").read_text(encoding="utf-8-sig"))
 require(vc["kind"]=="app-local-microsoft-visual-c-runtime" and vc["architecture"]=="x86_64","Unknown VC runtime")
 require(vc["authenticode"]["status"]=="Valid","Invalid VC signature provenance")
 for name,digest in vc["files_sha256"].items():require(sha(a.vc_runtime/name)==digest,"VC custody mismatch")
 out.mkdir(parents=True);retained=[];omitted=[]
 for name in git(source,"ls-tree","-r","--name-only",BASE,"godot").decode().splitlines():
  if name in (NATIVE,RAPIER):write(out/"source"/name,(source/name).read_bytes());retained.append(name);continue
  if "/bin/" in name or name.endswith((".so",".dll",".dylib",".wasm",".exe")) or ".framework/" in name:
   omitted.append(name);continue
  write(out/"source"/name,git(source,"show",BASE+":"+name));retained.append(name)
 for name in git(source,"ls-tree","-r","--name-only",head,"tools/rapier_renaissance_002").decode().splitlines():
  write(out/"source"/name,git(source,"show",head+":"+name))
 for name in PINS:
  if "/" not in name:shutil.copyfile(a.engine/name,out/name)
 for name in NOTICES:write(out/"notices"/("Godot-"+name),(a.notices/name).read_bytes())
 for name in (*vc["files_sha256"],"vc-runtime-provenance.json"):shutil.copyfile(a.vc_runtime/name,out/name)
 for name in git(source,"ls-tree","--name-only",BASE).decode().splitlines():
  if name.lower().startswith("license"):write(out/"notices"/("CyberSand-"+name),git(source,"show",BASE+":"+name))
 write(out/"Run-Research.ps1",git(source,"show",head+":tools/rapier_renaissance_002/owner/Run-Research.ps1"))
 fixtures=sorted(p.stem for p in (out/"source/tools/rapier_renaissance_002/fixtures/application").glob("*.json"))
 commands={"Run Water Research.cmd":("app-water-4-512",False),"Run Mixed Research.cmd":("app-mixed-workshop-1024",False),
 "Run Runner Research.cmd":("app-actor-runner-512",False),"Open Interactive Water.cmd":("app-water-4-512",True),
 "Open Interactive Workshop.cmd":("app-mixed-workshop-1024",True),
 "Run Terrain Research.cmd":("app-terrain-edit-512",False),
 "Run Reset Smoke.cmd":("app-water-impact-reset-smoke-512",False)}
 for name,(fixture,interactive) in commands.items():
  text='@echo off\r\nsetlocal\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Run-Research.ps1" -Fixture '+fixture+(" -Interactive" if interactive else "")+' %*\r\nset "result=%errorlevel%"\r\nif not "%result%"=="0" pause\r\nexit /b %result%\r\n'
  write(out/name,text)
 write(out/"README-RESEARCH.md",git(source,"show",head+":tools/rapier_renaissance_002/owner/README.md"))
 files={p.relative_to(out).as_posix():sha(p) for p in sorted(out.rglob("*")) if p.is_file()}
 r={"schema":"rr002-windows-research-package-v1","disposition":"Draft/HOLD","production_qualified":False,
 "owner_physical_acceptance_recorded":False,"application_source":BASE,"research_source":head,
 "research_tree":git(source,"rev-parse","HEAD^{tree}").decode().strip(),
 "runtime":{"native":PINS[NATIVE],"rapier":PINS[RAPIER],"godot_version":"4.7.stable.official.5b4e0cb0f"},
 "fixtures":fixtures,"application_files":retained,"omitted_nonfixture_runtime_files":omitted,"files_sha256":files}
 write(out/MANIFEST,json.dumps(r,indent=2)+"\n");verify(out)
 archive=a.archive.resolve();archive.parent.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
  for p in sorted(out.rglob("*")):
   if p.is_file():z.write(p,p.relative_to(out).as_posix())
 receipt={"schema":"rr002-windows-research-archive-v1","archive_sha256":sha(archive),
 "archive_bytes":archive.stat().st_size,"manifest_sha256":sha(out/MANIFEST),
 "source":head,"application_source":BASE,"files":len(files),"production_qualified":False}
 write(Path(str(archive)+".json"),json.dumps(receipt,indent=2)+"\n");print(json.dumps(receipt))

def main():
 p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="command",required=True)
 b=sub.add_parser("build")
 for name in ("source","engine","notices","vc-runtime","out","archive"):b.add_argument("--"+name,type=Path,required=True)
 v=sub.add_parser("verify");v.add_argument("folder",type=Path)
 a=p.parse_args()
 if a.command=="build":build(a)
 else:print(json.dumps({"verified_files":len(verify(a.folder)["files_sha256"])}))

if __name__=="__main__":main()
