extends SceneTree

# Controlled Main + real worker journal + drawn palette fixture. Synthetic
# capture packets, not native simulation throughput or physical GPU timings.
const Main = preload("res://scripts/main.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
const Palette = preload("res://scripts/palette_shader_selector.gd")
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const FRAMES := 96
var failures: int = 0
var mode: String = ""
var extent := Vector2i.ZERO
var host: Control
var worker: CyberSimulationWorker
var oracle: Image
var viewport: SubViewport
var material: ShaderMaterial
var serial: int = 0
var revision: int = 0
var rows: Array[Dictionary] = []
var recovery_captures: int = 0
var synthetic_input_bytes: int = 0
var output: String = ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error("PRESENTATION_BENCH: "+detail)


func _hash(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()


func _append(rect: Rect2i, cells: PackedByteArray, full: bool) -> void:
	serial += 1
	synthetic_input_bytes += cells.size()
	worker._append_native_render_packet({"serial":serial,"channels":2,"full_refresh":full,
		"rectangles":PackedInt32Array([rect.position.x,rect.position.y,rect.size.x,rect.size.y,0,rect.size.x*2]),
		"cells":cells})
	if worker._pending_render_recovery_required:
		# The oracle supplies the same complete bytes that a native recapture
		# would contain. Its cost is NOT a native capture measurement.
		recovery_captures += 1
		serial += 1
		var complete: PackedByteArray = oracle.get_data()
		synthetic_input_bytes += complete.size()
		worker._append_native_render_packet({"serial":serial,"channels":2,"full_refresh":true,
			"rectangles":PackedInt32Array([0,0,extent.x,extent.y,0,extent.x*2]),"cells":complete})


func _produce(index: int) -> void:
	var rect := Rect2i(64+(index%9)*3,64,4,4)
	var count: int = 257 if index in [59,60,80] else 1
	for inner: int in range(count):
		if index == 0 or index == 72:
			rect = Rect2i(Vector2i.ZERO,extent)
		elif count > 1:
			rect = Rect2i(67+(inner%2),65+(inner%2),4,4)
		var patch := Image.create(rect.size.x,rect.size.y,false,Image.FORMAT_RG8)
		patch.fill(Color8(3+(index+inner)%5,(index*7+inner*11)%256,0))
		oracle.blit_rect(patch,Rect2i(Vector2i.ZERO,rect.size),rect.position)
		_append(rect,patch.get_data(),rect == Rect2i(Vector2i.ZERO,extent))


func _mount() -> void:
	root.size = Vector2i(960,720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	host = Main.new()
	worker = Worker.new()
	worker._workbench_extent = extent
	worker._render_pending_compact = mode == "compact"
	host.simulation_worker = worker
	host.shared_workbench = Control.new()
	host.world_extent = extent
	host.render_channels = 2
	host.render_image_format = Image.FORMAT_RG8
	host.image = Image.create(extent.x,extent.y,false,Image.FORMAT_RG8)
	oracle = host.image.duplicate()
	host._material_publication_mode = "adaptive" if mode == "adaptive" else "full"
	host.cadence_lod_enabled = true
	viewport = SubViewport.new()
	viewport.size = Vector2i(640,360)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var terrain := TextureRect.new()
	terrain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	terrain.stretch_mode = TextureRect.STRETCH_SCALE
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.size = Vector2(viewport.size)
	viewport.add_child(terrain)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.texture = viewport.get_texture()
	display.size = Vector2(640,360)
	root.add_child(display)
	material = ShaderMaterial.new()
	material.shader = Palette.for_current_renderer(load("res://shaders/material_palette.gdshader"))
	terrain.material = material
	host.world_view = terrain
	host.world_shader = material
	host.create_render_textures()
	host._bind_material_texture_consumers()
	material.set_shader_parameter("world_size_px",Vector2(extent))
	material.set_shader_parameter("view_size_px",Vector2(mini(extent.x,640),mini(extent.y,360)))
	material.set_shader_parameter("view_rect_uv",Vector4(0,0,1,1))
	material.set_shader_parameter("player_origin_px",Vector2(-4096,-4096))
	material.set_shader_parameter("snapshot_blend",0.5)
	material.set_shader_parameter("presentation_time_override",12.25)
	material.set_shader_parameter("condition_projection_enabled",1.0)
	material.set_shader_parameter("material_lut",Appearance.create_texture())
	material.set_shader_parameter("material_program_lut",Appearance.create_program_texture())


func _run() -> void:
	mode = OS.get_environment("CYBERSAND_PRESENTATION_BENCH_MODE")
	output = OS.get_environment("CYBERSAND_PRESENTATION_BENCH_OUTPUT")
	var dimensions: PackedStringArray = OS.get_environment("CYBERSAND_PRESENTATION_BENCH_EXTENT").split("x")
	if dimensions.size() == 2:
		extent = Vector2i(int(dimensions[0]),int(dimensions[1]))
	check(mode in ["full","compact","adaptive"] and extent in [Vector2i(512,512),Vector2i(2048,1024),
		Vector2i(2048,2048),Vector2i(4096,1024),Vector2i(8192,1024)] and not output.is_empty(),
		"registered arm and extent")
	check(DisplayServer.get_name() != "headless","graphical execution")
	if failures > 0:
		quit(1)
		return
	var started: int = Time.get_ticks_usec()
	_mount()
	await process_frame
	await RenderingServer.frame_post_draw
	var startup: int = Time.get_ticks_usec()-started
	var previous_draw: int = Time.get_ticks_usec()
	var previous_expected: PackedByteArray
	for index: int in range(FRAMES):
		await process_frame
		if index == FRAMES-1: previous_expected = oracle.get_data()
		var input_started: int = Time.get_ticks_usec()
		_produce(index)
		var produced: int = Time.get_ticks_usec()
		worker._refresh_published_render_payload()
		var packet := CyberSimulationSnapshot.new()
		packet.render_snapshot_serial = worker._pending_render_snapshot_serial
		packet.render_world_generation = 1
		revision += 1
		packet.world_revision = revision
		packet.render_tick_index = revision
		packet.render_generated_usec = produced
		packet.render_channels = 2
		packet.render_full_refresh = worker._pending_render_full_refresh
		packet.render_patch_rectangles = worker._published_render_patch_rectangles
		packet.render_patch_cells = worker._published_render_patch_cells
		worker._published_snapshot = packet
		var handed: int = Time.get_ticks_usec()
		host.consume_render_snapshot(packet)
		var uploaded: int = Time.get_ticks_usec()
		check(worker._acknowledged_render_snapshot_serial == packet.render_snapshot_serial and
			host.last_uploaded_render_snapshot_serial == packet.render_snapshot_serial,"actual Main/worker ACK")
		check(not worker._pending_render_recovery_required,"journal recovery completes")
		worker._clear_pending_render_patches()
		var origin := Vector2((index*73)%maxi(1,extent.x-mini(extent.x,640)+1),
			(index*31)%maxi(1,extent.y-mini(extent.y,360)+1))
		material.set_shader_parameter("camera_origin_px",origin)
		await RenderingServer.frame_post_draw
		var drawn: int = Time.get_ticks_usec()
		rows.append({"index":index,"frame_interval_usec":drawn-previous_draw,"synthetic_produce_usec":produced-input_started,
			"handoff_usec":handed-produced,"main_upload_usec":uploaded-handed,"upload_to_observed_draw_usec":drawn-uploaded,
			"input_to_observed_draw_usec":drawn-input_started,"patches":packet.render_patch_rectangles.size()/6,
			"patch_bytes":packet.render_patch_cells.size(),"serial":packet.render_snapshot_serial,
			"recovery_captures":recovery_captures,"pending_compactions":worker._render_pending_compactions,
			"pending_removed_rectangles":worker._render_pending_removed_rectangles,
			"publication":host.material_publication_status(),"camera_origin":[origin.x,origin.y],
			"godot_memory_bytes":Performance.get_monitor(Performance.MEMORY_STATIC)})
		previous_draw = drawn
	var current: Image = host.texture.get_image()
	var previous: Image = host.previous_texture.get_image()
	var frame: Image = viewport.get_texture().get_image()
	var expected: PackedByteArray = oracle.get_data()
	check(current != null and current.get_data() == expected and host.image.get_data() == expected,"exact final current")
	check(previous != null and previous.get_data() == previous_expected,"exact final preceding history")
	check(frame != null and not frame.is_empty(),"actual drawn framebuffer")
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	if frame != null:
		check(frame.save_png(output.get_basename()+".png") == OK,"framebuffer saved")
	var file := FileAccess.open(output,FileAccess.WRITE)
	check(file != null,"receipt file writable")
	if file != null:
		file.store_string(JSON.stringify({"mode":mode,"extent":[extent.x,extent.y],"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
			"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
			"startup_usec":startup,"failures":failures,"current_hash":_hash(expected),"previous_hash":_hash(previous_expected),
			"frame_hash":_hash(frame.get_data()) if frame != null else "","synthetic_input_bytes":synthetic_input_bytes,
			"recovery_captures":recovery_captures,"pending_compactions":worker._render_pending_compactions,
			"pending_compaction_usec":worker._render_pending_compaction_usec,
			"scope":"synthetic exact Main and actual worker journal, no native capture/solver or physical scanout claim","rows":rows},"\t"))
		file.close()
	print("PRESENTATION_BENCH: %d frames, %d failures"%[rows.size(),failures])
	host.shared_workbench.free()
	host.free()
	quit(0 if failures == 0 else 1)
