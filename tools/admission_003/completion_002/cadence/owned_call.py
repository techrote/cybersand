"""Use the retained original subreaper/Job owner for diagnostic subprocesses."""
import json
from pathlib import Path
import subprocess
import sys
import time
ROOT=Path(__file__).resolve().parents[4]
sys.path.insert(0,str(ROOT/"tools/pubpres_playability_build"))
from process_owner import OwnedProcess, OwnershipFailure, ProcessCancelled


def execute(command, *, cwd, env, log, timeout):
    log=Path(log)
    record={"command":list(map(str,command)),"watchdog_seconds":timeout,"timed_out":False,
            "returncode":None,"tree_closed":False,"had_survivors":None,"cancelled":False}
    began=time.monotonic()
    try:
        with log.open("wb") as output:
            with OwnedProcess(command,cwd=cwd,env=env,stdout=output,stderr=subprocess.STDOUT) as owner:
                record["pid"]=owner.process.pid
                try:
                    record["returncode"]=owner.process.wait(timeout=timeout)
                except subprocess.TimeoutExpired:
                    record["timed_out"]=True
                finally:
                    record["had_survivors"]=owner.close()
                    record["tree_closed"]=owner.closed
    except BaseException as error:
        record["error"]=type(error).__name__+": "+str(error)
        record["cancelled"]=isinstance(error,KeyboardInterrupt)
        record["cleanup_uncertain"]=isinstance(error,OwnershipFailure)
        raise
    finally:
        record["seconds"]=time.monotonic()-began
        log.with_suffix(".process.json").write_text(json.dumps(record,indent=2)+"\n")
    return record
