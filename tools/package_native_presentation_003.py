#!/usr/bin/env python3
"""Build an explicitly unqualified, compiler-free Strata 004 evaluation kit.

The source-bound archive and extracted launcher smoke are separate from the
full Linux/Windows campaigns. Do not label this kit a qualified release.
"""
from __future__ import annotations
import argparse, hashlib, io, json, os, re, shutil, subprocess, sys, tarfile, zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools/ci"))
import package_strata_workbench as base
from package_explore001_candidate import stage_generator_profiles, verify_vc_runtime
from package_wave_flow_candidate import archive_environment, omit_regenerated_imports
from package_workbench_landscape_review import DEPENDENCIES
from qualify_strata_worldgen import SCENES, NATIVE_SCENES

MATERIALIZED = {
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/tools/gentek_reciprocal.exe",
}
MANIFEST = "evaluation-manifest.json"
PRESENTATION_SOURCE = "561d2161955a3a380e6097c95d0bdbeac33ca3eb"
STRATA_SOURCE = "3af38ea9635445c4e415fef8acd688859fd26649"
MODES = {"full":("full","0","baseline","0"),"compact":("full","1","compact","1"),"adaptive":("adaptive","0","baseline","0")}
EXTENTS = ("512x512","2048x1024","2048x2048","4096x1024","8192x1024")

def require(ok, msg):
    if not ok: raise ValueError(msg)

def sha(path):
    with path.open("rb") as f: return hashlib.file_digest(f,"sha256").hexdigest()

def git(*args):
    return subprocess.check_output(["git",*args],cwd=ROOT,timeout=90)

def identity():
    return {"source_commit":git("rev-parse","HEAD").decode().strip(),
            "source_tree":git("rev-parse","HEAD^{tree}").decode().strip()}

def safe(name):
    p=Path(name)
    require(not p.is_absolute() and ".." not in p.parts and ":" not in name and "\\" not in name,"Unsafe archive member: "+name)
    return p

def materialized():
    result={}
    for name in sorted(MATERIALIZED):
        pointer=git("show","HEAD:"+name).decode()
        match=re.fullmatch(r"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",pointer)
        require(match is not None,"Missing exact committed LFS pointer: "+name)
        path=ROOT/name
        require(path.stat().st_size==int(match[2]) and sha(path)==match[1],"Wrong materialized payload: "+name)
        result[name]={"sha256":match[1],"size":int(match[2])}
    return result

