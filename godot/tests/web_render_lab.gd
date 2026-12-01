extends Node

## Isolated renderer apparatus. The staging helper packages the actual source
## palette/LUT and a git-pinned baseline, without loading any simulation World.
## Frame callbacks and CPU submission are not GPU completion measurements.
const Appearance = preload("res://scripts/material_appearance_lut.gd")
const WEB_PREFIX: String = "#define CYBER_WEB_PALETTE\n#define CYBER_BOUNDED_CROSSFADE\n"
const VIEW_SIZE := Vector2i(960,540)
const PARITY_SIZE := Vector2i(192,128)
const ORDER: Array[String] = ["baseline","candidate","candidate","baseline"]
var report: Dictionary = {"schema":"cybersand-web-render-lab-v1", "terminal":false,
	"failures":[], "parity":[], "render_trials":[], "phase":"initializing",
	"scope":"Isolated production palette/LUT raster: no native World, Rapier, Workbench or simulation-throughput measurement. Frame intervals are opportunities observed after draw submission. GPU timings are reported only when supplied by the renderer. Hosted software rendering is not owner GPU acceptance."}
var shaders: Dictionary = {}
var palette: ImageTexture
var program: ImageTexture
var frame_count: int = 32
var output_path: String = "user://web-render-lab.json"
var parity_only: bool = false
var detailed: bool = false
var selected_case: String = ""


func _ready() -> void:
	_run.call_deferred()


func _publish() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.cybersandRenderLab="+JSON.stringify(report),true)


