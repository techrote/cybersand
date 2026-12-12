#!/usr/bin/env python3
"""Explicit diagnostic runtime substitution; no production admission credit."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "qualification"))
import run_candidate_controls as candidate
from isolated_cli import fresh_environment
import instrument
import readback
import owned_call

runner, windows, require = candidate.runner, candidate.windows, candidate.require


def authenticate_diagnostic(directory, source):
    receipt = directory / "diagnostic-provenance.json"
    value = json.loads(receipt.read_text())
    tree = windows.git(ROOT, "rev-parse", "HEAD^{tree}").decode().strip()
    require(value.get("schema") == "cybersand.poll-diagnostic-build.v1"
        and value.get("diagnostic_only") is True and value.get("production_native_candidate") is False
        and value.get("status") == "built" and value.get("source") == source and value.get("tree") == tree
        and value.get("original_header_restored") is True, "Diagnostic producer/source identity differs")
    require(value.get("original_header_sha256") == instrument.ORIGINAL_SHA256
        and value.get("patched_header_sha256") == instrument.hashlib.sha256(instrument.patched_header((ROOT / instrument.HEADER).read_bytes())).hexdigest(),
        "Diagnostic patch identity differs")
    expected = instrument.observer_inputs(ROOT, HERE.glob("*"))
    require(value.get("observer_inputs") == expected, "Diagnostic tool inputs differ")
    for key in ("dll", "benchmark"):
        entry = value[key]
        require(Path(entry["file"]).name == entry["file"], "Diagnostic artifact member escaped")
        require(runner.sha256(directory / entry["file"]) == entry["sha256"], "Diagnostic binary changed")
    benchmark = value["benchmark"]
    require(benchmark.get("import_log") == "benchmark-imports.log", "Helper import evidence member differs")
    imported = directory / benchmark["import_log"]
    require(runner.sha256(imported) == benchmark.get("import_log_sha256")
        and instrument.helper_imports(imported.read_text()) == benchmark.get("imports"),
        "Helper loader dependencies differ from the authenticated build")
    return value


def overhead(executable, directory, base):
    directory.mkdir()
    rows = []
    # Synthetic activity controls only. The real Mature is a later independent
    # process; no concurrent CPU load contaminates its timed case.
    for work in (0, 1000):
        for index, enabled in enumerate((True, False, False, True)):
            label = f"work-{work}-{index}-{'on' if enabled else 'off'}"
            mapping = directory / (label + ".bin")
            environment = dict(base)
            environment.pop("CYBERSAND_POLL_DIAGNOSTIC_FILE", None)
            if enabled: environment["CYBERSAND_POLL_DIAGNOSTIC_FILE"] = str(mapping)
            command = [str(executable), "precise", "250", "5", str(work)]
            log=directory/(label+".log")
            result=owned_call.execute(command,cwd=ROOT,env=environment,log=log,timeout=30)
            row = {"label":label,"enabled":enabled,"synthetic_work_usec":work,"command":command,
                "process":result}
            require(result["returncode"]==0 and not result["timed_out"] and not result["had_survivors"],
                    "Overhead helper failed: returncode=" + str(result["returncode"]) + "; receipt=" + str(log.with_suffix(".process.json")))
            row["benchmark"] = json.loads(log.read_text())
            require(row["benchmark"].get("poll_usec") == 250, "Unchanged polling request differs")
            if enabled:
                row["poll_observation"] = readback.readback(mapping)
            else:
                require(not mapping.exists(), "Observer OFF wrote a mapping")
            rows.append(row)
            runner.write_json(directory / "overhead.json", {"rows":rows,"scope":"Same diagnostic binary ON/OFF/OFF/ON; synthetic own-process work, no application/GPU claim"})
    return rows


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--godot-archive", type=Path, required=True)
    parser.add_argument("--native-candidate", type=Path, required=True)
    parser.add_argument("--diagnostic", type=Path, required=True)
    parser.add_argument("--material-domain", choices=("default","off","on"), default="default")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    require(sys.platform == "win32", "Actual Windows is required for wait API observations")
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    report = {"schema":"cybersand.poll-diagnostic-execution.v1","diagnostic_only":True,
        "production_native_candidate":False,"admission":False,"original_mature_qualified":False,
        "physical_acceptance":False,"status":"running","cases":[],"errors":[],
        "material_domain_requested":args.material_domain,"runtime_restored":False,
        "run_id":os.environ.get("GITHUB_RUN_ID"),"attempt":os.environ.get("GITHUB_RUN_ATTEMPT")}
    receipt = output / "diagnostic-execution.json"
    def save(): runner.write_json(receipt, report)
    save()
    live = ROOT / windows.NATIVE
    restore = None
    prior_term=signal.signal(signal.SIGTERM,instrument.cancel)
    try:
        with windows.metadata_budget():
            report["source_before"] = candidate.source_identity(args.expected_source)
            report["production_runtime"] = windows.verify_retained_runtime(ROOT, native_candidate=args.native_candidate.resolve())
            report["diagnostic_producer"] = authenticate_diagnostic(args.diagnostic.resolve(), args.expected_source)
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        producer = report["diagnostic_producer"]
        native_sha = producer["dll"]["sha256"]
        original_sha = report["production_runtime"]["cybersand_runtime"]["sha256"]
        require(native_sha != original_sha, "Diagnostic DLL cannot masquerade as the production producer")
        restore = args.native_candidate.resolve() / "cybersand_native.windows.x86_64.dll"
        require(runner.sha256(restore) == original_sha == runner.sha256(live), "Original native restore bytes differ")
        base = {key:value for key,value in os.environ.items() if not key.startswith(("CYBERSAND_","ARCHITECTURE_","MEGAFLORA_"))}
        report["overhead"] = overhead(args.diagnostic.resolve() / producer["benchmark"]["file"], output / "overhead", base)
        shutil.copyfile(args.diagnostic.resolve() / producer["dll"]["file"], live)
        require(runner.sha256(live) == native_sha, "Diagnostic native install differs")
        report["diagnostic_installed_sha256"] = native_sha
        save()
        original = candidate.foundation.select_cases(runner.discover_cases(), "megaflora")[0]
        require(original.timeout == 1200.0, "Original Mature watchdog changed")
        report["original_case"] = runner.case_dict(original)
        report["original_fixture_sha256"] = runner.sha256(ROOT / "godot/tests/test_megaflora_performance_app.gd")
        report["observer_sha256"] = runner.sha256(HERE / "mature_observer.gd")
        cases = [runner.Case("import", ("--editor","--quit"), runner.execution_policy.watchdog_seconds("godot_import_seconds"), 3.0),
            runner.Case(original.name, ("--script",str(HERE / "mature_observer.gd")),
                        original.timeout, original.weight, True)]
        for index, case in enumerate(cases):
            directory = output / f"{index:02d}-{case.name}"; directory.mkdir()
            environment = fresh_environment(output / "profiles", str(index), base)
            environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source,CYBERSAND_CI_WATCHDOG_SCALE="1",
                **runner.native_qualification_environment(native_sha,args.expected_source),
                **candidate.material_domain_environment(args.material_domain))
            mapping = directory / "poll-observation.bin"
            if index:
                environment.update(CYBERSAND_POLL_DIAGNOSTIC_FILE=str(mapping),
                    CYBERSAND_POLL_TRACE_DIR=str(directory / "cadence-windows"))
            record, failed = runner.run_case(str(godot),case,directory,"preflight" if index==0 else "diagnostic",env=environment)
            entry = {"case":runner.case_dict(case),"process":record,"failed":failed,
                "log_sha256":runner.sha256(directory / record["log"])}
            report["cases"].append(entry)
            if index:
                # Read after the unchanged supervisor's process-tree retirement.
                raw_log=(directory/record["log"]).read_text(errors="replace")
                identities=[json.loads(line.split(" ",1)[1]) for line in raw_log.splitlines()
                            if line.startswith("POLL_DIAGNOSTIC_PROCESS ")]
                require(len(identities)==1 and identities[0].get("diagnostic_only") is True
                    and identities[0].get("observer_sha256")==report["observer_sha256"]
                    and identities[0].get("source")==args.expected_source, "Actual diagnostic engine identity missing")
                entry["engine_process_identity"]=identities[0]
                if mapping.exists():
                    observed = readback.readback(mapping)
                    require(observed["process_id"]==identities[0]["process_id"], "Poll mapping is not the observed engine process")
                    runner.write_json(directory / "poll-readback.json", observed)
                    entry["poll_readback_sha256"] = runner.sha256(directory / "poll-readback.json")
                    entry["poll_summary"] = {"threads_observed":observed["threads_observed"],
                        "threads_dropped":observed["threads_dropped"],"threads":[{key:value for key,value in thread.items() if key!="rows"}
                            for thread in observed["threads"]]}
                else:
                    entry["failed"] = True; entry["observer_error"] = "No diagnostic mapping was produced"
                entry["cadence_windows"] = []
                for path in sorted((directory / "cadence-windows").glob("cadence-*.json")):
                    packet = json.loads(path.read_text())
                    native = [row for row in packet["events"] if row.get("kind") == "native_tick"]
                    require(packet.get("diagnostic_only") is True and packet.get("source") == args.expected_source
                        and packet.get("observer_sha256") == report["observer_sha256"], "Cadence window custody differs")
                    require(all(row.get("requested_hz")==60 and row.get("requested_interval_usec")==16667
                        and row.get("sample_wake") is True for row in native), "Original growth pacing controls changed")
                    entry["cadence_windows"].append({"file":path.name,"sha256":runner.sha256(path),
                        "events":len(packet["events"]),"native_ticks":len(native),"dropped":packet["dropped"],
                        "elapsed_usec":packet["elapsed_usec"],"first_tick":packet["first_tick"],"last_tick":packet["last_tick"],
                        "lateness_usec":readback.distribution([row["lateness_usec"] for row in native]),
                        "native_call_usec":readback.distribution([row["completed_usec"]-row["start_usec"] for row in native])})
                if not failed:
                    require(len(entry["cadence_windows"])==2
                        and all(window["native_ticks"]>0 for window in entry["cadence_windows"]),
                        "Natural diagnostic omitted expected early/middle native cadence windows")
                    require(mapping.exists() and observed["threads"]
                        and all(thread["retired"]==1 for thread in observed["threads"]),
                        "Natural diagnostic did not retire observed polling threads")
                    entry["original_terminal"] = candidate.validate_mature_terminal(
                        (directory / record["log"]).read_text(errors="replace"),record,args.expected_source)
            save()
            if failed and index==0: break
        report["status"] = "observed" if len(report["cases"])==2 and not any(row["failed"] for row in report["cases"]) else "failed"
    except Exception as error:
        report["status"] = "failed"; report["errors"].append(type(error).__name__+": "+str(error))
    except BaseException as error:
        report["status"]="cancelled";report["errors"].append(type(error).__name__+": "+str(error))
        report["cleanup_uncertain"]=isinstance(error,owned_call.OwnershipFailure)
        raise
    finally:
        try:
            require(not report.get("cleanup_uncertain",False),"Engine ownership uncertain; restore requires confirmed retirement")
            if restore is not None:
                require(runner.sha256(restore)==report["production_runtime"]["cybersand_runtime"]["sha256"], "Restore input changed")
                require(runner.sha256(live) in {report["production_runtime"]["cybersand_runtime"]["sha256"],
                    report["diagnostic_producer"]["dll"]["sha256"]}, "Unknown external runtime edit; refusing blind restore")
                shutil.copyfile(restore,live)
                report["runtime_restored"] = runner.sha256(live)==runner.sha256(restore)
                with windows.metadata_budget():
                    report["source_after"] = candidate.source_identity(args.expected_source)
                require(report["source_after"]==report["source_before"], "Production source/runtime did not restore exactly")
        finally:
            save()
            signal.signal(signal.SIGTERM,prior_term)
    print(json.dumps({"status":report["status"],"admission":False,"receipt":str(receipt)}))
    return 0 if report["status"]=="observed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
