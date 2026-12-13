#!/usr/bin/env python3
"""Read immutable original artifacts; never reclassify failed stages as success."""
import hashlib,json,sys
from pathlib import Path
root=Path(sys.argv[1]);request=json.loads(Path(sys.argv[2]).read_text())
files=[];source_receipts=[]
for path in sorted(root.rglob("*")):
    if not path.is_file(): continue
    relative=path.relative_to(root).as_posix()
    if path.name=="source.json":
        value=json.loads(path.read_text())
        assert value["commit"]==request["source"], (relative,value["commit"])
        source_receipts.append({"path":relative,"source":value["commit"],"tree":value["tree"]})
    if path.name in request["files"]:
        data=path.read_bytes();content=data.decode("utf-8",errors="replace")
        row={"path":relative,"size":len(data),"sha256":hashlib.sha256(data).hexdigest(),
             "content":content[-24000:],"truncated":len(content)>24000}
        files.append(row)
        print("M5_REVIEW_FILE "+json.dumps(row,sort_keys=True),flush=True)
assert source_receipts,"Missing original source receipts"
assert files,"Missing requested original evidence"
report={"schema":"cybersand.m5.independent-artifact-readback.v1","request":request,
        "sources":source_receipts,"files":files,"physical_acceptance":False}
(root/"readback.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
print("M5_REVIEW_SUMMARY "+json.dumps({"sources":source_receipts,
    "files":[{k:v for k,v in f.items() if k!="content"} for f in files],
    "classification":"original evidence read; no changed test disposition"}),flush=True)