def launcher(source,scene):
    original=base.launcher_text(source)
    require(original.count("-- --workbench")==1,"Ordinary launcher contract changed")
    if scene is None: return original
    require(scene in SCENES+NATIVE_SCENES,"Unknown scene launcher")
    return original.replace('"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" %* -- --workbench',
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/launch_strata4.gd -- --scene '+scene+' %*')

def mode_environment(mode):
    fields=("CYBERSAND_MATERIAL_PUBLICATION","CYBERSAND_RENDER_PENDING_COMPACT","CYBERSAND_DEPTH_PUBLICATION","CYBERSAND_STRATA_GEOMETRY_CACHE")
    return "\n".join('set "'+key+'='+value+'"' for key,value in zip(fields,MODES[mode]))+"\n"

def mode_launcher(source,scene,mode):
    text=launcher(source,scene).replace("--rendering-driver opengl3 ","--rendering-driver opengl3_angle ")
    if scene is None:
        text=text.replace('--path "%~dp0godot" %* -- --workbench','--path "%~dp0godot" --rendering-method gl_compatibility --rendering-driver opengl3_angle %* -- --workbench')
    text=text.replace("userdata\\roaming","userdata\\"+mode+"\\roaming").replace("userdata\\local","userdata\\"+mode+"\\local")
    marker="@echo off"
    require(marker in text.lower(),"Launcher header changed")
    index=text.lower().index(marker)+len(marker)
    return text[:index]+"\nsetlocal\n"+mode_environment(mode)+text[index:]

def ledger(folder):
    return {p.relative_to(folder).as_posix():sha(p) for p in sorted(folder.rglob("*"))
            if p.is_file() and p != folder/MANIFEST}

def build(dependencies,output,archive):
    source=identity()
    require(os.environ.get("GITHUB_SHA",source["source_commit"])==source["source_commit"],"Wrong checkout")
    runtime=base.qualification.custody.windows.verify_retained_runtime(ROOT)
    objects=materialized()
    for name,digest in DEPENDENCIES.items(): require(sha(dependencies/name)==digest,"Wrong pinned dependency: "+name)
    vc=verify_vc_runtime(dependencies)
    output.mkdir(parents=True,exist_ok=False)
    raw=git("ls-tree","-rz","HEAD","--",*base.ARCHIVE_INPUTS)
    blobs={}
    for row in raw.split(b"\0"):
        if not row: continue
        meta,name=row.split(b"\t",1)
        mode,kind,oid=meta.decode().split()
        name=name.decode()
        require(kind=="blob" and mode in ("100644","100755"),"Non-file input: "+name)
        blobs[name]=oid
    payload=subprocess.check_output(["git","archive","HEAD","--",*base.ARCHIVE_INPUTS],cwd=ROOT,env=archive_environment(),timeout=120)
    originals={}
    with tarfile.open(fileobj=io.BytesIO(payload)) as members:
        for item in members:
            name=item.name
            if not item.isfile() or name.startswith("godot/.godot/"):continue
            if ("/bin/" in name or name=="godot/tools/gentek_reciprocal") and name not in MATERIALIZED:continue
            dest=output/safe(name)
            data=(ROOT/name).read_bytes() if name in MATERIALIZED else members.extractfile(item).read()
            require(not data.startswith(b"version https://git-lfs.github.com/spec/v1\n"),"Unmaterialized package input: "+name)
            if name not in MATERIALIZED:
                require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==blobs[name],"Git blob mismatch: "+name)
            dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(data)
            originals[name]=blobs[name]
    require(MATERIALIZED<=set(originals),"Incomplete native payload")
    profiles=stage_generator_profiles(output)
    omitted=omit_regenerated_imports(output)
    for name in omitted: originals.pop(name,None)
    for name in [*DEPENDENCIES,"vcruntime140.dll","vc-runtime-provenance.json"]:
        shutil.copyfile(dependencies/name,output/name)
    require(" -- --workbench" in launcher(source,None),"Launcher changed")
    (output/"Open Workbench.cmd").write_text(launcher(source,None),encoding="utf-8",newline="\r\n")
    for scene in SCENES+NATIVE_SCENES:
        text=launcher(source,scene)
        require("--scene "+scene in text,"Direct launcher substitution failed")
        (output/(scene+".cmd")).write_text(text,encoding="utf-8",newline="\r\n")
    for mode in MODES:
        for scene in (None,*SCENES):
            label="Workbench" if scene is None else scene
            (output/(label+"-"+mode+".cmd")).write_text(mode_launcher(source,scene,mode),encoding="utf-8",newline="\r\n")
        for extent in EXTENTS:
            script='@echo off\nsetlocal\ncd /d "%~dp0"\n'+mode_environment(mode)+f'set "CYBERSAND_SOURCE_REVISION={source["source_commit"]}"\nset "CYBERSAND_PRESENTATION_BENCH_MODE={mode}"\nset "CYBERSAND_PRESENTATION_BENCH_EXTENT={extent}"\nset "CYBERSAND_PRESENTATION_BENCH_OUTPUT=%~dp0evidence\\{extent}-{mode}-%RANDOM%-%RANDOM%.json"\nset "APPDATA=%~dp0userdata\\\\bench-%RANDOM%-%RANDOM%"\nset "LOCALAPPDATA=%APPDATA%"\n"%~dp0Godot_v4.7-stable_win64_console.exe" --headless --path "%~dp0godot" --editor --quit\nif errorlevel 1 exit /b 1\n"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" --rendering-method gl_compatibility --rendering-driver opengl3_angle --audio-driver Dummy --script res://tools/benchmark_native_presentation_003.gd\nexit /b %ERRORLEVEL%\n'
            (output/("Benchmark-"+extent+"-"+mode+".cmd")).write_text(script,encoding="utf-8",newline="\r\n")
    (output/"PHYSICAL-PRESENTATION.md").write_text(
        "# Physical owner comparison — Draft/HOLD\n\n"
        "Use Windows 11 TITAN RTX at 1920x1080. Keep VSync/FPS and renderer settings identical. "
        "Run each extent in fresh processes full/compact/compact/full then full/adaptive/adaptive/full. "
        "Benchmark CMDs capture fixed synthetic inputs through Main and the worker journal; native recapture is emulated. "
        "Retain evidence JSON and PNGs, including failures. Compare p50/p95/p99/max frame intervals, input-to-observed-draw time, logical bytes and driver. "
        "Use original gallery scene CMDs with the same modes, same camera, Classic and explicit Diorama Rear 1.3; compare cold start, fresh reopen, PAINT/Undo/Redo and rapid panning. "
        "Adaptive admits up to 4,194,304 cells only. Do not infer physical scanout from post-draw timings. No automatic merge or Ready promotion.\n",encoding="utf-8")
    (output/"READ-ME.md").write_text(
        "# CyberSand Strata Worldgen 004 — experimental evaluator\n\n"
        "Draft/HOLD; not a cross-platform qualified release. Source: "+source["source_commit"]+"\n\n"
        "Extract the full ZIP into a short writable directory. Double-click Open Workbench.cmd or one of the 17 scene CMDs. "
        "The first run imports the bundled project. Godot, native CyberSand, Rapier and the SWARM helper are included. "
        "No separate Godot, compiler, or Python installation is required for Strata scenes. Other development tools such as Materials Lab are not qualified by this kit.\n\n"
        "In the ordinary Workbench open Strata Theatre, choose an original gallery scene, or open Native districts to adjust seed, extent, density, spacing, palette and variation. "
        "Generate read-only material schematic, review, then install. Save your existing authored start before replacement. "
        "Classic is default; try Diorama with Rear depth 1.3, then select a layer and paint/Undo/Redo. Save start, exit and reopen it.\n\n"
        "Play alone owns physics; rear geometry is not collision. Keep userdata when moving the kit. "
        "Layered canvases are bounded to 2048 per side. Persistent-area combinations remain refused. "
        "The experimental source-built strata_district hierarchy is on a separate stack and is not present in this retained-runtime kit.\n",
        encoding="utf-8")
    manifest={"schema":"strata-worldgen-004-experimental-kit-v1","draft_hold":True,
              "qualification":"extracted launcher smoke only; full campaign separate",
              "strata_source":STRATA_SOURCE,"presentation_source":PRESENTATION_SOURCE,"publication_modes":MODES,
              **source,"runtime":runtime,"materialized_lfs":objects,"archived_git_blobs":originals,
              "generator_profiles_sha256":profiles,"regenerated_imports_sha256":omitted,
              "vc_runtime_sha256":vc["files_sha256"]["vcruntime140.dll"],"files_sha256":ledger(output)}
    (output/MANIFEST).write_text(json.dumps(manifest,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    require(identity()==source,"Source changed during packaging")
    with zipfile.ZipFile(archive,"x",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for path in sorted(output.rglob("*")):
            if path.is_file(): z.write(path,path.relative_to(output).as_posix())
    archive.with_suffix(".zip.sha256").write_text(sha(archive)+"  "+archive.name+"\n",encoding="utf-8")
    return manifest

def extracted(archive,installation,evidence):
    installation.mkdir(parents=True,exist_ok=False);evidence.mkdir(parents=True,exist_ok=False)
    with zipfile.ZipFile(archive) as z:
        require(z.testzip() is None,"Archive CRC failure")
        names=z.namelist()
        require(len(names)==len({n.casefold() for n in names}),"Duplicate ZIP members")
        for n in names:safe(n)
        z.extractall(installation)
    manifest=json.loads((installation/MANIFEST).read_text(encoding="utf-8"))
    require(ledger(installation)==manifest["files_sha256"],"Pristine extracted payload differs")
    records=[]
    for scene,mode in (("industrial-valley","full"),("industrial-valley","compact"),("industrial-valley","adaptive"),("coastal-megastructure","compact")):
        cmd=installation/(scene+"-"+mode+".cmd")
        run=subprocess.run(["cmd.exe","/d","/c",cmd.name,"--smoke"],cwd=installation,
            stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=600)
        (evidence/(scene+"-"+mode+".log")).write_bytes(run.stdout)
        marker=[s for s in run.stdout.decode("utf-8",errors="replace").splitlines() if s.startswith("STRATA_DIRECT_LAUNCH_READY ")]
        require(run.returncode==0 and len(marker)==1,"Actual extracted direct launcher failed: "+scene)
        receipt=json.loads(marker[0].split(" ",1)[1])
        require(receipt["id"]==scene and receipt["source"]==manifest["source_commit"],"Wrong extracted scene/source")
        records.append({"mode":mode,**receipt})
    (evidence/"receipt.json").write_text(json.dumps({"status":"passed","source_commit":manifest["source_commit"],"archive_sha256":sha(archive),"launches":records},indent=2)+"\n",encoding="utf-8")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="command",required=True)
    b=sub.add_parser("build")
    for k in ("dependencies","output","archive"): b.add_argument("--"+k,type=Path,required=True)
    s=sub.add_parser("smoke")
    for k in ("archive","installation","evidence"): s.add_argument("--"+k,type=Path,required=True)
    a=p.parse_args()
    if a.command=="build":build(a.dependencies.resolve(),a.output.resolve(),a.archive.resolve())
    else:extracted(a.archive.resolve(),a.installation.resolve(),a.evidence.resolve())
