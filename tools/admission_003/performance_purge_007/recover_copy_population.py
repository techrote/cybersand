#!/usr/bin/env python3
"""Retain exact prior observed files and serialize every balanced raw block unchanged."""
import argparse,hashlib,json,shutil
from pathlib import Path
from run_usable_copy_controls import SOURCES
ORDER=[*SOURCES,*reversed(SOURCES)]
def require(value,message):
    if not value:raise ValueError(message)
def sha(path):
    with path.open("rb") as stream:return hashlib.file_digest(stream,"sha256").hexdigest()
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--input",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    a=p.parse_args();a.output.mkdir(parents=True,exist_ok=False)
    roots=[a.input,a.input/"build/copy-control",a.input/"copy-control"]
    matches=[root for root in roots if (root/"COPY-COMPARISON.json").is_file()]
    require(len(matches)==1,"Original balanced artifact root is missing or ambiguous")
    root=matches[0]
    summary=root/"COPY-COMPARISON.json"
    data=json.loads(summary.read_text());require(data["status"]=="passed" and data["process_order"]==ORDER and data["raw_blocks"]==432,"Original balanced population differs")
    shutil.copyfile(summary,a.output/summary.name)
    result={"schema":"cybersand007.complete-copy-population.v1","run":48696410064,"job":149684605670,
            "artifact":16478963738,"artifact_sha256":"7aa1bb52e0defb31673d2d356a3d92d2d425ebe9eb103bacea0056c43ae40f7d",
            "summary_sha256":sha(summary),"processes":[],
            "scope":"Original parsed observed.json values, without filtering/recalculation. Exact original file bytes retained beside this normalized aggregate. Owner snapshots/native revision are not full native-cell physical hashes."}
    for index,source in enumerate(ORDER):
        folder=root/("probe-"+str(index))
        control=json.loads((folder/"control.json").read_text())
        raw_path=folder/"00-usable007_copy/observed.json"
        require(control["source"]==source and control["status"]=="passed" and control["cases"][0]["raw_sha256"]==sha(raw_path),"Original raw receipt join differs")
        raw=json.loads(raw_path.read_text())
        require(raw["source"]==source and raw["failures"]==0 and len(raw["raw_blocks"])==72,"Original raw population differs")
        name="probe-"+str(index)+"-observed.json";shutil.copyfile(raw_path,a.output/name)
        result["processes"].append({"source":source,"file":name,"sha256":sha(raw_path),
                                    "fixtures":raw["fixtures"],"raw_blocks":raw["raw_blocks"]})
    (a.output/"COMPLETE-RAW-POPULATION.json").write_text(json.dumps(result,sort_keys=True,indent=2)+"\n",encoding="utf-8")
    print("USABLE007_COMPLETE_RAW_METADATA "+json.dumps({k:v for k,v in result.items() if k!="processes"},separators=(",",":")))
    for process in result["processes"]:
        print("USABLE007_COMPLETE_RAW_PROCESS "+json.dumps(process,separators=(",",":")))
    return 0
if __name__=="__main__":raise SystemExit(main())
