#!/usr/bin/env python3
"""Repackage exact M0 binaries with notices and an owner-entry-point verifier."""
import argparse
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import time
import zipfile
from qualification import HERE, ROOT, PINS, LOCK, bind, blob, digest, require, save
from window_close import close_godot_windows

def inventory(root):
    return {p.relative_to(root).as_posix():digest(p) for p in sorted(root.rglob("*"))
            if p.is_file() and p.name not in ("manifest.json","manifest.sha256")}

def read_zip(archive, target):
    with zipfile.ZipFile(archive) as z:
        names=z.namelist()
        require(len(names)==len(set(names)), "Duplicate archive members")
        require(all(not PurePosixPath(n).is_absolute() and ".." not in PurePosixPath(n).parts and
                    "\\" not in n and ":" not in n for n in names), "Unexpected archive paths")
        require(z.testzip() is None,"CRC failure")
        z.extractall(target)

def command(root, arm, suffix="auto", smoke=False):
    return [os.environ.get("COMSPEC","cmd.exe"),"/d","/c","call",str(root/f"Start-{arm}-{suffix}.cmd")] + (["-Smoke"] if smoke else [])

def run(root,cwd,arm,suffix,smoke,close,evidence,name):
    log=evidence/(name+".log")
    row={"name":name,"command":command(root,arm,suffix,smoke),"closed_windows":[],"forced_cleanup":False}
    started=time.monotonic()
    with log.open("wb") as stream:
        proc=subprocess.Popen(row["command"],cwd=cwd,stdout=stream,stderr=subprocess.STDOUT,
                              stdin=subprocess.DEVNULL,creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
        deadline=started+90
        try:
            while proc.poll() is None and time.monotonic()<deadline:
                if close and not row["closed_windows"]:
                    content=log.read_text(errors="replace")
                    if "MIGRATION_WORKSHOP_READY " in content:
                        row["closed_windows"]=close_godot_windows(proc.pid,"Godot_v4.7-stable_win64.exe")
                        if row["closed_windows"]:
                            deadline=min(deadline,time.monotonic()+20)
                time.sleep(.1)
        finally:
            if proc.poll() is None:
                row["forced_cleanup"]=True
                subprocess.run(["taskkill","/PID",str(proc.pid),"/T","/F"],stdout=stream,stderr=stream,timeout=20)
            row["exit"]=proc.wait(timeout=20)
    text=log.read_text(errors="replace")
    row.update(seconds=time.monotonic()-started,log_sha256=digest(log),
               ready="MIGRATION_WORKSHOP_READY " in text,engine_started="MIGRATION_PACKAGE_ENGINE_START " in text,
               refused="MIGRATION_PACKAGE_REFUSED " in text,
               diagnostics=re.findall(r"^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:)|panicked at",text,re.M))
    markers=[l.split("MIGRATION_WORKSHOP_RESULT ",1)[1] for l in text.splitlines()
             if l.startswith("MIGRATION_WORKSHOP_RESULT ")]
    try:
        row["result"]=json.loads(markers[0]) if len(markers)==1 else None
    except ValueError:
        row["result"]=None
    save(evidence/(name+".json"),row)
    return row

def passed(row,smoke=False,close=False):
    return (row["exit"]==0 and not row["forced_cleanup"] and not row["diagnostics"] and
            row["ready"] and row["engine_started"] and
            (not smoke or bool(row["result"] and row["result"].get("ok") and row["result"].get("ticks")==180)) and
            (not close or bool(row["closed_windows"])))

def main():
    p=argparse.ArgumentParser()
    for name in ("ordinary","dependencies","work","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    require(os.name=="nt","Windows delivery test requires Windows")
    work,out=a.work.resolve(),a.output.resolve()
    work.mkdir(parents=True,exist_ok=False);out.mkdir(parents=True,exist_ok=False)
    binary,build,comparison=bind(a.ordinary.resolve(),"ordinary")
    original=a.ordinary.resolve()/"comparison/windows-experimental-unaccepted.zip"
    require(digest(original)==PINS["windows_archive_sha256"],"Original package differs")
    bundle=work/"package"
    read_zip(original,bundle)
    old=json.loads((bundle/"manifest.json").read_text())
    require(inventory(bundle)==old,"Original payload mismatch or extra files")
    require(digest(bundle/"candidate"/binary.name)==digest(binary),"Wrong candidate in original package")
    control_name=Path(LOCK["control"]["windows"]["path"]).name
    require(digest(bundle/"control"/control_name)==LOCK["control"]["windows"]["sha256"],"Wrong control")
    for name,h in LOCK["godot"]["windows"]["members"].items():
        require(digest(bundle/name)==h,"Engine mismatch")
    for arm in ("control","candidate"):
        for name,h in comparison["fixture_sha256"].items():
            require(digest(bundle/arm/name)==h,"Packaged fixture changed")
    (bundle/"manifest.json").unlink()
    for path in bundle.glob("Start-*.cmd"):
        path.unlink()
    notices=bundle/"notices"
    notices.mkdir()
    deps=a.dependencies.resolve()
    for name in ("LICENSE.txt","COPYRIGHT.txt"):
        shutil.copy2(deps/"notices"/name,notices/("Godot-"+name))
    vc=json.loads((deps/"vc/vc-runtime-provenance.json").read_text())
    require(vc["authenticode"]["status"]=="Valid","Missing Microsoft signature custody")
    for name,h in vc["files_sha256"].items():
        src=deps/"vc"/name
        require(digest(src)==h,"VC redistribution identity drift")
        shutil.copy2(src,(bundle if name.endswith(".dll") else notices)/name)
    shutil.copy2(deps/"vc/vc-runtime-provenance.json",notices/"vc-runtime-provenance.json")
    shutil.copy2(a.ordinary.resolve()/"runtime/RAPIER-LICENSE",notices/"candidate-RAPIER-LICENSE")
    require(blob((HERE/"candidate-THIRDPARTY.txt").read_text(encoding="utf-8"))=="d115c877bb78eca9b5fadbbcf91caf5e83a4e451","Candidate notice drift")
    shutil.copy2(HERE/"candidate-THIRDPARTY.txt",notices/"candidate-THIRDPARTY.txt")
    for name in ("LICENSE","THIRDPARTY.txt"):
        shutil.copy2(ROOT/"godot/addons/godot-rapier2d"/name,notices/("control-"+name))
    shutil.copy2(HERE/"launch.ps1",bundle/"launch.ps1")
    for arm in ("control","candidate"):
        for suffix in (("auto",) if arm=="control" else ("auto","1","2","4","6")):
            cmd='@echo off\r\nsetlocal\r\n"%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0launch.ps1" -Backend '+arm+' -Workers '+suffix+' %*\r\nexit /b %errorlevel%\r\n'
            (bundle/f"Start-{arm}-{suffix}.cmd").write_bytes(cmd.encode("ascii"))
    (bundle/"READ-ME.md").write_text(
        "# Rapier migration laboratory\n\nExperimental Draft/HOLD. Extract the entire archive into a new directory. "
        "Use Start-control-auto.cmd for the repaired control; Start-candidate-auto.cmd or a numbered candidate launcher "
        "for the 0.36.1 experiment. R resets, Esc exits. No active runtime swap. The manifest detects accidental file "
        "changes but is not an externally signed authenticity proof. The external archive digest is in the delivery receipt. "
        "Hosted graphical qualification is distinct from owner physical Windows acceptance. The included MIT and third-party "
        "notices and VC redistribution custody are retained; no production release is authorised.\n",encoding="utf-8")
    source=subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip()
    manifest={"schema":2,"disposition":"experimental-draft-hold","packaging_source":source,
              "runtime_source":PINS["build_source"],"source_archive_sha256":digest(original),
              "files":inventory(bundle)}
    save(bundle/"manifest.json",manifest)
    (bundle/"manifest.sha256").write_text(digest(bundle/"manifest.json")+"\n",encoding="ascii")
    archive=out/"windows-migration-experimental.zip"
    with zipfile.ZipFile(archive,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=3) as z:
        for file in sorted(bundle.rglob("*")):
            if file.is_file():z.write(file,file.relative_to(bundle).as_posix())
    fresh=work/"fresh extracted package with spaces"
    read_zip(archive,fresh)
    require(inventory(fresh)==manifest["files"],"Final archive readback mismatch")
    require(digest(fresh/"manifest.json")== (fresh/"manifest.sha256").read_text().strip(),"Final seal mismatch")
    cwd=work/"unrelated working directory";cwd.mkdir()
    results=[]
    for arm in ("control","candidate"):
        results.append(run(fresh,cwd,arm,"auto",True,False,out,"gui-smoke-"+arm))
        results.append(run(fresh,cwd,arm,"auto",False,True,out,"owner-launch-"+arm))
    negative=[]
    target=fresh/"candidate/runtime-label.txt"
    data=target.read_bytes()
    for label,mutate in [("changed-payload",lambda:target.write_bytes(data+b" changed")),
                         ("missing-payload",lambda:target.unlink())]:
        try:
            mutate()
            row=run(fresh,cwd,"candidate","auto",False,False,out,label)
            row["ok"]=row["exit"]==23 and row["refused"] and not row["engine_started"] and not row["forced_cleanup"]
            negative.append(row)
        finally:
            target.write_bytes(data)
    ok=(all(passed(r,smoke=r["name"].startswith("gui"),close=r["name"].startswith("owner")) for r in results)
        and all(r["ok"] for r in negative) and len(negative)==2)
    receipt={"schema":1,"source":source,"runtime_source":PINS["build_source"],"archive_sha256":digest(archive),
             "bytes":archive.stat().st_size,"manifest_sha256":digest(bundle/"manifest.json"),"graphical":results,
             "negative_controls":negative,"owner_physical_acceptance":False,"ok":ok}
    save(out/"delivery-receipt.json",receipt)
    print(json.dumps({k:v for k,v in receipt.items() if k not in ("graphical","negative_controls")}),flush=True)
    return int(not ok)

if __name__=="__main__":raise SystemExit(main())
