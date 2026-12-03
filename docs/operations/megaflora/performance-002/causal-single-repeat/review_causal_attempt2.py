"""Independently replay original causal artifacts; perform no native benchmark execution."""
from __future__ import annotations
import argparse
from datetime import datetime
import hashlib
import json
import math
from pathlib import Path, PurePosixPath
import re
import subprocess
import review

OBSERVER = "4b442c2cef94cd9b9cfb892ac838e5eaf7965203"
RUN = 47016308236
PRODUCERS = {
    1: {"id":15677497622,"bytes":4096895,"sha256":"2f50a53836a9542297405c9868b295bc9f20e2bc938a3bb67a257884f8509edb","job":143946519913},
    2: {"id":15677516432,"bytes":4096753,"sha256":"dd1c3b35a77695cf4eb0804f52672e1c2f2b72cf075f88e3cde2960153a22d48","job":143946519634},
    3: {"id":15676896316,"bytes":4097225,"sha256":"309ed35428972edf465a7a43db6a56abbbcaaf9c720a7494abbbdcbe4e255431","job":143946519927},
}
require = review.require


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def source_inputs(root, source):
    result = {}
    for record in git(root, "ls-tree", "-r", "-z", source, "native/include", "native/src").split(b"\0"):
        if not record:
            continue
        metadata, path = record.split(b"\t", 1)
        mode, kind, blob = metadata.split()
        require(kind == b"blob" and mode in (b"100644", b"100755"), "Native source inventory contains a non-file")
        data = git(root, "cat-file", "blob", blob.decode())
        result[path.decode()] = {"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest()}
    require(bool(result), "Missing complete native source inventory")
    return result


def process(directory, name, context, command, budget, status="natural_exit", code=0, natural=True):
    receipt = review.read_json(directory / (name + "-process.json"))
    require(all(receipt.get(key) == value for key,value in context.items()), "Original process context differs: " + name)
    require(receipt.get("command") == command and receipt.get("watchdog_seconds") == budget and
            receipt.get("status") == status and receipt.get("natural_exit") is natural,
            "Original process command, watchdog or natural exit differs: " + name)
    if code is not None:
        require(receipt.get("returncode") == code, "Original process return code differs: " + name)
    require(math.isfinite(receipt["wall_seconds"]) and receipt["wall_seconds"] >= 0 and
            datetime.fromisoformat(receipt["completed_utc"]) >= datetime.fromisoformat(receipt["started_utc"]),
            "Original process duration is invalid: " + name)
    streams = {}
    for stream in ("stdout","stderr"):
        path = directory / (name + "." + stream)
        require(receipt[stream] == {"bytes":path.stat().st_size,"sha256":review.sha(path)},
                "Original native stream differs from its receipt: " + name)
        streams[stream] = path.read_bytes()
    return receipt, streams


def controls(directory):
    expected = (("normal","natural_exit",0,True,10),("nonzero","natural_exit",7,True,10),
                ("signal","terminated_by_signal",-15,False,10),("timeout","timed_out",None,False,1))
    for name,status,code,natural,budget in expected:
        receipt = review.read_json(directory / (name + "-process.json"))
        _, streams = process(directory,name,{"kind":"observer-negative-control"},receipt["command"],
                             budget,status,code,natural)
        require(streams["stdout"].strip() == b"original output", "Negative control lost its original stream")
    require(review.read_json(directory / "summary.json") ==
            {"controls":4,"passed":True,"native_timing_claim":False}, "Original observer controls changed")


def replay(root, directory, replica, tail, maps):
    metadata = review.read_json(directory / "execution.json")
    summary = review.read_json(directory / "summary.json")
    require(metadata["execution_source"] == OBSERVER and metadata["execution_tree"] ==
            git(root,"rev-parse",OBSERVER+"^{tree}").decode().strip() and metadata["selected_source"] == review.SOURCE and
            metadata["selected_architecture_changed"] is False and metadata["replica"] == replica and
            metadata["sources"] == tail.SOURCES, "Original observer/source identity differs")
    require(metadata["workflow"]["GITHUB_RUN_ID"] == str(RUN) and
            metadata["workflow"]["GITHUB_RUN_ATTEMPT"] == "2" and metadata["workflow"]["GITHUB_SHA"] == OBSERVER and
            metadata["workflow"]["GITHUB_JOB"] == "collect", "Original workflow attempt differs")
    require(metadata["orders"] == [list(tail.order(i)) for i in range(8)] and
            metadata["compiler_version"].split(".")[0] == "13" and len(metadata["affinity"]) >= 4,
            "Original role order, compiler or worker affinity differs")
    for path in ("tools/material_convergence/tail_causality.py",".github/workflows/material-tail-causality.yml"):
        require(metadata["execution_file_sha256"][path] == hashlib.sha256(git(root,"show",OBSERVER+":"+path)).hexdigest(),
                "Original observer implementation differs")
    require(summary["metadata"] == metadata and summary["original_runs_sha256"] ==
            review.sha(directory/"original-runs.jsonl"), "Original summary or raw row inventory differs")
    require((directory/"material_renaissance.cpp").read_bytes() ==
            git(root,"show",review.SOURCE+":"+tail.APPARATUS), "Original registered apparatus changed")
    controls(directory/"observer-controls")
    binaries = {}
    for role,source in tail.SOURCES.items():
        ledger = review.read_json(directory/(role+"-build.json"))
        require(ledger["source"] == source and ledger["source_tree"] ==
                git(root,"rev-parse",source+"^{tree}").decode().strip() and ledger["status"] == "completed" and
                ledger["exit_code"] == 0 and ledger["native_inputs"] == maps[role] and
                ledger["apparatus_source"] == review.SOURCE and ledger["apparatus_path"] == tail.APPARATUS and
                ledger["apparatus_sha256"] == review.sha(directory/"material_renaissance.cpp"),
                "Original build source or complete native input inventory differs: "+role)
        base = directory/"build"/role
        actual = {p.relative_to(base).as_posix() for p in (base/"native").rglob("*") if p.is_file()}
        require(actual == set(maps[role]), "Original native source file set differs: "+role)
        for path,expected in maps[role].items():
            observed = base/path
            require(observed.stat().st_size == expected["bytes"] and review.sha(observed) == expected["sha256"],
                    "Original compiled source bytes differ: "+path)
        binary = base/"material-probe"
        require(binary.stat().st_size == ledger["binary"]["bytes"] and review.sha(binary) == ledger["binary"]["sha256"],
                "Original compiled binary bytes differ: "+role)
        original_binary = PurePosixPath(ledger["binary"]["path"])
        original_base = original_binary.parent
        expected_command = ["g++-13","-std=c++20","-O2","-pthread","-I",str(original_base/"native/include"),
            *[str(original_base/"native/src"/name) for name in tail.SOURCE_FILES],
            str(original_base.parent.parent/"material_renaissance.cpp"),"-o",str(original_binary)]
        require(ledger["command"] == expected_command, "Original compile command differs")
        process(directory,role+"-build",{"role":role,"source":source,"kind":"build"},expected_command,600)
        binaries[role] = dict(ledger["binary"])
    rows = [json.loads(line) for line in (directory/"original-runs.jsonl").read_text().splitlines()]
    expected_order = [(repeat,side,role) for repeat in range(8)
        for side in ((512,1024) if repeat%2 == 0 else (1024,512)) for role in tail.order(repeat)]
    require(len(rows) == len(expected_order) == 64, "Incomplete original process window")
    added = {"role","source","repeat","command","stderr","exit_code","wall_seconds_including_setup"}
    for row,(repeat,side,role) in zip(rows,expected_order):
        command = [binaries[role]["path"],"--scene","active_liquids","--size",str(side),
                   "--workers","4","--ticks","128","--warmup","32","--seed","807"]
        require(row["role"] == role and row["side"] == side and row["repeat"] == repeat and
                row["source"] == tail.SOURCES[role] and row["command"] == command and row["exit_code"] == 0,
                "Original row order, source or command differs")
        name = f"{repeat:02d}-{side}-{role}"
        receipt, streams = process(directory,name,{"role":role,"source":tail.SOURCES[role],
            "side":side,"repeat":repeat,"kind":"measurement"},command,300)
        native = json.loads(streams["stdout"])
        require(set(row) == set(native)|added and all(row[key] == value for key,value in native.items()) and
                row["stderr"] == streams["stderr"].decode("utf-8",errors="replace"),
                "Original raw native output differs from the recorded observation")
        require(math.isfinite(row["wall_seconds_including_setup"]) and
                row["wall_seconds_including_setup"] >= receipt["wall_seconds"], "Original process timing receipt differs")
        tail.validate_observation(row, side)
    reduced = tail.reduce_observations(rows)
    require(all(summary[key] == value for key,value in reduced.items()), "Independent original reduction differs")
    cpu_models = sorted({line.split(":",1)[1].strip() for line in metadata["cpuinfo"].splitlines()
                         if line.startswith("model name")})
    return {"replica":replica,"status":"passed","original_rows":len(rows),
        "native_tick_intervals":sum(len(row["tick_ms"]) for row in rows),
        "cpu_models":cpu_models,"compiler":metadata["compiler"],"compiler_version":metadata["compiler_version"],
        "affinity":metadata["affinity"],"producer_host":metadata["workflow"],
        "binary_identity":binaries,"source_files_verified":{role:len(values) for role,values in maps.items()},
        "original_reduction":reduced,"original_summary_sha256":review.sha(directory/"summary.json"),
        "original_runs_sha256":review.sha(directory/"original-runs.jsonl"),
        "actual_worker_count":4,"all_native_intervals_revalidated":True,
        "new_native_execution_performed":False,"physical_owner_acceptance":False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args = parser.parse_args()
    root,output = args.source_root.resolve(strict=True),args.output.resolve()
    require(not output.exists(),"Use a fresh immutable independent causal review")
    output.mkdir(parents=True)
    result = {"schema":"cybersand.material-convergence.independent-tail-replay.v1","status":"running",
        "observer_source":OBSERVER,"selected_source":review.SOURCE,"original_run_id":RUN,"original_run_attempt":1,
        "replicas":[],"new_native_execution_performed":False,"runtime_publication_performed":False,
        "physical_owner_acceptance":False,"disposition":"EXPERIMENT_ONLY_NOT_ADMISSION_QUALIFICATION"}
    try:
        require(git(root,"rev-parse","HEAD").decode().strip() == OBSERVER,"Use the exact observer source")
        subprocess.run(["git","-C",str(root),"diff","--exit-code","HEAD"],check=True)
        tail = review.private_module("frozen_original_tail_observer",root/"tools/material_convergence/tail_causality.py")
        require(tail.FROZEN == review.SOURCE,"The original observer uses another selected source")
        maps = {role:source_inputs(root,source) for role,source in tail.SOURCES.items()}
        for replica,expected in PRODUCERS.items():
            artifact = review.api(f"/actions/artifacts/{expected['id']}")
            job = review.api(f"/actions/jobs/{expected['job']}")
            name = f"material-convergence-tail-causality-{OBSERVER}-{RUN}-1-{replica}"
            require(job["id"] == expected["job"] and job["run_id"] == RUN and job["run_attempt"] == 1 and
                    job["head_sha"] == OBSERVER and job["status"] == "completed" and job["conclusion"] == "success" and
                    job["name"] == f"Collect unchanged ordinary-tail evidence on host {replica}","Causal producer differs")
            require(artifact["id"] == expected["id"] and artifact["name"] == name and
                    artifact["size_in_bytes"] == expected["bytes"] and artifact["digest"] == "sha256:"+expected["sha256"] and
                    artifact["expired"] is False and artifact["workflow_run"]["id"] == RUN and
                    artifact["workflow_run"]["head_sha"] == OBSERVER,"Original causal artifact identity differs")
            review.write(output/f"producer-{replica}.json",{"artifact":artifact,"job":job})
            original = output/f"original-{replica}.zip"
            download = review.download(expected,original)
            directory = output/f"expanded-{replica}"
            inventory = review.extract_and_inventory(original,directory)
            review.write(output/f"inventory-{replica}.json",inventory)
            observation = replay(root,directory,replica,tail,maps)
            observation["original_artifact"] = {"id":expected["id"],**download,"payload_files":len(inventory)}
            observation["producer_runner_id"] = job.get("runner_id")
            review.write(output/f"replica-{replica}.json",observation)
            result["replicas"].append(observation)
            require(review.sha(original) == expected["sha256"],"Original artifact changed during replay")
        result["original_rows"] = sum(row["original_rows"] for row in result["replicas"])
        result["native_tick_intervals"] = sum(row["native_tick_intervals"] for row in result["replicas"])
        require(result["original_rows"] == 192 and result["native_tick_intervals"] == 24576,"Incomplete original windows")
        result["binary_identity_across_producers"] = {
            role:{"sha256_by_replica":{str(row["replica"]):row["binary_identity"][role]["sha256"] for row in result["replicas"]},
                  "identical":len({row["binary_identity"][role]["sha256"] for row in result["replicas"]}) == 1}
            for role in tail.ROLES}
        result["amd_models_observed"] = sorted({model for row in result["replicas"] for model in row["cpu_models"]
                                              if "amd" in model.lower()})
        result["scope"] = "Original native streams, all128 intervals per process, source inputs, actual workers and unchanged reduction independently replayed. Three collection jobs do not establish AMD coverage or replace the full registered material matrix."
        result["status"] = "passed"
    except BaseException as error:
        result.update(status="failed",error_type=type(error).__name__,error=str(error))
        raise
    finally:
        review.write(output/"review.json",result)
        review.emit_file("MATERIAL_CAUSAL_REVIEW_JSON",output/"review.json")

if __name__=="__main__":main()
