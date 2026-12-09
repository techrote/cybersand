#!/usr/bin/env python3
"""Read-only replay and descriptive reduction of already executed original cases."""
from pathlib import Path
from collections import Counter, defaultdict
import argparse, hashlib, importlib.util, json, math, statistics, datetime

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def stats(values):
    if not values:
        return None
    assert all(type(v) in (int, float) and math.isfinite(v) for v in values)
    ordered = sorted(values)
    return {"count": len(values), "sum": sum(values), "mean": statistics.fmean(values),
            "min": ordered[0], "p50": ordered[math.ceil(len(ordered)*0.5)-1],
            "p95": ordered[math.ceil(len(ordered)*0.95)-1], "max": ordered[-1]}

def census(value):
    if not isinstance(value, dict):
        return None
    counts = value.get("counts")
    return {"raw_json_sha256": hashlib.sha256(json.dumps(value, sort_keys=True,
            separators=(",", ":")).encode()).hexdigest(),
            "extent": value.get("extent"), "megaflora_cells": value.get("megaflora_cells"),
            "nonzero_counts": {str(i): n for i,n in enumerate(counts or []) if n},
            "count_sum": sum(counts) if isinstance(counts,list) else None}

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--root",type=Path,required=True)
    ap.add_argument("--platform",choices=["windows","linux"],required=True)
    ap.add_argument("--reader",type=Path,required=True)
    args=ap.parse_args()
    expected={"linux":"2ebd7430988c2b2b3fa5f55daa06f9255c0ee51aaba216d069b71e0b9c283078",
        "windows":"973a5c1b17712040def635234b516ff6ac6127b948bce8e6c1df44ecf310888b"}[args.platform]
    assert sha(args.reader)==expected
    spec=importlib.util.spec_from_file_location("published_comparison_reader",args.reader)
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
    root=args.root;payload=root/"payload"
    auth=m.read(root/"authentication.json")
    assert sha(root/"original.zip")==auth["sha256"]
    prepared=m.read(payload/"prepared/prepared.json")
    report=m.read(payload/"observed/receipt.json")
    assert sha(payload/"prepared/prepared.json")==report["prepared_sha256"]
    assert sha(payload/"acquired/acquisition.json")==prepared["acquisition_sha256"]
    assert sha(payload/"prepared/correctness-replay.json")==prepared["correctness"]["sha256"]
    assert report["source"]==prepared["source"]==m.SOURCE and report["tree"]==prepared["tree"]==m.TREE
    assert report["order"]==list(m.ORDERS[args.platform])
    reduction={"schema":"cybersand.original-mature-readonly-terminal-reduction.v1",
        "observed_at_utc":datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "source":m.SOURCE,"tree":m.TREE,"observer":report["observer"],
        "artifact":{k:auth[k] for k in ("artifact_id","run","attempt","job","bytes","sha256",
            "member_count","expanded_bytes","all_crc_and_member_sha256_checked")},
        "authentication_sha256":sha(root/"authentication.json"),
        "published_reader_sha256":expected,"published_report_sha256":sha(payload/"observed/receipt.json"),
        "original_report_status":report["status"],"original_report_errors":report["errors"],
        "native_sha256":prepared["native_sha256"],"rapier_sha256":prepared["rapier_sha256"],
        "controls":prepared["controls"],"required_correctness":prepared["correctness"],
        "phase_timing_semantics_review":{"git_blob":"ac3cbc47b0e620f50b92e35dbe79a8d3c7904783",
            "sha256":"354158666ad8d28779081a52bd01f446b497d31b66e085ee583abb87e83fbfc1"},
        "arms":[],"raw_ratio":None,"causal_gain_qualified":False,
        "scope":"Read-only original readers and raw observations; no new workload, resampling, normalization, grace or selection."}
    results=[]
    for entry,state in zip(report["arms"],m.ORDERS[args.platform]):
        d=payload/"observed"/f"{entry['ordinal']:02d}-{state}"
        scoped=m.read(d/"scoped-candidate.json")
        process=scoped["cases"][1]["process"]
        log=d/"01-test_megaflora_performance_app"/process["log"]
        raw=log.read_text(encoding="utf-8",errors="replace")
        r={"ordinal":entry["ordinal"],"state":state,"runner_returncode":entry["runner_returncode"],
            "process":process,"log_path":str(log.relative_to(payload)),"log_sha256":sha(log),
            "original_reader_matches":False,"original_trace_reader_matches":False,
            "reader_error":None}
        assert sha(payload/"observed"/f"{entry['ordinal']:02d}-{state}-supervisor.log")==entry["supervisor_log_sha256"]
        injection=m.check_injection(payload/"observed"/f"{entry['ordinal']:02d}-{state}-environment.json",
            scoped,state,entry["runner_returncode"])
        assert injection==entry["environment"]
        try:
            result=m.summarize_arm(d,state,args.platform,prepared,prepared["controls"])
            assert result==entry["original_result"]
            r["original_reader_matches"]=True
            r["result"]={k:v for k,v in result.items() if k not in ("mature_census","recovered_census","profile_roots")}
            results.append(result)
            trace=m.emission_trace(raw,state,args.platform,scoped["cases"][1]["installed_world"]["process_id"],
                result["status"]=="passed")
            assert trace==entry["emission_trace"]
            r["original_trace_reader_matches"]=True
        except Exception as error:
            r["reader_error"]=type(error).__name__+": "+str(error)
            trace={"observations":m.log_rows(raw,"PALETTE_STATIC_REGION_TRACE "),
                "summaries":m.log_rows(raw,"PALETTE_STATIC_REGION_TRACE_SUMMARY ")}
        terms=m.log_rows(raw,"MEGAFLORA_PERFORMANCE_APP_RESULT ")
        progress=m.log_rows(raw,"MEGAFLORA_PERFORMANCE_PROGRESS ")
        r["terminal_count"]=len(terms)
        r["readiness"]=scoped["cases"][1].get("installed_world")
        r["launch_progress"]=m.log_rows(raw,"WORKBENCH_LAUNCH_PROGRESS ")
        r["trace"]={"rows":len(trace["observations"]),"summaries":trace["summaries"],
            "reason_histogram":dict(Counter(x["emission_reuse"]["reason"] for x in trace["observations"])),
            "active_returned_reuse_rows":sum(x["emission_reuse"]["active"] is True and
                x["emission_reuse"]["fills"]>0 and x["emission_reuse"]["guarded_reuses"]>0 for x in trace["observations"]),
            "maximum_observed_fills":max((x["emission_reuse"]["fills"] for x in trace["observations"]),default=0),
            "maximum_observed_reuses":max((x["emission_reuse"]["guarded_reuses"] for x in trace["observations"]),default=0),
            "maximum_observed_invalidations":max((x["emission_reuse"]["invalidations"] for x in trace["observations"]),default=0),
            "summary_is_before_terminal_helper_retire":True,
            "previous_emission_elapsed_usec_is_trace_print_elapsed":True}
        segments=[]
        for row in progress:
            if not segments or segments[-1]["phase"]!=row["phase"]:
                segments.append({"phase":row["phase"],"rows":[]})
            segments[-1]["rows"].append(row)
        r["progress_segments"]=[]
        assigned_trace_rows=set()
        for segment in segments:
            rows=segment["rows"];first,last=rows[0],rows[-1]
            traces=[]
            for i,t in enumerate(trace["observations"]):
                if first["elapsed_msec"]<=t["time_usec"]/1000.0<=last["elapsed_msec"] and \
                        t["generation"]==first["world_generation"]==last["world_generation"] and \
                        first["publication_serial"]<=t["snapshot_serial"]<=last["publication_serial"]:
                    traces.append(t);assigned_trace_rows.add(i)
            r["progress_segments"].append({"phase":segment["phase"],"observations":len(rows),
                "first":first,"last":last,"observed_span_seconds":(last["elapsed_msec"]-first["elapsed_msec"])/1000,
                "tick_delta":last["tick"]-first["tick"],
                "process_frame_delta":last["process_frames"]-first["process_frames"],
                "rendered_frame_delta":last["rendered_frames"]-first["rendered_frames"],
                "publication_delta":last["publication_serial"]-first["publication_serial"],
                "trace_rows_within_observed_same_generation_serial_interval":len(traces),
                "sampled_trace_reason_histogram":dict(Counter(t["emission_reuse"]["reason"] for t in traces)),
                "sampled_trace_counter_endpoints":([traces[0]["emission_reuse"],traces[-1]["emission_reuse"]] if traces else None),
                "scope":"Sparse observed window; first rest observation is after first Step; no exact entire-phase duration."})
        r["unassigned_trace_rows"]=len(trace["observations"])-len(assigned_trace_rows)
        if terms:
            term=terms[-1];perf=term["performance"]
            grouped=defaultdict(list)
            for sample in term.get("samples",[]):grouped[sample["phase"]].append(sample)
            r["sampled_phases"]={}
            for phase,rows in grouped.items():
                literal=phase!="growth"
                r["sampled_phases"][phase]={"samples":len(rows),
                    "tick_first":rows[0]["tick"],"tick_last":rows[-1]["tick"],
                    "world_generations":sorted(set(x["world_generation"] for x in rows)),
                    "native_elapsed_ms":stats([x["native_ms"] for x in rows]),
                    "literal_step_acknowledgement_ms":stats([x["acknowledgement_ms"] for x in rows]) if literal else None,
                    "all_native_rest_counters_zero":all(all(x[k]==0 for k in
                        ("visited_cells","scheduled_jobs","eligible_cores","moves")) for x in rows),
                    "scope":"Literal one-Step ACK includes command/owner/publication and polling" if literal else
                        "Latest changed published tick sampled after process_frame; omitted intermediate ticks; default ACK0 is unmeasured"}
            r["authored_transitions"]=term["authored_transitions"]
            r["terminal_flags"]={k:term.get(k) for k in ("checks","ok","failures","native_backend","physical_owner_acceptance","disposition","frames")}
            r["performance_scalars"]={k:v for k,v in perf.items() if isinstance(v,(int,float,bool,str))}
            r["censuses"]={k:census(v) for k,v in perf.items() if k.endswith("_census")}
            r["play_windows"]=term.get("play_windows")
            r["live_edit_ack_scope"]="Paint plus camera change and at least64 continuing ticks, before pause ACK."
            r["unmeasured_phase_durations"]=["authored replacement","reopen","shutdown"]
        reduction["arms"].append(r)
    if len(results)==len(m.ORDERS[args.platform]):
        m.comparable(results,args.platform)
        reduction["original_same_host_profile_comparability_pass"]=True
    complete=report["status"]=="passed" and len(reduction["arms"])==len(m.ORDERS[args.platform]) and all(
        x["original_reader_matches"] and x["original_trace_reader_matches"] and
        x.get("result",{}).get("status")=="passed" and not x["reader_error"] for x in reduction["arms"])
    reduction["all_original_complete_readers_pass"]=complete
    reduction["raw_original_observations"]=report.get("observations")
    reduction["raw_original_comparison"]=report.get("comparison")
    if complete and args.platform=="windows":
        reduction["raw_ratio"]=report["comparison"]["on_over_off"]
    out=root/"independent-terminal-reduction.json"
    out.write_text(json.dumps(reduction,sort_keys=True,indent=2,allow_nan=False)+"\n")
    print(json.dumps({"path":str(out),"bytes":out.stat().st_size,"sha256":sha(out),
        "all_original_complete_readers_pass":complete,"raw_ratio":reduction["raw_ratio"],
        "arms":[{"state":r["state"],"seconds":r["process"]["seconds"],
            "checks":r.get("terminal_flags",{}).get("checks"),
            "trace":{k:v for k,v in r["trace"].items() if k!="summaries"},
            "sampled_phases":r.get("sampled_phases")} for r in reduction["arms"]]},allow_nan=False))
if __name__=="__main__":main()
