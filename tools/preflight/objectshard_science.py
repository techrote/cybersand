#!/usr/bin/env python3
"""R5 source-bound partial case reproduction and resumable original-ID sharding.

No exact-original execution credit: existing preparation/physical deviations remain.
The supplemental GDScript selects cases only; frozen case methods and reducers are reused.
"""
import argparse, copy, hashlib, importlib, json, math, shutil, sys
from pathlib import Path

R5 = "26dc800174644d561a82a6406b2afe6d83bfba8b"
TREE = "4557a8b6ec0f9ceaec9282e8a16a40a9e452f9e2"
FOCUS = ("M5-v1-0010-1-single-43-parent_rotation",
         "M5-v1-0307-32-splinter-43-falling",
         "M5-v1-0291-32-compact-43-rest")
MARKER = "M5_PREFLIGHT_CASE_RESULT "
LANES = {
    "motion": ("original_motion", "paired_case", "reduce_pair"),
    "native": ("original_native", "native_case", "reduce_pair"),
    "compact_rest": ("original_compact_rest", "paired_case", "pair"),
    "cover_followup": ("original_cover_followup", "paired_case", "reduce_pair"),
}

def require(ok, message):
    if not ok:
        raise ValueError(message)

def sha(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def load(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))

def write(path, obj):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(obj, sort_keys=True, indent=2) + "\n", encoding="utf-8")
    tmp.replace(path)

def canonical(obj):
    return json.dumps(obj, sort_keys=True, separators=(",", ":")).encode()

def apparatus(lane, probe=False):
    suffix, method, _ = LANES[lane]
    lines = [
        'extends "res://tests/test_object_shard_m5_%s.gd"' % suffix,
        "", "func run() -> void:",
        '\tvar id: String = ""',
        '\tfor argument: String in OS.get_cmdline_user_args():',
        '\t\tif argument.begins_with("--case-id="):',
        '\t\t\tid = argument.get_slice("=",1)',
        '\tvar selected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/object_shard_m5_%s.json"))' % suffix,
        '\tvar hits: int = 0',
        '\tvar admission: Dictionary = {}',
        '\tvar capacity: Dictionary = {}',
        '\tfor entry: Dictionary in selected.cases:',
        '\t\tif entry.input.case_id != id:',
        '\t\t\tcontinue',
        '\t\thits += 1',
    ]
    if probe:
        lines[8] = '\tvar selected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://m5_science_preflight_input.json"))'
    if lane == "compact_rest":
        lines += ['\t\tadmission = compact_rest_preflight(entry,selected.admission_contract)',
                  '\t\tif entry.input.compact_expected_admitted:',
                  '\t\t\tpaired_case(entry,false)', '\t\t\tpaired_case(entry,true)']
    else:
        lines += ['\t\t%s(entry,false)' % method, '\t\t%s(entry,true)' % method]
    if lane == "cover_followup":
        lines += ['\tfor entry: Dictionary in selected.capacity_refusals:',
                  '\t\tif entry.input.case_id == id:',
                  '\t\t\thits += 1', '\t\t\tcapacity_refusal(entry)',
                  '\t\t\tcapacity = capacity_records[0]']
    lines += [
        '\tcheck(hits==1,"one registered original identity")',
        '\tcheck((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all selected owners retired")',
        '\tprint("M5_PREFLIGHT_CASE_RESULT ",JSON.stringify({"case_id":id,"hits":hits,"records":records,"admission":admission,"capacity":capacity,"checks":checks,"failures":failures,"original405_matched_execution_count":0},"",true,true))',
        '\tquit(0 if failures.is_empty() else 1)', "",
    ]
    return "\n".join(lines)

