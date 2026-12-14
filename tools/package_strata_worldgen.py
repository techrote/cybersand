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
import native_candidate_identity as candidate_identity

MATERIALIZED = {
    "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
    "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
    "godot/tools/gentek_reciprocal.exe",
}
MANIFEST = "evaluation-manifest.json"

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

def materialized(candidate=None):
    result={}
    for name in sorted(MATERIALIZED):
        if candidate is not None and name==candidate_identity.NATIVE: continue
        pointer=git("show","HEAD:"+name).decode()
        match=re.fullmatch(r"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n",pointer)
        require(match is not None,"Missing exact committed LFS pointer: "+name)
        path=ROOT/name
        require(path.stat().st_size==int(match[2]) and sha(path)==match[1],"Wrong materialized payload: "+name)
        result[name]={"sha256":match[1],"size":int(match[2])}
    return result

def launcher(source,scene,native=False):
    original=base.launcher_text(source)
    require(original.count("-- --workbench")==1,"Ordinary launcher contract changed")
    if scene is None: return original
    require(scene in SCENES+NATIVE_SCENES,"Unknown scene launcher")
    return original.replace('"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" %* -- --workbench',
        '"%~dp0Godot_v4.7-stable_win64_console.exe" --path "%~dp0godot" --rendering-method gl_compatibility --rendering-driver opengl3 --script res://tools/launch_strata4.gd -- --scene '+scene+(' --native-hierarchy' if native else '')+' %*')

def ledger(folder):
    return {p.relative_to(folder).as_posix():sha(p) for p in sorted(folder.rglob("*"))
            if p.is_file() and p != folder/MANIFEST}

def build(dependencies,output,archive,candidate=None):
    source=identity()
    require(os.environ.get("GITHUB_SHA",source["source_commit"])==source["source_commit"],"Wrong checkout")
    candidate_manifest=candidate_identity.verify(ROOT,candidate) if candidate is not None else None
    runtime=(candidate_manifest if candidate_manifest is not None else
             base.qualification.custody.windows.verify_retained_runtime(ROOT))
    objects=materialized(candidate)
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
            if candidate_manifest is not None and name==candidate_identity.NATIVE:
                data=(candidate/Path(name).name).read_bytes()
                require(hashlib.sha256(data).hexdigest()==candidate_manifest["sha256"],"Candidate changed after verification")
            elif candidate_manifest is not None and name=="godot/addons/cybersand_native/runtime-provenance.json":
                # The retained Windows runtime identity does not describe this DLL.
                continue
            else:
                data=(ROOT/name).read_bytes() if name in MATERIALIZED else members.extractfile(item).read()
            require(not data.startswith(b"version https://git-lfs.github.com/spec/v1\n"),"Unmaterialized package input: "+name)
            if name not in MATERIALIZED:
                require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==blobs[name],"Git blob mismatch: "+name)
            dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(data)
            originals[name]=blobs[name]
    require(MATERIALIZED<=set(originals),"Incomplete native payload")
    if candidate_manifest is not None:
        (output/"native-candidate-provenance.json").write_text(json.dumps(candidate_manifest,sort_keys=True,indent=2)+"\n",encoding="utf-8")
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
    if candidate_manifest is not None:
        for scene in NATIVE_SCENES:
            (output/("Native hierarchy - "+scene+".cmd")).write_text(launcher(source,scene,True),encoding="utf-8",newline="\r\n")
    (output/"READ-ME.md").write_text(
        "# CyberSand STRATA native hierarchy — post-976 experimental evaluator\n\n"
        "Draft/HOLD; not a cross-platform qualified release. Source: "+source["source_commit"]+"\n\n"
        "Extract the full ZIP into a short writable directory. Double-click Open Workbench.cmd or one of the 17 scene CMDs. "
        "The first run imports the bundled project. Godot, native CyberSand, Rapier and the SWARM helper are included. "
        "No separate Godot, compiler, or Python installation is required for Strata scenes. Other development tools such as Materials Lab are not qualified by this kit.\n\n"
        "In the ordinary Workbench open Tools & settings → Strata Theatre… → Native districts. Select Environment family and Seed, then explicitly check Use native hierarchy (experimental) to select the new sampler. Legacy GEN007 remains the default. Adjust Canvas extent, Composition density, Structural spacing, Structural palette, Seeded district offsets and Additional layered environmental detail. "
        "Choose Generate read-only material schematic, review it, then Install reviewed replacement… and confirm Replace authored scene. Cancel preserves the existing scene; changing controls discards the old preview. Save your existing authored start before replacement. "
        "Classic is default; try Diorama with Rear depth 1.3, then select a layer and paint/Undo/Redo. Save start, exit and reopen it.\n\n"
        "Play alone owns physics; rear geometry is not collision. Keep userdata when moving the kit. "
        "Layered canvases are bounded to 2048 per side. Persistent-area combinations remain refused. "
        + ("Six additional Native hierarchy CMDs select the source-built sampler explicitly. The ordinary 17 launchers retain their original behaviour. Candidate DLL provenance is separate from retained-runtime LFS identities.\n" if candidate_manifest is not None else
           "The experimental source-built strata_district hierarchy is on a separate stack and is not present in this retained-runtime kit.\n"),
        encoding="utf-8")
    manifest={"schema":"strata-worldgen-004-experimental-kit-v1","draft_hold":True,
              "qualification":"extracted launcher smoke only; full campaign separate",
              **source,"runtime":runtime,"source_built_native":candidate_manifest,"materialized_lfs":objects,"archived_git_blobs":originals,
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
    cases=[("industrial-valley",False),("industrial-canyon-metropolis",False)]
    if manifest.get("source_built_native") is not None:
        cases.extend((scene,True) for scene in NATIVE_SCENES)
    for scene,native in cases:
        name=("Native hierarchy - " if native else "")+scene
        cmd=installation/(name+".cmd")
        run=subprocess.run(["cmd.exe","/d","/c",cmd.name,"--smoke"],cwd=installation,
            stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=600)
        (evidence/(name+".log")).write_bytes(run.stdout)
        marker=[s for s in run.stdout.decode("utf-8",errors="replace").splitlines() if s.startswith("STRATA_DIRECT_LAUNCH_READY ")]
        require(run.returncode==0 and len(marker)==1,"Actual extracted direct launcher failed: "+scene)
        receipt=json.loads(marker[0].split(" ",1)[1])
        require(receipt["id"]==scene and receipt["source"]==manifest["source_commit"] and bool(receipt.get("native_hierarchy",False))==native,"Wrong extracted scene/source/sampler")
        records.append(receipt)
    (evidence/"receipt.json").write_text(json.dumps({"status":"passed","source_commit":manifest["source_commit"],"archive_sha256":sha(archive),"launches":records},indent=2)+"\n",encoding="utf-8")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="command",required=True)
    b=sub.add_parser("build")
    for k in ("dependencies","output","archive"): b.add_argument("--"+k,type=Path,required=True)
    b.add_argument("--candidate-directory",type=Path)
    s=sub.add_parser("smoke")
    for k in ("archive","installation","evidence"): s.add_argument("--"+k,type=Path,required=True)
    a=p.parse_args()
    if a.command=="build":build(a.dependencies.resolve(),a.output.resolve(),a.archive.resolve(),a.candidate_directory.resolve() if a.candidate_directory else None)
    else:extracted(a.archive.resolve(),a.installation.resolve(),a.evidence.resolve())
