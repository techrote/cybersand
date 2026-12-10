#!/usr/bin/env python3
"""Independent three-source custody of actual Windows quiescence observations.

The 33617 application, 87be observer and genuine 02ee compiled inputs keep
distinct identities. No manifest, source guard, raw result or deadline changes.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path, PureWindowsPath
import subprocess
import sys

import qualification_production_custody as producer_reader
import qualification_production_replay as production
from qualification_step_production_replay import selection

APPLICATION = "33617b3fdf2c1b4984e863c2afbe3d8ae5f6f9d1"
APPLICATION_TREE = "34e51a3c188ea547bb4b67a899bc397b8092d175"
OBSERVER = "87be82aea6195a9af18a098f096df35d8f1395b0"
OBSERVER_TREE = "e88e0913799a5f16a3ed9d18d3c44fa570a5cae8"
RUN = 48596112930
TOOLS = production.TOOLS
FILES = {TOOLS+n for n in ("timing_quiescence_windows.py", "timing_native_runtime_reuse.py",
    "scheduler_read_quiescence.py", "scheduler_read_step_boundaries.py")}
ARTIFACTS = {16427024590: ("originals", False, "originals"),
    16430130042: ("step", False, "headless"), 16427314781: ("step", True, "angle")}
require, sha, load = producer_reader.require, producer_reader.sha, producer_reader.load


def blob(repo, source, path):
    return producer_reader.science.git(repo, "show", source+":"+path)


def digest(repo, source, path):
    return hashlib.sha256(blob(repo, source, path)).hexdigest()


def metadata(run, jobs, artifacts):
    require(run["id"] == RUN and type(run["run_attempt"]) is int and run["run_attempt"] == 1
        and run["head_sha"] == run["head_commit"]["id"] == OBSERVER
        and run["head_commit"]["tree_id"] == OBSERVER_TREE and run["head_branch"] == producer_reader.BRANCH
        and run["repository"]["full_name"] == "techrote/cybersand"
        and run["path"] == ".github/workflows/admission-003-native-cadence-006b-quiescence.yml",
        "Actual separate quiescence observer workflow/source differs")
    names = {"Authenticate existing unchanged native producer", "New GDS quiescence originals (headless)",
        "New GDS quiescence step (headless)", "New GDS quiescence step (angle)"}
    selected = [j for j in jobs["jobs"] if j["name"] in names]
    require(len(selected) == 4 and {j["name"] for j in selected} == names
        and all(j["run_id"] == RUN and j["status"] == "completed" and j["conclusion"] == "success" for j in selected),
        "Actual selected quiescence jobs did not complete successfully")
    index = {r["id"]: r for r in artifacts["artifacts"]}
    require(len(index) == len(artifacts["artifacts"]), "Duplicate actual artifact identity")
    for aid in (*ARTIFACTS, 16429422334):
        row = index[aid]
        if aid == 16429422334:
            name = f"006b-quiescence-producer-selection-{RUN}"
        else:
            task, graphical, _ = ARTIFACTS[aid]
            name = f"006b-quiescence-{task}-{'angle' if graphical else 'headless'}-{APPLICATION}-{RUN}"
        require(row["name"] == name and row["expired"] is False
            and row["workflow_run"]["id"] == RUN and row["workflow_run"]["head_sha"] == OBSERVER
            and row["workflow_run"]["head_branch"] == producer_reader.BRANCH,
            "Actual quiescence artifact belongs to another source/job")
    return index, [{k:j[k] for k in ("id", "name", "status", "conclusion")} for j in selected]


def inputs(repo, scopes, imports):
    require(producer_reader.science.git(repo, "rev-parse", APPLICATION+"^{tree}").decode().strip() == APPLICATION_TREE,
        "Actual quiescence Git tree differs")
    names = producer_reader.science.git(repo, "ls-tree", "-r", "--name-only", APPLICATION, "--", *scopes).decode().splitlines()
    names = sorted(n for n in names if not n.startswith("godot/.godot/"))
    require(len(names) == len(set(names)) == 2012, "Actual new application input population differs")
    data = subprocess.check_output(["git", "-C", str(repo), "cat-file", "--batch"],
        input="".join(APPLICATION+":"+n+"\n" for n in names).encode(), timeout=90)
    stream = io.BytesIO(data)
    values = subprocess.check_output(["git", "-C", str(repo), "check-attr", "--source="+APPLICATION,
        "-z", "text", "eol", "filter", "--stdin"], input=b"\0".join(n.encode() for n in names)+b"\0", timeout=60).split(b"\0")
    require(values[-1] == b"", "Incomplete frozen Git attribute evidence")
    attrs = {n:{} for n in names}
    for i in range(0, len(values)-1, 3):
        n,k,v = [x.decode() for x in values[i:i+3]]
        require(n in attrs and k not in attrs[n], "Duplicate/unknown exact-source attribute")
        attrs[n][k] = v
    result = {}
    for name in names:
        fields = stream.readline().split()
        require(len(fields) == 3 and fields[1] == b"blob", "Missing application Git blob")
        content = stream.read(int(fields[2])); require(stream.read(1) == b"\n", "Truncated application Git blob")
        original = content
        if name in imports: content = content.replace(b"\r\n", b"\n")
        require(set(attrs[name]) == {"text", "eol", "filter"}, "Incomplete application Git attribute set")
        result[name] = {"git_sha256": hashlib.sha256(content).hexdigest(),
            "original_blob_sha256": hashlib.sha256(original).hexdigest(),
            "windows_crlf_sha256": hashlib.sha256(content.replace(b"\n", b"\r\n")).hexdigest(),
            "text": b"\0" not in content and b"\r\n" not in content, "attributes": attrs[name]}
    require(not stream.read(), "Trailing unexpected Git source bytes")
    return result


def helpers(repo, application, observer):
    sys.path.insert(0, str(observer/TOOLS))
    spec = importlib.util.spec_from_file_location("_006b_independent_quiescence_driver", observer/TOOLS/"timing_quiescence_windows.py")
    driver = importlib.util.module_from_spec(spec); spec.loader.exec_module(driver)
    require(driver.ROOT == observer and driver.APPLICATION == APPLICATION and driver.APPLICATION_TREE == APPLICATION_TREE,
        "Separate immutable observer import escaped assigned source")
    qualification, fixed = driver.reuse.application_tools(application)
    reader = driver.reuse.load_module(observer/driver.READER, "_006b_independent_quiescence_value_reader")
    step = reader.load_reader(observer/driver.STEP_READER)
    identities = imported(repo, application, observer)
    require(FILES <= set(identities["observer"]), "Missing required original observer source")
    return driver, qualification, fixed, reader, step, identities


def imported(repo, application, observer):
    paths = {observer/n for n in FILES}
    for module in list(sys.modules.values()):
        name = getattr(module, "__file__", None)
        if name:
            path = Path(name).resolve()
            if path.suffix == ".py" and (path.is_relative_to(application) or path.is_relative_to(observer)):
                paths.add(path)
    result = {"application":{}, "observer":{}}
    for path in sorted(paths):
        role, root, source = (("application", application, APPLICATION) if path.is_relative_to(application)
                              else ("observer", observer, OBSERVER))
        relative = path.relative_to(root).as_posix()
        require(path.read_bytes() == blob(repo, source, relative), "Imported frozen helper changed: "+relative)
        result[role][relative] = sha(path)
    return result


def source_runtime(report, expected_inputs, producer, support, verifiers, pointers):
    source, reuse = report["source"], report["reuse"]
    require(set(reuse) == {"schema", "application_source", "compiled_source", "compiled_tree",
        "original_verified_runtime", "exact_compiled_input_count", "exact_compiled_inputs",
        "unchanged_build_and_dependency_support", "original_runtime_verifier_sha256",
        "original_candidate_verifier_sha256", "candidate_provenance_sha256", "manifest_rewritten",
        "new_native_build_claimed", "scope"}, "Unknown/incomplete native reuse witness")
    require(set(source) == {"commit", "tree", "inputs"} and source["commit"] == APPLICATION
        and source["tree"] == APPLICATION_TREE and set(source["inputs"]) == set(expected_inputs),
        "Current application source population differs")
    require(reuse["schema"] == "cybersand.006b.identical-native-input-reuse.v1" and reuse["application_source"] == source
        and reuse["compiled_source"] == producer_reader.SOURCE and reuse["compiled_tree"] == producer_reader.TREE
        and type(reuse["exact_compiled_input_count"]) is int and reuse["exact_compiled_input_count"] == 157
        and reuse["exact_compiled_inputs"] == producer["source_inputs"]
        and reuse["manifest_rewritten"] is False and reuse["new_native_build_claimed"] is False
        and reuse["unchanged_build_and_dependency_support"] == support
        and reuse["original_runtime_verifier_sha256"] == verifiers["runtime"]
        and reuse["original_candidate_verifier_sha256"] == verifiers["candidate"]
        and reuse["candidate_provenance_sha256"] == producer["windows_manifest_sha256"],
        "Genuine native reuse changed provenance, support or compiled inputs")
    native, rapier = production.earlier.WINDOWS_NATIVE, production.earlier.WINDOWS_RAPIER
    runtime = reuse["original_verified_runtime"]
    expected_runtime = {"runtime_source_commit":producer_reader.SOURCE, "runtime_build_commit":producer_reader.SOURCE,
        "native_source_inputs":producer["source_inputs"],
        "cybersand_runtime":{"path":native,"sha256":producer["windows_native_sha256"],"size":producer["windows_native_bytes"]},
        "rapier_runtime":{"path":rapier,"sha256":producer["windows_rapier_sha256"],"size":9985536},
        "runtime_provenance":{"path":"source-built-candidate-provenance.json","sha256":producer["windows_manifest_sha256"]}}
    require(runtime == expected_runtime, "Actual reused native runtime differs from genuine producer")
    require(report["engine"] == producer_reader.ENGINES["windows"], "Pinned actual engine identity differs")
    binaries = report["binary_identity"]
    values = {"native":(producer["windows_native_sha256"], producer["windows_native_bytes"]),
        "rapier":(producer["windows_rapier_sha256"], 9985536),
        "godot_engine":(report["engine"]["runtime_sha256"],178485256),
        "godot_launcher":(report["engine"]["console_sha256"],198152)}
    require(set(binaries) == set(values), "Incomplete actual four-binary population")
    for name, (digest_value, size) in values.items():
        row = binaries[name]
        require(set(row) == {"path","sha256","bytes"} and row["sha256"] == digest_value
            and type(row["bytes"]) is int and row["bytes"] == size and type(row["path"]) is str
            and PureWindowsPath(row["path"]).is_absolute(), "Actual pinned binary differs: "+name)
    observed = source["inputs"]; crlf = []
    for path, value in observed.items():
        if path in (native, rapier):
            require(value == values["native" if path == native else "rapier"][0], "Actual materialized native runtime differs")
        elif value != expected_inputs[path]["git_sha256"]:
            expected = expected_inputs[path]
            require(expected["text"] is True and expected["attributes"]["text"] in ("auto","set")
                and expected["attributes"]["eol"] in ("unspecified","crlf")
                and expected["attributes"]["filter"] == "unspecified" and value == expected["windows_crlf_sha256"],
                "Source differs beyond exact Git checkout representation: "+path)
            crlf.append({"path":path,"git_sha256":expected["git_sha256"],"observed_sha256":value,"attributes":expected["attributes"]})
    require(len(crlf) == 110 and all(observed[p] == value for p,value in producer["source_inputs"].items()),
        "Changed exact checkout representation or genuine compiled input")
    return {"application_inputs":2012,"compiled_inputs":157,"compiled_source":producer_reader.SOURCE,
        "application_source":APPLICATION,"exact_checkout_crlf":crlf,"canonical_runtime_pointer_sha256":pointers,
        "source_inventory_sha256":production.earlier.canonical_sha(expected_inputs),"new_native_build_claimed":False}


def outer(report, task, graphical, identities, source_join, probes):
    require(report["schema"] == "cybersand.006b.quiescence-windows-campaign.v1" and report["status"] == "passed"
        and report["errors"] == [] and report["task"] == task and report["graphical"] is graphical
        and report["run_id"] == str(RUN) and report["run_attempt"] == "1"
        and report["native_build_performed"] is False and report["default_selection"] is False
        and report["original_mature_acceptance"] is False, "Actual quiescence campaign status/scope differs")
    require(report["source_labeling"] == "MEGAFLORA_SOURCE_SHA and CYBERSAND_SOURCE_REVISION name the actual GDS application; immutable producer/runtime source and CYBERSAND_006B_COMPILED_SOURCE_REVISION name02ee",
        "Application and genuine compiled source labeling changed")
    require(report["observer"]["commit"] == OBSERVER and report["observer"]["tree"] == OBSERVER_TREE
        and report["observer"]["files"] == {n:identities["observer"][n] for n in FILES}
        and report["application_probes"] == probes, "Recorded observer/application probes differ")
    host = report["host"]
    require(set(host) == {"hostname","platform","cpu_count"} and type(host["cpu_count"]) is int
        and host["cpu_count"] == 4 and all(type(host[k]) is str and host[k] for k in ("hostname","platform")),
        "Actual host metadata differs")
    root = PureWindowsPath(report["observer"]["root"]); project = PureWindowsPath(report["project_path"])
    require(root.is_absolute() and project == root/"application/godot"
        and PureWindowsPath(report["evidence_root"]) == root/"build/quiescence",
        "Actual observer/project/evidence paths differ")
    for name, relative in (("native",production.earlier.WINDOWS_NATIVE),("rapier",production.earlier.WINDOWS_RAPIER)):
        require(PureWindowsPath(report["binary_identity"][name]["path"]) == project.parent/relative,
            "Actual native addon belongs to another launched project")
    require(report["execution_budget"] == {"admission":"full-case-watchdog-plus-readback-cleanup-and-terminal-reserve",
        "execution_seconds":9600 if task == "originals" else 4200,"terminal_reserve_seconds":900.0},
        "Original quiescence campaign budget changed")
    require(report["import"]["command"] == [report["binary_identity"]["godot_launcher"]["path"], "--headless",
        "--path",report["project_path"],"--editor","--quit"], "Original application import command changed")
    require((task == "originals" and report["executions"] == []) or (task == "step" and report["originals"] == []),
        "Unexpected additional actual application population")
    return source_join


def main(args):
    require(not args.output.exists(), "Refusing to overwrite an independent original-result receipt")
    repo, root, application, observer = [x.resolve() for x in (args.repo,args.artifacts,args.application_root,args.observer_root)]
    pr = load(args.metadata/"production-02ee-github-run.json"); pj = load(args.metadata/"production-02ee-github-jobs.json")
    pa = load(args.metadata/"production-02ee-github-artifacts.json")
    producer = producer_reader.producers(repo,args.producer_artifacts.resolve(),pr,pj,pa)
    producer_index,_ = producer_reader.metadata(pr,pj,pa)
    metadata_names = ["quiescence-33617-github-"+suffix+".json" for suffix in ("run","jobs","artifacts")]
    run,jobs,artifacts = [load(args.metadata/n) for n in metadata_names]
    index, completed = metadata(run,jobs,artifacts)
    selection_archive = producer_reader.artifact(root,index[16429422334])
    selection(load(root/"16429422334/quiescence-producer-selection.json"),producer_index,pj)
    driver,qualification,fixed,reader,step,identities = helpers(repo,application,observer)
    source_inputs = inputs(repo,fixed.windows.INPUT_SCOPES,fixed.windows.RAPIER_IMPORT_DESCRIPTORS)
    support = {}
    for name in driver.reuse.BUILD_SUPPORT:
        require(blob(repo,APPLICATION,name) == blob(repo,producer_reader.SOURCE,name), "Reused build/dependency support changed")
        support[name] = digest(repo,APPLICATION,name)
    verifiers = {"runtime":digest(repo,APPLICATION,Path(fixed.windows.__file__).relative_to(application).as_posix()),
        "candidate":digest(repo,APPLICATION,"tools/ci/native_candidate_identity.py")}
    for name in (Path(fixed.windows.__file__).relative_to(application).as_posix(),"tools/ci/native_candidate_identity.py"):
        require(blob(repo,APPLICATION,name) == blob(repo,producer_reader.SOURCE,name), "Original strict verifier changed")
    pointers = {}
    for name in (production.earlier.WINDOWS_NATIVE,production.earlier.WINDOWS_RAPIER):
        require(blob(repo,APPLICATION,name) == blob(repo,producer_reader.SOURCE,name), "Canonical native pointer changed")
        pointers[name] = digest(repo,APPLICATION,name)
    probes = {n:digest(repo,APPLICATION,n) for n in (driver.PROBE,driver.CONTRACT,driver.BASE_PROBE,driver.WORKER)}
    result = {"schema":"cybersand.006b.independent-quiescence-production-custody.v1","status":"PASSED",
        "application_source":APPLICATION,"application_tree":APPLICATION_TREE,"compiled_source":producer_reader.SOURCE,
        "observer_source":OBSERVER,"observer_tree":OBSERVER_TREE,"run":RUN,
        "observed_overall_workflow_status":run["status"],"observed_overall_workflow_conclusion":run["conclusion"],
        "overall_workflow_success_claimed":False,"default_selection":False,"original_mature_acceptance":False,
        "reader_sha256":sha(Path(__file__)),"producer_reader_sha256":sha(Path(producer_reader.__file__)),
        "producer":producer,"producer_selection":selection_archive,"completed_gate_jobs":completed,
        "primary_metadata_sha256":{n:sha(args.metadata/n) for n in metadata_names},"campaigns":[],
        "original_bytes_modified":False,"new_application_processes_run":False}
    for aid,(task,graphical,label) in ARTIFACTS.items():
        archive = producer_reader.artifact(root,index[aid]);base = root/str(aid)/"quiescence"
        path = base/"quiescence-campaign.json";report = step.strict_json(path.read_text())
        custody = source_runtime(report,source_inputs,producer,support,verifiers,pointers)
        outer(report,task,graphical,identities,custody,probes)
        require(sha(root/str(aid)/"windows-candidate/candidate-provenance.json") == producer["windows_manifest_sha256"],
            "Original installed candidate provenance bytes changed")
        install = load(root/str(aid)/"acquisition/install.json")
        require(install["status"] == "passed" and install["source_commit"] == producer_reader.SOURCE
            and install["run_id"] == str(producer_reader.RUN) and type(install["attempt"]) is int and install["attempt"] == 1
            and install["manifest_sha256"] == producer["artifact_custody"]["windows_rapier"]["verified_members"]["manifest.json"]["sha256"]
            and install["selected"] == [production.earlier.WINDOWS_RAPIER]
            and install["installed"] == [{"path":production.earlier.WINDOWS_RAPIER,"sha256":producer["windows_rapier_sha256"],"bytes":9985536}],
            "Actual original Rapier acquisition differs")
        if task == "originals":
            comparison = driver.validate_originals(report,base,qualification,fixed,step)
            rows = report["originals"]
        else:
            comparison = driver.validate_step_campaign(report,base,fixed,reader,step);rows = report["executions"]
        require(comparison == report["comparison"], "Original frozen semantic comparison does not reproduce")
        retained_path = args.retained_replays/f"quiescence-independent-{label}/quiescence-frozen-replay.json"
        retained = load(retained_path)
        require(retained["status"] == "passed" and retained["errors"] == [] and retained["original_status"] == "passed"
            and retained["original_campaign_sha256"] == sha(path) and retained["comparison"] == comparison
            and retained["application_source"] == APPLICATION and retained["compiled_source"] == producer_reader.SOURCE
            and retained["observer_source"] == OBSERVER, "Retained independent semantic receipt differs")
        processes = [production.earlier.inspect_process(fixed,report["import"],base/"00-import","import",1200,"windows",report["binary_identity"])]
        lifetimes = set()
        for row in rows:
            case_name = row["name"] if task == "originals" else "test_native_cadence_step_boundaries"
            timeout = row["case"]["timeout_seconds"] if task == "originals" else 240
            process = production.earlier.inspect_process(fixed,row["process"],base/row["directory"],case_name,timeout,"windows",report["binary_identity"])
            engine = row["process"]["engine_process"]
            require(type(engine["pid"]) is int and engine["pid"] > 0 and (engine["pid"],engine["start_id"]) not in lifetimes,
                "Reused actual engine creation identity within campaign")
            lifetimes.add((engine["pid"],engine["start_id"]))
            process.update(name=case_name,engine_creation_identity=[engine["pid"],engine["start_id"]],
                process_tree_cpu_scope="Original supervisor direct-process/resource availability only; no aligned request-to-ACK CPU claim")
            processes.append(process)
        result["campaigns"].append({"artifact":archive,"task":task,"graphical":graphical,"host":report["host"],
            "original_campaign_sha256":sha(path),"outer_source_runtime_join":custody,"processes":processes,
            "original_case_readbacks":[{"name":r["name"],"readback":r.get("original_readback",r.get("contract_readback"))} for r in report["originals"]],
            "comparison":comparison,"retained_value_replay_sha256":sha(retained_path),"original_status":report["status"]})
    result["all_imported_frozen_helpers"] = imported(repo,application,observer)
    result.update(original_case_executions=18,additional_contract_checks=600,actual_step_processes=8,actual_steps=1024,
        actual_import_processes=3,all_original_watchdogs_and_bodies_unchanged=True,
        limits=["Only two observations per quiescence arm per display route", "The Step observer requests 1 Hz rendering",
            "Normal owner priority and published polling in both Step arms", "Image/ACK status is not proof of GPU presentation",
            "The stamped handoff-to-successor tail is not a full metadata-clone or mutex-hold measurement",
            "Dependent original focused route and overall workflow remain separate", "No new native producer or physical-kernel change"])
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"original_cases":18,"actual_steps":1024,"sha256":sha(args.output)}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","producer-artifacts","application-root","observer-root","metadata","retained-replays","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