func _configure() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--render-lab-output="): output_path = argument.trim_prefix("--render-lab-output=")
		elif argument.begins_with("--render-lab-frames="): frame_count = clampi(int(argument.trim_prefix("--render-lab-frames=")),8,120)
		elif argument.begins_with("--render-lab-case="): selected_case = argument.trim_prefix("--render-lab-case=")
		elif argument == "--render-lab-parity-only": parity_only = true
		elif argument == "--render-lab-detailed": detailed = true
	if OS.has_feature("web"):
		var query: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(Object.fromEntries(new URLSearchParams(location.search)))",true)))
		if query is Dictionary:
			parity_only = query.get("parity_only","") == "1"
			detailed = query.get("detailed","") == "1"
			selected_case = str(query.get("case",""))
			frame_count = clampi(int(query.get("frames",str(frame_count))),8,120)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _hash(data: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(data)
	return hasher.finish().hex_encode()


func _distribution(values: Array) -> Dictionary:
	if values.is_empty(): return {"count":0, "median":null, "p95":null, "p99":null, "max":null}
	var ordered := values.duplicate()
	ordered.sort()
	var total: float = 0.0
	for value: Variant in values: total += float(value)
	var middle: int = ordered.size()/2
	return {"count":ordered.size(), "mean":total/ordered.size(),
		"median":float(ordered[middle]) if ordered.size()%2 else (float(ordered[middle-1])+float(ordered[middle]))*0.5,
		"p95":ordered[mini(ordered.size()-1,ceili(0.95*ordered.size())-1)],
		"p99":ordered[mini(ordered.size()-1,ceili(0.99*ordered.size())-1)], "max":ordered[-1]}


func _cell(target: Image, x: int, y: int, material: int, condition: int) -> void:
	target.set_pixel(x,y,Color(float(material)/255.0,float(condition)/255.0,0,1))


func _planes(kind: String, side: int) -> Array[Image]:
	var current := Image.create_empty(side,side,false,Image.FORMAT_RG8)
	var previous := Image.create_empty(side,side,false,Image.FORMAT_RG8)
	for y: int in range(side):
		for x: int in range(side):
			var condition: int = (x*17+y*29)%256
			var material: int = 0
			var old_material: int = 0
			if kind == "atlas":
				material = ((x/4)+(y/4)*16)%Appearance.MATERIAL_COUNT
				old_material = (material+1)%Appearance.MATERIAL_COUNT
			elif kind == "empty_after_water":
				old_material = 3
			elif kind == "empty":
				pass
			elif kind == "sparse":
				if x > side/3 and x < side/2 and y > side/2:
					material = 3 if y%4 else 2
				old_material = 3 if (x+7)%31 < 2 else 0
			elif kind == "water":
				material = 0 if (x+y)%5 == 0 else 3
				old_material = 3 if (x+y+1)%5 else 2
			else:
				material = [1,2,3,7,8,12,16,24,28,33,36,56][((x/16)+(y/16))%12]
				old_material = [3,2,0,1][(x+y)%4]
			_cell(current,x,y,material,condition)
			_cell(previous,x,y,old_material,255-condition)
	return [current,previous]


func _surface(shader: Shader, planes: Array[Image], size: Vector2i, blend: float,
		water_mode: float = 2.0, clipped: bool = false) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var current := ImageTexture.create_from_image(planes[0])
	var previous := ImageTexture.create_from_image(planes[1])
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("world_size_px",Vector2(planes[0].get_size()))
	material.set_shader_parameter("view_size_px",Vector2(planes[0].get_size()))
	material.set_shader_parameter("view_rect_uv",Vector4(0.1,0.1,0.8,0.8) if clipped else Vector4(0,0,1,1))
	material.set_shader_parameter("camera_origin_px",Vector2(0.25,-0.25) if clipped else Vector2.ZERO)
	material.set_shader_parameter("player_origin_px",Vector2(-100,-100))
	material.set_shader_parameter("condition_projection_enabled",1.0)
	material.set_shader_parameter("water_presentation_mode",water_mode)
	material.set_shader_parameter("snapshot_blend",blend)
	material.set_shader_parameter("presentation_time_override",1.25)
	material.set_shader_parameter("current_world_texture",current)
	material.set_shader_parameter("previous_world_texture",previous)
	material.set_shader_parameter("material_lut",palette)
	material.set_shader_parameter("material_program_lut",program)
	material.set_shader_parameter("material_lut_size",Vector2(Appearance.ATLAS_WIDTH,Appearance.ATLAS_HEIGHT))
	var rect := TextureRect.new()
	rect.size = Vector2(size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.texture = current
	rect.material = material
	viewport.add_child(rect)
	add_child(viewport)
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(),true)
	return {"viewport":viewport, "material":material, "current":current, "previous":previous}


func _pixels(surface: Dictionary) -> PackedByteArray:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var value: Image = surface.viewport.get_texture().get_image()
	if value == null or value.is_empty(): return PackedByteArray()
	value.convert(Image.FORMAT_RGBA8)
	return value.get_data()


func _parity(kind: String, blend: float, water_mode: float, clipped: bool = false) -> void:
	var planes: Array[Image] = _planes(kind,64)
	var start: int = Time.get_ticks_usec()
	var original: Dictionary = _surface(shaders.baseline,planes,PARITY_SIZE,blend,water_mode,clipped)
	var before: PackedByteArray = await _pixels(original)
	original.viewport.queue_free()
	original.clear()
	await get_tree().process_frame
	var changed: Dictionary = _surface(shaders.candidate,planes,PARITY_SIZE,blend,water_mode,clipped)
	var after: PackedByteArray = await _pixels(changed)
	changed.viewport.queue_free()
	changed.clear()
	await get_tree().process_frame
	var different: int = 0
	var maximum: int = 0
	if before.size() == after.size():
		for index: int in range(before.size()):
			var error: int = absi(int(before[index])-int(after[index]))
			if error > 0: different += 1
			maximum = maxi(maximum,error)
	var ok: bool = before.size() == PARITY_SIZE.x*PARITY_SIZE.y*4 and before == after
	report.parity.append({"case":kind,"blend":blend,"water_mode":water_mode,"clipped_fractional_view":clipped,
		"rgba8_bytes":before.size(),"baseline_sha256":_hash(before),"candidate_sha256":_hash(after),
		"differing_components":different,"maximum_component_error":maximum,"exact":ok,
		"wall_usec":Time.get_ticks_usec()-start})
	if not ok: report.failures.append("Raster parity failed: %s blend=%s mode=%s clipped=%s" % [kind,blend,water_mode,clipped])
	_publish()


func _trial(kind: String, planes: Array[Image], arm: String, ordinal: int, blend: float) -> void:
	var start: int = Time.get_ticks_usec()
	var surface: Dictionary = _surface(shaders[arm],planes,VIEW_SIZE,blend)
	var viewport: SubViewport = surface.viewport
	for _warmup: int in range(8): await RenderingServer.frame_post_draw
	var warmup_usec: int = Time.get_ticks_usec()-start
	var intervals: Array[float] = []
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	var last: int = Time.get_ticks_usec()
	for _frame: int in range(frame_count):
		await RenderingServer.frame_post_draw
		var now: int = Time.get_ticks_usec()
		intervals.append(float(now-last)/1000.0)
		last = now
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport.get_viewport_rid()))
		var gpu_ms: float = RenderingServer.viewport_get_measured_render_time_gpu(viewport.get_viewport_rid())
		if gpu_ms > 0.0: gpu.append(gpu_ms)
	var value: Image = viewport.get_texture().get_image()
	value.convert(Image.FORMAT_RGBA8)
	report.render_trials.append({"case":kind,"arm":arm,"ordinal":ordinal,"blend":blend,
		"world_size":[planes[0].get_width(),planes[0].get_height()],"viewport_size":[VIEW_SIZE.x,VIEW_SIZE.y],
		"warmup_frames":8,"warmup_wall_usec":warmup_usec,"measured_frames":frame_count,
		"frame_interval_ms":_distribution(intervals),"renderer_cpu_ms":_distribution(cpu),
		"renderer_gpu_ms":_distribution(gpu),"frame_interval_samples_ms":intervals,
		"renderer_cpu_samples_ms":cpu,"renderer_gpu_nonzero_samples_ms":gpu,"raster_sha256":_hash(value.get_data()),
		"scope":"Stable uploaded textures; draw-only callback intervals. Renderer timer values are backend observations; absent/zero GPU samples are unavailable, not zero cost."})
	viewport.queue_free()
	surface.clear()
	await get_tree().process_frame
	_publish()


