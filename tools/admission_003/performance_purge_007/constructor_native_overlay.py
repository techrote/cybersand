"""Explicit newly compiled constructor runtime; retained B/006B routes are unchanged.

The fixed selection file is committed only after the successful producer returns
its immutable archive. Original producer records stay byte-for-byte intact.
"""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import stat
import zipfile

SOURCE = "7e7eb82e0294cef0bb77d38a621ee171d1de5427"
TREE = "38dfe45d00c096e176c24a340664a68ed153b593"
RUN = 48703192056
JOB = 149707627370
WORKFLOW_SOURCE = "8aef2171d6b24c8f55910d28ba85e3b862e17830"
NAME = "cybersand_native.windows.x86_64.dll"
ORIGINAL_GUARDS = [
    "tools/ci/native_candidate_identity.py",
    "tools/rapier_production/native_runtime.py",
    "tools/cumulative_runtime_preflight/custody.py",
]
HERE = Path(__file__).resolve().parent

def require(value, message):
    if not value:
        raise ValueError(message)

def verify(repo, selected, binary, git, sha, equivalence):
    selection = json.loads((HERE/"constructor-producer-selection.json").read_text(encoding="utf-8"))
    require(selection["schema"] == "cybersand007.fresh-constructor-producer-selection.v1"
            and selection["compiled_source"] == SOURCE and selection["compiled_tree"] == TREE
            and selection["producer_run"] == RUN and selection["producer_job"] == JOB
            and selection["workflow_source"] == WORKFLOW_SOURCE
            and selection["producer_conclusion"] == "success", "Wrong explicit fresh native producer")
    require(re.fullmatch("[0-9a-f]{64}",selection["archive_sha256"]) and
            type(selection["producer_artifact"]) is int and selection["producer_artifact"] > 0,
            "Fresh producer archive is not pinned")
    archive_path=HERE/"native-constructor007-original.zip"
    require(archive_path.stat().st_size == selection["archive_bytes"]
            and sha(archive_path) == selection["archive_sha256"], "Original producer archive differs")
    files={}
    with zipfile.ZipFile(archive_path) as archive:
        names=[entry.filename for entry in archive.infolist()]
        require(len(names)==len(set(names))==len({name.casefold() for name in names}),
                "Duplicate producer archive member")
        for entry in archive.infolist():
            name=entry.filename
            require(not entry.is_dir() and Path(name).name == name and
                    name not in ("",".","..") and "/" not in name and "\\" not in name
                    and ":" not in name and not stat.S_ISLNK(entry.external_attr>>16),
                    "Unsafe or unexpected producer record path")
            data=archive.read(entry)
            files[name]={"bytes":len(data),"sha256":hashlib.sha256(data).hexdigest()}
        require(archive.testzip() is None, "Original producer archive CRC differs")
    directory = HERE/"native-overlay-constructor007"
    for name,item in files.items():
        path=directory/name
        require(path.is_file() and not path.is_symlink() and path.stat().st_size == item["bytes"]
                and sha(path) == item["sha256"], "Original fresh producer record changed: "+name)
    expected_names=set(files)
    require({p.name for p in directory.iterdir() if p.is_file()} == expected_names,
            "Fresh producer file inventory changed")
    require(NAME in expected_names and "PRODUCER-READBACK.json" in expected_names
            and "native-candidate.json" in expected_names and "native-input-custody.json" in expected_names
            and "candidate-provenance.json" in expected_names, "Missing original fresh producer custody")
    require(files["native-candidate.json"]["sha256"] == selection["native_manifest_sha256"]
            and files["native-input-custody.json"]["sha256"] == selection["native_custody_sha256"]
            and files["PRODUCER-READBACK.json"]["sha256"] == selection["producer_readback_sha256"],
            "Pinned full producer records differ")
    require(binary.resolve() == (directory/NAME).resolve(), "Wrong fresh producer binary path")
    require(git(repo,"rev-parse","HEAD").decode().strip() == selected,
            "Fresh overlay requires actual selected source checkout, not an unrelated working tree")
    require(git(repo,"rev-parse",SOURCE+"^{tree}").decode().strip() == TREE,
            "Fresh compiled Git source tree differs")
    for path in ORIGINAL_GUARDS:
        require(git(repo,"show",selected+":"+path) == git(repo,"show",SOURCE+":"+path),
                "Original fresh runtime guard changed in application source: "+path)
    producer=json.loads((directory/"PRODUCER-READBACK.json").read_text())
    record=json.loads((directory/"candidate-provenance.json").read_text())
    full=json.loads((directory/"native-candidate.json").read_text())
    require(producer["status"] == "PASS" and producer["compiled_source"] == SOURCE
            and producer["compiled_tree"] == TREE and producer["workflow_source"] == WORKFLOW_SOURCE
            and producer["run_id"] == RUN and producer["complete_native_build_inputs"] == 163
            and producer["native_definition_inputs"] == 153 and producer["input_bytes_unchanged"] is True
            and producer["runtime_execution"] is False and producer["accepted_runtime_publication"] is False,
            "Fresh producer completion identity differs")
    require(record["source_commit"] == record["build_commit"] == full["source_commit"] == SOURCE
            and record["source_tree"] == full["source_tree"] == TREE
            and record["sha256"] == full["sha256"] == selection["native"]["sha256"] == sha(binary)
            and record["size"] == full["size"] == selection["native"]["bytes"] == binary.stat().st_size,
            "Fresh producer manifests or binary disagree")
    for name, item in producer["files"].items():
        require(name in files and item == files[name],
                "Fresh producer internal readback differs: "+name)
    # Execute the original strict guards against the actual selected checkout.
    # They prove complete current/compiled input equality even when only GDScript
    # application files changed after compilation. No retained5fea guard is edited.
    verification=HERE/"constructor-original-guard-verification"
    verification.mkdir()
    def run_guard(script, arguments, name):
        completed=subprocess.run([sys.executable,str(repo/script),*map(str,arguments)],cwd=repo,
                                 check=False,timeout=300,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
        (verification/name).write_bytes(completed.stdout)
        require(completed.returncode == 0, "Original fresh native guard failed: "+script)
        return completed.stdout.decode("utf-8")
    runtime_result=json.loads(run_guard("tools/rapier_production/native_runtime.py",
        ["--manifest",directory/"native-candidate.json","--platform","windows"],"native-runtime.log"))
    custody_result=json.loads(run_guard("tools/cumulative_runtime_preflight/custody.py",
        ["verify","--record",directory/"native-input-custody.json",
         "--manifest",directory/"native-candidate.json","--platform","windows"],"native-custody.log"))
    require(runtime_result["runtime_sha256"] == selection["native"]["sha256"]
            and runtime_result["candidate_source"] == selected and
            custody_result["ok"] is True and custody_result["build_source"] == SOURCE
            and custody_result["candidate_source"] == selected and custody_result["inputs"] == 163
            and custody_result["accepted_runtime_publication"] is False,
            "Complete original fresh native equivalence was not proved")
    definitions=equivalence(repo,selected,record,"native")
    require(definitions["input_count"] == 153, "Fresh native definition count differs")
    return {"producer_directory":directory,"producer_record":record,
        "producer_files_sha256":{k:v["sha256"] for k,v in files.items()},
        "producer_archive_path":archive_path,"producer_archive_members":files,
        "verification_directory":verification,"selection":selection,
        "receipt":{"schema":"cybersand007.explicit-fresh-native-runtime-overlay.v1",
            "compiled_source":SOURCE,"compiled_tree":TREE,"producer_run":RUN,"producer_job":JOB,
            "producer_artifact":selection["producer_artifact"],"producer_archive_sha256":selection["archive_sha256"],
            "workflow_source":WORKFLOW_SOURCE,"sha256":sha(binary),"bytes":binary.stat().st_size,
            "definition_equivalence":definitions,"complete_scope_input_count":163,
            "complete_scope_equivalent":True,"original_full_custody_verification":custody_result,
            "application_source":selected,"application_tree":runtime_result["candidate_tree"],
            "original_runtime_publication":False,"owner_physical_acceptance":False,
            "limitations":["Original committed B pointer/provenance preserved under provenance/source-original.",
                "Fresh7e manifests and complete163-input custody remain unchanged.",
                "Original control receipts and portable execution are separately required.",
                "This is an experimental source-built candidate, not accepted runtime publication."]}}
