extends "res://tests/test_workbench_physics_play.gd"

## Additive original unpowered Kestrel/barrel/Sand recipe,
## ordinary Main and public paused Step. No pilot host, physics tick, worker
## schedule, native World, pause authority or presentation callback is replaced.
const STEP_COUNT := 32
var source_arm := OS.get_environment("CYBERSAND_006C_BODY_SOURCE_ARM")
var output_dir := OS.get_environment("CYBERSAND_006C_BODY_OUTPUT")
var observations: Array[Dictionary] = []
var before_block: Dictionary = {}
var after_block: Dictionary = {}
var source_bytes: Dictionary = {}
var block_elapsed_usec := 0


func digest(data: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()


func record_source() -> Dictionary:
	var result := {}
	for path: String in [get_script().resource_path,"res://tests/test_workbench_physics_play.gd",
		"res://scripts/main.gd","res://scripts/simulation_worker.gd","res://scripts/shared_workbench.gd",
		"res://scripts/physical_actor_session.gd","res://scripts/workbench_physics_bridge.gd",
		"res://scripts/exact_material_upload.gd","res://scripts/palette_material_domain_certificate.gd",
		"res://scripts/vapour_source_certificate.gd","res://scripts/emission_presentation_reuse.gd",
		"res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
		"res://addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so"]:
		result[path] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"
	return result


func process_resources() -> Dictionary:
	if OS.get_name()!="Linux": return {}
	var file := FileAccess.open("/proc/self/stat",FileAccess.READ)
	if file==null: return {}
	var line := file.get_line()
	file.close()
	var closing := line.rfind(")")
	if closing<0: return {}
	var fields := line.substr(closing+2).split(" ",false)
	if fields.size()<22: return {}
	return {"user_cpu_ticks":int(fields[11]),"system_cpu_ticks":int(fields[12]),
		"virtual_bytes":int(fields[20]),"resident_pages":int(fields[21])}


func transform_values(value: Transform2D) -> Array:
	return [value.x.x,value.x.y,value.y.x,value.y.y,value.origin.x,value.origin.y]


func value_copy(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x,value.y]
	if value is Vector3 or value is Vector3i: return [value.x,value.y,value.z]
	if value is Vector4 or value is Vector4i: return [value.x,value.y,value.z,value.w]
	if value is Transform2D: return transform_values(value)
	if value is Color: return [value.r,value.g,value.b,value.a]
	if value is Rect2 or value is Rect2i: return [value.position.x,value.position.y,value.size.x,value.size.y]
	if value is RID: return {"rid":value.get_id()}
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = value_copy(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(value_copy(item))
		return result
	if value is PackedByteArray or value is PackedInt32Array or value is PackedInt64Array \
		or value is PackedFloat32Array or value is PackedFloat64Array or value is PackedStringArray:
		return Array(value)
	if value is PackedVector2Array or value is PackedVector3Array or value is PackedColorArray:
		var result: Array = []
		for item: Variant in value: result.append(value_copy(item))
		return result
	if value is Texture2D:
		return {"class":value.get_class(),"instance":value.get_instance_id(),"rid":value.get_rid().get_id(),
			"size":[value.get_width(),value.get_height()],"path":value.resource_path}
	if value is Object: return {"unserialized_object":value.get_class(),"instance":value.get_instance_id()}
	return value


func save_bytes(name: String, bytes: PackedByteArray) -> Dictionary:
	var file := FileAccess.open(output_dir.path_join(name),FileAccess.WRITE)
	require(file!=null,"durable raw evidence opens: "+name)
	if file!=null:
		file.store_buffer(bytes)
		file.close()
	return {"file":name,"bytes":bytes.size(),"sha256":digest(bytes)}


func image_record(name: String, image: Image) -> Dictionary:
	if not require(image!=null and not image.is_empty(),"complete actual image: "+name): return {}
	var result := save_bytes(name,image.get_data())
	result["format"] = image.get_format()
	result["size"] = [image.get_width(),image.get_height()]
	return result


func shader_record(material: ShaderMaterial, label: String) -> Dictionary:
	var parameters := {}
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		var name := str(uniform.name)
		var value: Variant = material.get_shader_parameter(name)
		parameters[name] = value_copy(value)
		if value is Texture2D:
			# All reads occur outside the fixed Step block. Preserve actual source
			# IDs and full bytes, including current/previous samplers and LUTs.
			parameters[name]["image"] = image_record(label+"-"+name+".bin",value.get_image())
	return {"material_instance":material.get_instance_id(),"shader_instance":material.shader.get_instance_id(),
		"shader_code_sha256":material.shader.code.sha256_text(),"parameters":parameters}


func scalar_boundary() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var native: Dictionary = host.simulation_worker.paint_state()
	return {"time_usec":Time.get_ticks_usec(),"native_tick":int(native.tick),"generation":int(native.generation),
		"native_revision":int(native.revision),"host_paused":host.paused,"native_paused":native.paused,
		"session_tick":host.physical_actor_session.tick,"manual_steps":host.rapier_bridge.manual_step_count(),
		"physical_epoch":host._physical_epoch,"session":host.physical_actor_session.bridge._session,
		"step_serial":ui.step_serial,"step_pending":ui.step_pending,"snapshot_serial":snapshot.serial,
		"uploaded_serial":host.last_uploaded_render_snapshot_serial,"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision,"render_serial":snapshot.render_snapshot_serial,
		"render_revision":snapshot.world_revision,"simulation_revision":snapshot.simulation_world_revision,
		"render_tick":snapshot.render_tick_index,"native_ms":snapshot.simulation_time_ms,
		"visited_cells":snapshot.scanned_last_tick,"scheduled_jobs":snapshot.scheduler_jobs_last_tick,
		"eligible_blocks":snapshot.eligible_blocks_last_tick,"moves":snapshot.moves_last_tick,
		"process_frames":Engine.get_process_frames(),"rendered_frames":Engine.get_frames_drawn(),
		"cpu":process_resources(),"publication":host.material_publication_status(),
		"camera_origin":[host.camera_origin.x,host.camera_origin.y],"view_size":[host.current_view_size.x,host.current_view_size.y],
		"zoom":ui._zoom,"glow_enabled":host.glow_enabled,"body_count":host.physical_actor_session.bodies().size()}


func authoritative_material_current() -> bool:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	return snap!=null and snap.world_revision==snap.simulation_world_revision \
		and host.last_uploaded_world_generation==snap.render_world_generation \
		and host.last_uploaded_revision==snap.simulation_world_revision \
		and host.last_uploaded_render_snapshot_serial==snap.render_snapshot_serial


func native_material_capture(label: String) -> Dictionary:
	var worker: Object = host.simulation_worker
	var before: Dictionary = worker.paint_state()
	var admitted: Dictionary = worker.material_capture_request(int(before.generation))
	if not require(admitted.get("ok",false),"original owner value capture admitted"): return {}
	var token := int(admitted.token)
	if not await wait_for(func() -> bool: return not worker.material_capture_poll(token).is_empty()):
		worker.material_capture_cancel(token)
		require(false,"original owner value capture completes")
		return {}
	var packet: Dictionary = worker.material_capture_poll(token)
	var released: Dictionary = worker.material_capture_finish(token,false)
	if not require(packet.get("ok",false) and released.get("ok",false),"read-only capture and release succeed"): return {}
	var cells: PackedByteArray = packet.get("cells",PackedByteArray())
	require(cells.size()==512*512*2 and packet.get("extent")==Vector2i(512,512),"complete owner-captured RG8 plane")
	require(packet.get("sha256")==digest(cells),"native capture integrity")
	var after: Dictionary = worker.paint_state()
	require(after.tick==before.tick and after.generation==before.generation and after.revision==before.revision,
		"capture grants no native tick or mutation")
	var result := save_bytes(label+"-native-material.rg8",cells)
	for name: String in ["generation","native_generation","tick","revision","native_boundary_usec","capture_usec"]:
		result[name] = packet.get(name)
	return result


func endpoint(label: String) -> Dictionary:
	await RenderingServer.frame_post_draw
	var result := {"boundary":scalar_boundary(),"native_material":await native_material_capture(label)}
	var geometry: Array = []
	var physical_values := PackedFloat64Array()
	var body_index := 0
	for body: RigidBody2D in host.physical_actor_session.bodies():
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		physical_values.append_array(PackedFloat64Array(transform_values(pose)))
		physical_values.append_array(PackedFloat64Array([velocity.x,velocity.y,angular,body.mass,body.inertia,body.gravity_scale]))
		var shapes: Array = []
		for child: Node in body.get_children():
			if child is CollisionPolygon2D:
				require(false,"unknown polygon collision shape cannot be omitted from complete geometry")
			if not child is CollisionShape2D: continue
			var shape := {"class":child.shape.get_class(),"local_transform":transform_values(child.transform),"disabled":child.disabled}
			if child.shape is RectangleShape2D: shape["size"] = value_copy(child.shape.size)
			elif child.shape is CircleShape2D: shape["radius"] = child.shape.radius
			else: require(false,"complete original rectangle/circle collision geometry")
			shapes.append(shape)
		require(not shapes.is_empty(),"every original physical body has complete known collision geometry")
		require(shapes.size()==PhysicsServer2D.body_get_shape_count(body.get_rid()),
			"complete recorded collision geometry equals actual PhysicsServer shape count")
		geometry.append({"body_index":body_index,"collision_layer":body.collision_layer,"collision_mask":body.collision_mask,
			"mass":body.mass,"inertia":body.inertia,"gravity_scale":body.gravity_scale,"shapes":shapes})
		body_index += 1
	result["geometry"] = geometry
	result["geometry_sha256"] = digest(var_to_bytes(geometry))
	result["physical_values"] = Array(physical_values)
	result["physical_values_raw"] = save_bytes(label+"-body-float64.bin",physical_values.to_byte_array())
	result["display_frame"] = value_copy(host.workbench_display_frame())
	result["submitted_overlay_parts"] = value_copy(host.physical_actor_overlay._parts)
	result["submitted_overlay_mapping"] = {"origin":value_copy(host.physical_actor_overlay._origin),
		"view_size":value_copy(host.physical_actor_overlay._view_size),"position":value_copy(host.physical_actor_overlay.position),
		"size":value_copy(host.physical_actor_overlay.size),"visible":host.physical_actor_overlay.visible,
		"outlines":host.physical_actor_overlay.outlines}
	result["published_terrain"] = {"revision":host.latest_snapshot.hard_surface_revision,
		"installed_revision":host.last_hard_surface_revision,"pending_chunks":host.rapier_bridge.pending_hard_surface_chunks(),
		"rectangles_valid":host.latest_snapshot.hard_surface_rectangles_valid,
		"chunk_rectangles_valid":host.latest_snapshot.hard_surface_chunk_rectangles_valid,
		"rectangles":Array(host.latest_snapshot.hard_surface_rectangles),
		"chunk_rectangles":Array(host.latest_snapshot.hard_surface_chunk_rectangles)}
	result["native_response"] = value_copy(host.tower_context.get("workbench_gcr",{}))
	result["rapier_response"] = value_copy(host.physical_actor_session.bridge.last_application)
	result["world_shader"] = shader_record(host.world_shader,label+"-world")
	result["emission_shader"] = shader_record(host.glow_source_shader,label+"-emission")
	var histories := {}
	for slot: String in ["current","previous"]:
		var texture: Texture2D = host.texture if slot=="current" else host.previous_texture
		var image := texture.get_image()
		var expected: PackedByteArray = host._presentation_current_bytes if slot=="current" else host._presentation_previous_bytes
		require(image!=null and image.get_format()==host.image.get_format() and image.get_data()==expected,
			"actual "+slot+" material input equals immutable CPU history")
		histories[slot] = {"source":value_copy(texture),"cpu_sha256":digest(expected),
			"image":image_record(label+"-"+slot+".rg8",image)}
	result["histories"] = histories
	result["main_image"] = image_record(label+"-main.rgba",root.get_texture().get_image())
	result["emission_image"] = image_record(label+"-emission.rgba",host.glow_viewport.get_texture().get_image())
	result["native_full_physical_hash_available"] = false
	return result


func fixed_steps() -> void:
	var setup: Dictionary = recipe("kestrel",2)
	for installation: int in range(2):
		if not await install(setup): return
		if not require(await wait_for(func() -> bool: return host.paused and not ui.step_pending and authoritative_material_current()),
			"ordinary physical installation is paused and authoritative"): return
	ui.set_camera(2)
	for ignored: int in range(8): await process_frame
	before_block = await endpoint("before")
	if not require(failures.is_empty() and host.physical_actor_session.bodies().size()==2,"exact original two-body population"): return
	var started := Time.get_ticks_usec()
	for index: int in range(STEP_COUNT):
		var before := scalar_boundary()
		var requested := Time.get_ticks_usec()
		if not require(ui.step_once(),"ordinary public physical Step admitted"): return
		var frames: Array[Dictionary] = []
		var previous := requested
		while ui.step_pending and Time.get_ticks_usec()-requested<WATCHDOG_MS*1000:
			await process_frame
			var now := Time.get_ticks_usec()
			frames.append({"interval_usec":now-previous,"process_frame":Engine.get_process_frames(),
				"rendered_frame":Engine.get_frames_drawn()})
			previous = now
		var acknowledged := Time.get_ticks_usec()
		var after := scalar_boundary()
		var completed: bool = not ui.step_pending and after.native_tick==before.native_tick+1 \
			and after.session_tick==before.session_tick+1 and after.manual_steps==before.manual_steps+1
		require(completed,"exactly one original native, session and Rapier tick")
		require(after.generation==before.generation and after.physical_epoch==before.physical_epoch
			and after.session==before.session and after.body_count==2,"actual owner and two-body roster retained")
		require(authoritative_material_current(),"completed authoritative material before Step acknowledgement")
		require(not host.simulation_worker.has_failed() and not host.latest_snapshot.simulation_failed,
			"physical/native owner healthy")
		observations.append({"index":index,"elapsed_usec":acknowledged-requested,"before":before,"after":after,"frames":frames})
		if not completed or not failures.is_empty(): return
	block_elapsed_usec = Time.get_ticks_usec()-started
	after_block = await endpoint("after")
	after_block["recipe_sha256"] = JSON.stringify(setup).sha256_text()
	require(before_block.geometry_sha256==after_block.geometry_sha256,"complete collision geometry retained through motion")
	require(before_block.physical_values_raw.sha256!=after_block.physical_values_raw.sha256,
		"actual body state evolves under original physical Steps")


func run() -> void:
	if not output_dir.is_empty(): DirAccess.make_dir_recursive_absolute(output_dir)
	source_bytes = record_source()
	root.size = Vector2i(1600,900)
	require(DisplayServer.get_name()!="headless" and not output_dir.is_empty(),"actual graphical body comparison with durable output")
	require(source_arm in ["B","C"],"explicit immutable source arm")
	require(Engine.get_version_info().get("hash","")=="5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88"
		and Engine.physics_ticks_per_second==60,"original exact Godot and 60 Hz physics cadence")
	require(OS.get_environment("CYBERSAND_PALETTE_MATERIAL_DOMAIN")=="0","same explicit literal palette path")
	for flag: String in ["CYBERSAND_VAPOUR_NATIVE_SCAN","CYBERSAND_EXACT_MATERIAL_UPLOAD","CYBERSAND_EXPERIMENTAL_EMISSION_REUSE"]:
		require(OS.get_environment(flag)==("1" if source_arm=="C" else ""),"launch-only source selector: "+flag)
	if failures.is_empty():
		require(change_scene_to_file("res://feature_launcher.tscn")==OK,"ordinary feature launcher")
		await scene_changed
		current_scene.launch("shared_workbench")
		await scene_changed
		host = current_scene
		ui = host.shared_workbench
		if require(await wait_for(func() -> bool: return ui!=null and not ui.applied.is_empty()),"ordinary Workbench ready"):
			await fixed_steps()
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	require(not is_instance_valid(host),"ordinary physical owner naturally retires")
	require(observations.size()==STEP_COUNT,"all fixed original body Steps completed")
	require(record_source()==source_bytes,"all executed sources/runtime unchanged")
	var file := FileAccess.open(output_dir.path_join("live-body-fixed-steps.json"),FileAccess.WRITE)
	require(file!=null,"durable body comparison result opens")
	var report := {"schema":"cybersand.006c.main-live-body-fixed-steps.v1","source_arm":source_arm,
		"assertions":assertions,"failures":failures,"source_hashes":source_bytes,"engine":Engine.get_version_info(),
		"adapter":RenderingServer.get_video_adapter_name(),"rows":observations,"before":before_block,"after":after_block,
		"block_elapsed_usec":block_elapsed_usec,"original_acceptance":false,"gpu_timing":false,"physical_gpu":false,
		"physics_ticks_per_second":Engine.physics_ticks_per_second,"engine_max_fps":Engine.max_fps,
		"native_full_physical_hash_available":false,
		"physical_hash_limit":"Original persistent freeze/status refuses live body-pinned Worlds; this observer retains that refusal and records complete material plus actual body/geometry values instead.",
		"scope":"Additional original Kestrel/barrel/Sand recipe through public paused Steps; not original full physics-play or original23 shader qualification"}
	if file!=null:
		file.store_string(JSON.stringify(report,"  ")+"\n")
		file.close()
	print("LIVE_BODY_FIXED_STEPS_006C ",JSON.stringify({"checks":assertions,"failures":failures,"steps":observations.size()}))
	quit(0 if failures.is_empty() else 1)