func _finish() -> void:
	report["ok"] = report.failures.is_empty()
	report.terminal = true
	report.phase = "complete"
	_publish()
	var handle := FileAccess.open(output_path,FileAccess.WRITE)
	if handle != null:
		handle.store_string(JSON.stringify(report,"\t"))
		handle.close()
	print("WEB_RENDER_LAB "+JSON.stringify(report))
	if not OS.has_feature("web"): get_tree().quit(0 if report.ok else 1)


func _run() -> void:
	_configure()
	report["engine"] = Engine.get_version_info()
	report["web"] = OS.has_feature("web")
	report["display_server"] = DisplayServer.get_name()
	report["renderer"] = RenderingServer.get_current_rendering_driver_name()
	report["adapter"] = RenderingServer.get_video_adapter_name() if DisplayServer.get_name() != "headless" else "unavailable"
	report["quality"] = "detailed" if detailed else "efficient"
	report["source_manifest"] = JSON.parse_string(FileAccess.get_file_as_string("res://source-manifest.json"))
	if DisplayServer.get_name() == "headless":
		report.failures.append("Actual drawing is required; headless DisplayServer cannot qualify raster or render timing.")
		_finish()
		return
	for arm: String in ["baseline","candidate"]:
		var source := FileAccess.get_file_as_string("res://"+arm+".gdshader.txt")
		if source.is_empty(): report.failures.append("Missing source shader: "+arm)
		var shader := Shader.new()
		shader.code = ("" if detailed else "#define CYBER_EFFICIENT_PALETTE\n")+WEB_PREFIX+source
		shaders[arm] = shader
	if not report.failures.is_empty():
		_finish()
		return
	palette = Appearance.create_texture()
	program = Appearance.create_program_texture()
	report.phase = "pixel_parity"
	_publish()
	for kind: String in ["atlas","water","sparse","empty","empty_after_water"]:
		for blend: float in [0.0,0.5,1.0,1.25]:
			await _parity(kind,blend,2.0)
	for water_mode: float in [0.0,1.0,2.0]:
		await _parity("water",1.0,water_mode,true)
	var distinct_rasters := {}
	for row: Dictionary in report.parity: distinct_rasters[row.baseline_sha256] = true
	report["distinct_baseline_rasters"] = distinct_rasters.size()
	if distinct_rasters.size() < 8:
		report.failures.append("The baseline failed to render distinct material/coverage/blend witnesses; identical fallback pixels cannot establish parity.")
	if report.failures.is_empty() and not parity_only:
		report.phase = "draw_only_abba"
		_publish()
		for kind: String in ["empty","sparse","water","dense","empty_after_water"]:
			if not selected_case.is_empty() and kind != selected_case: continue
			var planes: Array[Image] = _planes(kind,512)
			for ordinal: int in range(ORDER.size()): await _trial(kind,planes,ORDER[ordinal],ordinal,1.0)
		if selected_case.is_empty():
			var planes: Array[Image] = _planes("water",512)
			for ordinal: int in range(ORDER.size()): await _trial("water_blending",planes,ORDER[ordinal],ordinal,0.5)
	_finish()
