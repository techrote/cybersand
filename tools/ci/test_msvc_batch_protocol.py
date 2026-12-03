#!/usr/bin/env python3
"""Execute synthetic Windows failure fixtures through the actual developer batch."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
ROOT = Path(__file__).resolve().parents[2]
BASELINE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
def require(value, message):
    if not value: raise ValueError(message)
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    require(sys.platform=="win32","Actual Windows execution required")
    require(not args.output.exists(),"Protocol output must be fresh")
    root=args.output.resolve(); root.mkdir(parents=True)
    compiler=shutil.which("cl")
    require(compiler is not None,"An actual MSVC developer environment is required")
    stub=root/"mock compiler tools";stub.mkdir()
    source=ROOT/"tools/ci/msvc_batch_protocol.cpp"
    built=subprocess.run([compiler,"/nologo","/std:c++20","/EHsc",str(source),"/Fe:"+str(stub/"cl.exe")],
                         cwd=root,capture_output=True,text=True,timeout=120)
    (root/"fixture-compiler.log").write_text(built.stdout+built.stderr)
    require(built.returncode==0,"Could not compile protocol executable")
    old=subprocess.check_output(["git","-C",str(ROOT),"show",BASELINE+":build_windows_msvc.bat"])
    new=(ROOT/"build_windows_msvc.bat").read_bytes()
    records=[]
    for label,mode,batch,expected in [
        ("legacy-negative","negative",old,0),
        ("corrected-negative","negative",new,1),
        ("corrected-positive","positive",new,1),
        ("corrected-compiler-negative","compiler-negative",new,1),
        ("corrected-partial","partial",new,1),
        ("corrected-no-oracle","no-oracle",new,1),
        ("corrected-complete","complete",new,0)]:
        work=root/(label+" with spaces");work.mkdir()
        (work/"build_windows_msvc.bat").write_bytes(batch)
        env=dict(os.environ,PATH=str(stub)+os.pathsep+os.environ["PATH"],
                 CYBERSAND_MSVC_PROTOCOL_CASE=mode)
        result=subprocess.run(["cmd.exe","/d","/c","build_windows_msvc.bat"],cwd=work,
                              capture_output=True,text=True,env=env,timeout=60)
        log=result.stdout+result.stderr
        (work/"process.log").write_text(log)
        command_file=work/"build/mock_compiler_commands.txt"
        commands=command_file.read_text().splitlines() if command_file.exists() else []
        require(result.returncode==expected,"Wrong batch exit for "+label+": "+str(result.returncode))
        require(len(commands)==(3 if expected==0 else 1),"Later compilation ran after a rejected test/compiler")
        recorded = None
        if label.startswith("corrected-") and mode != "compiler-negative":
            status_path = work/"build/msvc-native-tests.exit-code.txt"
            status_text = status_path.read_text().strip()
            require(status_text and status_text.lstrip("-").isdigit(),
                    "Process status file is not an integer for "+label)
            recorded = int(status_text)
            if mode == "negative":
                require(recorded & 0xffffffff == 0xc00000fd,
                        "Signed exception status was not preserved")
            else:
                require(recorded == (7 if mode == "positive" else 0),
                        "Exact child process status was not preserved for "+label)
        records.append({"fixture":label,"expected_batch_exit":expected,"batch_exit":result.returncode,
            "recorded_process_exit":recorded,"compiler_calls":commands,"batch_sha256":hashlib.sha256(batch).hexdigest(),
            "log_sha256":hashlib.sha256((work/"process.log").read_bytes()).hexdigest()})
    receipt={"schema":"msvc-batch-failure-protocol-v1","source_sha":subprocess.check_output(
        ["git","-C",str(ROOT),"rev-parse","HEAD"],text=True).strip(),"baseline":BASELINE,
        "status":"passed","controls":records,
        "scope":"Synthetic Windows batch failure propagation; no CyberSand native runtime qualification"}
    (root/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print(json.dumps(receipt,sort_keys=True))
if __name__=="__main__":
    main()
