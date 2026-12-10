#!/usr/bin/env python3
"""Independent outer-custody refusals over retained positive ABBA documents."""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
import sys
import qualification_fixed_work_replay as reader


def main(args):
    repo, root = args.repo.resolve(), args.artifacts.resolve()
    sys.path.insert(0, str(repo / reader.TOOLS))
    import run_fixed_work as fixed
    inputs = reader.git_hashes(repo, fixed.windows.INPUT_SCOPES)
    producer = reader.load(args.positive)["producer"]
    driver_sha = hashlib.sha256(reader.blob(repo, reader.SOURCE, reader.TOOLS+"run_fixed_work.py")).hexdigest()
    raw_sha = hashlib.sha256(reader.blob(repo, reader.SOURCE, reader.TOOLS+"read_fixed_work.py")).hexdigest()
    documents = [(reader.load(root/str(aid)/"cadence-fixed-work/fixed-work-campaign.json"), platform, graphical)
                 for aid,platform,graphical in ((16418587066,"windows",False),(16418467629,"linux",False),(16419680535,"windows",True))]
    def check(doc, platform="windows", graphical=False):
        return reader.validate_outer(doc, platform, graphical, inputs, producer, driver_sha, raw_sha)
    for doc, platform, graphical in documents:
        check(doc, platform, graphical)
    controls = [
        ("different application source", lambda d:d["source"].update(commit="0"*40)),
        ("different source tree", lambda d:d["source"].update(tree="0"*40)),
        ("failed collection", lambda d:d.update(status="failed")),
        ("retained collection error", lambda d:d.update(errors=["injected"])),
        ("false complete campaign credit", lambda d:d.update(full_qualification=True)),
        ("false Mature credit", lambda d:d.update(original_mature_qualification=True)),
        ("false production selection", lambda d:d.update(production_selection=True)),
        ("another workflow run", lambda d:d.update(run_id="0")),
        ("another attempt", lambda d:d.update(run_attempt="2")),
        ("unrequested graphical arm", lambda d:d.update(graphical_requested=True)),
        ("different fixed tick work", lambda d:d["plan"].update(ticks=599)),
        ("different warmup", lambda d:d["plan"].update(warmup=119)),
        ("boolean worker metadata", lambda d:d["plan"].update(workers=[True,4])),
        ("unbalanced order", lambda d:d["plan"].update(order=["A","A","B","B"])),
        ("collector source substitution", lambda d:d.update(driver_sha256="0"*64)),
        ("value-reader substitution", lambda d:d.update(reader_sha256="0"*64)),
        ("engine binary substitution", lambda d:d["engine"].update(runtime_sha256="0"*64)),
        ("engine archive substitution", lambda d:d["engine"].update(archive_sha512="0"*128)),
        ("host CPU population mismatch", lambda d:d["host"].update(cpu_count=8)),
        ("false host scalar type", lambda d:d["host"].update(process_id=True)),
        ("shortened campaign reserve", lambda d:d["execution_budget"].update(terminal_reserve_seconds=0)),
        ("old native provenance", lambda d:d["runtime"].update(runtime_source_commit=reader.TREE)),
        ("old native build", lambda d:d["runtime"].update(runtime_build_commit=reader.TREE)),
        ("missing compiled header", lambda d:d["runtime"]["native_source_inputs"].pop("godot/native_extension/scheduler_deadline_wait.hpp")),
        ("native artifact substitution", lambda d:d["runtime"]["cybersand_runtime"].update(sha256="0"*64)),
        ("Rapier artifact substitution", lambda d:d["runtime"]["rapier_runtime"].update(sha256="0"*64)),
        ("native manifest substitution", lambda d:d["runtime"]["runtime_provenance"].update(sha256="0"*64)),
        ("missing source file", lambda d:d["source"]["inputs"].pop("godot/scripts/main.gd")),
        ("changed native production header", lambda d:d["source"]["inputs"].update({"godot/native_extension/scheduler_deadline_wait.hpp":"0"*64})),
        ("changed Godot script", lambda d:d["source"]["inputs"].update({"godot/scripts/main.gd":"0"*64})),
        ("unmaterialized native pointer", lambda d:d["source"]["inputs"].update({reader.WINDOWS_NATIVE:inputs[reader.WINDOWS_NATIVE]["git_sha256"]})),
        ("missing binary custody", lambda d:d["binary_identity"].pop("native")),
        ("false binary bytes scalar", lambda d:d["binary_identity"]["native"].update(bytes=True)),
        ("native bytes substitution", lambda d:d["binary_identity"]["native"].update(sha256="0"*64)),
        ("wrong binary relative path", lambda d:d["binary_identity"]["native"].update(path="elsewhere.dll")),
        ("wrong binary absolute project", lambda d:d["binary_identity"]["native"].update(path="D:\\other\\cybersand_native.windows.x86_64.dll")),
        ("missing assigned group", lambda d:d["groups"].pop()),
        ("duplicate assigned group", lambda d:d["groups"].__setitem__(1,copy.deepcopy(d["groups"][0]))),
        ("Boolean group worker", lambda d:d["groups"][0].update(workers=True)),
        ("wrong actual platform", lambda d:d["groups"][0].update(platform="linux")),
        ("changed application root", lambda d:d["groups"][1].update(project_path="D:\\other\\godot")),
        ("changed evidence root", lambda d:d["groups"][1].update(evidence_root="D:\\other\\evidence")),
    ]
    def prohibited_crlf(doc):
        # Preserve the total changed-EOL population while moving one conversion
        # onto an eol=lf executable script. A broad newline allowance is unsafe.
        values=doc["source"]["inputs"]
        uid="godot/scripts/main.gd.uid"
        script="godot/scripts/main.gd"
        values[uid]=inputs[uid]["git_sha256"]
        values[script]=inputs[script]["windows_crlf_sha256"]
    controls.append(("CRLF moved onto source eol=lf while preserving population",prohibited_crlf))
    results=[]
    for label, mutate in controls:
        bad=copy.deepcopy(documents[0][0]);mutate(bad)
        try:
            check(bad)
        except (ValueError,KeyError,TypeError) as error:
            results.append({"control":label,"rejected":True,"reason":str(error)})
        else:
            raise AssertionError("Unsafe outer custody accepted: "+label)
    for label, mutate in (("Linux artifact source substitution",lambda d:d["runtime"].update(source_sha="0"*40)),
                          ("Linux artifact manifest substitution",lambda d:d["runtime"].update(manifest_sha256="0"*64)),
                          ("Linux CRLF source substitution",lambda d:d["source"]["inputs"].update({"godot/scripts/main.gd.uid":inputs["godot/scripts/main.gd.uid"]["windows_crlf_sha256"]}))):
        bad=copy.deepcopy(documents[1][0]);mutate(bad)
        try:check(bad,"linux",False)
        except (ValueError,KeyError,TypeError) as error:results.append({"control":label,"rejected":True,"reason":str(error)})
        else:raise AssertionError("Unsafe outer custody accepted: "+label)
    report={"schema":"cybersand.006b.fixed-work-outer-custody-controls.v1","status":"PASSED",
            "reader_sha256":reader.sha(reader.__file__),"controls_sha256":reader.sha(__file__),
            "original_positive_receipt_sha256":reader.sha(args.positive),"actual_positive_campaigns":3,
            "rejected_controls":len(results),"controls":results,
            "scope":"Independent value controls only; original actual observations and artifacts are unchanged"}
    reader.require(not args.output.exists(),"Refusing to overwrite evidence")
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":"PASSED","positive_campaigns":3,"rejected_controls":len(results),"sha256":reader.sha(args.output)}))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--repo",type=Path,required=True);p.add_argument("--artifacts",type=Path,required=True)
    p.add_argument("--positive",type=Path,required=True);p.add_argument("--output",type=Path,required=True)
    main(p.parse_args())
