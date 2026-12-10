extends "res://tests/probe_main_publication_replay_006c.gd"

## Isolate returned emission reuse inside the real Main replay. The immutable
## material publisher, native vapour scan and full shader stay identical across
## arms. Native World/counters and ACK custody remain the inherited observer's.

func replay_identity() -> Dictionary:
	var observed := super.replay_identity()
	observed["res://scripts/emission_presentation_reuse.gd"] = FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd")
	observed["res://tests/probe_main_publication_replay_006c.gd"] = FileAccess.get_sha256("res://tests/probe_main_publication_replay_006c.gd")
	return observed


func select_replay_arm(candidate: bool) -> void:
	host._exact_material_upload.enabled = true
	host._palette_domain_certificate.exact_upload_enabled = true
	host._vapour_source_certificate._native_scan_requested = true
	# The launch-time certificate owner remains fixed across this switch. No
	# texture resources, program bytes, effect settings or camera values change.
	host._emission_presentation_reuse_requested = candidate
	host._emission_presentation_reuse.refuse("diagnostic_emission_arm_boundary")
	host.glow_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func replay_expected_exact_upload(_arm: String) -> bool:
	return true


func replay_selectors_changed() -> Array[String]:
	return ["Main._emission_presentation_reuse_requested"]


func replay_scope() -> String:
	return "real Main exact emission-product ABBA; fixed full-image proof/upload/native-scan owner; original full domain-OFF shader/effects and authentic historical presentation input; zero native work, not original Mature completion"


func replay_boundary() -> Dictionary:
	var observed := super.replay_boundary()
	observed["emission"] = host._emission_presentation_reuse.status()
	observed["emission_requested"] = host._emission_presentation_reuse_requested
	observed["emission_proof_requested"] = host._emission_proof_requested
	observed["emission_proof_supported"] = host._emission_certificate_owner_supported()
	observed["emission_target_mode"] = host.glow_viewport.render_target_update_mode
	observed["emission_target_size"] = [host.glow_viewport.size.x,host.glow_viewport.size.y]
	observed["palette_shader_path"] = host.world_shader.shader.resource_path
	observed["palette_shader_sha256"] = host.world_shader.shader.code.sha256_text()
	observed["domain_policy"] = host._palette_domain_policy
	observed["proof_instance"] = host._palette_domain_certificate.get_instance_id()
	observed["material_program_rid"] = host.material_appearance_program.get_rid().get_id()
	var rendering: Dictionary = {}
	for name: String in ["RENDER_TOTAL_DRAW_CALLS_IN_FRAME", "RENDER_TOTAL_PRIMITIVES_IN_FRAME",
		"RENDER_TEXTURE_MEM_USED", "RENDER_VIDEO_MEM_USED"]:
		if ClassDB.class_has_integer_constant("Performance", name):
			rendering[name] = Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", name))
	observed["renderer_counters"] = rendering
	return observed


func replay() -> bool:
	check(OS.get_environment("CYBERSAND_REPLAY_ARMS") != "factorial", "emission uses only repeated balanced ABBA")
	check(host._emission_proof_requested and not host._palette_domain_requested,
		"explicit emission proof with original palette domain OFF")
	var result := await super.replay()
	var emission_hash := ""
	for block: Dictionary in replay_blocks:
		check(block.before.emission_proof_requested and block.after.emission_proof_requested,
			"launch-fixed exact proof owner retained in every arm")
		check(block.before.proof_instance == block.after.proof_instance
			and block.before.material_program_rid == block.after.material_program_rid,
			"same material certificate and program resource throughout each block")
		check(block.before.palette_shader_sha256 == block.after.palette_shader_sha256
			and block.after.domain_policy == "off", "original complete shader retained in domain-OFF arm")
		var after: Dictionary = block.after.emission
		if block.candidate:
			check(block.after.emission_proof_supported and after.active and not after.pending_draw,
				"actual Main admits returned static emission reuse")
			check(int(after.guarded_reuses)-int(block.before.emission.guarded_reuses) >= BLOCK_SAMPLES,
				"actual Main counts repeated returned emission products")
		else:
			check(not after.active and block.after.emission_target_mode == SubViewport.UPDATE_ALWAYS,
				"literal Main arm renders the original target every frame")
		if emission_hash.is_empty(): emission_hash = block.emission.sha256
		check(block.emission.sha256 == emission_hash, "all real Main emission raw frames byte-identical across arms")
	if result and failures.is_empty(): await replay_animated_adverse()
	return result and failures.is_empty()


