"""Phase-bound R01 continuation runner, not an application qualification."""
import argparse
import json
import os
import platform
import subprocess
import time
from pathlib import Path

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--binary",type=Path,default=Path(__file__).parent/"target"/"release"/("ownership_witness.exe" if os.name=="nt" else "ownership_witness"))
    a=p.parse_args()
    assert a.binary.is_file()
    cases=[]
    for n in (1,2,4,8):
        cases.append(("structured-clean",n,"pass",["ARMED","RETURNED"]))
    cases += [
        ("join-dependent",2,"timeout",["ARMED","STRUCTURED_BODY_RETURN","DEPENDENT_ENTERED"]),
        ("scope-dependent",2,"timeout",["ARMED","STRUCTURED_BODY_RETURN","DEPENDENT_ENTERED"]),
        ("structured-panic",2,"pass",["ARMED","JOIN_PEER_FINISHED","SCOPE_PEER_FINISHED","RETURNED"]),
        ("claimed-running-clean",2,"pass",["CLAIMED","RUNNING_OWNER_WAIT","RETURNED"]),
        ("claimed-running-dependent",2,"timeout",["CLAIMED","RUNNING_OWNER_WAIT","DEPENDENT_ENTERED"]),
        ("claim-race",512,"pass",["ARMED","EXACTLY_ONCE=512 SELF=*","RETURNED"]),
        ("claim-joiner-first",128,"pass",["ARMED","EXACTLY_ONCE=128 SELF=128 WORKER=0","RETURNED"]),
        ("claim-worker-first",128,"pass",["ARMED","EXACTLY_ONCE=128 SELF=0 WORKER=128","RETURNED"]),
        ("claim-contended",512,"pass",["ARMED","EXACTLY_ONCE=512 SELF=*","RETURNED"]),
        ("concurrent-install-blocking",2,"timeout",["BOTH_INSTALLS_ARMED"]),
        ("concurrent-install-cooperative",2,"pass",["BOTH_INSTALLS_ARMED","RETURNED"]),
        ("serial-worlds",4,"pass",["ARMED","WORLD_STEP_RESULTS=4096","RETURNED"]),
        ("outside-global",2,"pass",["NONWORKER_GLOBAL_SPAWN","RETURNED"]),
        ("completion-not-quiescence",2,"pass",["RESULT_READY_JOB_NOT_DONE","DETACHED_JOB_FINISHED","RETURNED"]),
        ("first-use-pool",2,"pass",["FIRST_USE_COUNT=2","RETURNED"]),
    ]
    def decode(x):
        return x.decode("utf-8","replace") if isinstance(x,bytes) else (x or "")
    records=[]
    for case,n,expected,markers in cases:
        start=time.monotonic()
        code=None
        timeout=10 if case in ("claim-race","claim-joiner-first","claim-worker-first","claim-contended","serial-worlds") else 5
        try:
            q=subprocess.run([str(a.binary.resolve()),case,str(n)],capture_output=True,timeout=timeout)
            code=q.returncode
            actual="pass" if code==0 else "error"
            out,err=decode(q.stdout),decode(q.stderr)
        except subprocess.TimeoutExpired as e:
            actual="timeout"
            out,err=decode(e.stdout),decode(e.stderr)
        lines=out.splitlines()
        exact=len(lines)==len(markers) and all(
            line.startswith(marker[:-1]) if marker.endswith("*") else line==marker
            for line,marker in zip(lines,markers)
        )
        stderr_ok=(("join branch witness" in err and "scope branch witness" in err)
                   if case=="structured-panic" else not err)
        rec=dict(case=case,parameter=n,expected=expected,observed=actual,returncode=code,
                 timeout_seconds=timeout,elapsed_seconds=time.monotonic()-start,
                 stdout=out,stderr=err,oracle_pass=actual==expected and exact and stderr_ok)
        records.append(rec)
        print("R01_OWNERSHIP "+json.dumps(rec),flush=True)
    a.output.parent.mkdir(parents=True,exist_ok=True)
    a.output.write_text(json.dumps(dict(scope="Standalone pinned Rayon; synthetic dependencies, not Rapier or Godot qualification",
        platform=platform.platform(),records=records),indent=2)+"\n",encoding="utf-8")
    return 0 if all(r["oracle_pass"] for r in records) else 1

if __name__=="__main__":
    raise SystemExit(main())
