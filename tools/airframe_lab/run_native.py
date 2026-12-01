#!/usr/bin/env python3
"""Compile and execute the bounded airframe native corpus with source identities."""
from __future__ import annotations
import argparse, hashlib, json, os, platform, re, subprocess, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CORE = ["world.cpp", "material_rules.cpp", "scheduler_geometry.cpp", "settled_world_discovery.cpp", "render_snapshot.cpp"]
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def fingerprints():
    files = [*sorted((ROOT/"native/include").rglob("*.hpp")), *sorted((ROOT/"native/src").rglob("*"))]
    files += list((ROOT/"native/tests/airframe_lab").glob("*.cpp")) + [Path(__file__)]
    return {p.relative_to(ROOT).as_posix(): digest(p) for p in files if p.is_file()}
def reported_pass(value):
    if not isinstance(value,dict):
        return False
    has_status="status" in value
    has_passed="passed" in value
    return (has_status or has_passed) and (not has_status or value["status"] in ["pass","passed","PASS","ok"]) and (not has_passed or value["passed"] is True) and not value.get("failures",[])
def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--output", type=Path, default=ROOT/"build/airframe-lab/native")
    ap.add_argument("--suite", choices=["structure","aerodynamics","breakup","scenarios","fragment_damage","world_return","all"], default="all")
    ap.add_argument("--sanitize", action="store_true")
    ap.add_argument("--disable-leak-check", action="store_true", help="Explicit unsupported-local-LSan qualification only")
    args = ap.parse_args()
    out=args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    windows=os.name=="nt"
    if windows and args.sanitize:
        raise SystemExit("This ASan/UBSan corpus requires GCC/Clang")
    before=fingerprints()
    suites=["structure","aerodynamics","breakup","scenarios","fragment_damage","world_return"] if args.suite=="all" else [args.suite]
    rows=[]
    for suite in suites:
        source=ROOT/"native/tests/airframe_lab"/("test_"+suite+".cpp")
        binary=out/(suite+(".exe" if windows else ""))
        inputs=[source]+([ROOT/"native/src"/n for n in CORE] if suite=="world_return" else [])
        if windows:
            command=["cl","/nologo","/std:c++20","/EHsc","/MT","/O2","/DNOMINMAX","/W4","/I"+str(ROOT/"native/include")]
            command += [str(p) for p in inputs]+["/Fe"+str(binary),"/Fo"+str(out)+os.sep]
        else:
            command=[os.environ.get("CXX","g++"),"-std=c++20","-O2","-g0","-pthread","-Wall","-Wextra","-Wpedantic"]
            if suite!="world_return":
                command += ["-Werror"]
            if args.sanitize:
                command += ["-O1","-g","-fno-omit-frame-pointer","-fsanitize=address,undefined"]
            command += ["-I"+str(ROOT/"native/include")]+[str(p) for p in inputs]+["-o",str(binary)]
        start=time.perf_counter()
        compiled=subprocess.run(command,cwd=out,capture_output=True,text=True,timeout=1800)
        (out/(suite+"-build.log")).write_text(compiled.stdout+compiled.stderr,encoding="utf-8")
        row=dict(suite=suite,command=command,compile_seconds=time.perf_counter()-start,compile_exit=compiled.returncode,status="failed")
        if compiled.returncode==0:
            env=os.environ.copy()
            if args.sanitize:
                env["ASAN_OPTIONS"]="detect_leaks="+("0" if args.disable_leak_check else "1")+":halt_on_error=1"
                env["UBSAN_OPTIONS"]="halt_on_error=1:print_stacktrace=1"
            start=time.perf_counter()
            executed=subprocess.run([str(binary)],cwd=ROOT,capture_output=True,text=True,timeout=300,env=env)
            output=executed.stdout+executed.stderr
            (out/(suite+".log")).write_text(output,encoding="utf-8")
            row.update(exit_code=executed.returncode,run_seconds=time.perf_counter()-start,binary_sha256=digest(binary))
            matches=re.findall(r"^AIRFRAME_[A-Z_]+_RESULT=(.*)$",output,re.M)
            if executed.returncode==0 and len(matches)==1:
                try:
                    row["result"]=json.loads(matches[0],parse_constant=lambda v: (_ for _ in ()).throw(ValueError(v)))
                    if not reported_pass(row["result"]):
                        raise ValueError("test reported non-passing status")
                    row["status"]="passed"
                except (ValueError,AttributeError) as exc:
                    row["error"]=str(exc)
            else:
                row["error"]="Nonzero process or missing/duplicate structured result"
            print(output,flush=True)
        else:
            print(compiled.stdout+compiled.stderr,flush=True)
        rows.append(row)
    result=dict(schema=1,status="passed" if all(r["status"]=="passed" for r in rows) and fingerprints()==before else "failed",
        source_commit=subprocess.check_output(["git","rev-parse","HEAD"],cwd=ROOT,text=True).strip(),
        source_hashes=before,source_unchanged=fingerprints()==before,platform=platform.platform(),
        sanitizer=args.sanitize,leak_check=args.sanitize and not args.disable_leak_check,suites=rows)
    (out/"results.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print("AIRFRAME_NATIVE_CAMPAIGN="+json.dumps({k:v for k,v in result.items() if k!="source_hashes"}))
    raise SystemExit(0 if result["status"]=="passed" else 1)
if __name__=="__main__":
    main()