func adverse_publish(bytes: PackedByteArray, revision: int) -> void:
	host.upload_texture(bytes, revision)
	await process_frame
	await RenderingServer.frame_post_draw


func adverse_capture(name: String, reused: bool, expected_current: PackedByteArray,
		expected_previous: PackedByteArray) -> Dictionary:
	await RenderingServer.frame_post_draw
	var status: Dictionary = host._emission_presentation_reuse.status()
	check(status.active == reused and not status.pending_draw, "actual Main adverse eligibility: " + name)
	check(host.glow_viewport.render_target_update_mode == (SubViewport.UPDATE_DISABLED if reused else SubViewport.UPDATE_ALWAYS),
		"actual Main adverse literal/retained target: " + name)
	var time_override: Variant = host.glow_source_shader.get_shader_parameter("presentation_time_override")
	check(time_override == null or float(time_override) < 0.0, "original engine TIME remains live: " + name)
	var current_image: Image = host.texture.get_image()
	var previous_image: Image = host.previous_texture.get_image()
	check(current_image.get_data() == expected_current and previous_image.get_data() == expected_previous,
		"actual GPU current and previous material bytes: " + name)
	return {"name":name,"reused":reused,"status":status,"boundary":replay_boundary(),
		"current":retain_raw(current_image,"adverse-"+name+"-current.rg8"),
		"previous":retain_raw(previous_image,"adverse-"+name+"-previous.rg8"),
		"emission":retain_raw(host.glow_viewport.get_texture().get_image(),"adverse-"+name+"-emission.rgba"),
		"presentation_time_override":time_override}


func replay_animated_adverse() -> void:
	# This additional phase measures no throughput. Actual Main and its original
	# animated neon program must keep changing with engine TIME while the
	# immutable material bytes stay fixed; a previous-only animated history also
	# refuses reuse until both history records recover. Native World stays paused.
	var before := replay_boundary()
	var census_before := await flora_census(Vector2i(2048,1024))
	var seed: PackedByteArray = host.image.get_data()
	var revision: int = host.last_uploaded_revision
	var original := FileAccess.get_file_as_bytes(OS.get_environment("CYBERSAND_PUBLICATION_INPUT"))
	var changed := Image.create_from_data(2048,1024,false,Image.FORMAT_RG8,original)
	changed.fill_rect(Rect2i(512,256,48,32),Color(77.0/255.0,1.0,0.0,1.0))
	var animated := changed.get_data()
	select_replay_arm(true)
	await adverse_publish(original,revision)
	await adverse_publish(original,revision)
	var observations: Array[Dictionary] = []
	observations.append(await adverse_capture("static_restored",true,original,original))
	await adverse_publish(animated,revision)
	await adverse_publish(animated,revision)
	observations.append(await adverse_capture("animated_first",false,animated,animated))
	for ignored: int in range(8): await RenderingServer.frame_post_draw
	observations.append(await adverse_capture("animated_later",false,animated,animated))
	check(observations[1].emission.sha256 != observations[2].emission.sha256,
		"actual Main animated emission changes with engine TIME and unchanged material bytes")
	await adverse_publish(original,revision)
	observations.append(await adverse_capture("previous_animated",false,original,animated))
	await adverse_publish(original,revision)
	observations.append(await adverse_capture("both_histories_static",true,original,original))
	check(observations[0].emission.sha256 == observations[4].emission.sha256,
		"actual Main returns to exact original static emission after both histories recover")
	select_replay_arm(false)
	await adverse_publish(seed,revision)
	await adverse_publish(seed,revision)
	var census_after := await flora_census(Vector2i(2048,1024))
	var after := replay_boundary()
	check(census_before == census_after and before.tick == after.tick and before.revision == after.revision
		and before.generation == after.generation and before.uploaded_serial == after.uploaded_serial,
		"actual Main adverse inputs perform no native work or acknowledge a native Step")
	var result := {"schema":"cybersand.006c.main-emission-adverse.v1","observations":observations,
		"native_before":before,"native_after":after,"census_before":census_before,"census_after":census_after,
		"source_identity":replay_identity(),"checks":checks,"failures":failures,
		"scope":"actual Main animated TIME and current/previous-history fallback; no performance claim"}
	var stream := FileAccess.open(evidence.path_join("main-emission-adverse.json"),FileAccess.WRITE)
	if stream != null:
		stream.store_string(JSON.stringify(result,"  ")+"\n")
		stream.close()
	print("MAIN_EMISSION_ADVERSE_006C_RESULT ",JSON.stringify({"checks":checks,"failures":failures,"rows":observations.size()}))
