#!/usr/bin/env python3
"""Reassemble original native-seam artifact and verify its explicit custody defect."""
from __future__ import annotations
import argparse, hashlib, io, json, stat, tarfile, zipfile
from pathlib import Path, PurePosixPath
HERE=Path(__file__).resolve().parent
MISSING="observer/.github/workflows/material-native-seam-trace.yml"
WORKFLOW_BLOB="8e2470e473934abffa8d7c89b053cfdf6d1cceba"
def require(value,message):
    if not value: raise ValueError(message)
def sha(data): return hashlib.sha256(data).hexdigest()
def blob(data): return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def read_json(path): return json.loads(path.read_bytes())
def safe(name):
    path=PurePosixPath(name)
    require(not path.is_absolute() and ".." not in path.parts and "\\" not in name
            and ":" not in name and str(path)==name,"Unsafe archive member")
    return name
def verify():
    manifest=read_json(HERE/"archive-parts.json");expected=manifest["original_artifact"]
    require(expected=={"id":15683693800,"bytes":9971663,
        "sha256":"9103f7d4ab16436d6d2edce06c6d42d07df0fb8ab922fa2d9ab8e799020b22fa"},
        "Unexpected original artifact identity")
    require(manifest["original_bytes_recompressed"] is False,"Original bytes were recompressed")
    parts=manifest["parts"];require(len(parts)==2,"Unexpected part count");raw=bytearray()
    for number,part in enumerate(parts,1):
        require(part["path"]==f"original.zip.part{number:02d}" and part["offset"]==len(raw),"Invalid part order")
        data=(HERE/part["path"]).read_bytes()
        require(0<len(data)<=5_000_000 and len(data)==part["bytes"]
            and sha(data)==part["sha256"] and blob(data)==part["git_blob_sha1"],"Part size or digest mismatch")
        raw.extend(data)
    original=bytes(raw)
    require(len(original)==expected["bytes"] and sha(original)==expected["sha256"],"Complete original ZIP identity mismatch")
    proof_inventory=read_json(HERE/"inventory.json");proof=(HERE/"evidence.tar.gz").read_bytes()
    require(len(proof)==proof_inventory["bytes"] and sha(proof)==proof_inventory["sha256"]
        and blob(proof)==proof_inventory["git_blob_sha1"],"Proof archive identity mismatch")
    members={}
    with tarfile.open(fileobj=io.BytesIO(proof),mode="r:gz") as archived:
        for item in archived.getmembers():
            require(item.isfile() and safe(item.name) not in members,"Invalid proof member")
            require(item.size<=64*1024**2,"Oversized proof member")
            members[item.name]=archived.extractfile(item).read()
    rows=proof_inventory["records"]
    require(len(rows)==len({x["path"] for x in rows}),"Duplicate proof record")
    require(set(members)=={x["path"] for x in rows},"Proof inventory differs")
    for row in rows:
        data=members[row["path"]]
        require(len(data)==row["bytes"] and sha(data)==row["sha256"],"Proof member differs")
    restored=members["review/restored-observer-workflow.yml"]
    require(blob(restored)==WORKFLOW_BLOB,"Restored workflow Git identity mismatch")
    with zipfile.ZipFile(io.BytesIO(original)) as archived:
        entries={}
        for item in archived.infolist():
            safe(item.filename.rstrip("/") if item.is_dir() else item.filename)
            if item.is_dir(): continue
            require(item.filename not in entries and not stat.S_ISLNK(item.external_attr>>16),"Duplicate or symlink ZIP member")
            entries[item.filename]=item
        inventory=json.loads(archived.read("payload-inventory.json"))
        require(set(inventory)-set(entries)=={MISSING}
            and set(entries)-set(inventory)=={"payload-inventory.json"},"Original custody defect differs from the one retained omission")
        for name,entry in inventory.items():
            data=restored if name==MISSING else archived.read(name)
            require(entry=={"bytes":len(data),"sha256":sha(data)},"Original inventoried payload differs: "+name)
    report=read_json(HERE/"independent-review.json")
    require(report["status"]=="passed" and report["original_artifact_inventory_status"]=="failed"
        and report["original_archive_complete"] is False,"Review disposition differs")
    require(report["native_processes"]==20 and report["raw_trace_rows"]==13280,"Unexpected replay scope")
    require(members["review/independent-review.json"]==(json.dumps(report,sort_keys=True,indent=2)+"\n").encode(),
        "Published review differs from retained proof")
    return original,{"original_zip_sha256":sha(original),"original_zip_bytes":len(original),
        "original_inventory_status":"failed","missing_original_files":[MISSING],
        "restored_workflow_git_blob":blob(restored),"all_original_present_members_and_reconstruction_verified":True,
        "proof_archive_sha256":sha(proof),"proof_members":len(members),"native_execution_repeated":False}
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,help="Write the exact original ZIP to a new path after every check passes")
    args=parser.parse_args();original,report=verify()
    if args.output:
        with args.output.open("xb") as stream: stream.write(original)
        report["original_output"]=str(args.output)
    print(json.dumps(report,sort_keys=True,indent=2))
if __name__=="__main__": main()
