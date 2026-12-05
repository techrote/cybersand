extends SceneTree

const Main = preload("res://scripts/main.gd")
const Policy = preload("res://scripts/adaptive_material_publication.gd")
const Publisher = preload("res://scripts/blit_material_publisher.gd")
const Palette = preload("res://scripts/palette_shader_selector.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const EXTENT := Vector2i(512,512)
var failures: int = 0
var checks: int = 0
var output: String = ""
var observations: Array[Dictionary] = []


class AckProbe extends "res://scripts/simulation_worker.gd":
	var serials: Array[int] = []
	func acknowledge_render_snapshot(serial: int) -> void:
		serials.append(serial)


func _initialize() -> void:
	output = OS.get_environment("CYBERSAND_NATIVE_PRESENTATION_EVIDENCE")
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("NATIVE_PRESENTATION_RENDER: "+detail)


func _make(mode: String, channels: int) -> Dictionary:
	var host: Control = Main.new()
	var ack := AckProbe.new()
	host.simulation_worker = ack
	host.shared_workbench = Control.new()
	host.world_extent = EXTENT
	host.render_channels = channels
	host.render_image_format = Image.FORMAT_R8 if channels == 1 else Image.FORMAT_RG8
	host.image = Image.create(EXTENT.x,EXTENT.y,false,host.render_image_format)
	host._material_publication_mode = mode
	host.cadence_lod_enabled = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(193,129)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var terrain := TextureRect.new()
	terrain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	terrain.stretch_mode = TextureRect.STRETCH_SCALE
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.size = Vector2(viewport.size)
	viewport.add_child(terrain)
	var material := ShaderMaterial.new()
	material.shader = Palette.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	terrain.material = material
	host.world_view = terrain
	host.world_shader = material
	host.create_render_textures()
	host._bind_material_texture_consumers()
	material.set_shader_parameter("world_size_px",Vector2(EXTENT))
	material.set_shader_parameter("view_size_px",Vector2(EXTENT)+Vector2(7,9))
	material.set_shader_parameter("camera_origin_px",Vector2(-3.25,-2.75))
	material.set_shader_parameter("player_origin_px",Vector2(-2000,-2000))
	material.set_shader_parameter("snapshot_blend",0.5)
	material.set_shader_parameter("presentation_time_override",12.25)
	material.set_shader_parameter("condition_projection_enabled",1.0)
	material.set_shader_parameter("material_lut",Appearance.create_texture())
	material.set_shader_parameter("material_program_lut",Appearance.create_program_texture())
	return {"host":host,"ack":ack,"viewport":viewport}


func _snapshot(serial: int, channels: int, rect: Rect2i, value: int) -> CyberSimulationSnapshot:
	var packet := CyberSimulationSnapshot.new()
	packet.render_snapshot_serial = serial
	packet.render_world_generation = 7
	packet.render_tick_index = serial
	packet.world_revision = serial
	packet.render_generated_usec = Time.get_ticks_usec()
	packet.render_channels = channels
	packet.render_full_refresh = rect == Rect2i(Vector2i.ZERO,EXTENT)
	packet.render_patch_rectangles = PackedInt32Array([rect.position.x,rect.position.y,rect.size.x,rect.size.y,0,rect.size.x*channels])
	var patch := Image.create(rect.size.x,rect.size.y,false,Image.FORMAT_R8 if channels == 1 else Image.FORMAT_RG8)
	patch.fill(Color8(value,(value*7)%256,0))
	packet.render_patch_cells = patch.get_data()
	return packet


func _gpu(texture: Texture2D, expected: PackedByteArray) -> bool:
	var read: Image = texture.get_image()
	return read != null and read.get_size() == EXTENT and read.get_data() == expected


func _case(channels: int) -> void:
	var baseline: Dictionary = _make("full",channels)
	var candidate: Dictionary = _make("adaptive",channels)
	var a: Control = baseline.host
	var b: Control = candidate.host
	var serial: int = 0
	var expected: Image = a.image.duplicate()
	var initial_frame := PackedByteArray()
	for index: int in range(Policy.SPARSE_RUN+Policy.SPARSE_RUN+3):
		serial += 1
		var rect := Rect2i(64+index%4,64,2,2)
		if index == Policy.SPARSE_RUN+1:
			rect = Rect2i(Vector2i.ZERO,EXTENT)
		var packet: CyberSimulationSnapshot = _snapshot(serial,channels,rect,3+index%5)
		var previous: PackedByteArray = expected.get_data()
		expected.blit_rect(Image.create_from_data(rect.size.x,rect.size.y,false,a.render_image_format,packet.render_patch_cells),
			Rect2i(Vector2i.ZERO,rect.size),rect.position)
		a.consume_render_snapshot(packet)
		b.consume_render_snapshot(packet)
		var expected_bytes: PackedByteArray = expected.get_data()
		check(a.image.get_data() == expected_bytes and b.image.get_data() == expected_bytes,"exact CPU source")
		check(a._presentation_previous_bytes == previous and b._presentation_previous_bytes == previous,"exact CPU history")
		check(b.last_uploaded_render_snapshot_serial == serial and candidate.ack.serials.size() == serial,
			"one accepted ACK per serial")
		var state: Dictionary = b.material_publication_status()
		var boundary: bool = index in [0,Policy.SPARSE_RUN-2,Policy.SPARSE_RUN-1,Policy.SPARSE_RUN,Policy.SPARSE_RUN+1,Policy.SPARSE_RUN+2,2*Policy.SPARSE_RUN+2]
		if boundary:
			check(_gpu(a.texture,expected_bytes) and _gpu(a.previous_texture,previous),"baseline first GPU histories")
			check(_gpu(b.texture,expected_bytes) and _gpu(b.previous_texture,previous),"candidate first GPU histories")
			await process_frame
			await RenderingServer.frame_post_draw
			var full_frame: Image = baseline.viewport.get_texture().get_image()
			var adaptive_frame: Image = candidate.viewport.get_texture().get_image()
			check(full_frame != null and adaptive_frame != null and not full_frame.is_empty() and full_frame.get_data() == adaptive_frame.get_data(),
				"actual material palette framebuffer equivalence")
			if full_frame != null:
				if index == 0:
					initial_frame = full_frame.get_data()
				elif index == Policy.SPARSE_RUN+1:
					check(not initial_frame.is_empty() and full_frame.get_data() != initial_frame,
						"dense edit changes actual displayed framebuffer")
			if not output.is_empty() and full_frame != null and adaptive_frame != null:
				full_frame.save_png(output.path_join("r%d-%03d-full.png" % [channels*8,serial]))
				adaptive_frame.save_png(output.path_join("r%d-%03d-adaptive.png" % [channels*8,serial]))
			observations.append({"channels":channels,"serial":serial,"publication":state})
		if index < Policy.SPARSE_RUN-1:
			check(state.backend == "full","compact before sparse admission")
		elif index < Policy.SPARSE_RUN+1:
			check(state.backend == "blit","stable sparse uses drawable")
		else:
			check(state.backend == "full" and state.adaptive.phase == "compact_locked","dense fallback remains compact")
	check(b.material_publication_status().adaptive.promotions == 1 and b.material_publication_status().adaptive.demotions == 1,
		"exact transition population")
	var before: PackedByteArray = b.image.get_data()
	var rid: RID = b.texture.get_rid()
	var rejected := _snapshot(serial+1,channels,Rect2i(1,1,2,2),4)
	rejected.render_patch_cells = PackedByteArray([0])
	b.consume_render_snapshot(rejected)
	check(b.image.get_data() == before and b.texture.get_rid() == rid and candidate.ack.serials.size() == serial,
		"invalid payload changes neither visible plane nor ACK")
	for entry: Dictionary in [baseline,candidate]:
		entry.viewport.queue_free()
		entry.host.shared_workbench.free()
		entry.host.free()
	await process_frame


func _run() -> void:
	check(Publisher.supported_driver(),"actual desktop Compatibility backend required")
	if failures > 0:
		quit(1)
		return
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	for channels: int in [1,2]:
		await _case(channels)
	var report := {"assertions":checks,"failures":failures,"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_video_adapter_name(),"godot":Engine.get_version_info(),"observations":observations,
		"scope":"Synthetic exact-source Main texture and framebuffer witnesses; readbacks perturb timing; no physical GPU claim."}
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("receipt.json"),FileAccess.WRITE)
		if file == null:
			check(false,"evidence receipt writable")
		else:
			file.store_string(JSON.stringify(report,"\t"))
			file.close()
	print("NATIVE_PRESENTATION_RENDER: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
