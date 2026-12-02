#!/usr/bin/env python3
"""Export the compiler-free frozen physics instrument without runtime binaries."""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args()
    if args.output.exists():parser.error("output exists")
    local=Path(__file__).resolve().parent
    files={name:(local/name).read_bytes() for name in ["run_physics.py","run_terrain.py","analyze_physics.py","fixture_geometry.py","variant_bridges.py",
        "physics_probe.gd","terrain_probe.gd","trace_viewer.html","trace_viewer.js","OWNER-README.txt"]}
    for source_root in [local/"frozen",local/"frozen_main"]:
        for path in source_root.rglob("*"):
            if path.is_file() and path.name!=".gitattributes":files[str(path.relative_to(local))]=path.read_bytes()
    manifest={"schema":"cybersand.rr002.structural.owner-package.v1","disposition":"Draft/HOLD research instrument",
        "runtime_binaries_included":False,"native_extension_required":False,"compiler_required":False,"git_required":False,
        "files":{name:hashlib.sha256(raw).hexdigest() for name,raw in sorted(files.items())}}
    files["PACKAGE-MANIFEST.json"]=(json.dumps(manifest,indent=2)+"\n").encode()
    args.output.parent.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(args.output,"w",zipfile.ZIP_DEFLATED) as archive:
        for name,raw in sorted(files.items()):
            info=zipfile.ZipInfo(name,date_time=(1980,1,1,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED
            archive.writestr(info,raw)
    print(json.dumps({"package":str(args.output),"bytes":args.output.stat().st_size,
        "sha256":hashlib.sha256(args.output.read_bytes()).hexdigest(),"files":len(files)}))


if __name__=="__main__":main()
