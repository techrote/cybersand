#!/usr/bin/env python3
"""Execute the existing regressions and full graphical scene lane via the shared process monitor."""
import argparse
import json
import os
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools/ci"))
import run_godot_regressions as runner
import execution_policy
from application_contract import SCENES, GRAPHICAL_SECONDS, PROFILE_COUNT, PROFILE_TRANSITIONS, graphical_receipt


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot",required=True,type=Path)
    p.add_argument("--output",required=True,type=Path)
    p.add_argument("--scene",choices=SCENES)
    p.add_argument("--project-root",type=Path,default=ROOT)
    p.add_argument("--regressions",action="store_true")
    a=p.parse_args()
    if not (a.scene or a.regressions): p.error("choose a scene or regressions")
    out=a.output.resolve()
    out.mkdir(parents=True,exist_ok=False)
    runner.ROOT=a.project_root.resolve()
    godot=str(a.godot.resolve(strict=True))
    env=os.environ.copy()
    if os.name=="nt":
        for k in ("APPDATA","LOCALAPPDATA"):
            directory=out/k;directory.mkdir();env[k]=str(directory)
    else:
        for k in ("XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME"):
            directory=out/k;directory.mkdir();env[k]=str(directory)
    cases=[runner.Case("import",("--editor","--quit"),execution_policy.watchdog_seconds("godot_import_seconds"),3.0)]
    if a.regressions:
        cases.extend(runner.Case(n,("--script","res://tests/"+n+".gd"),
            execution_policy.watchdog_seconds("complex_fixture_seconds"),60.0)
            for n in ("test_water_dynamics_gallery","test_water_dynamics_profiles",
                      "test_workbench_wave_spill","test_pf_bulk_workbench_apply"))
    if a.scene:
        env["WATER_DYNAMICS_SCENE"]=a.scene
        env["WATER_DYNAMICS_OUTPUT"]=str(out/"frames")
        flags=("--script","res://tests/test_water_dynamics_graphical.gd")
        if os.name=="nt": flags=("--rendering-driver","opengl3_angle",*flags)
        cases.append(runner.Case("test_water_dynamics_graphical",flags,GRAPHICAL_SECONDS,120.0,requires_display=True))
    results=[]
    failed_any=False
    for case in cases:
        record,failed=runner.run_case(godot,case,out,"case",env=env)
        log=(out/(case.name+".log")).read_text(encoding="utf-8",errors="replace")
        if not failed and case.name=="test_water_dynamics_gallery":
            failed=log.count("Water dynamics gallery errors=0")!=1
        if not failed and case.name in ("test_water_dynamics_profiles","test_water_dynamics_graphical"):
            graphical=case.name.endswith("graphical")
            marker="WATER_DYNAMICS_GRAPHICAL_RESULT " if graphical else "WATER_DYNAMICS_PROFILE_RESULT "
            rows=[json.loads(l[len(marker):]) for l in log.splitlines() if l.startswith(marker)]
            required = PROFILE_COUNT if graphical else PROFILE_TRANSITIONS
            failed = (len(rows) != 1 or not isinstance(rows[0], dict)
                      or rows[0].get("completed") != required or rows[0].get("required") != required
                      or rows[0].get("failures") != [])
            if graphical and not failed:
                try:
                    record["frames_sha256"]=graphical_receipt(log,out/"frames",a.scene)["frames_sha256"]
                except (OSError,ValueError,KeyError,TypeError) as error:
                    failed=True
                    record["graphical_receipt_error"]=str(error)
        results.append({"name":case.name,"failed":failed,"record":record})
        failed_any |= failed
        (out/"register.json").write_text(json.dumps({"results":results,"failed":failed_any},indent=2)+"\n",encoding="utf-8")
        if case.name=="import" and failed: break
    return int(failed_any or len(results)!=len(cases))

if __name__=="__main__": raise SystemExit(main())
