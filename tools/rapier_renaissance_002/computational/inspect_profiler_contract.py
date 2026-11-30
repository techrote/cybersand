#!/usr/bin/env python3
"""Review frozen profiler source and selected feature provenance; no runtime/build."""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import subprocess
from datetime import datetime, timezone
from pathlib import Path

APPLICATION = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
ADDON = "172c66f5a88bf1164c2b8cf2d775ed889edefd75"


def source(root, revision, path):
    data = subprocess.check_output(["git", "show", f"{revision}:{path}"], cwd=root)
    return data.decode(), {"revision":revision, "path":path, "bytes":len(data),
        "sha256":hashlib.sha256(data).hexdigest(),
        "git_blob_sha":hashlib.sha1(f"blob {len(data)}\0".encode()+data).hexdigest()}


def anchors(text, needles):
    found = {needle:[n for n,line in enumerate(text.splitlines(),1) if needle in line]
             for needle in needles}
    if any(not matches for matches in found.values()):
        raise ValueError("Frozen source anchor absent")
    return found


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--application-root",type=Path,default=Path(__file__).resolve().parents[3])
    p.add_argument("--addon-root",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    args=p.parse_args(); identities=[]; texts={}
    for path in ("Cargo.toml","src/servers/rapier_profiler.rs",
                 "src/rapier_wrapper/physics_world.rs","src/spaces/rapier_space.rs"):
        texts[path],identity=source(args.addon_root,ADDON,path);identities.append(identity)
    profiler=texts["src/servers/rapier_profiler.rs"]
    declaration=re.search(r"const SPANS:\s*\[\(Span,\s*&str\);\s*(\d+)\]\s*=\s*\[(.*?)\n\s*\];",profiler,re.S)
    enum=re.search(r"pub enum Span\s*\{(.*?)\n\}",profiler,re.S)
    if declaration is None or enum is None:raise ValueError("Frozen table/enum syntax changed")
    entries=re.findall(r'\(Span::(\w+),\s*"([^"]+)"\)',declaration[2])
    names=re.findall(r"^\s*(\w+),\s*$",enum[1],re.M)
    if set(names)!={entry[0] for entry in entries}:raise ValueError("Table/enum names differ")
    runtimes=[]
    for platform in ("linux","windows"):
        path=f"godot/addons/godot-rapier2d/runtime-provenance.{platform}.json"
        text,identity=source(args.application_root,APPLICATION,path);identities.append(identity)
        provenance=json.loads(text);build=provenance["build_record"]["build_inputs"]
        if build["addon_commit"]!=ADDON:raise ValueError("Selected runtime addon differs")
        features=build["features"]
        runtimes.append({"platform":platform,"sha256":provenance["sha256"],
            "features":features,"profiling_enabled":"profiling" in features})
    result={"schema":"rr002-profiler-source-contract-v1",
        "recorded_utc":datetime.now(timezone.utc).isoformat(),
        "evidence_class":"exact-frozen-source-and-selected-runtime-provenance",
        "application_source":APPLICATION,"addon_source":ADDON,
        "runtime_executed":False,"profiling_feature_compiled_here":False,
        "sources":identities,"selected_runtimes":runtimes,
        "span_table":{"declared_array_length":int(declaration[1]),"initializer_entries":len(entries),
            "enum_variants":len(names),"lengths_match":int(declaration[1])==len(entries),
            "entries":[{"span":name,"monitor":monitor} for name,monitor in entries]},
        "source_anchors":{
            "profiler":anchors(profiler,["const SPANS:","static SPAN_ACCUM:","static GAUGE_VALUE:",
                "fn take_mean_ms","nanos.swap(0","count.swap(0","accum.count.fetch_add(1",
                "start: Instant::now()","pub fn report_if_due()","const EVERY: u64 = 120",
                '#[cfg(not(feature = "profiling"))]']),
            "world":anchors(texts["src/rapier_wrapper/physics_world.rs"],["Span::Step","Span::Solver",
                "thread_pool.install","physics_pipeline.step(","Span::Fluids","Span::ActiveSync",
                "Span::Events)","Span::EventsCollision","Span::EventsContactForce"]),
            "space":anchors(texts["src/spaces/rapier_space.rs"],["Span::FlushQueries","Span::FlushCollect",
                "Span::FlushDispatch","Span::FlushCall","callback.call()","report_if_due()"] )},
        "algebraic_example_not_a_measurement":{"dispatch_total_usec":10,"callback_count":2,
            "callback_total_usec":6,"callback_mean_usec":3,"dispatch_minus_callback_mean_usec":7,
            "actual_dispatch_bookkeeping_usec":4,
            "interpretation":"Means with different event denominators cannot be subtracted as nested total costs."},
        "limitations":["No profiling build or monitor execution was attempted.",
            "The array-length inconsistency belongs to the excluded profiling feature, not the selected runtime path.",
            "Elapsed Instant scopes are wall time, not summed per-worker CPU time.",
            "Global per-span means and last-written gauges lack world/step identity.",
            "Reading resets an accumulator; separate monitor/report consumers change its averaging window."]}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n")
    print(json.dumps({"output":str(args.output),"runtime_executed":False,
        "selected_runtime_profiling":[r["profiling_enabled"] for r in runtimes],
        "declared_spans":int(declaration[1]),"initialized_spans":len(entries)}))


if __name__=="__main__":main()
