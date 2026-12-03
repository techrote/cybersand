"""Actual same-host collector comparison after external source/runtime custody."""
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
from statistics import median

PHASES = ("fresh_native_path_file","extension_config_and_hash","manifest_read_parse_and_hash",
 "actual_resource_script_observations","historical_native_only_script_scope","actual_full_collect",
 "actual_record_snapshot_copy","canonical_json_and_utf8","canonical_record_sha256","recursive_freeze")
PROBE="godot/tests/bench_mainline_host_observation.gd"
COLLECTOR="godot/scripts/liquid_host_evidence.gd"

def require(value,message):
    if not value: raise ValueError(message)
def digest(path):
    with Path(path).open("rb") as stream: return hashlib.file_digest(stream,"sha256").hexdigest()

def compare_manifest_views(*, root, godot, output, runner, view_helper, execution_source,
 full_manifest_bytes, native_path, expected_native_sha256, expected_probe_sha256,
 expected_collector_sha256, platform):
    """Use four fresh Godot processes in ABBA order and restore exact input bytes."""
    root,output=Path(root).resolve(),Path(output).resolve()
    output.mkdir(parents=True,exist_ok=True)
    require(platform in ("linux","windows"),"Unsupported platform")
    manifest_path=root/("godot/addons/cybersand_native/runtime-provenance"+
      (".linux" if platform=="linux" else "")+".json")
    require(not manifest_path.is_symlink(),"Manifest must be an ordinary file")
    original_working=manifest_path.read_bytes();native_path=root/native_path
    require(digest(native_path)==expected_native_sha256,"Native bytes differ before comparison")
    require(digest(root/PROBE)==expected_probe_sha256 and digest(root/COLLECTOR)==expected_collector_sha256,
      "Probe or production collector differs")
    view=view_helper.make_native_publication_view(full_manifest_bytes)
    full=view_helper.verify_native_publication_view(view,full_manifest_bytes)
    require(full["platform"]==platform and full["sha256"]==expected_native_sha256,
      "Original full manifest does not identify actual native bytes")
    view_bytes=view_helper.canonical_bytes(view)
    require(original_working in (full_manifest_bytes,view_bytes),"Unexpected original working manifest")
    env={k:os.environ.get(k) for k in ("CYBERSAND_SOURCE_REVISION","MAINLINE_HOST_PHASE_OUTPUT")}
    rows=[];reports=[]
    expected_phases=Counter({(phase,sample):1 for phase in PHASES for sample in range(3)})
    try:
        for index,arm in enumerate(("full","native_only","native_only","full")):
            raw=full_manifest_bytes if arm=="full" else view_bytes
            manifest_path.write_bytes(raw)
            directory=output/(str(index)+"-"+arm);directory.mkdir()
            os.environ["CYBERSAND_SOURCE_REVISION"]=execution_source
            os.environ["MAINLINE_HOST_PHASE_OUTPUT"]=str(directory/"phases.json")
            name="bench_mainline_host_observation_"+str(index)+"_"+arm
            case=runner.Case(name,("--script","res://tests/bench_mainline_host_observation.gd"),600,1.0)
            row,failed=runner.run_case(str(godot),case,directory,"diagnostic")
            rows.append(row);(output/"processes.json").write_bytes(view_helper.canonical_bytes(rows))
            require(not failed and row.get("status")=="passed","Probe did not finish: "+arm)
            report=json.loads((directory/"phases.json").read_text(encoding="utf-8"))
            require(report.get("completed") is True and report.get("failures")==0
              and report.get("checks",0)>=25 and report.get("source_revision")==execution_source,"Incomplete report")
            require(Counter((p["phase"],p["sample"]) for p in report["phases"])==expected_phases,
              "Phase inventory differs")
            require(report["probe_sha256"]==expected_probe_sha256
              and report["production_collector_sha256"]==expected_collector_sha256
              and report["runtime_file"]["current_file_sha256"]==expected_native_sha256
              and report["manifest"]["sha256"]==hashlib.sha256(raw).hexdigest()
              and report["manifest"]["source_commit"]==full["source_commit"]
              and report["manifest"]["source_tree"]==full["source_tree"],"Observed identities differ")
            require(manifest_path.read_bytes()==raw and digest(native_path)==expected_native_sha256,
              "Native or manifest bytes changed during probe")
            declared=sum(p.startswith("godot/") and p.endswith(".gd") for p in full["build_inputs"])
            expected_status="capacity_refused" if declared>1024 else "observed" if declared else "no_resource_scripts_listed"
            if arm=="native_only":
                require(report["manifest"]["script_status"]=="not_declared_native_only"
                  and report["manifest"]["observed_script_count"]==0
                  and report["manifest"]["declared_script_count"]==0,"Native-only script scope differs")
            else:
                require(report["manifest"]["script_status"]==expected_status
                  and report["manifest"]["declared_script_count"]==declared
                  and report["manifest"]["observed_script_count"]==min(declared,1024),"Original script scope differs")
            reports.append({"arm":arm,"index":index,"report":report,
              "report_sha256":digest(directory/"phases.json"),"log_sha256":digest(directory/(name+".log"))})
    finally:
        manifest_path.write_bytes(original_working)
        for key,value in env.items():
            if value is None: os.environ.pop(key,None)
            else: os.environ[key]=value
    require(manifest_path.read_bytes()==original_working and digest(native_path)==expected_native_sha256
      and digest(root/PROBE)==expected_probe_sha256 and digest(root/COLLECTOR)==expected_collector_sha256,
      "Original source/runtime bytes not restored")
    identities={(r["report"]["physical_state_hash"],r["report"]["native_receipt_canonical_sha256"]) for r in reports}
    require(len(reports)==4 and len(identities)==1,"Manifest scope changed native physical state or receipt")
    result={"schema":"mainline-paired-host-manifest-view-v1","completed":True,
      "scope":"Four fresh headless collector-component processes in ABBA order; not complete Workbench admission",
      "execution_source":execution_source,"native_sha256":expected_native_sha256,
      "original_full_manifest_sha256":hashlib.sha256(full_manifest_bytes).hexdigest(),
      "native_view_sha256":hashlib.sha256(view_bytes).hexdigest(),
      "physical_state_hash":next(iter(identities))[0],"native_receipt_canonical_sha256":next(iter(identities))[1],
      "original_manifest_restored":True,"reports":reports,"phase_median_usec":{
        arm:{phase:median(p["duration_usec"] for r in reports if r["arm"]==arm
          for p in r["report"]["phases"] if p["phase"]==phase) for phase in PHASES}
        for arm in ("full","native_only")}}
    (output/"comparison.json").write_bytes(view_helper.canonical_bytes(result))
    return result
