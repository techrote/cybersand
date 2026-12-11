#!/usr/bin/env python3
"""Seal a small external add-on; never rebuild or repack a CyberSand runtime."""
from __future__ import annotations
import argparse,hashlib,json,subprocess,zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
FOLDER = HERE/"physical_supplement"
NAME = "CYBERSAND-007-Kit004-Comparison-Extras-001"

def require(value,message):
    if not value:
        raise ValueError(message)

def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()

def build(output):
    output=Path(output).resolve()
    require(not output.exists(),"Preserve prior products; choose a fresh output")
    output.mkdir(parents=True)
    index=json.loads((FOLDER/"SUPPLEMENT.json").read_text(encoding="utf-8"))
    index_sha=sha(FOLDER/"SUPPLEMENT.json")
    require((FOLDER/"SUPPLEMENT.sha256").read_text(encoding="ascii").strip()==index_sha,"Add-on index differs")
    names=set(index["files_sha256"])|{"SUPPLEMENT.json","SUPPLEMENT.sha256"}
    require({p.name for p in FOLDER.iterdir() if p.is_file()}==names,"Unexpected or missing add-on member")
    for name,expected in index["files_sha256"].items():
        require("/" not in name and "\\" not in name and ":" not in name and name not in (".",".."),"Unsafe member")
        require(sha(FOLDER/name)==expected,"Helper byte identity differs: "+name)
    require(index["observer_source"]["sha256"]==sha(FOLDER/"gameplay_probe.gd")==
            "61a4107d4e2b1287b730bd769519e762cfa02151cd905cf34447798aae644dac",
            "Exact previously executed external observer differs")
    archive=output/(NAME+".zip")
    with zipfile.ZipFile(archive,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as target:
        for name in sorted(names):
            info=zipfile.ZipInfo(NAME+"/"+name,date_time=(1980,1,1,0,0,0))
            info.create_system=3;info.external_attr=0o100644<<16;info.compress_type=zipfile.ZIP_DEFLATED
            target.writestr(info,(FOLDER/name).read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    with zipfile.ZipFile(archive) as opened:
        require(opened.testzip() is None,"ZIP CRC failed")
        require(set(opened.namelist())=={NAME+"/"+name for name in names},"ZIP membership differs")
        for name in names:
            require(opened.read(NAME+"/"+name)==(FOLDER/name).read_bytes(),"ZIP byte readback differs")
    source=subprocess.check_output(["git","-C",str(HERE),"rev-parse","HEAD"],text=True).strip()
    product={"schema":"cybersand007.physical-supplement-product.v1","file":archive.name,
        "bytes":archive.stat().st_size,"sha256":sha(archive),"manifest_sha256":index_sha,
        "helper_source":source,"observer_source":index["observer_source"],
        "source_count_covered":2,"external_profiles":6,"sealed_kit004_modified":False,
        "native_build":False,"application_execution_by_builder":False,"physical_acceptance":False,
        "merge_authorized":False,"validation":"Executed route controls are a separate receipt"}
    (output/"ADDON-PRODUCT.json").write_text(json.dumps(product,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    print("SUPPLEMENT_PRODUCT",json.dumps(product),flush=True)
    return product

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    build(args.output)

if __name__=="__main__":
    main()
