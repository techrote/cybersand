#!/usr/bin/env python3
"""Independently bind the actual shipped Windows native comparison to raw evidence."""
from __future__ import annotations
import argparse, gzip, hashlib, io, json, math, statistics, subprocess, tarfile, zipfile
from pathlib import Path, PureWindowsPath

SOURCE="6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
CONTROL="867b31fcb3bee9a7b092e74641e30053fe1bb27a"
ARTIFACT={"id":15687761134,"bytes":33029320,
          "sha256":"73b4630e3bd139cd4fed326f00247618baf68eb932bc01781dfbeeef5f6f5991"}
PREFIX="evidence/independent-windows/"
CASES={"botanical-monument-512x512":32768,"botanical-forest-512x512":32768,
       "botanical-fungal-512x512":8192}
PHASES=("all","active","rest","rest_nonwrap","rest_epoch_wraps")
def require(condition,message):
    if not condition: raise ValueError(message)
def digest(data): return hashlib.sha256(data).hexdigest()
def read(path): return json.loads(path.read_text())
def write(path,value): path.write_text(json.dumps(value,indent=2,sort_keys=True)+"\n")


def require_same_extraction(short,canonical):
    if short==canonical: return "exact"
    require(short.parts[:3]==PureWindowsPath("C:/Users/RUNNER~1").parts and
            canonical.parts[:3]==PureWindowsPath("C:/Users/runneradmin").parts,
            "Unregistered Windows profile-prefix alias")
    require(short.parts[3:]==canonical.parts[3:],
            "The complete unique extraction suffix changed")
    return "original_observed_profile_short_name"

