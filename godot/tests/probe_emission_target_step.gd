extends "res://tests/probe_paused_step_lifetime.gd"
## Cache-specific graphical observations around the exact inherited native
## completion, duplicate delivery, held reset claim and ordinary stop/join.
## The base fixture and its production authority checks are unchanged.
const EmissionReuse = preload("res://scripts/emission_presentation_reuse.gd")
const Emission = preload("res://shaders/material_emission.gdshader")
const HdrReadback = preload("res://tests/hdr_framebuffer_readback.gd")
const BASE_SHA := "8e2175bab3427ca00f4b770adcd03b4c46c9bff076709e01f39cd85c6b813581"
var cache_rows: Array[Dictionary] = []
var cache_installs: int = 0
var cache_hdr = HdrReadback.new()
var cache_reference: Dictionary = {}
var cache_helper: RefCounted
var cache_transport: Dictionary = {}
var cache_last_install: Dictionary = {}

const CameraMain = preload("res://scripts/main.gd")
const CACHE_VIEW_PRESETS: Array[Vector2i] = [Vector2i(320,180),Vector2i(480,270),Vector2i(640,360),Vector2i(960,540)]
var cache_camera_rows: Array[Dictionary] = []

func cache_callback_inventory() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for index: int in range(2):
		var value: ImageTexture = host.texture if index==0 else host.previous_texture
		var record: Dictionary = host._palette_domain_certificate._known(value)
		for connection: Dictionary in value.changed.get_connections():
			var callback: Callable = connection.get("callable",Callable())
			var owner: Object = callback.get_object()
			var native_plain: bool = callback.is_custom() and callback.get_method()==&"TextureRect::_texture_changed" \
				and callback.get_bound_arguments_count()==0 and callback.get_unbound_arguments_count()==0 \
				and is_instance_valid(owner) and owner.get_class()=="TextureRect" and owner.get_script()==null
			var kind: String = "foreign"
			if int(connection.get("flags",0))==0:
				if callback==record.get("callback",Callable()): kind="publication"
				elif callback==Callable(host._vapour_source_certificate,"_texture_changed"): kind="vapour"
				elif native_plain and index==0 and owner==host.world_view and host.world_view.texture==value: kind="main"
				elif native_plain and owner==host._palette_presentation_cache.drawable \
					and host._palette_presentation_cache.active and owner.texture==value: kind="grid"
			rows.append({"slot":"current" if index==0 else "previous","kind":kind,
				"flags":int(connection.get("flags",0)),"method":str(callback.get_method()),"custom":callback.is_custom(),
				"bound":callback.get_bound_arguments_count(),"unbound":callback.get_unbound_arguments_count(),
				"object_id":owner.get_instance_id() if is_instance_valid(owner) else 0,
				"object_class":owner.get_class() if is_instance_valid(owner) else "invalid",
				"scripted":owner.get_script()!=null if is_instance_valid(owner) else true,
				"texture_id":value.get_instance_id(),
				"bound_texture_id":int(callback.get_bound_arguments()[0]) if kind=="publication" and callback.get_bound_arguments_count()==1 else 0,
				"object_path":str(owner.get_path()) if owner is Node and owner.is_inside_tree() else "",
				"texture_rid":value.get_rid().get_id()})
	return rows

func cache_camera_state() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var paint: Dictionary = live_worker.paint_state()
	var extent: Vector2i = paint.get("extent",Vector2i.ZERO)
	var view: Vector2i = host.current_view_size
	var gate: Dictionary = live_worker.gate_state()
	return {"view":[view.x,view.y],"view_index":host.view_size_index,
		"palette_requested":host._palette_cache_requested,
		"grid_active":host._palette_presentation_cache.active,"grid_reason":host._palette_presentation_cache.reason,
		"grid_drawable_id":host._palette_presentation_cache.drawable.get_instance_id(),
		"main_drawable_id":host.world_view.get_instance_id(),
		"certificate_id":host._palette_domain_certificate.get_instance_id(),
		"companion_id":host._vapour_source_certificate.get_instance_id(),
		"callbacks":cache_callback_inventory(),
		"held_claim":bool(gate.get("extracted",false)) and not bool(gate.get("returned",false)),
		"frontier":{"generation":snapshot.render_world_generation,"tick":snapshot.tick_index,
			"revision":snapshot.world_revision,"simulation_revision":snapshot.simulation_world_revision,
			"extent":[extent.x,extent.y],"current_sha256":bytes_sha(host._presentation_current_bytes),
			"previous_sha256":bytes_sha(host._presentation_previous_bytes)}}

