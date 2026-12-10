#!/usr/bin/env python3
"""Independent paired-clock mathematical and full-reader admission controls.

Synthetic QPC additions are labeled controls, never actual Windows witnesses.
Original v1 raw/readback pairs are replayed without rewriting their receipts.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import importlib.util
import json
from pathlib import Path, PureWindowsPath
import random
import sys
import tempfile


def digest(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def pair(frequency=10_000_000, origin=123456789, first=700000, last=900000):
    records = []
    for tick in (first, last):
        counter = origin + (tick*frequency+999999)//1000000
        records.append({"schema":"cybersand.native-owner-thread-accounting.v2", "qpc_valid":True,
            "qpc_frequency":frequency,"qpc_before":counter-2,"qpc_after":counter+3,
            "clock_godot_usec":((counter-origin)*1000000)//frequency,"observed_godot_usec":tick+10})
    return records


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reader",type=Path,required=True)
    parser.add_argument("--artifacts",type=Path,required=True)
    parser.add_argument("--godot-clock-source",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    sys.path.insert(0,str(args.reader.resolve().parent))
    spec=importlib.util.spec_from_file_location("qualified_clock_reader",args.reader)
    reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
    report={"schema":"cybersand.006b.thread-clock-adversaries.v1","status":"RUNNING",
        "reader_sha256":digest(args.reader),"control_sha256":digest(__file__),
        "godot_clock_source_sha256":digest(args.godot_clock_source),
        "scope":"Synthetic paired-clock controls plus exact unchanged original v1 readbacks; no newly observed Windows clock data",
        "positive_controls":[],"negative_controls":[],"legacy_readbacks":[]}
    def positive(name, action):
        try:
            action();report["positive_controls"].append({"name":name,"status":"PASS"})
        except Exception as exc:
            report["positive_controls"].append({"name":name,"status":"FAIL","error":repr(exc)})
    def negative(name, action):
        try:
            action();report["negative_controls"].append({"name":name,"status":"ACCEPTED_ADVERSE"})
        except (ValueError,TypeError,KeyError,IndexError) as exc:
            report["negative_controls"].append({"name":name,"status":"REJECTED","error":str(exc)})
    def check(value,message):
        if not value: raise AssertionError(message)
    positive("legacy_v1_has_no_clock_join",lambda:check(reader.read_thread_clock(
        [{"schema":"cybersand.native-owner-thread-accounting.v1"}]*2,"Windows",1,2) is None,"legacy changed"))
    absent=[dict(a,qpc_valid=False,qpc_frequency=0,qpc_before=0,qpc_after=0,clock_godot_usec=0) for a in pair()]
    for platform in ("Windows","Linux"):
        positive("explicit_unavailable_"+platform,lambda p=platform:check(
            reader.read_thread_clock(absent,p,700000,900000)=={"available":False,"reason":"Native paired QPC witness unavailable","epoch_equated":False},
            "unavailable witness fabricated an epoch"))
    rng=random.Random(0x006B)
    for frequency in (3,32768,999983,1000000,1000003,3579545,10000000,1000000000):
        def oracle(f=frequency):
            for _ in range(60):
                origin=rng.randrange(100000,1000000)
                actual=[origin+rng.randrange(1000,3000),origin+rng.randrange(10000,20000)]
                accounts=[]
                for counter in actual:
                    g=(counter-origin)*1000000//f
                    accounts.append({"schema":"cybersand.native-owner-thread-accounting.v2","qpc_valid":True,
                        "qpc_frequency":f,"qpc_before":counter-rng.randrange(0,4),"qpc_after":counter+rng.randrange(0,4),
                        "clock_godot_usec":g,"observed_godot_usec":g+10})
                # Frequencies above 1GHz with small deltas can quantize zero;
                # use only genuine positive timestamps admitted by the contract.
                if min(a["clock_godot_usec"] for a in accounts)<=0:continue
                begin_counter=actual[0]+20;end_counter=actual[1]-20
                begin=(begin_counter-origin)*1000000//f;end=(end_counter-origin)*1000000//f
                got=reader.read_thread_clock(accounts,"Windows",begin,end)
                lo,hi=got["godot_qpc_origin_bounds"]
                check(lo<=origin<=hi,"true origin omitted")
                for label,counter in (("measured_native_begin_qpc_bounds",begin_counter),("measured_native_end_qpc_bounds",end_counter)):
                    check(got[label][0]<=counter<=got[label][1],"true event counter omitted")
                # Enumerate the small raw-QPC brackets independently. Every
                # feasible integer origin must remain within the admitted bounds.
                for candidate in range(max(0,lo-3),hi+4):
                    possible=all(any((x-candidate)*1000000//f==a["clock_godot_usec"]
                        for x in range(a["qpc_before"],a["qpc_after"]+1)) for a in accounts)
                    if possible:check(lo<=candidate<=hi,"feasible origin excluded")
            return True
        positive("integer_oracle_frequency_"+str(frequency),oracle)
    base=pair()
    mutations=[]
    for index in (0,1):
        for field in reader.THREAD_CLOCK_FIELDS:
            values=(0,1,"true",None) if field=="qpc_valid" else (True,1.5,-1,2**63,None)
            for value in values:
                mutations.append((f"account{index}_{field}_{value!r}",index,field,value))
    for name,index,field,value in mutations:
        def action(i=index,k=field,v=value):
            records=copy.deepcopy(base);records[i][k]=v;return reader.read_thread_clock(records,"Windows",700000,900000)
        negative(name,action)
    for name,edit in (
        ("mixed_schema",lambda a:a[1].update(schema="cybersand.native-owner-thread-accounting.v1")),
        ("unknown_schema",lambda a:[x.update(schema="cybersand.native-owner-thread-accounting.v9") for x in a]),
        ("frequency_changed",lambda a:a[1].update(qpc_frequency=9999999)),
        ("zero_frequency",lambda a:[x.update(qpc_frequency=0) for x in a]),
        ("inverted_bracket",lambda a:a[0].update(qpc_after=a[0]["qpc_before"]-1)),
        ("unobserved_clock_after_return",lambda a:a[0].update(clock_godot_usec=a[0]["observed_godot_usec"]+1)),
        ("changed_availability",lambda a:a[0].update(qpc_valid=False,qpc_frequency=0,qpc_before=0,qpc_after=0,clock_godot_usec=0)),
        ("overlapping_observations",lambda a:a[1].update(qpc_before=a[0]["qpc_after"])),
        ("inconsistent_origins",lambda a:a[1].update(qpc_before=a[1]["qpc_before"]+100000,qpc_after=a[1]["qpc_after"]+100000)),
        ("negative_origin",lambda a:[x.update(qpc_before=1,qpc_after=2) for x in a]),
    ):
        def action(fn=edit):
            records=copy.deepcopy(base);fn(records);return reader.read_thread_clock(records,"Windows",700000,900000)
        negative(name,action)
    negative("Linux_cannot_claim_Windows_QPC",lambda:reader.read_thread_clock(base,"Linux",700000,900000))
    for field in reader.THREAD_CLOCK_FIELDS-{"qpc_valid"}:
        def action(k=field):
            records=copy.deepcopy(absent);records[0][k]=1;return reader.read_thread_clock(records,"Windows",700000,900000)
        negative("unavailable_has_"+field,action)
    # An impossible microsecond at a slow hypothetical QPC cannot be legitimized
    # by expanding the observation bracket across two adjacent integer ticks.
    impossible=[{"schema":"cybersand.native-owner-thread-accounting.v2","qpc_valid":True,"qpc_frequency":3,
        "qpc_before":100,"qpc_after":101,"clock_godot_usec":1,"observed_godot_usec":2},
        {"schema":"cybersand.native-owner-thread-accounting.v2","qpc_valid":True,"qpc_frequency":3,
        "qpc_before":200,"qpc_after":201,"clock_godot_usec":33333334,"observed_godot_usec":33333335}]
    negative("unattainable_quantized_clock",lambda:reader.read_thread_clock(impossible,"Windows",1,33333334))
    first_legacy=None
    # Reproduce every old v1 readback exactly; new schema support cannot silently
    # revise previously admitted timing/CPU/physical identities.
    for artifact in ("16418587066","16418467629","16419680535"):
        directory=args.artifacts/artifact/"cadence-fixed-work"
        campaign=json.loads((directory/"fixed-work-campaign.json").read_text())
        for group in campaign["groups"]:
            for execution in group["executions"]:
                old=execution["raw_file"]
                parent=PureWindowsPath(old).parent.name if "\\" in old else Path(old).parent.name
                path=directory/parent/"actual-fixed-work.json"
                if first_legacy is None:first_legacy=path
                current=reader.read(path,campaign["source"]["commit"])
                report["legacy_readbacks"].append({"artifact":artifact,"execution_id":execution["execution_id"],
                    "raw_sha256":digest(path),"byte_value_equal":current==execution["readback"]})
    # Exercise the complete actual-raw schema path with explicitly synthetic
    # additions; these files are controls and cannot be admitted as observations.
    original=json.loads(first_legacy.read_text())
    source=original["source_revision"]
    synthetic=copy.deepcopy(original)
    for key in ("thread_accounting_begin","thread_accounting_end"):
        account=synthetic["result"][key];g=account["observed_godot_usec"]
        account.update(schema="cybersand.native-owner-thread-accounting.v2",qpc_valid=True,qpc_frequency=10000000,
            qpc_before=123456789+g*10,qpc_after=123456789+g*10+9,clock_godot_usec=g)
    with tempfile.TemporaryDirectory(prefix="006b-clock-controls-") as temporary:
        path=Path(temporary)/"synthetic-control-only.json"
        def full_read(document):
            path.write_text(json.dumps(document,sort_keys=True)+"\n")
            return reader.read(path,source)
        positive("full_reader_synthetic_v2",lambda:check(full_read(synthetic)["native_clock_join"]["available"],"v2 clock absent"))
        for label,edit in (
            ("new_fields_with_v1_tag",lambda d:d["result"]["thread_accounting_begin"].update(schema="cybersand.native-owner-thread-accounting.v1")),
            ("missing_new_qpc_field",lambda d:d["result"]["thread_accounting_end"].pop("qpc_before")),
            ("qpc_float_in_full_raw",lambda d:d["result"]["thread_accounting_begin"].update(qpc_before=1.5)),
            ("mixed_legacy_new_accounts",lambda d:d["result"].update(thread_accounting_end=original["result"]["thread_accounting_end"])),
            ("forged_shared_epoch",lambda d:[d["result"][k].update(qpc_before=d["result"][k]["clock_godot_usec"],
                qpc_after=d["result"][k]["clock_godot_usec"]+1) for k in ("thread_accounting_begin","thread_accounting_end")]),
        ):
            def action(fn=edit):
                document=copy.deepcopy(synthetic);fn(document);return full_read(document)
            negative("full_reader_"+label,action)
    positive("reader_unchanged_during_controls",lambda:check(digest(args.reader)==report["reader_sha256"],"reader bytes changed during control execution"))
    report["status"]="PASS" if all(x["status"]=="PASS" for x in report["positive_controls"]) and all(
        x["status"]=="REJECTED" for x in report["negative_controls"]) and len(report["legacy_readbacks"])==96 and all(
        x["byte_value_equal"] for x in report["legacy_readbacks"]) else "FAIL"
    args.output.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print(json.dumps({"status":report["status"],"positive":len(report["positive_controls"]),
        "negative":len(report["negative_controls"]),"admitted_adverse":[x["name"] for x in report["negative_controls"] if x["status"]!="REJECTED"],
        "legacy":len(report["legacy_readbacks"])}))
    return int(report["status"]!="PASS")


if __name__=="__main__":raise SystemExit(main())
