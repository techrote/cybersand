#!/usr/bin/env python3
"""Independent genuine 02ee producer/ZIP/source custody, without new execution."""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import zipfile

import qualification_scientific_join as science
from qualification_fixed_work_replay import ENGINES, WINDOWS_NATIVE, LINUX_NATIVE, WINDOWS_RAPIER, LINUX_RAPIER
from qualification_fixed_work_replay import WINDOWS_RAPIER_SHA, LINUX_RAPIER_SHA, load, canonical_sha

SOURCE = "02ee99eb882890301af2946c4566ab8b64e587eb"
TREE = "8c3a5229c6ff6a66a7dc719cc52637f182871d10"
RUN = 48586115226
BRANCH = "renaissance/admission-003-native-cadence-006b"
ARTIFACTS = {
    "windows_native": 16425640956, "linux_runtime": 16424516814,
    "windows_build": 16425576889, "linux_build": 16424621864,
    "native_controls": 16423314398, "windows_rapier": 16425091328,
}
CPP = {".c", ".cc", ".cpp", ".cxx", ".h", ".hh", ".hpp", ".hxx", ".inc", ".inl", ".tpp"}
require = science.require


def sha(path):
    h = hashlib.sha256()
    with Path(path).open("rb") as stream:
        for block in iter(lambda: stream.read(1024*1024), b""):
            h.update(block)
    return h.hexdigest()


def metadata(run, jobs, artifacts):
    require(run["id"] == RUN and type(run["run_attempt"]) is int and run["run_attempt"] == 1 and run["head_sha"] == SOURCE
            and run["head_commit"]["id"] == SOURCE and run["head_commit"]["tree_id"] == TREE
            and run["head_branch"] == BRANCH and run["repository"]["full_name"] == "techrote/cybersand"
            and run["path"] == ".github/workflows/admission-003-native-cadence-006b-candidate.yml",
            "Authenticated genuine producer run/source differs")
    expected_jobs = {"Cadence source and adversarial primitive controls", "linux build x86_64", "Pinned exact-source Windows candidate"}
    observed = [row for row in jobs["jobs"] if row["name"] in expected_jobs]
    require(len(observed) == 3 and {row["name"] for row in observed} == expected_jobs
            and all(row["run_id"] == RUN and row["status"] == "completed" and row["conclusion"] == "success" for row in observed),
            "Actual producer/control jobs did not complete successfully")
    index = {row["id"]: row for row in artifacts["artifacts"]}
    require(len(index) == len(artifacts["artifacts"]), "Duplicate artifact identity")
    expected_names = {"windows_native":"native-candidate-windows", "linux_runtime":"linux-runtime",
        "windows_build":"godot-build-timing-windows", "linux_build":"godot-build-timing-linux",
        "native_controls":"006b-native-controls", "windows_rapier":"windows-lfs-runtime"}
    for role, aid in ARTIFACTS.items():
        row = index[aid]
        require(row["workflow_run"]["id"] == RUN and row["workflow_run"]["head_sha"] == SOURCE
                and row["workflow_run"]["head_branch"] == BRANCH and row["expired"] is False
                and row["name"] == f"{expected_names[role]}-{RUN}-1"
                and re.fullmatch(r"sha256:[0-9a-f]{64}", row["digest"]), "Producer artifact belongs to another source/run: "+role)
    return index, [{k:row[k] for k in ("id","name","status","conclusion","run_id")} for row in observed]


def artifact(root, row):
    aid = row["id"]
    archive = root / f"{aid}.zip"
    require(archive.stat().st_size == row["size_in_bytes"] and sha(archive) == row["digest"].removeprefix("sha256:"),
            "Authenticated ZIP bytes differ: "+str(aid))
    members = {}
    with zipfile.ZipFile(archive) as zipped:
        for item in zipped.infolist():
            name = PurePosixPath(item.filename)
            require(item.filename not in members and not name.is_absolute() and ".." not in name.parts
                    and "\\" not in item.filename, "Unsafe/duplicate artifact member")
            if item.is_dir():
                continue
            h = hashlib.sha256()
            with zipped.open(item) as stream:
                for block in iter(lambda: stream.read(1024*1024), b""):
                    h.update(block)
            digest = h.hexdigest()
            path = root / str(aid) / Path(*name.parts)
            if path.exists():
                require(path.is_file() and path.stat().st_size == item.file_size and sha(path) == digest,
                        "Extracted artifact differs: "+item.filename)
                extracted = True
            else:
                require(item.filename in {Path(LINUX_RAPIER).name, "payload/"+WINDOWS_RAPIER},
                        "Required extracted member missing: "+item.filename)
                extracted = False
            members[item.filename] = {"bytes":item.file_size,"sha256":digest,"extracted":extracted}
    files = {p.relative_to(root / str(aid)).as_posix() for p in (root / str(aid)).rglob("*") if p.is_file()}
    require(files == {name for name,row in members.items() if row["extracted"]}, "Unarchived extracted producer file")
    return {"id":aid,"name":row["name"],"zip_sha256":sha(archive),"zip_bytes":archive.stat().st_size,
            "verified_members":members,"scope":"All ZIP member streams CRC/decompressed-hash verified; omitted large Rapier files verified without duplicate extraction"}