func cache_direct_camera(label: String) -> bool:
	# Only the ordinary camera control changes. The original small Water World,
	# native work and callback authority remain unchanged. Never cycle while a
	# real native preclaim is held; reset calls this only after its owner returned.
	if not require(CameraMain.VIEW_SIZE_PRESETS==CACHE_VIEW_PRESETS,"exact four original camera presets"): return false
	if not require(idle() and image_current(),"camera precondition starts at the actual paused image frontier"): return false
	var before: Dictionary = cache_camera_state()
	if not require(not bool(before.held_claim) and bool(before.palette_requested),
		"ordinary requested palette policy and unheld native owner before camera precondition"): return false
	for callback: Dictionary in before.callbacks:
		if not require(callback.kind!="foreign","camera precondition refuses any unidentified publication callback"): return false
	var grid_count: int = 0
	for callback: Dictionary in before.callbacks:
		if callback.kind=="grid": grid_count+=1
	if label=="install_1" and not require(bool(before.grid_active) and grid_count>0,
		"actual first small Water fixture has the original live grid TextureRect consumer"): return false
	var transitions: Array[Dictionary] = []
	for index: int in range(CACHE_VIEW_PRESETS.size()):
		if not host._palette_presentation_cache.active \
			and host._palette_presentation_cache.reason=="direct_path_cheaper_or_capacity": break
		if not require(host.cycle_view_size(),"ordinary camera cycle admitted without native work"): return false
		await process_frame
		await process_frame
		var observed: Dictionary = cache_camera_state()
		if not require(observed.frontier==before.frontier and not bool(observed.held_claim),
			"ordinary camera cycle preserves native generation/tick/revision and both immutable images"): return false
		transitions.append(observed)
	var after: Dictionary = cache_camera_state()
	if not require(after.frontier==before.frontier and not bool(after.held_claim)
		and bool(after.palette_requested) and not bool(after.grid_active)
		and after.grid_reason=="direct_path_cheaper_or_capacity",
		"original direct-render cost policy reached without changing the native fixture"): return false
	for callback: Dictionary in after.callbacks:
		if not require(callback.kind!="foreign" and callback.kind!="grid",
			"original inactive grid consumer retired before returned emission reuse"): return false
	var row: Dictionary = {"label":label,"before":before,"transitions":transitions,"after":after,
		"only_ordinary_camera_control":true,"maximum_cycles":4,"native_frontier_unchanged":true,
		"original_main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"original_cache_sha256":FileAccess.get_sha256("res://scripts/palette_presentation_cache.gd")}
	cache_camera_rows.append(row)
	print("EMISSION_TARGET_STEP_CAMERA ",JSON.stringify(row))
	return failures.is_empty()

func cache_target() -> void:
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.use_hdr_2d = true
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	var shader := Shader.new()
	shader.code = Emission.code
	var material := ShaderMaterial.new()
	material.shader = shader
	var drawable := ColorRect.new()
	drawable.material = material
	viewport.add_child(drawable)
	cache_reference = {"viewport":viewport,"source":drawable,"material":material}

func cache_state() -> Dictionary:
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	return {"generation":snapshot.render_world_generation,"tick":snapshot.tick_index,
		"revision":snapshot.world_revision,"simulation_revision":snapshot.simulation_world_revision,
		"uploaded_generation":host.last_uploaded_world_generation,"uploaded_revision":host.last_uploaded_revision,
		"current_rid":host.texture.get_rid().get_id(),"previous_rid":host.previous_texture.get_rid().get_id(),
		"target_rid":host.glow_viewport.get_texture().get_rid().get_id(),
		"current_sha256":bytes_sha(host._presentation_current_bytes),
		"previous_sha256":bytes_sha(host._presentation_previous_bytes),
		"program_rid":host.material_appearance_program.get_rid().get_id(),
		"publication_count":host._palette_domain_certificate.publication_count,
		"domain":host._palette_domain_certificate.pair_domain(host.texture,host.previous_texture).hex_encode()}

func cache_raw(name: String, image: Image) -> Dictionary:
	if not require(image != null and not image.is_empty(),"actual Step target HDR image exists: "+name): return {}
	var bytes: PackedByteArray = image.get_data()
	var finite: bool = true
	var positive: bool = false
	for offset: int in range(0,bytes.size(),4):
		var value: float = bytes.decode_float(offset)
		finite = finite and is_finite(value)
		positive = positive or value > 0.0
	require(finite,"actual Step target HDR remains finite: "+name)
	var filename: String = name+".rgbaf"
	var path: String = output_directory.path_join(filename)
	var file: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	if require(file != null,"Step target raw frame opens"):
		file.store_buffer(bytes)
		file.close()
		require(FileAccess.get_file_as_bytes(path)==bytes,"Step target raw frame readback")
	return {"file":filename,"sha256":bytes_sha(bytes),"bytes":bytes.size(),
		"size":[image.get_width(),image.get_height()],"format":image.get_format(),"finite":finite,"positive":positive}

func cache_wait_return(label: String) -> bool:
	var began: int = int(host._emission_presentation_reuse.status().guarded_reuses)
	var deadline: int = Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<deadline:
		var status: Dictionary = host._emission_presentation_reuse.status()
		if image_current() and bool(status.active) and int(status.guarded_reuses)>=began+2:
			return true
		await process_frame
	return require(false,label+" did not observe actual returned emission reuse: "+str(host._emission_presentation_reuse.status()))

func cache_row(label: String) -> bool:
	if not await cache_wait_return(label): return false
	var state: Dictionary = cache_state()
	var before: Dictionary = host._emission_presentation_reuse.status().duplicate(true)
	var size: Vector2i = host.glow_viewport.size
	cache_reference.viewport.size = size
	cache_reference.source.size = Vector2(size)
	for parameter: String in EmissionReuse.DEFAULTS:
		var value: Variant = host.glow_source_shader.get_shader_parameter(parameter)
		cache_reference.material.set_shader_parameter(parameter,value)
	cache_reference.material.set_shader_parameter("world_texture",host.texture)
	cache_reference.material.set_shader_parameter("material_program_lut",host.material_appearance_program)
	cache_reference.material.set_shader_parameter("presentation_time_override",host.glow_source_shader.get_shader_parameter("presentation_time_override"))
	cache_reference.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await process_frame
	cache_reference.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var literal: Image = await cache_hdr.read(cache_reference.viewport.get_texture(),size)
	var retained: Image = await cache_hdr.read(host.glow_viewport.get_texture(),size)
	var a: Dictionary = cache_raw(label+"-literal",literal)
	var b: Dictionary = cache_raw(label+"-retained",retained)
	var exact: bool = not a.is_empty() and not b.is_empty() and a.sha256==b.sha256 and a.bytes==b.bytes
	require(exact,"actual Step lifetime target equals the complete literal emission output: "+label)
	require(cache_state()==state,"immutable Step input epoch remains exact through returned HDR readback: "+label)
	var after: Dictionary = host._emission_presentation_reuse.status().duplicate(true)
	require(bool(after.active) and int(after.guarded_reuses)>int(before.guarded_reuses),
		"actual guarded reuse continued through Step HDR readback: "+label)
	require(host.glow_enabled and host.glow_overlay.visible
		and host.glow_overlay.texture==host.glow_viewport.get_texture(),
		"original glow and live composite remain enabled during Step lifetime")
	var row: Dictionary = {"label":label,"state":state,"before":before,"after":after,
		"literal":a,"retained":b,"exact":exact,"glow_enabled":host.glow_enabled,
		"composite_visible":host.glow_overlay.visible}
	cache_rows.append(row)
	print("EMISSION_TARGET_STEP_ROW ",JSON.stringify(row))
	return failures.is_empty()

func install_material_fixture(moving: bool) -> bool:
	if not await super.install_material_fixture(moving): return false
	if cache_reference.is_empty():
		require(DisplayServer.get_name()!="headless"
			and RenderingServer.get_current_rendering_driver_name()=="opengl3_angle",
			"actual graphical ANGLE Step lifetime required")
		require(OS.get_environment("CYBERSAND_EXPERIMENTAL_EMISSION_REUSE")=="1"
			and host._emission_presentation_reuse_requested,"explicit actual Main emission reuse opt-in")
		require(FileAccess.get_sha256("res://tests/probe_paused_step_lifetime.gd")==BASE_SHA,
			"exact executed original real-owner lifetime seam is preserved")
		cache_helper = host._emission_presentation_reuse
		cache_hdr.initialize(root)
		cache_transport = await cache_hdr.self_test()
		require(bool(cache_transport.get("ok",false)),"original exact HDR transport for Step lifetime")
		print("EMISSION_TARGET_STEP_HDR_CONTROL ",JSON.stringify(cache_transport))
		cache_target()
	cache_installs += 1
	if not await cache_direct_camera("install_"+str(cache_installs)): return false
	if not await cache_row("install_"+str(cache_installs)): return false
	cache_last_install = cache_rows.back().duplicate(true)
	return failures.is_empty()

func one_step(label: String,moving: bool) -> bool:
	var before: Dictionary = cache_state()
	var fills: int = int(cache_helper.status().fills)
	if not await super.one_step(label,moving): return false
	if not await cache_row("changed_step_complete"): return false
	var after: Dictionary = cache_rows.back().state
	require(int(after.generation)==int(before.generation) and int(after.tick)==int(before.tick)+1,
		"cached target follows the same genuine single completed native Step")
	require(after.current_sha256!=before.current_sha256 and int(cache_helper.status().fills)>fills,
		"changed native material requires a new returned emission fill before reuse")
	return failures.is_empty()

func deliver_completion(label: String) -> bool:
	if label=="late_completion_after_replacement":
		if not await cache_direct_camera("reset_completed"): return false
	# The inherited owner consumes the actual retained packet and proves its
	# stale/duplicate rejection before any material, Step or publication change.
	if not await cache_wait_return(label+" before delivery"): return false
	var before: Dictionary = cache_state()
	var fills: int = int(cache_helper.status().fills)
	if not await super.deliver_completion(label): return false
	if not await cache_row(label): return false
	require(cache_state()==before and int(cache_helper.status().fills)==fills,
		"rejected immutable completion leaves the current returned target intact: "+label)
	return failures.is_empty()

func queue_at_actual_claim(label: String) -> bool:
	if not await super.queue_at_actual_claim(label): return false
	var gate_before: Dictionary = live_worker.gate_state()
	require(bool(gate_before.get("extracted",false)) and not bool(gate_before.get("returned",false)),
		"actual native preclaim remains held before graphical observation")
	if not await cache_row("held_"+label): return false
	var gate_after: Dictionary = live_worker.gate_state()
	require(bool(gate_after.get("extracted",false)) and not bool(gate_after.get("returned",false))
		and not bool(gate_after.get("timed_out",false)),
		"actual returned emission observation did not release or expire the native claim")
	return failures.is_empty()

func gate_cancel_with_real_reset() -> bool:
	if not await super.gate_cancel_with_real_reset(): return false
	if not await cache_row("reset_completed"): return false
	var after: Dictionary = cache_rows.back().state
	var before: Dictionary = cache_last_install.state
	require(int(after.generation)>int(before.generation) and int(after.tick)==0
		and after.current_rid!=before.current_rid and after.previous_rid!=before.previous_rid,
		"genuine pending-Step cancellation installed a new World and both immutable histories")
	require(int(cache_helper.status().fills)>int(cache_last_install.after.fills),
		"canceling reset required a new actual returned target fill")
	return failures.is_empty()

func close_at_real_claim() -> void:
	# The exact inherited method installs its final fixture, reaches the actual
	# owner claim, invokes normal Main exit, and verifies stop/cancel/join plus
	# the retained immutable packet hashes. No test-side owner field is changed.
	await super.close_at_real_claim()
	var status: Dictionary = cache_helper.status().duplicate(true) if cache_helper!=null else {}
	require(not status.is_empty() and bool(status.get("retired",false)) and not bool(status.get("active",true)) and status.get("reason","")=="retired"
		and not RenderingServer.frame_post_draw.is_connected(Callable(cache_helper,"_returned")),
		"normal stop/join retires the actual cached target and returned-frame observer")
	if not cache_reference.is_empty():
		var retired_reference: SubViewport = cache_reference.viewport
		retired_reference.queue_free()
		await process_frame
		require(not is_instance_valid(retired_reference),"literal Step target also retires naturally")
	var result: Dictionary = {"schema":"cybersand.emission-target-step.correctness.v1",
		"rows":cache_rows,"camera_preconditions":cache_camera_rows,"installs":cache_installs,"checks":checks,"failures":failures,
		"retired_status":status,"natural_shutdown":not is_instance_valid(host)
			and not live_worker._thread.is_started(),"actual_claims":live_worker.gate_history(),
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"fixture_sha256":FileAccess.get_sha256(get_script().resource_path),
		"base_fixture_sha256":FileAccess.get_sha256("res://tests/probe_paused_step_lifetime.gd"),
		"helper_sha256":FileAccess.get_sha256("res://scripts/emission_presentation_reuse.gd"),
		"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"shader_sha256":FileAccess.get_sha256("res://shaders/material_emission.gdshader"),
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll"),
		"engine":Engine.get_version_info(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_video_adapter_name(),"hdr_transport":cache_transport,
		"original_mature_qualification":false,"performance_qualification":false,
		"scope":"Actual cached zero-emission Water target during inherited real pending Step/reset/stale delivery/stop; nonzero HDR is separately required"}
	print("EMISSION_TARGET_STEP_RESULT ",JSON.stringify(result))
