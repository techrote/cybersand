#!/usr/bin/env python3
"""Retained producer positives and in-memory metadata/compile custody adversaries."""
import argparse
import copy
import json
from pathlib import Path
from unittest.mock import patch

import qualification_production_custody as target


def main(args):
    run=target.load(args.metadata/"production-02ee-github-run.json")
    jobs=target.load(args.metadata/"production-02ee-github-jobs.json")
    artifacts=target.load(args.metadata/"production-02ee-github-artifacts.json")
    index,_=target.metadata(run,jobs,artifacts)
    inputs=target.source_inputs(args.repo)
    negatives=[]
    def rejects(name,call):
        try:call()
        except (ValueError,KeyError,TypeError) as error:
            negatives.append({"name":name,"status":"REJECTED","reason":str(error)})
        else:raise AssertionError("Adverse producer custody admitted: "+name)
    for key,value in (("head_sha","0"*40),("head_branch","principal"),("run_attempt",True),("run_attempt",2),
                      ("path",".github/workflows/another.yml"),("id",1)):
        altered=copy.deepcopy(run);altered[key]=value
        rejects("run_"+key+"_"+str(value),lambda:target.metadata(altered,jobs,artifacts))
    for key,value in (("status","in_progress"),("conclusion","failure"),("run_id",1)):
        altered=copy.deepcopy(jobs)
        row=next(row for row in altered["jobs"] if row["name"]=="Pinned exact-source Windows candidate")
        row[key]=value
        rejects("producer_job_"+key,lambda:target.metadata(run,altered,artifacts))
    for key,value in (("name","native-candidate-windows-old"),("expired",True),("digest","missing")):
        altered=copy.deepcopy(artifacts)
        row=next(row for row in altered["artifacts"] if row["id"]==target.ARTIFACTS["windows_native"])
        row[key]=value
        rejects("artifact_"+key,lambda:target.metadata(run,jobs,altered))
    for key,value in (("digest","sha256:"+"0"*64),("size_in_bytes",1)):
        altered=copy.deepcopy(index[target.ARTIFACTS["windows_native"]]);altered[key]=value
        rejects("zip_"+key,lambda:target.artifact(args.artifacts,altered))
    actual_load=target.load
    positives=[]
    for platform in ("windows","linux"):
        aid=target.ARTIFACTS[platform+"_build"]
        binary=(args.artifacts/str(target.ARTIFACTS["windows_native"])/Path(target.WINDOWS_NATIVE).name
                if platform=="windows" else args.artifacts/str(target.ARTIFACTS["linux_runtime"])/Path(target.LINUX_NATIVE).name)
        binary_sha=target.sha(binary)
        target.build(args.repo,args.artifacts,aid,platform,inputs,binary_sha)
        positives.append({"name":platform+"_actual19TUs_and_link","status":"PASS"})
        path=args.artifacts/str(aid)/("extension-"+platform)/"compilation/compilation.json"
        original=actual_load(path)
        def mutate(name,change):
            altered=copy.deepcopy(original);change(altered)
            def loading(selected):return altered if Path(selected)==path else actual_load(selected)
            with patch.object(target,"load",loading):
                rejects(platform+"_"+name,lambda:target.build(args.repo,args.artifacts,aid,platform,inputs,binary_sha))
        mutate("old_source",lambda d:d.__setitem__("source_commit","0"*40))
        mutate("old_output",lambda d:d.__setitem__("output_sha256","0"*64))
        mutate("surviving_compiler",lambda d:d.__setitem__("surviving_descendants",{"42":7}))
        mutate("unbounded_jobs",lambda d:d.__setitem__("jobs",3))
        mutate("boolean_peak",lambda d:d.__setitem__("peak_compiler_processes",True))
        mutate("missing_TU",lambda d:d["records"].pop(0))
        mutate("physics_macro_in_original",lambda d:d["original_command"].insert(1,"-DSKIP_PHYSICS"))
        mutate("physics_macro_in_compile",lambda d:d["records"][0]["command"].insert(1,"-DSKIP_PHYSICS"))
        mutate("boolean_compile_index",lambda d:d["records"][1].__setitem__("index",True))
        mutate("false_success_code",lambda d:d["records"][0].__setitem__("returncode",False))
        mutate("changed_compile_log",lambda d:d["records"][0].__setitem__("log_sha256","0"*64))
        mutate("link_missing_object",lambda d:d["records"][-1]["command"].remove(d["records"][0]["command"][-1]))
        mutate("changed_TU_digest",lambda d:d["source_sha256"].__setitem__(next(iter(d["source_sha256"])),"0"*64))
    target.require(not args.output.exists(),"Refusing to overwrite producer controls")
    result={"schema":"cybersand.006b.02ee-producer-controls.v1","status":"PASS",
        "reader_sha256":target.sha(Path(target.__file__)),"control_sha256":target.sha(Path(__file__)),
        "positive_controls":positives,"negative_controls":negatives,
        "scope":"Two actual retained producer positives and synthetic in-memory adverse metadata/commands; original artifact bytes unchanged; no new compilation"}
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":"PASS","positives":len(positives),"rejected":len(negatives),"sha256":target.sha(args.output)}))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","metadata","output"):parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