def source_inputs(repo):
    require(science.git(repo,"rev-parse",SOURCE+"^{tree}").decode().strip() == TREE, "Frozen source tree differs")
    data = science.content_inventory(repo,SOURCE,("native/include","native/src","godot/native_extension"))
    result = {p:row["sha256"] for p,row in data.items() if Path(p).suffix in CPP}
    require(len(result) == 157, "Exact genuine compiled input population differs")
    return result


def build(repo, root, aid, platform, inputs, native_sha):
    directory = root / str(aid)
    parent = directory / ("extension-"+platform)
    receipt = load(parent / "receipt.json")
    compiled = load(parent / "compilation/compilation.json")
    require(receipt["status"] == "passed" and receipt["complete"] is True and receipt["natural_completion"] is True
            and type(receipt["returncode"]) is int and receipt["returncode"] == 0 and receipt["timed_out"] is False
            and receipt["timeout_seconds"] == 3600 and receipt["source"]["commit"] == SOURCE
            and receipt["source"]["tree"] == TREE and receipt["source"]["run_id"] == str(RUN)
            and receipt["source"]["run_attempt"] == "1" and receipt["source"]["tracked_delta_sha256"] is None
            and receipt["source"]["job"] == platform+"-build", "Actual genuine build/source did not complete")
    require(receipt["command"] == ["tools/build_native_extension_windows.sh" if platform == "windows" else "tools/build_native_extension.sh"]
            and sha(parent / receipt["log"]) == receipt["log_sha256"], "Genuine build command/log differs")
    require(compiled["source_commit"] == SOURCE and compiled["run_id"] == str(RUN) and compiled["run_attempt"] == "1"
            and compiled["status"] == "passed" and compiled["complete"] is True and type(compiled["returncode"]) is int
            and compiled["returncode"] == 0 and compiled["jobs"] == 2 and compiled["signal"] is None
            and compiled["cleanup_error"] is None and compiled["surviving_descendants"] == {}
            and compiled["terminated_descendants"] == {} and compiled["output_sha256"] == native_sha,
            "Actual compile/link completion, cleanup or output identity differs")
    records = compiled["records"]
    require(len(records) == 20 and [row["phase"] for row in records] == ["compile"]*19+["link"]
            and len(compiled["source_sha256"]) == 19 and type(compiled["peak_compiler_processes"]) is int
            and 1 <= compiled["peak_compiler_processes"] <= 2,
            "Actual compile unit/link/population bound differs")
    compiler = ("/home/runner/work/_temp/llvm-mingw/bin/x86_64-w64-mingw32-g++" if platform == "windows" else "/usr/bin/g++-13")
    require(compiled["original_command"][0] == compiler, "Pinned compiler command differs")
    project = "/home/runner/work/cybersand/cybersand"
    dependency_root = "/home/runner/work/_temp/godot-cpp"
    builder_path = "tools/build_native_extension_windows.sh" if platform == "windows" else "tools/build_native_extension.sh"
    builder = science.git(repo,"show",SOURCE+":"+builder_path).decode()
    command_block = builder.split("command=(\n",1)[1].split("\n)\n",1)[0]
    authored_sources = re.findall(r'"\$project_root/([^"\n]+\.cpp)"',command_block)
    require(len(authored_sources) == len(set(authored_sources)) == 19, "Frozen builder translation-unit population changed")
    flags = (["-std=c++20","-O3","-DNDEBUG","-DWINDOWS_ENABLED","-shared","-pthread","-Wno-c++11-narrowing"]
        if platform == "windows" else ["-std=c++20","-O3","-DNDEBUG","-fPIC","-shared","-pthread","-fno-math-errno"])
    prefix = [compiler,*flags,"-ffile-prefix-map="+project+"=.","-ffile-prefix-map="+dependency_root+"=godot-cpp",
        "-I"+project+"/native/include","-I"+dependency_root+"/include","-I"+dependency_root+"/gen/include","-I"+dependency_root+"/gdextension"]
    archive = dependency_root+f"/bin/libgodot-cpp.{platform}.template_debug.x86_64.a"
    tail = (["-Wl,--no-undefined","-static"] if platform == "windows" else ["-Wl,--build-id=sha1"])
    original_command = compiled["original_command"]
    output = original_command[-1]
    require(type(output) is str and output.startswith("/home/runner/work/_temp/.") and ".partial." in output
            and original_command == [*prefix,*[project+"/"+p for p in authored_sources],archive,*tail,"-o",output],
            "Actual compiler flags, dependency, translation-unit order or output differs from frozen builder")
    require(set(compiled["archives_sha256"]) == {archive}, "Actual linked dependency archive population differs")
    actual_sources = {}
    for absolute,digest in compiled["source_sha256"].items():
        checkout_prefix = "/home/runner/work/cybersand/cybersand/"
        require(absolute.startswith(checkout_prefix), "Compiled source escaped exact checkout")
        relative = absolute.removeprefix(checkout_prefix)
        require(inputs.get(relative) == digest, "Actually compiled translation unit differs: "+relative)
        actual_sources[absolute] = digest
    for index,row in enumerate(records):
        require(type(row["returncode"]) is int and row["returncode"] == 0 and row.get("cancelled",False) is False
                and row["command"][0] == compiler and sha(parent / "compilation" / row["log"]) == row["log_sha256"],
                "Compiler subprocess/log differs")
        if index < 19:
            require(type(row["index"]) is int and row["index"] == index and "-c" in row["command"]
                    and row["command"] == [*prefix,"-c",project+"/"+authored_sources[index],"-o",row["command"][-1]]
                    and row["command"][-1].startswith("/tmp/cybersand-native-compile-")
                    and row["command"][row["command"].index("-c")+1] in actual_sources, "Actual compilation unit command differs")
    require(len({row["command"][row["command"].index("-c")+1] for row in records[:-1]}) == 19,
            "Repeated translation unit replaced required compile work")
    require(records[-1]["command"] == [*prefix,*[row["command"][-1] for row in records[:-1]],archive,*tail,"-o",output],
            "Actual link omitted or substituted an object/dependency/output")
    dependency = directory / ("godot-cpp-"+platform)
    dependency_receipt = load(dependency / "receipt.json")
    require(dependency_receipt["status"] == "passed" and dependency_receipt["complete"] is True
            and dependency_receipt["natural_completion"] is True and dependency_receipt["returncode"] == 0
            and dependency_receipt["source"]["commit"] == SOURCE and dependency_receipt["source"]["tree"] == TREE
            and sha(dependency / dependency_receipt["log"]) == dependency_receipt["log_sha256"], "Pinned godot-cpp build did not complete")
    return {"platform":platform,"receipt_sha256":sha(parent/"receipt.json"),
        "compilation_sha256":sha(parent/"compilation/compilation.json"),"dependency_receipt_sha256":sha(dependency/"receipt.json"),
        "compiler":compiler,"compile_units":19,"link_steps":1,"jobs":2,"output_sha256":native_sha,
        "actual_translation_units":actual_sources,"dependency_archives_sha256":compiled["archives_sha256"],
        "natural_completion":True,"cleanup_confirmed":True}


