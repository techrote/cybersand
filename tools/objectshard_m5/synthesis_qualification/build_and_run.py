#!/usr/bin/env python3
"""Source-bound experimental M5 builds and execution; no runtime publication."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "tools/rapier_synthesis"))
sys.path.insert(0, str(ROOT / "tools/rapier_production"))
sys.path.insert(0, str(ROOT / "tools/objectshard_m5/native_debris"))
import qualify
import native_runtime
from canonical import verify_capture
from reduce_engine import reduce_report
from reduce_lifecycle import reduce_lifecycle
from reduce_micro_control import reduce_control
from reduce_micro_material import reduce_micro_report
from reduce_inherited_motion import reduce_micro_inheritance
from reduce_translating_native import reduce_translating_native
from reduce_micro_lifecycle import reduce_micro_lifecycle
from reduce_micro_geometry import reduce_micro_geometry
from reduce_terrain_capacity import reduce_terrain_capacity
from reduce_common_subset import reduce_common_subset
from reduce_cost_scopes import reduce_cost_scopes
from reduce_native_population import reduce_native_population
from reduce_micro_foreign_reset import reduce_micro_foreign_reset
from reduce_partial_native_credit import reduce_partial_native_credit
from reduce_material_eligibility import reduce_material_eligibility
from reduce_acid_severance import reduce_acid_severance
from reduce_renaissance_native import reduce_report as reduce_renaissance_native, adverse_controls as native_renaissance_adverse
from reduce_micro_roster import reduce_report as reduce_micro_roster, adverse as micro_roster_adverse
from reduce_micro_reuse import reduce_report as reduce_micro_reuse, adverse as micro_reuse_adverse
from reduce_micro_contacts import reduce_report as reduce_micro_contacts, adverse as micro_contacts_adverse
from reduce_common_renaissance import reduce_common_renaissance
from reduce_native_wake import reduce_report as reduce_native_wake, adverse_controls as native_wake_adverse
from reduce_native_material_chemistry import reduce_report as reduce_native_material_chemistry, adverse_controls as native_material_chemistry_adverse
from reduce_continuing_mixed import reduce_report as reduce_continuing_mixed, adverse as continuing_mixed_adverse
from reduce_compact_cost_scopes import reduce_report as reduce_compact_cost_scopes, adverse as compact_cost_adverse
from reduce_native_population_4096 import reduce_report as reduce_native_population_4096, adverse_controls as native_population_4096_adverse
from reduce_native_contact_support import reduce_report as reduce_native_contact_support, adverse_controls as native_contact_support_adverse
from reduce_transition_queue import reduce_report as reduce_transition_queue, adverse as transition_queue_adverse
from reduce_pending_native_motion import reduce_report as reduce_pending_motion, adverse_controls as pending_motion_adverse
from reduce_cut_geometry_boundaries import reduce_report as reduce_cut_geometry_boundaries, adverse as cut_geometry_adverse
from reduce_destruction_tools import reduce_report as reduce_destruction_tools, adverse as destruction_tools_adverse
from reduce_native_authoring import reduce_report as reduce_native_authoring, adverse as native_authoring_adverse
from reduce_matched_contacts import reduce_report as reduce_matched_contacts, adverse as matched_contacts_adverse
from reduce_representation_policy import reduce_report as reduce_representation_policy, adverse as representation_policy_adverse
from reduce_shared_acceleration import reduce_report as reduce_shared_acceleration, adverse as shared_acceleration_adverse
from reduce_shared_gravity_adverses import reduce_report as reduce_shared_gravity_adverses, adverse as shared_gravity_adverses_adverse
from reduce_brick_crumble import reduce_report as reduce_brick_crumble, adverse as brick_crumble_adverse
from reduce_original_input_refusal import reduce_report as reduce_original_input_refusal, adverse as original_input_refusal_adverse
from reduce_native_foundation import expected_cases as foundation_cases, reduce_log as reduce_foundation, adverse as foundation_adverse
from qualify_accepted_foundation import run as run_accepted_foundation
from common_register import annotate_partial
from reduce_auxiliary import reduce_bounded, reduce_disabled
from reduce_presentation_observation import reduce_report as reduce_presentation_observation, adverse as presentation_adverse
from reduce_dynamic_destruction import reduce_report as reduce_dynamic_destruction, adverse as dynamic_destruction_adverse
from reduce_compact_envelope import reduce_report as reduce_compact_envelope, adverse as compact_envelope_adverse
from reduce_scene_gallery import reduce_report as reduce_scene_gallery, adverse as scene_gallery_adverse
from reduce_fast_return import reduce_report as reduce_fast_return, adverse_controls as fast_return_adverse
from reduce_prepare_custody import reduce_report as reduce_prepare_custody, adverse_controls as prepare_custody_adverse
from reduce_dynamic_native_boundary import reduce_report as reduce_dynamic_native_boundary, adverse as dynamic_native_boundary_adverse
from reduce_compact_envelope_reuse import reduce_report as reduce_compact_envelope_reuse, adverse as compact_envelope_reuse_adverse
from reduce_receipt_isolation import reduce_report as reduce_receipt_isolation, adverse_controls as receipt_isolation_adverse
from reduce_interval_frontier import reduce_report as reduce_interval_frontier, adverse_controls as interval_frontier_adverse
from reduce_sync_snapshot import reduce_report as reduce_sync_snapshot, adverse_controls as sync_snapshot_adverse
from reduce_compact_recut import reduce_report as reduce_compact_recut, adverse as compact_recut_adverse
from reduce_compact_ui import reduce_report as reduce_compact_ui, adverse as compact_ui_adverse
from reduce_compact_ui_pump import reduce_report as reduce_compact_ui_pump, adverse as compact_ui_pump_adverse
from reduce_recut_gallery import reduce_report as reduce_recut_gallery, adverse as recut_gallery_adverse
from reduce_recut_retirement_reuse import reduce_report as reduce_recut_retirement_reuse, adverse as recut_retirement_reuse_adverse
from reduce_recut_continuing_stress import reduce_report as reduce_recut_continuing_stress, adverse as recut_continuing_stress_adverse
from reduce_compact_step_budget import reduce_report as reduce_compact_step_budget, adverse as compact_step_budget_adverse
from reduce_compact_ui_cancel import reduce_report as reduce_compact_ui_cancel, adverse as compact_ui_cancel_adverse
from reduce_graphical_lifecycle import reduce_report as reduce_graphical_lifecycle, adverse as graphical_lifecycle_adverse
from reduce_navigation_retirement import reduce_report as reduce_navigation_retirement, adverse as navigation_retirement_adverse, read_report as read_navigation_retirement
from reduce_original_cover_followup import reduce_report as reduce_original_cover_followup, adverse as original_cover_followup_adverse, read_log as read_original_cover_followup
from stress_evidence import aggregate_report as aggregate_stress_report
SCOPES = ["Makefile", "native/include", "native/src", "native/tests", "native/bench", "godot/native_extension", "godot/scripts",
          "godot/tests", "godot/*.tscn", "godot/project.godot", "tools/objectshard_m5", "tools/build_pinned_godot_cpp.sh",
          "tools/build_native_extension.sh", "tools/build_native_extension_windows.sh",
          "tools/requirements-build.txt", "tools/toolchains/g++",
          "third_party/native-toolchain.lock.json", "third_party/godot-runtime.lock.json",
          "godot/third_party/rapier2d.lock.json", "tools/ci/native_candidate_identity.py",
          "tools/rapier_production/native_runtime.py", "tools/rapier_production/run_msvc.py",
          "tools/rapier_synthesis/qualify.py", ".github/workflows/objectshard-m5-synthesis.yml",
          ".github/workflows/objectshard-m5-renaissance.yml", ".github/workflows/objectshard-m5-renaissance-002.yml",
          ".github/workflows/objectshard-definitive-completion-004.yml"]
WORLD = ["native/src/world.cpp", "native/src/material_rules.cpp",
         "native/src/scheduler_geometry.cpp", "native/src/settled_world_discovery.cpp"]
OBJECT = WORLD + ["native/src/object_shard.cpp", "native/src/object_shard_coordinator.cpp"]
OBJECT_TESTS = ("storage", "contact", "native_contact", "chemistry", "coordinator", "admission", "external_fire", "material_census", "digest_cache", "stored_payload")

def require(ok, detail):
    if not ok: raise ValueError(detail)

def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def verify_include_manifest(identity, manifest):
    includes={path:sha for path,sha in identity["inputs"].items()
              if path.endswith((".inc",".inl",".tpp")) and
              path.startswith(("native/include/","native/src/","godot/native_extension/"))}
    require(bool(includes),"Native include source inventory unexpectedly empty")
    require(all(manifest.get("source_inputs",{}).get(path)==sha for path,sha in includes.items()),
            "Native manifest omits or mismatches a compiled include source")
    return sorted(includes)

def write(path, value):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps(value, separators=(",",":"), sort_keys=True)+"\n", encoding="utf-8")

def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], timeout=60).decode().strip()

def source():
    # The existing native manifest does not cover tools/** included headers.
    # Keep a second complete M5 input inventory, without rewriting old provenance.
    git("diff", "--exit-code", "HEAD", "--", *SCOPES)
    untracked = [p for p in git("ls-files", "--others", "--exclude-standard", "--", *SCOPES).splitlines()
                 if not p.endswith((".uid", ".import", ".pyc")) and "/__pycache__/" not in p]
    require(not untracked, "Untracked M5 source: "+", ".join(untracked))
    inputs = {}
    for p in git("ls-files", "--", *SCOPES).splitlines():
        require((ROOT/p).is_file(), "Missing input: "+p)
        inputs[p] = hashlib.sha256((ROOT/p).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
    require(bool(inputs), "No source inputs")
    return {"schema":"cybersand.m5.synthesis-source-custody.v1",
            "commit":git("rev-parse","HEAD"),"tree":git("rev-parse","HEAD^{tree}"),
            "inputs":inputs,"clean":True}

def execute(label, command, out, timeout=1800, marker=None, cwd=ROOT):
    row = qualify.execute(label, [str(x) for x in command], out, timeout, marker=marker, cwd=cwd)
    if row["status"] != "pass":
        print("M5_FAILURE_TAIL "+label, flush=True)
        print((out/(label+".log")).read_text(encoding="utf-8", errors="replace")[-12000:], flush=True)
    require(row["status"]=="pass", label+" failed; original receipt retained")
    return row

def compile_native(label, command, out):
    if os.name != "nt": return execute(label,command,out,2400)
    from run_msvc import run_compiler_stage
    compiler = shutil.which(command[0])
    require(compiler is not None, "MSVC unavailable")
    code = run_compiler_stage([str(Path(compiler).resolve()), *map(str,command[1:])],
        cwd=ROOT,output=out/label,timeout=2400,stage=label)
    require(code==0,label+" compiler failed")
    return json.loads((out/label/"compiler-process.json").read_text())

def execute_native(label, binary, out, timeout=1800):
    before=digest(binary)
    row=execute(label,[binary],out,timeout)
    require(digest(binary)==before,"Native executable changed during execution: "+label)
    row["binary_sha256"]=before
    row["binary_size"]=Path(binary).stat().st_size
    return row

def native(args):
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    identity=source();write(out/"source.json",identity)
    mode=args.mode;require((mode=="msvc")== (os.name=="nt"),"Native mode/platform mismatch")
    compiler=args.compiler or ("cl" if mode=="msvc" else "g++-13")
    suffix=".exe" if mode=="msvc" else ""
    if mode=="sanitizer":
        os.environ["ASAN_OPTIONS"]="detect_leaks=0:strict_string_checks=1"
        os.environ["UBSAN_OPTIONS"]="halt_on_error=1:print_stacktrace=1"
    flags=(["/nologo","/std:c++20","/EHsc","/O2","/bigobj","/I","native/include"] if mode=="msvc" else
           ["-std=c++20","-pthread","-I","native/include"]+
           (["-O1","-g","-fsanitize=address,undefined","-fno-omit-frame-pointer"] if mode=="sanitizer" else ["-O2","-g"]))
    records=[];lab="tools/objectshard_m5/representation_transitions"
    for name,files in [
        ("reference",[lab+"/reference.cpp"]),
        ("original-capture",[lab+"/native_capture_witness.cpp","native/src/object_shard.cpp"]),
        ("canonical-capture",["tools/objectshard_m5/synthesis_qualification/capture_witness.cpp","native/src/object_shard.cpp"]),
        ("micro-destination-contract",["tools/objectshard_m5/microfragment_convergence/destination_test.cpp"]),
        ("native-contact-independent-science",["tools/objectshard_m5/native_debris/native_contact_science.cpp"]),
        ("native-chain-axes-independent-science",["tools/objectshard_m5/native_debris/native_chain_axes_science.cpp"]),
        ("native-peer-integer-science",["tools/objectshard_m5/native_debris/peer_integer_science.cpp"])]:
        binary=out/(name+suffix)
        command=[compiler,*flags,*files]+(["/Fe:"+str(binary)] if mode=="msvc" else ["-o",str(binary)])
        records.append(compile_native("compile-"+name,command,out))
        records.append(execute_native(name,binary,out))
    raw=json.loads((out/"canonical-capture.log").read_text(encoding="utf-8"))
    write(out/"canonical-capture-reduction.json",verify_capture(raw["capture"]))
    records.append(execute("original-reducer",[sys.executable,lab+"/reduce.py","--self-test"],out))
    records.append(execute("independent-oracle-controls",
        [sys.executable,"-m","unittest","discover","-s",str(HERE),"-p","test_*.py","-v"],out,cwd=HERE))
    records.append(execute("common-registry",[sys.executable,HERE/"common_register.py",
        "--output",out/"common-405-register.json"],out))
    if mode!="sanitizer":
        records.append(execute("cumulative-material-boundary",[sys.executable,
            HERE/"cumulative_material_boundary.py","--compiler",compiler,
            "--output",out/"cumulative-material-boundary"],out,600))
    if mode=="msvc":
        objects=out/"objectshard-objects";objects.mkdir(exist_ok=True)
        object_files=[]
        for path in OBJECT:
            obj=objects/(Path(path).stem+".obj")
            records.append(compile_native("compile-core-"+Path(path).stem,
                [compiler,*flags,"/c",path,"/Fo:"+str(obj)],out))
            object_files.append(obj)
        for name in OBJECT_TESTS:
            binary=out/(name+".exe")
            records.append(compile_native("compile-"+name,
                [compiler,*flags,"native/tests/test_object_shard_"+name+".cpp",*object_files,"/Fe:"+str(binary)],out))
            records.append(execute_native(name,binary,out))
        owner=out/"native-owner.exe"
        records.append(compile_native("compile-native-owner",
            [compiler,*flags,"tools/objectshard_m5/native_debris/world_owner_probe.cpp",*object_files[:len(WORLD)],"/Fe:"+str(owner)],out))
    else:
        targets=["build/test_object_shard_"+name+("_sanitized" if mode=="sanitizer" else "") for name in OBJECT_TESTS]
        objects=ROOT/"build/objectshard-objects"
        if mode=="sanitizer":objects/="sanitized"
        object_files=[objects/(Path(p).stem+".o") for p in OBJECT]
        world_objects=object_files[:len(WORLD)]
        # Explicit goals retain the implicit-rule products needed by the
        # second actual-World witness. Do not depend on discarded intermediates.
        records.append(execute("compile-objectshard-tests",["make","-j1","CXX="+compiler,*targets,
            *[p.relative_to(ROOT) for p in object_files]],out,3600))
        for name,target in zip(OBJECT_TESTS,targets):
            records.append(execute_native(name,ROOT/target,out))
        require(all(p.is_file() for p in object_files),"Make did not retain exact-mode ObjectShard objects")
        owner=out/"native-owner"
        records.append(compile_native("compile-native-owner",[compiler,*flags,
            "tools/objectshard_m5/native_debris/world_owner_probe.cpp",
            *world_objects,"-o",owner],out))
    records.append(execute_native("native-owner",owner,out,1200))
    renaissance=out/("native-renaissance-owner"+suffix)
    records.append(compile_native("compile-native-renaissance-owner",
        [compiler,*flags,"tools/objectshard_m5/native_debris/world_renaissance_probe.cpp",*object_files]+
        (["/Fe:"+str(renaissance)] if mode=="msvc" else ["-o",str(renaissance)]),out))
    records.append(execute_native("native-renaissance-owner",renaissance,out,1200))
    peers=out/("native-peer-qualification"+suffix)
    records.append(compile_native("compile-native-peer-qualification",
        [compiler,*flags,"tools/objectshard_m5/native_debris/world_peer_qualification.cpp",*object_files]+
        (["/Fe:"+str(peers)] if mode=="msvc" else ["-o",str(peers)]),out))
    records.append(execute_native("native-peer-qualification",peers,out,1200))
    if mode != "sanitizer":
        performance=out/("native-ballistic-performance"+suffix)
        include=["/I","tools/objectshard_m5/native_debris"] if mode=="msvc" else ["-Itools/objectshard_m5/native_debris"]
        records.append(compile_native("compile-native-ballistic-performance",
            [compiler,*flags,*include,"tools/objectshard_m5/native_debris/world_ballistic_performance.cpp",*object_files]+
            (["/Fe:"+str(performance)] if mode=="msvc" else ["-o",str(performance)]),out))
        records.append(execute_native("native-ballistic-performance",performance,out,1200))
    for line in (out/"native-renaissance-owner.log").read_text(encoding="utf-8").splitlines():
        if line.startswith("{"):
            print("M5_NATIVE_RENAISSANCE_OBSERVATION "+json.dumps({"source":identity["commit"],
                "tree":identity["tree"],"mode":mode,"observation":json.loads(line)},sort_keys=True),flush=True)

    # Accepted main #920 shares World storage and execution with destruction.
    # Reuse only this job's exact-mode World objects, and execute the complete
    # actual native registry without a case filter on the combined source.
    declared=re.search(r"^TEST_SOURCES := (.+)$",(ROOT/"Makefile").read_text(),re.MULTILINE)
    require(declared is not None,"Native foundation build registry is unavailable")
    test_sources=declared.group(1).split()
    require(len(set(test_sources))==len(test_sources) and all(
        re.fullmatch(r"native/tests/test_[a-z0-9_]+\.cpp",p) and (ROOT/p).is_file() for p in test_sources),
        "Native foundation build input registry changed")
    required_foundation=foundation_cases(ROOT)
    foundation=out/("native-foundation"+suffix)
    records.append(compile_native("compile-native-foundation",[compiler,*flags,
        "native/src/render_snapshot.cpp","native/src/c_api.cpp",*test_sources,*object_files[:len(WORLD)]]+
        (["/Fe:"+str(foundation)] if mode=="msvc" else ["-o",str(foundation)]),out))
    records.append(execute_native("native-foundation",foundation,out,2400))
    foundation_text=(out/"native-foundation.log").read_text(encoding="utf-8").replace("\r\n","\n")
    foundation_result=reduce_foundation(foundation_text,required_foundation)
    foundation_result["adverse_controls"]=foundation_adverse(foundation_text,required_foundation)
    foundation_result.update(source=identity["commit"],tree=identity["tree"],mode=mode,
        registry=required_foundation,build_inputs=test_sources,binary_sha256=digest(foundation))
    write(out/"native-foundation-reduction.json",foundation_result)
    print("M5_NATIVE_FOUNDATION "+json.dumps(foundation_result,sort_keys=True),flush=True)

    require(source()==identity,"Native source changed during execution")
    summary={"schema":"cybersand.m5.synthesis-native-campaign.v1","source":identity["commit"],
        "tree":identity["tree"],"mode":mode,"ok":True,"records":records,"ordinary_objectshard_tests":list(OBJECT_TESTS),
        "native_foundation":foundation_result,
        "scope":"Native Registry/World and value oracles; synthetic physical receipts",
        "actual_engine":"NOT_RUN_IN_THIS_JOB"}
    write(out/"native-campaign.json",summary)
    print("M5_NATIVE_CAMPAIGN "+json.dumps({k:summary[k] for k in ("source","tree","mode","ok")}),flush=True)

def build(args):
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    identity=source();write(out/"m5-source-inputs.json",identity)
    target=args.platform;library=out/native_runtime.NAMES[target]
    os.environ["CYBERSAND_NATIVE_OUTPUT"]=str(library)
    commands=[
        ("godot-cpp-build",[ROOT/"tools/build_pinned_godot_cpp.sh",target]),
        ("native-extension-build",[ROOT/("tools/build_native_extension.sh" if target=="linux" else "tools/build_native_extension_windows.sh")])]
    records=[execute(label,command,out,3600) for label,command in commands]
    compiler=os.environ["LINUX_CXX" if target=="linux" else "WINDOWS_CXX"]
    static=Path(os.environ["GODOT_CPP_ROOT"])/"bin"/("libgodot-cpp."+target+".template_debug.x86_64.a")
    toolchain={"compiler":subprocess.check_output([compiler,"--version"],text=True,timeout=60),
        "godot_cpp_commit":os.environ["GODOT_CPP_COMMIT"],"scons":"4.10.1",
        "godot_cpp_library_sha256":digest(static),"platform":target,"toolchain_drift":False,
        "windows_toolchain_archive_sha256":os.environ["LLVM_MINGW_SHA256"] if target=="windows" else None}
    write(out/"toolchain.json",toolchain)
    manifest=native_runtime.create(ROOT,library,target,toolchain)
    include_inputs=verify_include_manifest(identity,manifest)
    write(out/"native-candidate.json",manifest)
    verified=native_runtime.verify(ROOT,out/"native-candidate.json",target)
    require(source()==identity,"Source changed during native build")
    write(out/"build-custody.json",{"schema":"cybersand.m5.synthesis-native-build.v1",
        "source":identity["commit"],"tree":identity["tree"],"platform":target,
        "native_manifest_sha256":digest(out/"native-candidate.json"),
        "m5_source_inputs_sha256":digest(out/"m5-source-inputs.json"),
        "native_runtime_sha256":verified["runtime_sha256"],"commands":records,
        "compiled_include_inputs":include_inputs,
        "ok":True,"runtime_publication":False})
    print("M5_NATIVE_BUILD "+json.dumps({"platform":target,"source":identity["commit"],
        "tree":identity["tree"],"sha256":manifest["sha256"],"ok":True}),flush=True)

def terminal(text,marker):
    prefix=marker+" "
    rows=[line[len(prefix):] for line in text.splitlines() if line.startswith(prefix)]
    require(len(rows)==1,"Expected one terminal record: "+marker)
    value=json.loads(rows[0])
    require(isinstance(value,dict) and value.get("ok") is True,"Terminal test did not report success: "+marker)
    return value

def engine(args):
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
    identity=source();write(out/"source.json",identity)
    native_record=native_runtime.verify(ROOT,args.native_manifest.resolve(),args.platform)
    verify_include_manifest(identity,native_record["manifest"])
    build_dir=args.native_manifest.resolve().parent
    supplemental=json.loads((build_dir/"m5-source-inputs.json").read_text())
    require(supplemental==identity,"Native supplemental M5 tool-header/source custody mismatch")
    receipt=json.loads((build_dir/"build-custody.json").read_text())
    require(receipt.get("ok") is True and
        receipt.get("native_manifest_sha256")==digest(args.native_manifest) and
        receipt.get("m5_source_inputs_sha256")==digest(build_dir/"m5-source-inputs.json"),
        "Native same-build custody mismatch")
    godot,engine_identity=qualify.prepare_engine(args.godot_archive.resolve())
    godot=Path(godot).resolve()
    version=subprocess.check_output([str(godot),"--version"],text=True,timeout=60).strip()
    rapier_manifest=ROOT/"godot/addons/godot-rapier2d"/("runtime-provenance."+args.platform+".json")
    rapier=json.loads(rapier_manifest.read_text());rapier_path=ROOT/rapier["artifact"]
    require(rapier_path.is_file() and digest(rapier_path)==rapier["sha256"] and
        rapier_path.stat().st_size==rapier["size"],"Selected Rapier bytes differ from retained provenance")
    require("oid sha256:"+rapier["sha256"] in git("show","HEAD:"+rapier["artifact"]),
        "Selected Rapier pointer mismatch")
    require(version==rapier["godot_version"] and digest(godot)==rapier["godot_sha256"],
        "Actual engine differs from selected backend engine")
    selected=qualify.selected_rapier()
    target=ROOT/"godot"/native_record["runtime_path"]
    shutil.copy2(native_record["library"],target)
    require(digest(target)==native_record["runtime_sha256"],"Compiled native overlay readback differs")
    write(out/"runtime-identity.json",{"schema":"cybersand.m5.synthesis-engine-runtime.v1",
        "source":identity["commit"],"tree":identity["tree"],"platform":args.platform,
        "engine":engine_identity,"native":native_record,"selected_rapier":selected,
        "rapier_runtime_sha256":rapier["sha256"],"rapier_manifest_sha256":digest(rapier_manifest),
        "native_provenance_rewritten":False})
    prefix=[godot,"--headless","--audio-driver","Dummy","--path",ROOT/"godot"]
    execute("import",[*prefix,"--editor","--quit"],out,600)
    results=[];errors=[]
    specifications=[(False,specification) for specification in args.test]
    specifications += [(True,specification) for specification in args.scene]
    for is_scene,specification in specifications:
        filename,marker=specification.split("=",1)
        suffix="tscn" if is_scene else "gd"
        require(re.fullmatch(r"[a-zA-Z0-9_]+\."+suffix,filename) is not None and marker,"Invalid registered test")
        require(not is_scene or filename in ("object_shard_m5_synthesis.tscn","object_shard_m5_destruction.tscn"), "Unregistered experimental scene")
        path=ROOT/("godot" if is_scene else "godot/tests")/filename
        require(path.is_file(),"Registered engine test missing: "+filename)
        label=Path(filename).stem
        command=[*prefix,"res://"+filename,"--","--rapier-production-owned",("--m5-renaissance-smoke" if filename=="object_shard_m5_destruction.tscn" else "--m5-synthesis-smoke")] if is_scene else \
            [*prefix,"--script","res://tests/"+filename,"--","--rapier-production-owned"]
        row=qualify.execute(label,[str(x) for x in command],out,1200,marker=marker)
        report=None;reduction=None
        try:
            log_text=(out/(label+".log")).read_text(encoding="utf-8", errors="replace")
            observed=[line[len(marker)+1:] for line in log_text.splitlines() if line.startswith(marker+" ")]
            if len(observed)==1:
                report=json.loads(observed[0])
                write(out/(label+".terminal.json"),report)
                if row["status"]!="pass":
                    print("M5_FAILURE_SUMMARY "+json.dumps({"test":filename,"checks":report.get("checks"),"failures":report.get("failures",[])[:40]},sort_keys=True))
            require(row["status"]=="pass","Actual engine process failed")
            report=terminal(log_text,marker)
            if marker=="M5_SYNTHESIS_RESULT":
                reduction=reduce_report(report)
            elif marker=="M5_PRESENTATION_OBSERVATION_RESULT":
                reduction=reduce_presentation_observation(report)
                reduction["adverse_controls"]=presentation_adverse(report)
            elif marker=="M5_DYNAMIC_DESTRUCTION_RESULT":
                reduction=reduce_dynamic_destruction(report)
                reduction["adverse_controls"]=dynamic_destruction_adverse(report)
            elif marker=="M5_COMPACT_ENVELOPE_RESULT":
                reduction=reduce_compact_envelope(report)
                reduction["adverse_controls"]=compact_envelope_adverse(report)
            elif marker=="M5_RENAISSANCE_GALLERY_RESULT":
                reduction=reduce_scene_gallery(report)
                reduction["adverse_controls"]=scene_gallery_adverse(report)
            elif marker=="M5_FAST_RETURN_RESULT":
                reduction=reduce_fast_return(report)
                reduction["adverse_controls"]=fast_return_adverse(report)
            elif marker=="M5_PREPARE_CUSTODY_RESULT":
                reduction=reduce_prepare_custody(report)
                reduction["adverse_controls"]=prepare_custody_adverse(report)
            elif marker=="M5_DYNAMIC_NATIVE_BOUNDARY_RESULT":
                reduction=reduce_dynamic_native_boundary(report)
                reduction["adverse_controls"]=dynamic_native_boundary_adverse(report)
            elif marker=="M5_COMPACT_ENVELOPE_REUSE_RESULT":
                reduction=reduce_compact_envelope_reuse(report)
                reduction["adverse_controls"]=compact_envelope_reuse_adverse(report)
            elif marker=="M5_RECEIPT_ISOLATION_RESULT":
                reduction=reduce_receipt_isolation(report)
                reduction["adverse_controls"]=receipt_isolation_adverse(report)
            elif marker=="M5_INTERVAL_FRONTIER_RESULT":
                reduction=reduce_interval_frontier(report)
                reduction["adverse_controls"]=interval_frontier_adverse(report)
            elif marker=="M5_SYNC_SNAPSHOT_RESULT":
                reduction=reduce_sync_snapshot(report)
                reduction["adverse_controls"]=sync_snapshot_adverse(report)
            elif marker=="M5_COMPACT_RECUT_RESULT":
                reduction=reduce_compact_recut(report)
                reduction["adverse_controls"]=compact_recut_adverse(report)
            elif marker=="M5_COMPACT_STEP_BUDGET_RESULT":
                reduction=reduce_compact_step_budget(report)
                reduction["adverse_controls"]=compact_step_budget_adverse(report)
            elif marker=="M5_RENAISSANCE_COMPACT_UI_CANCEL_RESULT":
                reduction=reduce_compact_ui_cancel(report)
                reduction["adverse_controls"]=compact_ui_cancel_adverse(report)
            elif marker=="M5_RENAISSANCE_GRAPHICAL_LIFECYCLE_RESULT":
                reduction=reduce_graphical_lifecycle(report)
                reduction["adverse_controls"]=graphical_lifecycle_adverse(report)
            elif marker=="M5_RENAISSANCE_NAVIGATION_RETIREMENT_RESULT":
                report=read_navigation_retirement(out/(label+".log"))
                reduction=reduce_navigation_retirement(report)
                reduction["adverse_controls"]=navigation_retirement_adverse(report)
            elif marker=="M5_ORIGINAL_COVER_FOLLOWUP_RESULT":
                report=read_original_cover_followup(out/(label+".log"))
                reduction=reduce_original_cover_followup(report)
                reduction["adverse_controls"]=original_cover_followup_adverse(report)
            elif marker=="M5_RENAISSANCE_COMPACT_UI_RESULT":
                reduction=reduce_compact_ui(report)
                reduction["adverse_controls"]=compact_ui_adverse(report)
            elif marker=="M5_RENAISSANCE_COMPACT_UI_PUMP_RESULT":
                reduction=reduce_compact_ui_pump(report)
                reduction["adverse_controls"]=compact_ui_pump_adverse(report)
            elif marker=="M5_RENAISSANCE_RECUT_GALLERY_RESULT":
                reduction=reduce_recut_gallery(report)
                reduction["adverse_controls"]=recut_gallery_adverse(report)
            elif marker=="M5_RECUT_RETIREMENT_REUSE_RESULT":
                reduction=reduce_recut_retirement_reuse(report)
                reduction["adverse_controls"]=recut_retirement_reuse_adverse(report)
            elif marker=="M5_RECUT_CONTINUING_STRESS_RESULT":
                reduction=reduce_recut_continuing_stress(report)
                reduction["adverse_controls"]=recut_continuing_stress_adverse(report)
            elif marker=="M5_MICRO_MATERIAL_RESULT":
                reduction=reduce_micro_report(report)
            elif marker=="M5_MICRO_INHERITANCE_RESULT":
                reduction=reduce_micro_inheritance(report)
            elif marker=="M5_SYNTHESIS_TRANSLATING":
                reduction=reduce_translating_native(report)
            elif marker=="M5_MICRO_LIFECYCLE_RESULT":
                reduction=reduce_micro_lifecycle(report)
            elif marker=="M5_MICRO_EXACT_GEOMETRY_RESULT":
                reduction=reduce_micro_geometry(report)
            elif marker=="M5_TERRAIN_CAPACITY_RESULT":
                reduction=reduce_terrain_capacity(report)
            elif marker=="M5_COST_SCOPES_RESULT":
                reduction=reduce_cost_scopes(report)
            elif marker=="M5_SYNTHESIS_NATIVE_POPULATION":
                reduction=reduce_native_population(report)
            elif marker=="M5_RENAISSANCE_NATIVE":
                reduction=reduce_renaissance_native(report)
                reduction["adverse_controls"]=native_renaissance_adverse(report)
            elif marker=="M5_RENAISSANCE_COMPACT_RESULT":
                reduction=reduce_micro_roster(report)
                reduction["adverse_controls"]=micro_roster_adverse(report)
            elif marker=="M5_RENAISSANCE_REUSE_RESULT":
                reduction=reduce_micro_reuse(report)
                reduction["adverse_controls"]=micro_reuse_adverse(report)
            elif marker=="M5_RENAISSANCE_CONTACT_RESULT":
                reduction=reduce_micro_contacts(report)
                reduction["adverse_controls"]=micro_contacts_adverse(report)
            elif marker=="M5_RENAISSANCE_COMMON_RESULT":
                reduction=reduce_common_renaissance(report)
                write(out/"common-405-renaissance-execution-register.json",annotate_partial(reduction,{
                    "source":identity["commit"],"tree":identity["tree"],"platform":args.platform,
                    "native_runtime_sha256":native_record["runtime_sha256"],"log_sha256":row["log_sha256"],
                    "test":filename,"workflow_run":os.environ.get("GITHUB_RUN_ID"),
                    "workflow_attempt":os.environ.get("GITHUB_RUN_ATTEMPT")}))
            elif marker=="M5_RENAISSANCE_NATIVE_CHEMISTRY":
                reduction=reduce_native_material_chemistry(report)
                reduction["adverse_controls"]=native_material_chemistry_adverse(report)
            elif marker=="M5_RENAISSANCE_NATIVE_WAKE":
                reduction=reduce_native_wake(report)
                reduction["adverse_controls"]=native_wake_adverse(report)
            elif marker=="M5_RENAISSANCE_MIXED_RESULT":
                reduction=reduce_continuing_mixed(report)
                reduction["adverse_controls"]=continuing_mixed_adverse(report)
            elif marker=="M5_RENAISSANCE_COMPACT_COST_RESULT":
                reduction=reduce_compact_cost_scopes(report)
                reduction["adverse_controls"]=compact_cost_adverse(report)
            elif marker=="M5_RENAISSANCE_NATIVE_4096":
                reduction=reduce_native_population_4096(report)
                reduction["adverse_controls"]=native_population_4096_adverse(report)
            elif marker=="M5_RENAISSANCE_NATIVE_CONTACT":
                reduction=reduce_native_contact_support(report)
                reduction["adverse_controls"]=native_contact_support_adverse(report)
            elif marker=="M5_PENDING_NATIVE_MOTION_RESULT":
                reduction=reduce_pending_motion(report)
                reduction["adverse_controls"]=pending_motion_adverse(report)
            elif marker=="M5_RENAISSANCE_BATCH_RESULT":
                reduction=reduce_transition_queue(report)
                reduction["adverse_controls"]=transition_queue_adverse(report)
            elif marker=="M5_RENAISSANCE_CUT_GEOMETRY_RESULT":
                reduction=reduce_cut_geometry_boundaries(report)
                reduction["adverse_controls"]=cut_geometry_adverse(report)
            elif marker=="M5_RENAISSANCE_TOOLS_RESULT":
                reduction=reduce_destruction_tools(report)
                reduction["adverse_controls"]=destruction_tools_adverse(report)
            elif marker=="M5_RENAISSANCE_NATIVE_AUTHORING_RESULT":
                reduction=reduce_native_authoring(report)
                reduction["adverse_controls"]=native_authoring_adverse(report)
            elif marker=="M5_RENAISSANCE_MATCHED_CONTACTS_RESULT":
                reduction=reduce_matched_contacts(report)
                reduction["adverse_controls"]=matched_contacts_adverse(report)
            elif marker=="M5_SHARED_GRAVITY_ADVERSES_RESULT":
                reduction=reduce_shared_gravity_adverses(report)
                reduction["adverse_controls"]=shared_gravity_adverses_adverse(report)
            elif marker=="M5_SHARED_ACCELERATION_RESULT":
                reduction=reduce_shared_acceleration(report)
                reduction["adverse_controls"]=shared_acceleration_adverse(report)
            elif marker=="M5_RENAISSANCE_POLICY_RESULT":
                reduction=reduce_representation_policy(report)
                reduction["adverse_controls"]=representation_policy_adverse(report)
            elif marker=="M5_RENAISSANCE_CRUMBLE_RESULT":
                reduction=reduce_brick_crumble(report)
                reduction["adverse_controls"]=brick_crumble_adverse(report)
            elif marker=="M5_RENAISSANCE_ORIGINAL_INPUT_REFUSAL":
                reduction=reduce_original_input_refusal(report)
                reduction["adverse_controls"]=original_input_refusal_adverse(report)
            elif marker=="M5_MICRO_FOREIGN_RESET_RESULT":
                reduction=reduce_micro_foreign_reset(report)
            elif marker=="M5_PARTIAL_NATIVE_CREDIT_RESULT":
                reduction=reduce_partial_native_credit(report)
            elif marker=="M5_MATERIAL_ELIGIBILITY_RESULT":
                reduction=reduce_material_eligibility(report)
            elif marker=="M5_ACID_SEVERANCE_RESULT":
                reduction=reduce_acid_severance(report)
            elif marker=="M5_COMMON_SUBSET_RESULT":
                reduction=reduce_common_subset(report)
                write(out/"common-405-execution-register.json",annotate_partial(reduction,{
                    "source":identity["commit"],"tree":identity["tree"],"platform":args.platform,
                    "native_runtime_sha256":native_record["runtime_sha256"],"log_sha256":row["log_sha256"],
                    "test":filename,"workflow_run":os.environ.get("GITHUB_RUN_ID"),
                    "workflow_attempt":os.environ.get("GITHUB_RUN_ATTEMPT")}))
            elif marker=="M5_SYNTHESIS_LIFECYCLE":
                reduction=reduce_lifecycle(report)
            elif marker=="M5_SYNTHESIS_BOUNDED":
                reduction=reduce_bounded(report)
            elif marker=="M5_SYNTHESIS_DISABLED":
                reduction=reduce_disabled(report)
            elif marker in ("M5_MICRO_SAME_SPACE_CONTROL","M5_MICRO_RAW_PHYSICS_CONTROL"):
                reduction=reduce_control(report)
            if reduction is not None:
                write(out/(label+".independent-reduction.json"),reduction)
                print("M5_INDEPENDENT_REDUCTION "+json.dumps(reduction,sort_keys=True),flush=True)
            report=aggregate_stress_report(marker,report,reduction,row,out,identity)
        except (ValueError,KeyError,TypeError,json.JSONDecodeError) as error:
            errors.append({"test":filename,"reason":str(error)})
            if isinstance(report,dict):
                print("M5_FAILURE_SUMMARY "+json.dumps({"test":filename,"ok":report.get("ok"),
                    "checks":report.get("checks"),"failures":report.get("failures",[])},sort_keys=True),flush=True)
            if isinstance(report,dict):
                for failed_record in report.get("records",[]):
                    if failed_record.get("failure"):
                        print("M5_FAILURE_DETAIL "+json.dumps({"test":filename,
                            "case_id":failed_record.get("case_id"),"failure":failed_record["failure"]},sort_keys=True),flush=True)
                    for refusal in failed_record.get("retirement_refusals",[])[-2:]:
                        print("M5_RETIREMENT_REFUSAL "+json.dumps(refusal,sort_keys=True),flush=True)
            print("M5_FAILURE_TAIL "+label+": "+str(error),flush=True)
            print((out/(label+".log")).read_text(encoding="utf-8", errors="replace")[-12000:],flush=True)
        results.append({"test":filename,"test_sha256":digest(path),"process":row,"report":report,
            "independent_reduction":reduction})
    accepted_foundation = run_accepted_foundation(ROOT, prefix, out, qualify.execute) if args.accepted_foundation else None
    if accepted_foundation is not None:
        errors.extend(accepted_foundation["errors"])
    require(source()==identity,"Source changed during actual-engine execution")
    summary={"schema":"cybersand.m5.synthesis-engine-campaign.v1","source":identity["commit"],
        "tree":identity["tree"],"platform":args.platform,"ok":not errors,"results":results,"errors":errors,
        "native_runtime_sha256":native_record["runtime_sha256"],"rapier_runtime_sha256":rapier["sha256"],
        "physical_owner_acceptance":False,"disposition":"EXPERIMENTAL_DRAFT_HOLD",
        "accepted_foundation":accepted_foundation}
    write(out/"engine-campaign.json",summary)
    print("M5_ENGINE_CAMPAIGN "+json.dumps({"source":identity["commit"],"platform":args.platform,
        "ok":summary["ok"],"errors":errors}),flush=True)
    require(summary["ok"],"Actual engine campaign failed; original logs and receipts retained")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    sub=parser.add_subparsers(dest="command",required=True)
    n=sub.add_parser("native");n.add_argument("--mode",choices=["normal","sanitizer","msvc"],required=True)
    n.add_argument("--compiler");n.add_argument("--output",type=Path,required=True)
    b=sub.add_parser("build");b.add_argument("--platform",choices=["linux","windows"],required=True)
    b.add_argument("--output",type=Path,required=True)
    e=sub.add_parser("engine");e.add_argument("--platform",choices=["linux","windows"],required=True)
    e.add_argument("--godot-archive",type=Path,required=True)
    e.add_argument("--native-manifest",type=Path,required=True)
    e.add_argument("--test",action="append",required=True);e.add_argument("--output",type=Path,required=True)
    e.add_argument("--scene",action="append",default=[])
    e.add_argument("--accepted-foundation",action="store_true")
    args=parser.parse_args();{"native":native,"build":build,"engine":engine}[args.command](args)

if __name__=="__main__": main()
