"""Independent reporting correction for original fixed-work emission evidence.

All substantive predicates are preserved from immutable observer e3427469.
Incomplete capture populations explicitly remain NOT_ESTABLISHED; zero or
partial captures cannot assert whole-population HDR/input equivalence.
This separate reader does not alter that in-flight observer or application.
"""
import hashlib
import math
import re
from pathlib import Path
import statistics
import numpy as np

PHASES = ("mature-before-cut", "mature-after-cut")
HEX64=re.compile(r"[0-9a-f]{64}")
UNIFORMS={"world_texture","material_program_lut","world_size_px","view_size_px","camera_origin_px",
          "condition_projection_enabled","ambient_sources_absent","ambient_bounds_valid",
          "ambient_source_bounds","sample_radius_px","presentation_time_override"}

def require(condition, message):
    if not condition:
        raise ValueError(message)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def distribution(values):
    ordered = sorted(values)
    return {"count":len(values), "sum":sum(values), "p50":statistics.median(values),
            "p95":ordered[math.ceil(len(values)*.95)-1],
            "p99":ordered[math.ceil(len(values)*.99)-1], "worst":ordered[-1]}

def validate_observations(rows, script_sha, fixture_sha, complete, source):
    require(len(rows) <= 514, "Original fixed-work rest population exceeded")
    counts = dict.fromkeys(PHASES, 0)
    prior = {}
    for index, row in enumerate(rows):
        phase = row.get("phase")
        require(phase in PHASES, "Foreign rest phase")
        phase_index = counts[phase]
        counts[phase] += 1
        require(phase == PHASES[0] if index < 257 else phase == PHASES[1],
                "Original phase order differs")
        require(row.get("schema") == "cybersand.completion005.emission-fixedwork-step.v1"
                and row.get("source") == source and row.get("observer_sha256") == script_sha
                and row.get("original_fixture_sha256") == fixture_sha
                and row.get("index") == index and row.get("phase_index") == phase_index
                and row.get("block") == phase_index//64,
                "Fixed-work source or ordered population differs")
        arm = phase_index//64 in (1,2)
        require(row.get("reuse_arm") is arm and row.get("original_step_ok") is True
                and row.get("original_acceptance") is False and row.get("physical_acceptance") is False,
                "Original Step or experimental scope differs")
        before, after = row["before"], row["after"]
        if phase in prior:
            require(all(before[k] == prior[phase][k] for k in
                    ("tick","native_tick","generation","simulation_revision","render_revision","uploaded_revision","uploaded_generation")),
                    "Hidden tick or authoritative transition between original Steps")
        prior[phase] = after
        require(after["tick"] == before["tick"]+1 and after["native_tick"] == after["tick"]
                and before["native_tick"] == before["tick"] and after["step_pending"] is False,
                "Early, omitted or additional native Step")
        require(after["generation"] == before["generation"] == after["uploaded_generation"]
                and after["simulation_revision"] == before["simulation_revision"]
                == after["uploaded_revision"] == after["render_revision"],
                "Rest physical/image identity or completed-image acknowledgement differs")
        for state in (before, after):
            require(state.get("domain_active") is True and state.get("owner_supported") is True
                    and state.get("absent_families") == 7 and state.get("requested") is arm,
                    "Original domain/owner or requested arm differs")
        require(all(after.get(k) == 0 for k in ("visited_cells","scheduled_jobs","eligible_cores","moves")),
                "Rest physical work differs")
        require(type(after.get("native_ms")) in (int,float) and math.isfinite(after["native_ms"])
                and after["native_ms"] >= 0, "Native time invalid")
        require(after["process_frame"] > before["process_frame"]
                and after["rendered_frame"] > before["rendered_frame"], "Original rendered frame missing")
        if not arm:
            require(after.get("target_mode") == 4 and after["reuse"].get("active") is False,
                    "Literal target is not updated every frame")
        else:
            require(after["reuse"].get("active") is True and after["reuse"].get("pending_draw") is False
                    and after.get("target_mode") == 0, "Returned result reuse not demonstrated")
            if phase_index % 64:
                require(after["reuse"]["guarded_reuses"] > before["reuse"]["guarded_reuses"],
                        "Optimization-hit witness absent")
        require(type(row.get("requested_usec")) is int and type(row.get("observed_usec")) is int
                and row["observed_usec"] >= row["requested_usec"]
                and type(row.get("arm_transition_usec")) is int and row["arm_transition_usec"] >= 0,
                "Fixed-work clocks invalid")
    if complete:
        require(counts == dict.fromkeys(PHASES,257), "Original two257-Step rests incomplete")
    blocks=[]
    for phase in PHASES:
        for block in range(4):
            selected=[r for r in rows if r["phase"]==phase and r["block"]==block]
            if selected:
                if complete:require(len(selected)==64,"Unequal crossover block population")
                blocks.append({"phase":phase,"block":block,"reuse":block in (1,2),
                    "acknowledgement_ms":distribution([(r["observed_usec"]-r["requested_usec"])/1000 for r in selected]),
                    "native_ms":distribution([r["after"]["native_ms"] for r in selected]),
                    "arm_transition_usec":sum(r["arm_transition_usec"] for r in selected)})
    return {"counts":counts,"blocks":blocks,"original_acceptance":False,"physical_acceptance":False,
            "scope":"Two independent64-Step A/B/B/A fixed-work rest crossovers; original257thStep retained outside balanced estimate; captures and arm-switch overhead retained separately"}

