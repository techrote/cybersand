#!/usr/bin/env python3
"""Freeze accepted-main terrain bridge and its source constants for research."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

REF="2e8d81dd9510657e537e52a6e9e493e9576bf89c"
PATHS=["godot/scripts/rapier_physics_bridge.gd","godot/scripts/rigid_body_coupling.gd","godot/scripts/cell_world.gd"]


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-repo",required=True,type=Path)
    args=parser.parse_args()
    root=Path(__file__).resolve().parent/"frozen_main"
    records=[]
    for path in PATHS:
        raw=subprocess.check_output(["git","-C",str(args.source_repo),"show",REF+":"+path])
        target=root/path;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
        records.append({"source":REF,"path":path,"bytes":len(raw),"sha256":hashlib.sha256(raw).hexdigest(),
                        "git_blob_sha1":hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()})
    (root/"manifest.json").write_text(json.dumps({"schema":"cybersand.rr002.accepted-terrain-sources.v1","source":REF,
        "files":records,"scope":"Verbatim source; terrain harness loads a clearly identified constants-only CellWorld stand-in."},indent=2)+"\n")
    (root/".gitattributes").write_text("* -text\n")
    print(json.dumps({"files":len(records),"manifest":str(root/"manifest.json")}))


if __name__=="__main__":main()
