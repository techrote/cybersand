#!/usr/bin/env python3
"""Authenticated isolated fixed-input image publication comparison; no admission credit."""
from __future__ import annotations
import argparse,ast,hashlib,json,math,os,shutil,statistics,sys,time,zipfile,struct
from dataclasses import replace
from pathlib import Path
SOURCE="d8d96277eadb51fa6a72b5d833a13c3f46cc5681"
TREE="ded196745e7b96e107b4a679e24b69fc4419e9d5"
BASELINE="927cc44c46c9cfacd5017806d0f2bb51ea079a15"
BUILD_SOURCE="5feaf97c9bde0525b360bbb3f25a978d75aaddc6"
SELF="tools/admission_003/completion_005/performance/run_image_publication.py"
SCRIPT="tools/admission_003/completion_005/performance/probe_image_publication.gd"
WORKFLOW=".github/workflows/admission-003-completion-005-image-publication.yml"
CERTIFICATE="godot/scripts/palette_material_domain_certificate.gd"
CERTIFICATE_BLOB="82edfbad46f84f3ebf7538131580b6e88994129d"
INPUT_SHA="5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c"
INPUT_ARCHIVE_SHA="de5458fa1c2b0d77c83fa4ba0316d0e7a25a4a3ca6a8a40763c62f66bf889367"
PROFILES=("APPDATA","LOCALAPPDATA","TEMP","TMP","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME")
PHASE_KEYS=("preparation_usec","binding_before_usec","retirement_usec","companion_begin_usec","image_submit_usec","companion_finish_usec","acceptance_usec","binding_after_usec","total_usec")
FRONTIER = (
 "godot/addons/cybersand_native/runtime-provenance.json", "godot/addons/cybersand_native/runtime-provenance.linux.json",
 "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll", "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
 "godot/addons/godot-rapier2d/runtime-provenance.windows.json", "godot/addons/godot-rapier2d/runtime-provenance.linux.json",
 "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
 "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rows(text, prefix):
    return [json.loads(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]

def validate_result(result, directory, backend="opengl3_angle"):
    require(result.get("schema")=="cybersand.completion005.image-publication-component.v1" and result.get("source")==SOURCE,"Component source/schema differs")
    require(result.get("failures")==0 and result.get("natural_shutdown") is True,"Component assertions or natural shutdown failed")
    require(result.get("original_acceptance") is False and result.get("physical_acceptance") is False,"Diagnostic scope changed")
    require(result.get("input_sha256")==INPUT_SHA and result.get("backend")==backend and result.get("adapter"),"Input/backend identity differs")
    require(result.get("shader_sha256")=="8af3f89817a58da5ba161713c7a979feb0a70fda12fcc0a67fb3f93c5e377dcf","Exact mask7 shader differs")
    require(result.get("engine",{}).get("hash")=="5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88","Actual engine source differs")
    observed=result.get("rows",[]);require(len(observed)==128,"Complete ABBA128 publication population missing")
    for ordinal,row in enumerate(observed):
        block,index=divmod(ordinal,32);t=row.get("timing",{})
        require(row.get("block")==block and row.get("index")==index and row.get("slot")==((index+1)%2),"Publication order or slot differs")
        require(row.get("replacement") is (block in (1,2)) and t.get("replacement_requested") is row["replacement"],"ABBA arm differs")
        require(row.get("input_sha256")==INPUT_SHA and t.get("accepted") is True and t.get("initializing") is False and t.get("retained_binding") is True,"Exact owned retained publication missing")
        require(t.get("publication_count")==3+ordinal and row.get("retained_publications")==1+ordinal,"Publication/hit population differs")
        for key in PHASE_KEYS:
            require(type(t.get(key)) is int and t[key]>=0,"Missing/nonfinite phase timing")
        require(type(row.get("publication_usec")) is int and row["publication_usec"]>=t["total_usec"],"Invalid publication boundary")
        require(type(row.get("memory_bytes")) in (int,float) and math.isfinite(row["memory_bytes"]) and row["memory_bytes"]>0,"Missing memory observation")
        if ordinal:
            require(row.get("process_frame",-1)>observed[ordinal-1]["process_frame"],"Publication frame order differs")
            require(row.get("rendered_frame",-1)>observed[ordinal-1]["rendered_frame"],"Actual rendered frame order differs")
    hashes=result.get("raw_frame_sha256",[]);formats=result.get("raw_frame_formats",[])
    require(len(hashes)==len(formats)==4 and len(set(hashes))==len(set(formats))==1 and formats[0] in (15,11),"Exact four-arm native HDR population differs")
    for index,(digest,fmt) in enumerate(zip(hashes,formats)):
        raw=(directory/f"block-{index}-frame.raw").read_bytes()
        require(len(raw)==960*540*(8 if fmt==15 else 16) and hashlib.sha256(raw).hexdigest()==digest,"Raw HDR custody/representation differs")
        require(all(math.isfinite(x[0]) for x in struct.iter_unpack('<e' if fmt==15 else '<f',raw)),"Nonfinite native framebuffer")
    result_summary={"rows":len(observed),"raw_hdr_byte_exact":True,"scope":"fixed-input component only; no original/application/physical admission","arms":{}}
    for arm in (False,True):
        arm_rows=[r for r in observed if r["replacement"] is arm]
        result_summary["arms"]["replacement" if arm else "update"]={"publications":len(arm_rows),"publication_mean_usec":statistics.mean(r["publication_usec"] for r in arm_rows),"phase_mean_usec":{key:statistics.mean(r["timing"][key] for r in arm_rows) for key in PHASE_KEYS},"max_observed_memory_bytes":max(r["memory_bytes"] for r in arm_rows)}
    return result_summary

def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--observer-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--input-archive", type=Path, required=True)
    args = parser.parse_args(argv)
    root = args.root.resolve(strict=True)
    observer_root = Path(__file__).resolve().parents[4]
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    require(root != observer_root and not output.is_relative_to(root), "Observer/output must be outside application checkout")
    sys.path[:0] = [str(root / "tools/admission_003/completion_002/qualification"),
                   str(root / "tools/ci"), str(root / "tools/rapier_production")]
    import run_candidate_controls as original
    import run_godot_regressions as runner
    import run_windows_godot_regressions as windows
    import runtime_publication as publication
    from isolated_cli import fresh_environment
    report = {"schema":"cybersand.completion005.image-publication-run.v1", "status":"running",
        "source_expected":{"commit":SOURCE,"tree":TREE}, "cases":[], "errors":[],
        "run_id":os.environ.get("GITHUB_RUN_ID"), "attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),
        "original_acceptance":False, "full_qualification":False, "physical_acceptance":False,
        "scope":"Isolated128-publication ABBA component using complete retained mature inputs; no original fixture or startup acceptance",
        "cache_coldness":"unverified; fresh seven-variable profiles are not cold driver/GPU caches"}
    target = output / "image-publication-run.json"
    runner.write_json(target,report)
    began = time.monotonic()
    staged = output / "observer-input.gd"
    try:
        require(sys.platform == "win32", "Actual Windows execution required")
        require(root == original.ROOT == runner.ROOT == windows.ROOT, "Original readers came from another source")
        with windows.metadata_budget():
            observer_commit = windows.git(observer_root,"rev-parse","HEAD").decode().strip()
            require(observer_commit == args.observer_source, "Observer checkout differs")
            report["observer"] = {"commit":observer_commit,"tree":windows.git(observer_root,"rev-parse","HEAD^{tree}").decode().strip()}
            for path in (SELF,SCRIPT,WORKFLOW):
                require((observer_root/path).read_bytes() == windows.git(observer_root,"show",observer_commit+":"+path),
                        "Observer input differs from frozen commit")
            report["observer_inputs"] = {path:sha(observer_root/path) for path in (SELF,SCRIPT,WORKFLOW)}
            report["source"] = original.source_identity(SOURCE)
            require(windows.git(root,"diff","--name-only",BASELINE,SOURCE).decode().splitlines()==[CERTIFICATE],"Unexpected application delta")
            require(windows.git(root,"rev-parse",SOURCE+":"+CERTIFICATE).decode().strip()==CERTIFICATE_BLOB,"Certificate source differs")
            require(report["source"]["tree"] == TREE, "Application tree differs")
            custody_module = ast.parse(windows.git(root,"show",BASELINE+":tools/cumulative_runtime_preflight/custody.py"))
            scopes = ast.literal_eval(next(node.value for node in custody_module.body if isinstance(node,ast.Assign)
                and any(isinstance(t,ast.Name) and t.id=="SCOPES" for t in node.targets)))
            compiled = windows.git(root,"ls-tree","-r","-z",BUILD_SOURCE,"--",*scopes)
            require(len([x for x in compiled.split(b"\0") if x]) == 163
                    and windows.git(root,"ls-tree","-r","-z",SOURCE,"--",*scopes) == compiled,
                    "Complete compiled/build frontier differs")
            report["compiled_input_count"] = 163
            report["publication_frontier"] = {}
            for path in FRONTIER:
                original_blob = windows.git(root,"show",BASELINE+":"+path)
                require(windows.git(root,"show",SOURCE+":"+path) == original_blob, "Published frontier changed")
                report["publication_frontier"][path] = hashlib.sha256(original_blob).hexdigest()
            runtime = windows.verify_retained_runtime(root)
            require(runtime["runtime_build_commit"] == runtime["runtime_source_commit"] == BUILD_SOURCE,
                    "Native build was replaced or relabelled")
            report["runtime"] = runtime
            report["publication_custody"] = {}
            for kind in ("native","backend"):
                path = publication.PROVENANCE[kind]["windows"]
                raw = (root/path).read_bytes()
                require(raw == windows.git(root,"show",BASELINE+":"+path), "Published provenance changed")
                verified = publication.verify_provenance(root,json.loads(raw),"windows",kind)
                require(verified["materialization"] == "materialized and hash-verified", "Runtime materialization not authenticated")
                report["publication_custody"][kind] = verified
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
        archive=args.input_archive.resolve(strict=True)
        require(archive.stat().st_size==1111171 and sha(archive)==INPUT_ARCHIVE_SHA,"Original producer archive identity differs")
        with zipfile.ZipFile(archive) as z:
            members=[n for n in z.namelist() if n.endswith("/input-"+INPUT_SHA+".bin")]
            require(len(members)==1,"Missing/duplicate original mature input")
            payload=z.read(members[0]);require(len(payload)==4194304 and hashlib.sha256(payload).hexdigest()==INPUT_SHA,"Complete original input bytes differ")
        input_path=output/"original-mature-rg8.bin";input_path.write_bytes(payload)
        report["input_custody"]={"run":48424720722,"attempt":1,"artifact":16347035661,"archive_sha256":INPUT_ARCHIVE_SHA,"producer_application":"b34946e568027354f531c725fbdef21d7030779b","producer_observer":"e342746978e40df2faee04383f30dc99fcec2808","original_case_conclusion":"timeout; retained input only, no completion pass","member":members[0],"bytes":len(payload),"sha256":INPUT_SHA}
        selected=original.select_cases("mature","windows",runner.discover_cases())
        require(len(selected)==1 and selected[0].timeout==1200 and selected[0].requires_display,"Original descriptor registration changed")
        parent=selected[0];report["original_descriptor_unmodified"]=runner.case_dict(parent)
        shutil.copyfile(observer_root/SCRIPT,staged)
        flags=list(parent.flags);require(flags.count("res://tests/test_megaflora_performance_app.gd")==1,"Original selector differs")
        flags[flags.index("res://tests/test_megaflora_performance_app.gd")]=str(staged)
        if "--rendering-driver" not in flags:flags=["--rendering-driver","opengl3_angle",*flags]
        component=replace(parent,name="completion005_image_publication_component",flags=tuple(flags),timeout=600)
        report["experimental_descriptor"]=runner.case_dict(component)
        import_case=runner.Case("import",("--editor","--quit"),runner.execution_policy.watchdog_seconds("godot_import_seconds"),3.0)
        require(import_case.timeout==1200,"Original import deadline differs")
        for index,case in enumerate((import_case,component)):
            directory=output/(f"{index:02d}-"+case.name);directory.mkdir()
            base={k:v for k,v in os.environ.items() if not k.startswith(("CYBERSAND_","MEGAFLORA_","ARCHITECTURE_"))}
            env=fresh_environment(output/"profiles",str(index),base)
            env.update(CYBERSAND_SOURCE_REVISION=SOURCE,CYBERSAND_CI_WATCHDOG_SCALE="1",GODOT_SILENCE_ROOT_WARNING="1",**runner.native_qualification_environment(runtime["cybersand_runtime"]["sha256"],SOURCE))
            env.update(CYBERSAND_PUBLICATION_INPUT=str(input_path),CYBERSAND_PUBLICATION_OUTPUT=str(directory))
            process,failed=runner.run_case(str(godot),case,directory,"preflight" if index==0 else "case",env=env)
            entry={"case":runner.case_dict(case),"process":process,"failed":failed,"profile_roots":{k:env[k] for k in PROFILES},"log_sha256":sha(directory/process["log"])}
            report["cases"].append(entry)
            if index:
                try:
                    raw=(directory/process["log"]).read_text(encoding="utf-8",errors="replace")
                    markers=rows(raw,"COMPLETION005_IMAGE_PUBLICATION_RESULT ")
                    require(len(markers)==1,"Missing/duplicate component terminal marker")
                    result=json.loads((directory/"image-publication-component.json").read_text())
                    require(result==markers[0],"Retained result/terminal marker differs")
                    entry["independent_readback"]=validate_result(result,directory)
                except (ValueError,KeyError,OSError) as error:entry["failed"]=True;entry["reader_error"]=str(error)
            runner.write_json(target,report)
            if failed and index==0:break
        with windows.metadata_budget():
            require(original.source_identity(SOURCE)==report["source"],"Application/source/runtime changed")
            require(sha(staged)==report["observer_inputs"][SCRIPT] and all(sha(observer_root/p)==h for p,h in report["observer_inputs"].items()),"Observer changed during execution")
        require(len(report["cases"])==2,"Component process population incomplete")
        report["status"]="failed" if any(x["failed"] for x in report["cases"]) else "passed"
    except Exception as error:
        report["status"]="failed";report["errors"].append(type(error).__name__+": "+str(error))
    report["seconds"]=time.monotonic()-began;runner.write_json(target,report)
    print(json.dumps({k:report[k] for k in ("status","seconds","errors","original_acceptance")}))
    return int(report["status"]!="passed")
if __name__=="__main__":raise SystemExit(main())