def authenticated_package_root(top,independent):
    short=PureWindowsPath(top["shipped_launcher"]["process"]["command"][0]).parent
    roots=[];witnesses=[]
    for phase,field in (("legacy-botanical","legacy_execution_sha256"),
                        ("botanical","botanical_execution_sha256")):
        path=independent/phase/"execution.json"
        data=path.read_bytes()
        require(digest(data)==top[field],"Canonical-root application receipt digest changed")
        executed=json.loads(data)
        require(executed["cases"],"No original application root witness")
        for index,case in enumerate(executed["cases"]):
            command=case["command"]
            engine=PureWindowsPath(command[0]);root=engine.parent
            require(engine.name=="Godot_v4.7-stable_win64_console.exe" and command.count("--path")==1 and
                    PureWindowsPath(command[command.index("--path")+1])==root/"source/godot",
                    "Original application engine/project roots disagree")
            roots.append(root)
            witnesses.append({"path":str(path.relative_to(independent)),"sha256":digest(data),
                              "case":index,"engine":command[0],
                              "project":command[command.index("--path")+1]})
    require(len(set(roots))==1,"Independent original application canonical roots differ")
    canonical=roots[0]
    mapping=require_same_extraction(short,canonical)
    for phase in ("legacy-botanical","botanical","mature-application"):
        path=independent/phase/"import.receipt.json";data=path.read_bytes();imported=json.loads(data)
        command=imported["command"]
        require(imported["status"]=="passed" and imported["exit_code"]==0 and
                PureWindowsPath(command[0])==canonical/"Godot_v4.7-stable_win64_console.exe" and
                command.count("--path")==1 and
                PureWindowsPath(command[command.index("--path")+1])==canonical/"source/godot",
                "Independent original import root does not corroborate canonicalization")
        witnesses.append({"path":str(path.relative_to(independent)),"sha256":digest(data),
                          "engine":command[0],"project":command[command.index("--path")+1]})
    controls=[]
    for name,bad in (
        ("another profile",PureWindowsPath("C:/Users/unrelated")/PureWindowsPath(*canonical.parts[3:])),
        ("another unique extraction suffix",canonical.parent/"Different extraction"),
        ("another drive",PureWindowsPath("D:/")/PureWindowsPath(*canonical.parts[1:]))):
        try: require_same_extraction(short,bad)
        except ValueError as error: controls.append({"name":name,"status":"rejected","reason":str(error)})
        else: raise ValueError("Invalid canonical path was accepted: "+name)
    return canonical,{"command_root":str(short),"canonical_root":str(canonical),"mapping":mapping,
        "witnesses":witnesses,"negative_controls":controls,
        "source_basis":"Frozen owner_tools.main resolves its package strictly; timing.main resolves the derived bundle strictly; load_bundle verifies the actual regular binaries against manifest and build before returning the executed paths.",
        "live_windows_file_id_comparison_performed":False,
        "scope":"Only the authenticated original profile-prefix expansion is admitted; drive, complete unique extraction suffix and role paths remain exact."}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("repository","archive","extracted","bundle","review","prior-refusal","prior-helper","output"):
        parser.add_argument("--"+name,type=Path,required=True)
    args=parser.parse_args()
    require(not args.output.exists(),"Use a new immutable assurance directory")
    args.output.mkdir(parents=True)
    report={"schema":"cybersand.material-convergence.shipped-native-assurance.v1",
        "status":"incomplete","source_commit":SOURCE,"control_commit":CONTROL,
        "original_run_id":47004333542,"original_run_attempt":1,"original_job_id":143965664130,
        "original_artifact":ARTIFACT,"new_native_execution":False,
        "physical_owner_acceptance":False,"ordinary_material_tail_hold_unchanged":True,
        "observer_sha256":digest(Path(__file__).read_bytes())}
    retained={}
    try:
        with args.archive.open("rb") as stream:
            require(args.archive.stat().st_size==ARTIFACT["bytes"] and
                    hashlib.file_digest(stream,"sha256").hexdigest()==ARTIFACT["sha256"],
                    "Actual original consumer ZIP changed")
        root=args.extracted
        with zipfile.ZipFile(args.archive) as archived:
            for info in archived.infolist():
                name=info.filename
                wanted=name.startswith(PREFIX+"native-comparison/") or name in {
                    PREFIX+"independent-execution.json",PREFIX+"native-comparison.log",
                    PREFIX+"native-comparison.receipt.json",PREFIX+"owner-diagnostics/diagnostics.json",
                    PREFIX+"legacy-botanical/execution.json",PREFIX+"botanical/execution.json",
                    PREFIX+"legacy-botanical/import.receipt.json",PREFIX+"botanical/import.receipt.json",
                    PREFIX+"mature-application/import.receipt.json"}
                if not wanted or info.is_dir(): continue
                require(name not in retained,"Duplicate selected original member")
                data=archived.read(name)
                require((root/name).read_bytes()==data,"Extracted native evidence differs from original ZIP")
                retained[name]=data
        independent=root/PREFIX
        top=read(independent/"independent-execution.json")
        native_path=independent/"native-comparison/report.json"
        producer=read(native_path)
        complete_review=read(args.review)
        require(len(complete_review["reports"])==1,"Unexpected frozen reduction count")
        reduced=complete_review["reports"][0]
        bundle=read(args.bundle/"manifest.json")
        require(top["status"]=="passed" and top["source_commit"]==SOURCE and
                top["physical_owner_acceptance"] is False,"Original execution receipt scope changed")
        require(top["archive_sha256"]=="0f59789b6d2cff923a89e82d057353b8b7f8d4a0f7aacbfebd0144e7b8fdb0bf" and
                top["package_manifest_sha256"]=="ea1f5a0f08f8573d4147b87d326cc140d35430cff81e428e2216130f3645e6a7" and
                top["native_sha256"]=="0c72ef2bffa9b83cdd85743f9d0dec8535faaeab7d5bfacfb4f642f2be5df7fc",
                "The actual shipped archive/runtime identity changed")
        require(top["native_comparison_sha256"]==digest(native_path.read_bytes())==
                reduced["report_sha256"],"Original native report binding changed")
        require(reduced["native_source_custody_verified"] is True and
                reduced["raw_and_work_ledgers_verified"] is True and reduced["original_status"]=="passed" and
                reduced["execution_repeated"] is False,"Frozen raw replay did not qualify")
        require(producer["source_inputs"]==reduced["source_inputs"]==bundle["source_inputs"] and
                producer["builds"]==reduced["builds"]==bundle["builds"],"Portable source/build objects differ")
        require(producer["cases"]==list(CASES) and producer["workers"]==[1] and
                producer["native_budget_seconds"]==600 and producer["abba_blocks"]==1,
                "Original quick registration changed")
        package_command_root=PureWindowsPath(top["shipped_launcher"]["process"]["command"][0]).parent
        package,canonical_binding=authenticated_package_root(top,independent)
        prior=read(args.prior_refusal)
        require(prior["status"]=="failed" and prior["error"]=="ValueError(\'Native process used another executable\')" and
                prior["observer_sha256"]==digest(args.prior_helper.read_bytes()),"Original literal-path refusal changed")
        outer=top["processes"]["native_comparison"]
        output=PureWindowsPath(outer["command"][3])
        require(PureWindowsPath(outer["command"][0])==package_command_root/"Compare native performance.cmd" and
                outer["command"][1:3]==["--noninteractive","--output"] and
                outer["command"][4:]==["--workers","1"],"Actual shipped wrapper command changed")
        require(outer["status"]=="passed" and type(outer["exit_code"]) is int and outer["exit_code"]==0 and
                outer["timeout_seconds"]==7800 and
                digest((independent/"native-comparison.log").read_bytes())==outer["log_sha256"],
                "Actual shipped wrapper did not exit naturally with its original log")
        bindings=[]; groups=[]; total_rows=0
        for group in reduced["groups"]:
            case=group["case"]
            require(case in CASES and group["workers"]==1 and group["qualified_comparison"] is True and
                    group["all_tick_biological_scheduling_work_equal"] is True,"Native group failed")
            require([r["role"] for r in group["runs"]]==["control","candidate","candidate","control"],
                    "Original ABBA order changed")
            runs=[]
            for run in group["runs"]:
                role,sequence=run["role"],run["sequence"]
                process,result=run["process"],run["result"]
                command=process["command"]
                require(PureWindowsPath(command[0])==package/"native-comparison"/bundle["binaries"][role]["file"],
                        "Native process used another executable")
                require(PureWindowsPath(command[1])==output/"runs"/(case+"-w1")/(str(sequence)+"-"+role),
                        "Native process used another output prefix")
                require(type(process["returncode"]) is int and process["returncode"]==0 and
                        process.get("timed_out",False) is False and result["complete"] is True,
                        "Native process was incomplete or failed")
                require(result["summary"]["planned_ticks"]==result["summary"]["completed_ticks"]==CASES[case] and
                        result["summary"]["native_budget_seconds"]==600,"Native tick/budget scope changed")
                actual=run["observed_worker_distribution"]
                require(sum(actual["all_ticks"].values())==CASES[case] and
                        sum(actual["active_ticks"].values())==result["active"]["ticks"] and
                        actual["active_ticks"]=={"1":result["active"]["ticks"]} and
                        set(actual["all_ticks"]).issubset({"0","1"}),"Actual worker participation differs")
                binary=args.bundle/bundle["binaries"][role]["file"]
                require(digest(binary.read_bytes())==bundle["binaries"][role]["sha256"],
                        "Restored exact portable executable changed")
                bindings.append({"case":case,"role":role,"sequence":sequence,
                    "executed_binary":command[0],"output_prefix":command[1],
                    "source":bundle["source_inputs"][role]["commit"],
                    "native_inputs_sha256":bundle["source_inputs"][role]["native_inputs_sha256"],
                    "binary_sha256":bundle["binaries"][role]["sha256"],
                    "returncode":process["returncode"],"native_log_sha256":process["log_sha256"]})
                runs.append({"role":role,"sequence":sequence,"summary":result["summary"],
                    "observed_worker_distribution":actual,"phases":{p:result[p] for p in PHASES}})
                total_rows+=CASES[case]
            ratios={}
            for phase in PHASES:
                require(len({r["result"][phase]["ticks"] for r in group["runs"]})==1,"Phase populations changed")
                rates={role:[r["result"][phase]["ticks"]/r["result"][phase]["native_seconds"]
                             for r in group["runs"] if r["role"]==role] for role in ("control","candidate")}
                ratio=statistics.median(rates["candidate"])/statistics.median(rates["control"])
                original=next(g for g in producer["groups"] if g["case"]==case)["speedups"][phase]
                require(math.isclose(ratio,group["speedups"][phase]["candidate_over_control"],rel_tol=1e-12) and
                        math.isclose(ratio,original["candidate_over_control"],rel_tol=1e-12),
                        "Independent phase arithmetic differs")
                ratios[phase]={"candidate_over_control":ratio,
                    "control_ticks_per_second":rates["control"],"candidate_ticks_per_second":rates["candidate"],
                    "method":"Ratio of the two per-role median per-process tick rates; no pooled percentile"}
            groups.append({"case":case,"workers":1,"ticks_per_process":CASES[case],
                "all_four_windows_complete":True,"all_tick_work_equal":True,
                "independently_recomputed_speedups":ratios,"runs":runs})
        require(len(bindings)==12 and total_rows==294912,"Actual complete quick coverage differs")
        diagnostics=read(independent/"owner-diagnostics/diagnostics.json")
        observer_paths=("tools/megaflora_performance/review.py","tools/megaflora_performance/atlas.py",
                        "tools/megaflora_performance/timing.py","tools/megaflora_performance/compare.py",
                        "tools/megaflora_performance/delivery_contract.py","tools/megaflora_performance/owner_tools.py",
                        "tools/megaflora_performance/package.py")
        fingerprints={}
        for path in observer_paths:
            data=(args.repository/path).read_bytes()
            exact=subprocess.check_output(["git","-C",str(args.repository),"show",SOURCE+":"+path])
            require(data==exact,"Frozen raw reader source changed")
            fingerprints[path]=digest(data)
        report.update(status="passed",frozen_reader_sha256=fingerprints,
            canonical_package_path_binding=canonical_binding,
            original_literal_path_refusal_sha256=digest(args.prior_refusal.read_bytes()),
            frozen_review_sha256=digest(args.review.read_bytes()),
            original_native_report_sha256=digest(native_path.read_bytes()),
            original_top_receipt_sha256=digest((independent/"independent-execution.json").read_bytes()),
            original_wrapper_process=outer,processes=12,complete_native_rows=total_rows,
            native_budget_seconds=600,hardware=reduced["hardware"],owner_hardware=diagnostics.get("hardware"),
            owner_hardware_query_error=diagnostics.get("hardware_query_error"),
            owner_diagnostics_sha256=digest((independent/"owner-diagnostics/diagnostics.json").read_bytes()),
            process_bindings=bindings,groups=groups,
            scope="Actual original shipped one-worker quick ABBA on hosted Windows, raw rows independently replayed and exact portable executable/output/source/build identities bound. No new native execution, worker-scaling, full seven-profile Windows matrix, ordinary-material p99 closure or physical-owner acceptance.")
        retained["review/shipped-native-assurance.json"]=(json.dumps(report,sort_keys=True,indent=2)+"\n").encode()
        retained["review/shipped-native-independent-review.json"]=args.review.read_bytes()
        retained["review/assure_shipped_native_canonical.py"]=Path(__file__).read_bytes()
        retained["review/initial-literal-path-helper.py"]=args.prior_helper.read_bytes()
        retained["review/initial-literal-path-refusal.json"]=args.prior_refusal.read_bytes()
        retained["review/portable-native-manifest.json"]=(args.bundle/"manifest.json").read_bytes()
        buffer=io.BytesIO()
        with tarfile.open(fileobj=buffer,mode="w") as package:
            for name,data in sorted(retained.items()):
                item=tarfile.TarInfo(name);item.size=len(data);item.mtime=0;item.mode=0o644
                package.addfile(item,io.BytesIO(data))
        compressed=gzip.compress(buffer.getvalue(),compresslevel=9,mtime=0)
        (args.output/"raw-native-evidence.tar.gz").write_bytes(compressed)
        write(args.output/"raw-native-inventory.json",{
            "schema":"cybersand.material-convergence.shipped-native-raw-subset.v1",
            "original_artifact":ARTIFACT,"archive":"raw-native-evidence.tar.gz",
            "bytes":len(compressed),"sha256":digest(compressed),
            "records":[{"path":name,"bytes":len(data),"sha256":digest(data)} for name,data in sorted(retained.items())],
            "scope":"Exact selected original native records plus clearly separated independent review records. The original complete consumer ZIP remains separately retained."})
    except BaseException as error:
        report.update(status="failed",error=repr(error))
        raise
    finally:
        write(args.output/"shipped-native-assurance.json",report)
    print(json.dumps({"status":report["status"],"processes":len(bindings),"native_rows":total_rows,
                      "raw_subset_bytes":len(compressed),
                      "groups":[{"case":g["case"],"ratios":{p:x["candidate_over_control"] for p,x in g["independently_recomputed_speedups"].items()}} for g in groups]}))
if __name__=="__main__": main()