def producers(repo, root, run, jobs, artifacts):
    index, completed_jobs = metadata(run,jobs,artifacts)
    archives = {role:artifact(root,index[aid]) for role,aid in ARTIFACTS.items()}
    inputs = source_inputs(repo)
    win = root / str(ARTIFACTS["windows_native"])
    provenance = load(win/"candidate-provenance.json")
    win_native = win/Path(WINDOWS_NATIVE).name
    require(provenance["kind"] == "source-built-windows-candidate" and type(provenance["schema_version"]) is int and provenance["schema_version"] == 1
            and provenance["source_commit"] == provenance["build_commit"] == SOURCE and provenance["source_tree"] == TREE
            and provenance["artifact"] == WINDOWS_NATIVE and provenance["source_inputs"] == inputs
            and provenance["sha256"] == sha(win_native) and provenance["size"] == win_native.stat().st_size,
            "Genuine Windows binary/provenance/157 inputs differ")
    require((win/"source-sha.txt").read_text().strip() == SOURCE
            and (win/"runtime.sha256").read_text() == sha(win_native)+"  "+win_native.name+"\n", "Windows source/runtime manifest differs")
    require((win/"toolchain.txt").read_text() == "godot_cpp_commit=101ae38034304346a46ea9ea84ae156d3e860496\nllvm_mingw_sha256=cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65\n",
            "Pinned Windows toolchain identity differs")
    linux = root / str(ARTIFACTS["linux_runtime"])
    lin_native = linux/Path(LINUX_NATIVE).name
    require((linux/"source-sha.txt").read_text().strip() == SOURCE, "Linux source manifest differs")
    manifest = {}
    for line in (linux/"runtime.sha256").read_text().splitlines():
        digest,name = line.split()
        require(name not in manifest and archives["linux_runtime"]["verified_members"][name]["sha256"] == digest,
                "Linux actual ZIP runtime manifest differs")
        manifest[name] = digest
    require(set(manifest) == {Path(LINUX_NATIVE).name,Path(LINUX_RAPIER).name}
            and manifest[Path(LINUX_RAPIER).name] == LINUX_RAPIER_SHA, "Linux retained Rapier differs")
    toolchain = (linux/"toolchain.txt").read_text()
    require(toolchain.startswith("godot_cpp_commit=101ae38034304346a46ea9ea84ae156d3e860496\nscons=4.10.1\n")
            and "g++-13 (Ubuntu 13.3.0-6ubuntu2~24.04.1) 13.3.0\n" in toolchain
            and "GNU ld (GNU Binutils for Ubuntu) 2.42\n" in toolchain, "Pinned Linux compiler/dependency differs")
    require(archives["windows_rapier"]["verified_members"]["payload/"+WINDOWS_RAPIER]["sha256"] == WINDOWS_RAPIER_SHA,
            "Windows retained Rapier binary differs")
    for path,expected in ((WINDOWS_RAPIER,WINDOWS_RAPIER_SHA),(LINUX_RAPIER,LINUX_RAPIER_SHA)):
        pointer = science.git(repo,"show",SOURCE+":"+path).decode()
        require("oid sha256:"+expected+"\n" in pointer, "Retained Rapier does not join committed LFS identity")
    builds = [build(repo,root,ARTIFACTS["windows_build"],"windows",inputs,sha(win_native)),
              build(repo,root,ARTIFACTS["linux_build"],"linux",inputs,sha(lin_native))]
    controls = root/str(ARTIFACTS["native_controls"])
    expected_logs = {
        "signal":"WORKER_DEADLINE_SIGNAL checks=124 failures=0 production_acceptance=false\n",
        "win32":"WORKER_DEADLINE_WIN32_CONTRACT checks=105 failures=0 actual_windows_execution=false production_acceptance=false\n",
        "owner-portable":"PASS worker owner policy portable: 1091 checks; populations 1..32; no Windows policy or timing claim\n",
        "owner-win32":"PASS worker owner policy Windows API controls: 2723 checks; populations 1..32; Linux stubs, no Windows kernel claim\n"}
    for name,expected in expected_logs.items():
        require((controls/(name+".log")).read_text() == expected, "Fresh hosted native control failed/population differs")
    return {"schema":"cybersand.006b.02ee-genuine-producer-custody.v1","status":"GENUINE_PRODUCERS_JOINED",
        "source":SOURCE,"tree":TREE,"run":RUN,"attempt":1,"workflow_may_still_have_running_application_jobs":True,
        "completed_producer_jobs":completed_jobs,"artifact_custody":archives,"source_inputs":inputs,
        "source_input_count":157,"builds":builds,"windows_native_sha256":sha(win_native),
        "windows_native_bytes":win_native.stat().st_size,"windows_manifest_sha256":sha(win/"candidate-provenance.json"),
        "linux_native_sha256":sha(lin_native),"linux_native_bytes":lin_native.stat().st_size,
        "linux_manifest_sha256":sha(linux/"runtime.sha256"),"windows_rapier_sha256":WINDOWS_RAPIER_SHA,
        "linux_rapier_sha256":LINUX_RAPIER_SHA,"fresh_hosted_native_checks":4043,
        "fresh_hosted_native_test_scope":"124+105 wait controls and1091+2723 owner-scope controls; normal Ubuntu builds, Win32 API stubs, not actual Windows kernel or fresh hosted sanitizer execution",
        "sanitizers":"Separate exact-header local normal/ASan+UBSan/TSan receipts; no whole-Godot sanitizer claim",
        "production_selection":False,"canonical_runtime_publication":False,
        "scope":"Fresh genuine source-built Windows/Linux binary custody; application, scientific result and timing acceptance remain separate joins"}


def main(args):
    require(not args.output.exists(),"Refusing to overwrite original producer receipt")
    result=producers(args.repo,args.artifacts,load(args.run_metadata),load(args.jobs_metadata),load(args.artifact_metadata))
    result["reader_sha256"]=sha(Path(__file__))
    result["authenticated_metadata_sha256"]={"run":sha(args.run_metadata),"jobs":sha(args.jobs_metadata),"artifacts":sha(args.artifact_metadata)}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2,sort_keys=True,allow_nan=False)+"\n")
    print(json.dumps({"status":result["status"],"compiled_inputs":157,"native_checks":4043,
        "windows":result["windows_native_sha256"],"linux":result["linux_native_sha256"],"receipt_sha256":sha(args.output)}))
    return 0


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repo","artifacts","run-metadata","jobs-metadata","artifact-metadata","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    raise SystemExit(main(parser.parse_args()))
