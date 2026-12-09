extends "res://tests/test_megaflora_performance_app.gd"

# Experimental equal-work crossover inside the original two 257-Step rests.
# No added Step, altered acknowledgement, hidden frame or disabled effect.
# Both arms use the same private target/program; A executes its literal shader
# every frame, B may reuse only the helper's proved returned literal result.
var _steps: FileAccess
var _captures: FileAccess
var _indices := {}
var _row_index := 0
var _observer_hash := ""
var _fixture_hash := ""

func _initialize() -> void:
	super._initialize()
	_observer_hash = FileAccess.get_sha256(get_script().resource_path)
	_fixture_hash = FileAccess.get_sha256("res://tests/test_megaflora_performance_app.gd")
	if not evidence.is_empty():
		_steps = FileAccess.open(evidence.path_join("step-boundaries.jsonl"),FileAccess.WRITE)
		_captures = FileAccess.open(evidence.path_join("emission-fixedwork-captures.jsonl"),FileAccess.WRITE)
	print("CYBERSAND_STEP_BOUNDARY_OBSERVER ",JSON.stringify({"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_hash,"original_fixture_sha256":_fixture_hash,
		"maximum_rows":514,"file_opened":_steps!=null and _captures!=null,
		"original_acceptance":false,"physical_acceptance":false}))

func _select_arm(reuse: bool) -> int:
	var began := Time.get_ticks_usec()
	# Synchronously revoke any retained result before changing the observer arm.
	# Literal means UPDATE_ALWAYS with the same live source, never UPDATE_DISABLED.
	host._emission_presentation_reuse.refuse("fixed_work_arm_transition")
	host.glow_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host._emission_presentation_reuse_requested = reuse
	return Time.get_ticks_usec()-began

func install_fixture() -> bool:
	_select_arm(false)
	return await super.install_fixture()

func _hash(data: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(data)
	return hasher.finish().hex_encode()

func _store_input(value: Image) -> Dictionary:
	var bytes := value.get_data()
	var digest := _hash(bytes)
	var name := "input-"+digest+".bin"
	if not FileAccess.file_exists(evidence.path_join(name)):
		var file := FileAccess.open(evidence.path_join(name),FileAccess.WRITE)
		if file != null:
			file.store_buffer(bytes)
			file.close()
	return {"file":name,"sha256":digest,"bytes":bytes.size(),
		"size":[value.get_width(),value.get_height()],"format":value.get_format()}

func _boundary() -> Dictionary:
	var snap: Variant = host.latest_snapshot
	var native: Dictionary = worker.paint_state()
	var domain: Dictionary = host._palette_domain_certificate.status()
	return {"tick":int(snap.tick_index),"native_tick":int(native.tick),
		"generation":int(snap.physics_world_generation),"simulation_revision":int(snap.simulation_world_revision),
		"render_revision":int(snap.world_revision),"uploaded_revision":int(host.last_uploaded_revision),
		"uploaded_generation":int(host.last_uploaded_world_generation),"step_pending":bench.step_pending,
		"visited_cells":int(snap.scanned_last_tick),"scheduled_jobs":int(snap.scheduler_jobs_last_tick),
		"eligible_cores":int(snap.eligible_blocks_last_tick),"moves":int(snap.moves_last_tick),
		"native_ms":float(snap.simulation_time_ms),"process_frame":Engine.get_process_frames(),
		"rendered_frame":Engine.get_frames_drawn(),"domain_active":domain.active,"absent_families":domain.absent_families,
		"owner_supported":host._palette_domain_owner_supported(),"requested":host._emission_presentation_reuse_requested,
		"reuse":host._emission_presentation_reuse.status(),"target_mode":host.glow_viewport.render_target_update_mode}

func _capture(phase: String, boundary: int) -> void:
	var began := Time.get_ticks_usec()
	var frame: Image = host.glow_viewport.get_texture().get_image()
	var raw := frame.get_data()
	var name := "%s-%03d.rgba" % [phase,boundary]
	var output := FileAccess.open(evidence.path_join(name),FileAccess.WRITE)
	if output != null:
		output.store_buffer(raw)
		output.close()
	var uniforms: Dictionary = {}
	for descriptor: Dictionary in host.glow_source_shader.shader.get_shader_uniform_list():
		var key: String = descriptor.name
		var value: Variant = host.glow_source_shader.get_shader_parameter(key)
		if value is Texture2D:
			var image_value: Image = value.get_image()
			uniforms[key] = _store_input(image_value)
			uniforms[key].instance = value.get_instance_id()
			uniforms[key].rid = value.get_rid().get_id()
		elif value is Vector2:
			uniforms[key] = [value.x,value.y]
		elif value is Vector4:
			uniforms[key] = [value.x,value.y,value.z,value.w]
		else:
			uniforms[key] = value
	var current := _store_input(host._presentation_current_image)
	var previous := _store_input(host._presentation_previous_image)
	var row := {"schema":"cybersand.completion005.emission-fixedwork-capture.v1","phase":phase,"boundary":boundary,
		"raw":name,"raw_sha256":_hash(raw),"bytes":raw.size(),"format":frame.get_format(),"size":[frame.get_width(),frame.get_height()],
		"source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),"observer_sha256":_observer_hash,
		"current_sha256":current.sha256,"current_input":current,
		"previous_sha256":previous.sha256,"previous_input":previous,
		"palette_shader_sha256":host.world_shader.shader.code.sha256_text(),
		"emission_shader_sha256":host.glow_source_shader.shader.code.sha256_text(),
		"uniforms":uniforms,"viewport_id":host.glow_viewport.get_instance_id(),
		"viewport_rid":host.glow_viewport.get_viewport_rid().get_id(),"state":_boundary(),
		"capture_usec":Time.get_ticks_usec()-began,"original_acceptance":false,"physical_acceptance":false}
	if _captures != null:
		_captures.store_line(JSON.stringify(row))
		_captures.flush()

func literal_step(phase: String, require_rest: bool = false) -> bool:
	if not require_rest:
		_select_arm(false) if host._emission_presentation_reuse_requested else 0
		return await super.literal_step(phase,require_rest)
	var index: int = int(_indices.get(phase,0))
	var block: int = index/64
	var reuse: bool = block == 1 or block == 2
	var transition_usec := 0
	if index % 64 == 0:
		_capture(phase,index)
		transition_usec = _select_arm(reuse)
	var before := _boundary()
	var began := Time.get_ticks_usec()
	var result: bool = await super.literal_step(phase,require_rest)
	var ended := Time.get_ticks_usec()
	var after := _boundary()
	var row := {"schema":"cybersand.completion005.emission-fixedwork-step.v1","source":OS.get_environment("MEGAFLORA_SOURCE_SHA"),
		"observer_sha256":_observer_hash,"original_fixture_sha256":_fixture_hash,
		"index":_row_index,"phase_index":index,"phase":phase,"reuse_arm":reuse,"block":block,
		"before":before,"after":after,"requested_usec":began,"observed_usec":ended,"arm_transition_usec":transition_usec,
		"original_step_ok":result,"original_acceptance":false,"physical_acceptance":false}
	if _steps != null:
		_steps.store_line(JSON.stringify(row))
		_steps.flush()
	_row_index += 1
	_indices[phase] = index+1
	if index == 256:
		_capture(phase,257)
		_select_arm(false)
	return result
