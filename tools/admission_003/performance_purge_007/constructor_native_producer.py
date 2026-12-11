#!/usr/bin/env python3
"""Seal a genuine exact-source Windows rebuild; never relabel retained DLLs."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

SOURCE = "7e7eb82e0294cef0bb77d38a621ee171d1de5427"
TREE = "38dfe45d00c096e176c24a340664a68ed153b593"
PARENT = "c09271a33dbb1fc3352ea8ae6603ba03f00ed623"
BASE = "95016ffcb4cb6315a30498928ff9cd7ee1645e35"
CHANGES = {
    "godot/native_extension/cyber_demo_bridge.hpp":"edcd6b8ec44eba03db17f9e4ec3a8cde14b41b09",
    "godot/native_extension/cyber_native_cell_world.cpp":"b502e0c8c78726dec673f096ea3652ee31d0bd1f",
    "godot/native_extension/cyber_native_cell_world.hpp":"98227f278d40e1ecfe6595c72934f8adcd080fca",
}
GODOT_CPP = "101ae38034304346a46ea9ea84ae156d3e860496"
LLVM_SHA = "cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65"
OLD_DLL = "de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26"
NAME = "cybersand_native.windows.x86_64.dll"
# Retained separately from the original full 163-input custody schema.
AUXILIARY = (
    "tools/ci/execution_telemetry.py", "tools/ci/parallel_native_compile.py",
    "tools/ci/run_timed_command.py", "tools/ci/execution_policy.py",
    "tools/ci/native_candidate_identity.py",
    "tools/rapier_production/native_runtime.py",
    "tools/cumulative_runtime_preflight/custody.py",
)

def require(value, message):
    if not value:
        raise ValueError(message)

def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def git(root, *arguments):
    return subprocess.check_output(["git", "-C", str(root), *arguments], timeout=180)

def write_new(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8", newline="\n") as stream:
        json.dump(value, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write("\n")

def run_source(root, script, arguments, log):
    command = [sys.executable, str(root/script), *map(str, arguments)]
    completed = subprocess.run(command, cwd=root, check=False, timeout=300,
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    log.write_bytes(completed.stdout)
    require(completed.returncode == 0, "Original source helper failed: "+script)
    return completed.stdout.decode("utf-8")

def guard(root):
    require(git(root, "rev-parse", "HEAD").decode().strip() == SOURCE, "Wrong compiled source")
    require(git(root, "rev-parse", "HEAD^{tree}").decode().strip() == TREE, "Wrong compiled tree")
    require(git(root, "rev-parse", "HEAD^").decode().strip() == PARENT, "Wrong reviewed source parent")
    require(git(root, "diff", "--name-only", BASE, SOURCE).decode().splitlines() == sorted(CHANGES),
            "Constructor source changes exceed the reviewed three-file scope")
    for path, expected in CHANGES.items():
        require(git(root, "rev-parse", SOURCE+":"+path).decode().strip() == expected,
                "Reviewed native source differs: "+path)
    git(root, "diff", "--exit-code", "HEAD", "--", ".")
    rows = {}
    for path in AUXILIARY:
        raw = git(root, "ls-tree", SOURCE, "--", path).decode().strip()
        meta, actual = raw.split("\t")
        mode, kind, blob = meta.split()
        data = (root/path).read_bytes()
        require(actual == path and kind == "blob" and mode in ("100644","100755"),
                "Unsupported producer script")
        require(hashlib.sha1(("blob %d\0" % len(data)).encode()+data).hexdigest() == blob,
                "Producer script working bytes differ")
        rows[path] = {"mode":mode, "git_blob":blob, "sha256":hashlib.sha256(data).hexdigest()}
    return rows

def preflight(root, output):
    output.mkdir(parents=True, exist_ok=False)
    auxiliary = guard(root)
    run_source(root, "tools/cumulative_runtime_preflight/custody.py",
               ["capture","--output",output/"input-before.json"], output/"capture-before.log")
    before = json.loads((output/"input-before.json").read_text())
    require(before["source_commit"] == SOURCE and before["source_tree"] == TREE
            and len(before["inputs"]) == 163, "Original complete native input scope differs")
    write_new(output/"producer-inputs-before.json", auxiliary)
    (output/"constructor-source.patch").write_bytes(git(root,"diff","--binary",BASE,SOURCE))
    write_new(output/"SOURCE.json", {
        "schema":"cybersand007.constructor-rebuild-source.v1",
        "compiled_source":SOURCE, "compiled_tree":TREE, "reviewed_parent":PARENT,
        "source_comparison_base":BASE,"changed_git_blobs":CHANGES,
        "original_native_input_count":163, "fresh_native_build_required":True,
        "workflow_source":os.environ["GITHUB_SHA"],
        "run_id":int(os.environ["GITHUB_RUN_ID"]),
        "run_attempt":int(os.environ["GITHUB_RUN_ATTEMPT"]),
        "repository":os.environ["GITHUB_REPOSITORY"],
        "workflow_ref":os.environ.get("GITHUB_WORKFLOW_REF"),
        "retained_runtime_relabelled":False, "accepted_runtime_publication":False,
    })
    print("CONSTRUCTOR_PREFLIGHT", json.dumps({"source":SOURCE,"tree":TREE,"inputs":163}))

def seal(root, output, binary):
    require(binary.is_file() and binary.stat().st_size > 1024, "Fresh native output missing")
    require(digest(binary) != OLD_DLL, "Rebuild produced retained B binary; source change not established")
    before = json.loads((output/"input-before.json").read_text())
    require(guard(root) == json.loads((output/"producer-inputs-before.json").read_text()),
            "Producer scripts changed during compilation")
    run_source(root,"tools/cumulative_runtime_preflight/custody.py",
               ["capture","--output",output/"input-after.json"],output/"capture-after.log")
    require(before == json.loads((output/"input-after.json").read_text()),
            "Complete native/build inputs changed during compilation")
    destination = output/NAME
    require(not destination.exists(), "Fresh native destination already exists")
    shutil.copyfile(binary,destination)
    (output/"source-sha.txt").write_text(SOURCE+"\n",encoding="utf-8")
    (output/"toolchain.txt").write_text("godot_cpp_commit="+GODOT_CPP+"\nllvm_mingw_sha256="+LLVM_SHA+"\n",encoding="utf-8")
    (output/"runtime.sha256").write_text(digest(destination)+"  "+NAME+"\n",encoding="utf-8")
    run_source(root,"tools/ci/native_candidate_identity.py",[output,"--create"],output/"candidate-create.log")
    run_source(root,"tools/ci/native_candidate_identity.py",[output],output/"candidate-verify.log")
    compiler = os.environ["WINDOWS_CXX"]
    library = Path(os.environ["GODOT_CPP_ROOT"])/"bin/libgodot-cpp.windows.template_debug.x86_64.a"
    toolchain = {
        "compiler":subprocess.check_output([compiler,"--version"],text=True,timeout=60),
        "godot_cpp_commit":GODOT_CPP,"scons":"4.10.1",
        "godot_cpp_library_sha256":digest(library),"platform":"windows",
        "toolchain_drift":False,"windows_toolchain_archive_sha256":LLVM_SHA,
    }
    write_new(output/"toolchain.json",toolchain)
    run_source(root,"tools/rapier_production/native_runtime.py",
               ["--create","--manifest",output/"native-candidate.json","--library",destination,
                "--platform","windows","--toolchain",output/"toolchain.json"],output/"native-create.log")
    run_source(root,"tools/rapier_production/native_runtime.py",
               ["--manifest",output/"native-candidate.json","--platform","windows"],output/"native-verify.log")
    run_source(root,"tools/cumulative_runtime_preflight/custody.py",
               ["seal","--record",output/"input-before.json","--manifest",output/"native-candidate.json",
                "--platform","windows","--output",output/"native-input-custody.json"],output/"custody-seal.log")
    run_source(root,"tools/cumulative_runtime_preflight/custody.py",
               ["verify","--record",output/"native-input-custody.json","--manifest",output/"native-candidate.json",
                "--platform","windows"],output/"custody-verify.log")
    candidate = json.loads((output/"candidate-provenance.json").read_text())
    full = json.loads((output/"native-candidate.json").read_text())
    require(candidate["source_commit"] == full["source_commit"] == SOURCE and
            candidate["source_tree"] == full["source_tree"] == TREE and
            candidate["sha256"] == full["sha256"] == digest(destination), "Original manifests disagree")
    require(len(candidate["source_inputs"]) == 153, "Original native definition count differs")
    guard(root)
    readback = {
        "schema":"cybersand007.constructor-native-producer.v1", "status":"PASS",
        "compiled_source":SOURCE,"compiled_tree":TREE,"reviewed_parent":PARENT,
        "source_comparison_base":BASE,"workflow_source":os.environ["GITHUB_SHA"],
        "run_id":int(os.environ["GITHUB_RUN_ID"]),"run_attempt":int(os.environ["GITHUB_RUN_ATTEMPT"]),
        "native":{"file":NAME,"bytes":destination.stat().st_size,"sha256":digest(destination)},
        "native_definition_inputs":153,"complete_native_build_inputs":163,
        "input_bytes_unchanged":True,"producer_script_inputs_unchanged":True,
        "manifest_sha256":digest(output/"native-candidate.json"),
        "candidate_provenance_sha256":digest(output/"candidate-provenance.json"),
        "native_input_custody_sha256":digest(output/"native-input-custody.json"),
        "auxiliary_files_hash_checked":list(AUXILIARY),
        "original_helpers_invoked":[
            "tools/ci/run_timed_command.py", "tools/build_pinned_godot_cpp.sh",
            "tools/build_native_extension_windows.sh", "tools/ci/native_candidate_identity.py",
            "tools/rapier_production/native_runtime.py", "tools/cumulative_runtime_preflight/custody.py"],
        "nested_execution_helpers":[
            "tools/ci/parallel_native_compile.py","tools/ci/execution_policy.py",
            "tools/ci/execution_telemetry.py"],
        "dynamic_capacity_helper_executed":False,
        "scons_workers":2,"extension_translation_unit_workers":2,
        "files":{p.name:{"bytes":p.stat().st_size,"sha256":digest(p)}
                 for p in sorted(output.iterdir()) if p.is_file()},
        "runtime_execution":False,"qualification_complete":False,
        "engine_or_rapier_rebuilt":False,"accepted_runtime_publication":False,
        "physical_acceptance":False,"merge_authorized":False,
    }
    write_new(output/"PRODUCER-READBACK.json",readback)
    print("CONSTRUCTOR_NATIVE_PRODUCER",json.dumps({k:readback[k] for k in
          ("status","compiled_source","compiled_tree","native","complete_native_build_inputs",
           "manifest_sha256","native_input_custody_sha256","runtime_execution")}))

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=("preflight","seal"))
    parser.add_argument("--root",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--binary",type=Path)
    args=parser.parse_args()
    root=args.root.resolve();output=args.output.resolve()
    if args.mode=="preflight":
        preflight(root,output)
    else:
        require(args.binary is not None,"Seal requires actual fresh binary")
        seal(root,output,args.binary.resolve())

if __name__=="__main__":
    main()