def validate_captures(rows, directory, script_sha, source, complete, steps):
    directory=Path(directory).resolve()
    require(len(rows)<=12,"Unexpected capture population")
    seen=set()
    for row in rows:
        require(all(isinstance(row.get(k),str) and HEX64.fullmatch(row[k]) for k in
                ("current_sha256","previous_sha256","palette_shader_sha256","emission_shader_sha256","raw_sha256")),
                "Complete capture digest inventory missing")
        require(all(type(row.get(k))is int and row[k]>0 for k in ("viewport_id","viewport_rid"))
                and type(row.get("capture_usec"))is int and row["capture_usec"]>=0,
                "Capture target identity or cost missing")
        uniforms=row.get("uniforms")
        require(isinstance(uniforms,dict) and set(uniforms)==UNIFORMS,"Exact pinned shader uniform inventory missing")
        for name in ("world_texture","material_program_lut"):
            value=uniforms[name]
            require(isinstance(value,dict) and all(k in value for k in
                    ("instance","rid","file","sha256","bytes","size","format"))
                    and all(type(value[k])is int and value[k]!=0 for k in ("instance","rid")),
                    "Complete bound texture identity missing")
        require(uniforms["material_program_lut"]["size"]==[4,256]
                and uniforms["material_program_lut"]["format"]==15,"Original HDR program representation differs")
        for name in UNIFORMS-{"world_texture","material_program_lut"}:
            value=uniforms[name]
            if value is None:continue  # Explicit source-default binding; sealed literal shader supplies its value.
            if name in {"ambient_sources_absent","ambient_bounds_valid"}:
                require(type(value)is bool,"Boolean uniform type differs")
            elif name in {"world_size_px","view_size_px","camera_origin_px","ambient_source_bounds"}:
                require(isinstance(value,list) and len(value)==(4 if name=="ambient_source_bounds" else 2)
                        and all(type(v)in (int,float) and math.isfinite(v) for v in value),"Vector uniform differs")
            else:
                require(type(value)in (int,float) and math.isfinite(value),"Scalar uniform differs")
        require(all(isinstance(row.get(k),dict) and all(field in row[k] for field in
                    ("file","sha256","bytes","size","format")) for k in ("current_input","previous_input")),
                "Both complete immutable input records missing")
        identity=(row.get("phase"),row.get("boundary"))
        require(identity[0] in PHASES and identity[1] in (0,64,128,192,256,257)
                and identity not in seen,"Missing, duplicate or foreign fixed-work capture")
        seen.add(identity)
        require(row.get("schema")=="cybersand.completion005.emission-fixedwork-capture.v1"
                and row.get("source")==source and row.get("observer_sha256")==script_sha
                and row.get("original_acceptance") is False and row.get("physical_acceptance") is False,
                "Capture source or scope differs")
        matches=[s for s in steps if s["phase"]==identity[0]
                 and s["phase_index"]==(0 if identity[1]==0 else identity[1]-1)]
        require(len(matches)==1,"Capture has no unique original Step boundary")
        boundary=matches[0]["before" if identity[1]==0 else "after"]
        require(all(row["state"].get(k)==boundary.get(k) for k in
                ("tick","native_tick","generation","simulation_revision","render_revision","uploaded_revision","uploaded_generation")),
                "Stale or foreign capture boundary")
        path=directory/row["raw"]
        require(path.resolve().parent==directory and path.is_file() and not path.is_symlink(),"Foreign raw capture path")
        raw=path.read_bytes()
        require(len(raw)==row["bytes"] and digest(raw)==row["raw_sha256"],"Raw capture custody differs")
        require(row["format"] in (11,15) and len(row["size"])==2
                and all(type(v)is int and v>0 for v in row["size"]),"Original HDR representation missing")
        pixels=np.frombuffer(raw,dtype="<f4" if row["format"]==11 else "<f2")
        require(pixels.size==row["size"][0]*row["size"][1]*4 and np.isfinite(pixels).all(),"HDR coverage or finite-value contract failed")
        require(row.get("emission_shader_sha256")=="35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d",
                "Literal emission shader changed")
        for history in ("current","previous"):
            require(row[history+"_input"]["sha256"]==row[history+"_sha256"],"Immutable history identity differs")
        inputs=[row["current_input"],row["previous_input"]]
        inputs.extend(v for v in row["uniforms"].values() if isinstance(v,dict) and "file" in v)
        for value in inputs:
            input_path=directory/value["file"]
            require(input_path.resolve().parent==directory and not input_path.is_symlink()
                    and input_path.is_file(),"Original input bytes missing or foreign")
            payload=input_path.read_bytes()
            size=value.get("size")
            pixel_bytes={2:1,3:2,4:3,5:4,8:4,9:8,10:12,11:16,12:2,13:4,14:6,15:8}.get(value.get("format"))
            require(isinstance(size,list) and len(size)==2 and all(type(n)is int and n>0 for n in size)
                    and pixel_bytes is not None and len(payload)==value["bytes"]==size[0]*size[1]*pixel_bytes
                    and digest(payload)==value["sha256"],"Original complete input custody differs")
    if complete:
        require(seen=={(phase,n) for phase in PHASES for n in (0,64,128,192,256,257)},"Complete capture population missing")
    for phase in PHASES:
        phase_rows=sorted([r for r in rows if r["phase"]==phase],key=lambda r:r["boundary"])
        if not phase_rows:continue
        first=phase_rows[0]
        for row in phase_rows:
            require(all(row.get(k)==first.get(k) for k in ("current_sha256","previous_sha256","palette_shader_sha256",
                    "emission_shader_sha256","uniforms","viewport_id","viewport_rid","raw_sha256","bytes","format","size")),
                    "Crossover physical inputs, binding or literal HDR output differ")
            require(all(row["state"][k]==first["state"][k] for k in ("generation","simulation_revision","render_revision","uploaded_revision","uploaded_generation")),
                    "Crossover authoritative image changed")
    expected = {(phase, boundary) for phase in PHASES for boundary in (0,64,128,192,256,257)}
    complete_population = seen == expected
    missing = [{"phase": phase, "boundary": boundary} for phase, boundary in sorted(expected - seen)]
    return {"status": "PASS" if complete_population else "NOT_ESTABLISHED",
            "captures":len(rows), "required_captures":len(expected), "missing_capture_count":len(missing),
            "missing_captures":missing, "byte_exact_hdr":complete_population,
            "complete_inputs_equal_within_each_rest":complete_population,
            "capture_usec":sum(r["capture_usec"] for r in rows),"original_acceptance":False,"physical_acceptance":False}