def plan(root):
    from common_register import register
    reg = register()
    identities = {r["case_id"]: r for r in reg["cases"]}
    require(len(identities) == 405 and reg["matched_executions"] == 0, "Original denominator changed")
    entries = {}
    for lane, (suffix, _, _) in LANES.items():
        generated = importlib.import_module(suffix + "_inputs").inputs()
        committed = load(root / ("godot/tests/fixtures/object_shard_m5_" + suffix + ".json"))
        normalized = json.loads(json.dumps(generated))
        require(canonical(normalized) == canonical(committed), "Committed fixture differs from generator: " + lane + "; differing top-level fields: " + str([k for k in set(normalized)|set(committed) if normalized.get(k)!=committed.get(k)]))
        require(generated["original_case_count"] == 405 and generated["original_matched_executions"] == 0, "Original matching relabelled")
        entries[lane] = {}
        for entry in generated["cases"] + generated.get("capacity_refusals", []):
            spec = entry["input"]
            cid = spec["case_id"]
            require(cid in identities and cid not in entries[lane], "Unknown/duplicate case")
            require(hashlib.sha256(spec["original_fixture_json"].encode()).hexdigest() ==
                    spec["original_fixture_sha256"] == identities[cid]["fixture_sha256"], "Fixture identity differs")
            require(hashlib.sha256(canonical(spec)).hexdigest() == entry["input_sha256"], "Derived input differs")
            entries[lane][cid] = entry
    rows = []
    for cid, record in identities.items():
        lanes = [name for name in LANES if cid in entries[name]]
        rows.append({"case_id":cid,"fixture_sha256":record["fixture_sha256"],
                     "lanes":lanes,"exact_original_matched_execution":"NOT_RUN",
                     "exact_original_blocker":"Existing preparation adds a retained parent and changes original birth/due/launch state; full original preparation is not implemented.",
                     "partial_execution":"PLANNED" if lanes else "NOT_RUN_NO_REGISTERED_PARTIAL_APPARATUS"})
    return reg, entries, rows

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--root", type=Path, required=True)
    p.add_argument("--archive", type=Path, help="Extracted exact R5 platform engine artifact")
    p.add_argument("--godot-archive", type=Path)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--platform", choices=("linux","windows"), default="linux")
    p.add_argument("--mode", choices=("focus","shard","plan","probe"), default="focus")
    p.add_argument("--probe-segments", type=int, choices=(2,4,8,16))
    p.add_argument("--shard-index", type=int, default=0)
    p.add_argument("--shard-count", type=int, default=1)
    p.add_argument("--resume", action="store_true")
    a = p.parse_args()
    root, out = a.root.resolve(), a.output.resolve()
    require((a.mode == "probe") == (a.probe_segments is not None), "Probe segmentation requires explicit separate mode")
    require(0 <= a.shard_index < a.shard_count <= 405, "Invalid shard")
    require(not out.exists() or a.resume, "Existing output requires explicit --resume")
    out.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(root / "tools/objectshard_m5/synthesis_qualification"))
    import build_and_run as campaign
    from original_motion_campaign import execute_stream
    require(campaign.ROOT.resolve() == root, "Wrong imported source root")
    identity = campaign.source()
    require(identity["commit"] == R5 and identity["tree"] == TREE, "This executable is frozen R5 only")
    reg, entries, rows = plan(root)
    selected = [r for i,r in enumerate(rows) if
                (r["case_id"] in FOCUS if a.mode == "focus" else (r["case_id"] in (FOCUS[0],FOCUS[1]) if a.mode == "probe" else i % a.shard_count == a.shard_index))]
    write(out / "register.json", reg)
    write(out / "plan.json", {"source":identity["commit"],"tree":identity["tree"],
          "denominator":405,"matched_executions":0,"all_rows":rows,"selected":selected})
    if a.mode == "plan":
        return
    require(a.archive is not None and a.godot_archive is not None, "Pinned runtime inputs required")
    arch = a.archive.resolve()
    q = arch / (a.platform + "-engine")
    manifest = arch / (a.platform + "-native") / "native-candidate.json"
    native = campaign.native_runtime.verify(root, manifest, a.platform)
    require(load(q/"source.json") == identity == load(manifest.parent/"m5-source-inputs.json"), "Complete source/supplement mismatch")
    qualified = load(q/"engine-campaign.json")
    previous = load(q/"runtime-identity.json")
    require(qualified["ok"] is True and qualified["source"] == R5 and qualified["tree"] == TREE and
            qualified["native_runtime_sha256"] == native["runtime_sha256"] == previous["native"]["runtime_sha256"], "Qualification/runtime mismatch")
    godot, engine = campaign.qualify.prepare_engine(a.godot_archive.resolve())
    require(engine == previous["engine"] and campaign.qualify.selected_rapier() == previous["selected_rapier"], "Engine/selected backend changed")
    prov = root / "godot/addons/godot-rapier2d" / ("runtime-provenance."+a.platform+".json")
    rapier = load(prov); library = root / rapier["artifact"]
    require(sha(prov) == previous["rapier_manifest_sha256"] and
            sha(library) == rapier["sha256"] == qualified["rapier_runtime_sha256"] and
            library.stat().st_size == rapier["size"] and sha(godot) == rapier["godot_sha256"], "Rapier byte identity mismatch")
    target = root / "godot" / native["runtime_path"]
    shutil.copy2(native["library"], target)
    require(sha(target) == native["runtime_sha256"], "Native overlay mismatch")
    runtime = {"native":native["runtime_sha256"],"rapier":rapier["sha256"],"engine":engine,
               "source":R5,"tree":TREE,"qualification_sha256":sha(q/"engine-campaign.json")}
    write(out/"runtime.json",runtime)
    prefix = [str(godot),"--headless","--audio-driver","Dummy","--path",str(root/"godot")]
    imp = out / "import"
    imp.mkdir(exist_ok=True)
    result = campaign.qualify.execute("cold-import",prefix+["--editor","--quit"],imp,600)
    require(result["status"]=="pass", "Cold import failed")
    results = []
    for row in selected:
        cid = row["case_id"]
        for lane in row["lanes"]:
            if a.mode == "focus" and (lane != ("native" if cid == FOCUS[2] else "motion")):
                continue
            if a.mode == "probe" and lane != "motion":
                continue
            entry = copy.deepcopy(entries[lane][cid])
            original_input_sha256 = entry["input_sha256"]
            if a.mode == "probe":
                require(entry["input"]["segments_per_interval"] == 1,"Unexpected original segmentation")
                entry["input"]["segments_per_interval"] = a.probe_segments
                entry["input"]["original_input_deviations"].append("Counterfactual engineering probe: only continuation segments changed; original 405 status remains NOT_RUN.")
                entry["input_sha256"] = hashlib.sha256(canonical(entry["input"])).hexdigest()
            folder = out / cid / lane
            folder.mkdir(parents=True, exist_ok=True)
            finished = folder / "reduction.json"
            source = apparatus(lane, a.mode == "probe")
            apparatus_hash = hashlib.sha256(source.encode()).hexdigest()
            if a.resume and finished.exists():
                saved = load(finished)
                require(saved["runtime"]==runtime and saved["apparatus_sha256"]==apparatus_hash and
                        saved["case_id"]==cid and saved["lane"]==lane and
                        saved.get("derived_input_sha256")==entry["input_sha256"] and
                        saved["fixture_sha256"]==row["fixture_sha256"] and
                        saved["log_sha256"]==sha(folder/"actual-case.log"), "Resume custody mismatch")
                results.append(saved)
                continue
            if (folder / "actual-case.log").exists():
                n = 1
                while (folder / ("previous-attempt-%03d" % n)).exists():
                    n += 1
                archived = folder / ("previous-attempt-%03d" % n)
                archived.mkdir()
                for prior in list(folder.iterdir()):
                    if prior.is_file():
                        prior.rename(archived / prior.name)
            path = root / "godot/m5_science_preflight_case.gd"
            require(not path.exists(), "Supplemental script path occupied")
            input_path = root / "godot/m5_science_preflight_input.json"
            require(not input_path.exists(),"Supplemental input path occupied")
            path.write_bytes(source.encode())
            if a.mode == "probe":
                input_path.write_bytes(canonical({"cases":[entry]}))
            try:
                command = prefix + ["--script","res://m5_science_preflight_case.gd","--",
                                    "--rapier-production-owned","--case-id="+cid]
                receipt, log = execute_stream(command,folder,2400,"case",MARKER)
                require(receipt["joined"] and not receipt.get("timed_out") and not receipt["diagnostics"] and
                        receipt["returncode"] in (0,1) and receipt["terminal_count"]==1, "Process incomplete or diagnostics")
                terminal = None
                with log.open(encoding="utf-8") as stream:
                    for line in stream:
                        if line.startswith(MARKER):
                            terminal = json.loads(line[len(MARKER):])
                require(terminal and terminal["case_id"]==cid and terminal["hits"]==1 and
                        terminal["original405_matched_execution_count"]==0 and
                        receipt["returncode"]==int(bool(terminal["failures"])), "Terminal mismatch")
                reader = importlib.import_module("reduce_"+LANES[lane][0])
                reduced = {}
                if terminal["admission"]:
                    require(lane=="compact_rest", "Unexpected census")
                    reduced["admission"] = reader.admission(terminal["admission"],entry)
                if terminal["capacity"]:
                    require(lane=="cover_followup", "Unexpected capacity witness")
                    reduced["capacity"] = reader.reduce_capacity(terminal["capacity"],entry)
                if terminal["records"]:
                    if lane=="cover_followup":
                        # The frozen cover programme uses the same moving pair reducer.
                        reader = importlib.import_module("reduce_original_motion")
                    if a.mode == "probe":
                        from reduce_matched_contacts import reduce_execution
                        from reduce_original_motion import reduce_refusal
                        from reduce_common_subset import same_fixture
                        records = {v["representation"]:v for v in terminal["records"]}
                        require(set(records)=={"full","compact"} and len(terminal["records"])==2,"Missing probe representation")
                        parts = {}; evidence = {}; domains = {}
                        for rep, record in records.items():
                            try:
                                if "failure" in record:
                                    require(rep=="compact","Unqualified full refusal")
                                    item, obs, domain = reduce_refusal(record,entry)
                                else:
                                    item, obs, domain = reduce_execution(record,entry,trajectory_contract=(120,a.probe_segments,False))
                                    item["execution_disposition"] = "COMPLETED"
                                parts[rep]=item; evidence[rep]=obs; domains[rep]=domain
                            except (ValueError, KeyError, TypeError, AssertionError) as exc:
                                parts[rep]={"execution_disposition":"NOT_QUALIFIED","reason":str(exc),"completed_rows_observed":len(record.get("rows",[]))}
                        if len(domains)==2:
                            for key in ("atoms","source_bounds","bounds","component_root","mass","parent_mass","parent_pose","proposed_pose"):
                                same_fixture(domains["full"]["capture"][key],domains["compact"]["capture"][key])
                            for key in ("full_atoms","full","native","total","tick","step"):
                                require(domains["full"][key]==domains["compact"][key],"Probe initial custody differs: "+key)
                        equal=sum(all(x[k]==y[k] for k in ("world_com","pose","velocity")) for x,y in zip(evidence.get("full",[]),evidence.get("compact",[])))
                        reduced.update(probe={"segments":a.probe_segments,"original_segments":1,"exact_original_matched_execution":"NOT_RUN","scope":"SUPPLEMENTARY_SEGMENTATION_INTERVENTION","equal_exported_motion_samples":equal,"qualified_completed_pair":all(v["execution_disposition"]=="COMPLETED" for v in parts.values()),"parts":parts})
                    else:
                        pair, executions = getattr(reader,LANES[lane][2])(terminal["records"],entry)
                        reduced.update(pair=pair,executions=executions)
                require(bool(reduced), "No independently reduced actual case evidence")
                # A fresh focused run may reveal a different adverse outcome. Never
                # convert an unrecognised failure into a successful measurement.
                require(campaign.source()==identity and sha(target)==native["runtime_sha256"] and
                        sha(library)==rapier["sha256"] and sha(godot)==engine["binary_sha256"], "Runtime/source moved")
                saved = {"case_id":cid,"lane":lane,"fixture_sha256":row["fixture_sha256"],
                         "apparatus_sha256":apparatus_hash,"runtime":runtime,"log_sha256":sha(log),
                         "original_derived_input_sha256":original_input_sha256,"derived_input_sha256":entry["input_sha256"],
                         "process":receipt,"engine_failures":terminal["failures"],"reduction":reduced,
                         "original_matched_execution":"NOT_RUN"}
                write(finished,saved)
                results.append(saved)
            finally:
                path.unlink(missing_ok=True)
                input_path.unlink(missing_ok=True)
            write(out/"progress.json",{"results":results,"exact_original_matched_executions":0})
    write(out/"summary.json",{"mode":a.mode,"selected":selected,"results":results,
          "original_denominator":405,"exact_original_matched_executions":0,
          "representation_equivalence":"INCONCLUSIVE_NO_ADMITTED_TOLERANCE","owner_acceptance":False})

if __name__ == "__main__":
    main()
