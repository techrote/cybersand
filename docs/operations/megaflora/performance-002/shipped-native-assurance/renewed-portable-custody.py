#!/usr/bin/env python3
"""Renew read-only portable source/build custody after an executor reset."""
from __future__ import annotations
import argparse, datetime, hashlib, json, subprocess, sys, traceback, zipfile
from pathlib import Path, PureWindowsPath

SOURCE = "6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b"
TREE = "b73f3d399a52b0877a0cd9c9733215dea3058cfc"
MSVC = {"id":15671333088,"bytes":27322067,
        "sha256":"580704d13ea1932b84862d50556f3c43bfcb4dc74bc9228e630a97508181acdd"}
def digest(data): return hashlib.sha256(data).hexdigest()
def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("repository","bundle","msvc-archive","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    root=a.repository.resolve(strict=True)
    result={"schema":"cybersand.material-convergence.renewed-portable-custody.v1",
            "status":"incomplete","candidate":SOURCE,"source_tree":TREE,
            "native_execution_repeated":False,"owner_archive_reopened":False,
            "observer_sha256":digest(Path(__file__).read_bytes()),
            "original_msvc_artifact":MSVC,
            "scope":"Fresh read-only replay of frozen source/binary validators and original build logs after reset. The prior missing temporary receipts are not relabelled as retained; target execution remains separate."}
    try:
        for expression,expected in (("HEAD",SOURCE),("HEAD^{tree}",TREE)):
            assert subprocess.check_output(["git","-C",str(root),"rev-parse",expression],text=True).strip()==expected
        sys.path.insert(0,str(root/"tools/megaflora_performance"))
        import timing, delivery_contract
        binaries,bundle=timing.load_bundle(a.bundle)
        delivery_contract.validate_native_bundle(bundle,binaries,root,SOURCE)
        result["frozen_validators"]={
            path:{"sha256":digest((root/path).read_bytes()),
                  "git_blob":subprocess.check_output(["git","-C",str(root),"rev-parse",SOURCE+":"+path],text=True).strip()}
            for path in ("tools/megaflora_performance/timing.py","tools/megaflora_performance/compare.py",
                         "tools/megaflora_performance/delivery_contract.py")}
        result["manifest_sha256"]=digest((a.bundle/"manifest.json").read_bytes())
        result["source_and_binary_roles"]={}
        for role in ("control","candidate"):
            source=bundle["source_inputs"][role]
            result["source_and_binary_roles"][role]={
                "source_commit":source["commit"],"source_tree":source["tree"],
                "native_inputs_sha256":source["native_inputs_sha256"],"native_files":len(source["inputs"]),
                "binary_bytes":binaries[role].stat().st_size,"binary_sha256":digest(binaries[role].read_bytes()),
                "compiler":bundle["builds"][role]["compiler"],"flags":bundle["builds"][role]["flags"],
                "static_msvc_runtime":bundle["builds"][role]["static_msvc_runtime"]}
        original=a.msvc_archive.read_bytes()
        assert len(original)==MSVC["bytes"] and digest(original)==MSVC["sha256"]
        result["build_logs"]=[]
        with zipfile.ZipFile(a.msvc_archive) as z:
            for role in ("control","candidate"):
                prefix="build/native-comparison/build/"+role+"/"
                raw=z.read(prefix+"build.json")
                build=json.loads(raw)
                assert build==bundle["builds"][role]
                processes=build["processes"]
                assert len(processes)==5
                for row in processes:
                    assert row["returncode"]==0 and row.get("timed_out") is not True
                    assert row["command"][1:1+len(build["flags"])]==build["flags"]
                    name=prefix+PureWindowsPath(row["log"]).name
                    data=z.read(name)
                    assert digest(data)==row["log_sha256"]
                    result["build_logs"].append({"role":role,"path":name,"bytes":len(data),
                        "sha256":digest(data),"returncode":row["returncode"],"command":row["command"],
                        "build_receipt_sha256":digest(raw)})
        assert len(result["build_logs"])==10
        result.update(status="passed",observed_at_utc=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                      frozen_bundle_and_native_source_validators_passed=True,
                      original_build_receipts_equal_manifest=True,all_ten_original_logs_rehashed=True)
    except BaseException as error:
        result.update(status="failed",error=repr(error),traceback=traceback.format_exc())
        raise
    finally:
        a.output.parent.mkdir(parents=True,exist_ok=True)
        a.output.write_text(json.dumps(result,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":result["status"],"output":str(a.output),
                      "source_counts":{k:v["native_files"] for k,v in result["source_and_binary_roles"].items()},
                      "build_logs":len(result["build_logs"])}))
if __name__=="__main__": main()
