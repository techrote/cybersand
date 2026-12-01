extends Node

## Actual texture upload API experiment. No World, native extension or Rapier.
## ImageTexture API elapsed time is CPU admission; frame waits are not GPU fences.
const VIEW_SIZE := Vector2i(128,128)
const WARMUP_SAMPLES: int = 3
var sample_count: int = 16
var selected_side: int = 0
var format_name: String = "RG8"
var image_format: Image.Format = Image.FORMAT_RG8
var channels: int = 2
var output_path: String = "user://web-upload-lab.json"
var report := {"schema":"cybersand-web-upload-lab-v1","terminal":false,"ok":false,
	"phase":"initializing","failures":[],"upload_trials":[],
	"scope":"Isolated Godot RG8 or RGBA8 ImageTexture creation/update API clocks. RG8 matches the product material-plane byte layout; synthetic payload preparation does not measure native rendering. No World, Rapier or simulation rate. CPU upload admission is not GPU completion. Cloud only."}


func _ready() -> void:
	_run.call_deferred()


func _publish() -> void:
	if OS.has_feature("web"):
		# Reuse the isolated renderer host's receipt transport, with a distinct schema.
		JavaScriptBridge.eval("window.cybersandRenderLab="+JSON.stringify(report),true)


func _configure() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--upload-lab-output="): output_path = argument.trim_prefix("--upload-lab-output=")
		elif argument.begins_with("--upload-lab-samples="): sample_count = int(argument.trim_prefix("--upload-lab-samples="))
		elif argument.begins_with("--upload-lab-side="): selected_side = int(argument.trim_prefix("--upload-lab-side="))
		elif argument.begins_with("--upload-lab-format="): format_name = argument.trim_prefix("--upload-lab-format=").to_upper()
	if OS.has_feature("web"):
		var query: Variant = JSON.parse_string(str(JavaScriptBridge.eval("JSON.stringify(Object.fromEntries(new URLSearchParams(location.search)))",true)))
		if query is Dictionary:
			sample_count = int(query.get("frames",str(sample_count)))
			selected_side = int(query.get("case","0"))
			format_name = str(query.get("format","rg8")).to_upper()
	if format_name == "RGBA8":
		image_format = Image.FORMAT_RGBA8
		channels = 4
	elif format_name != "RG8": report.failures.append("Upload format must be rg8 or rgba8")
	if sample_count < 8 or sample_count > 32: report.failures.append("Upload samples must be in [8,32]")
	if selected_side not in [0,512,1024,2048]: report.failures.append("Upload side must be 512, 1024 or 2048, or zero for all")
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func _hash(bytes: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(bytes)
	return hasher.finish().hex_encode()


func _distribution(values: Array) -> Dictionary:
	if values.is_empty(): return {"count":0,"median":null,"p95":null,"p99":null,"max":null}
	var ordered := values.duplicate()
	ordered.sort()
	var middle: int = ordered.size()/2
	return {"count":ordered.size(),
		"median":ordered[middle] if ordered.size()%2 else (float(ordered[middle-1])+float(ordered[middle]))*0.5,
		"p95":ordered[ceili(ordered.size()*0.95)-1],"p99":ordered[ceili(ordered.size()*0.99)-1],"max":ordered[-1]}


func _payload(side: int, seed: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(side*side*channels)
	bytes.fill(seed)
	# Distinct corner/channel markers complement the changing whole-plane fill.
	for offset: int in [0,(side-1)*channels,(side*side-side)*channels,(side*side-1)*channels]:
		bytes[offset] = (seed+17)%256
		bytes[offset+1] = (seed+71)%256
		if channels == 4:
			bytes[offset+2] = (seed+143)%256
			bytes[offset+3] = 255
	return bytes


func _memory() -> Dictionary:
	var tracked: int = OS.get_static_memory_usage()
	var capacity: Variant = null
	if OS.has_feature("web"):
		capacity = JavaScriptBridge.eval("typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.HEAPU8 ? engine.rtenv.HEAPU8.buffer.byteLength : null",true)
	return {"godot_static_bytes":tracked if tracked > 0 else null,
		"wasm_linear_capacity_bytes":int(capacity) if (capacity is int or capacity is float) and float(capacity) > 0.0 else null,
		"scope":"Godot tracked allocations and WASM addressable capacity only; no native live-use, physical commitment, GPU residency or process RSS claim"}


func _surface(texture: ImageTexture) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := TextureRect.new()
	rect.size = Vector2(VIEW_SIZE)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.texture = texture
	viewport.add_child(rect)
	add_child(viewport)
	return viewport


func _readback(texture: ImageTexture, expected: PackedByteArray) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var image: Image = texture.get_image()
	var api_usec: int = Time.get_ticks_usec()-started
	var observed := PackedByteArray()
	var format: int = -1
	if image != null:
		format = image.get_format()
		observed = image.get_data()
	var exact: bool = format == image_format and observed == expected
	var row := {"readback_api_usec":api_usec,"readback_and_equality_usec":Time.get_ticks_usec()-started,
		"exact":exact,"bytes":observed.size(),"expected_sha256":_hash(expected),"observed_sha256":_hash(observed),
		"requested_format":format_name,"requested_format_enum":image_format,"observed_format_enum":format,
		"format_conversion_used":false,
		"scope":"Actual texture.get_image readback API can block for prior GPU work. Its elapsed time is separate from upload admission and frame waits; equality/hashing are outside measured upload intervals."}
	if image != null and format != image_format:
		started = Time.get_ticks_usec()
		image.convert(image_format)
		row["format_conversion_used"] = true
		row["conversion_api_usec"] = Time.get_ticks_usec()-started
		var converted: PackedByteArray = image.get_data()
		row["converted_bytes_exact"] = converted == expected
		row["converted_sha256"] = _hash(converted)
		row["conversion_scope"] = "Separate channel-conversion witness; exact remains false and cannot claim raw-format byte parity."
	return row


func _update(image: Image, texture: ImageTexture, side: int, ordinal: int) -> Dictionary:
	var seed: int = (ordinal*19+53)%251+1
	var started: int = Time.get_ticks_usec()
	var bytes: PackedByteArray = _payload(side,seed)
	var payload_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	image.set_data(side,side,false,image_format,bytes)
	var image_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	texture.update(image)
	var admission_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return {"ordinal":ordinal,"seed":seed,"payload_bytes":bytes.size(),
		"payload_prepare_usec":payload_usec,"image_prepare_usec":image_usec,
		"texture_prepare_usec":payload_usec+image_usec,"update_api_usec":admission_usec,
		"two_draw_callback_wait_usec":Time.get_ticks_usec()-started}


func _trial(side: int) -> void:
	var row := {"side":side,"pixels":side*side,"channels":channels,"format":format_name,
		"payload_bytes":side*side*channels,"viewport_size":[VIEW_SIZE.x,VIEW_SIZE.y],
		"warmup_count":WARMUP_SAMPLES,"measured_count":sample_count,
		"before":_memory(),"warmup":[],"samples":[],
		"scope":"Fresh ImageTexture per extent; warm updates reuse one Image and texture with new synthetic known payloads. RG8 is the product's 2-byte/cell format; RGBA8 is a 4-byte/pixel control. Two draw callbacks separate updates without certifying GPU completion."}
	var started: int = Time.get_ticks_usec()
	var initial: PackedByteArray = _payload(side,37)
	var payload_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	var image := Image.create_from_data(side,side,false,image_format,initial)
	var image_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	var texture := ImageTexture.create_from_image(image)
	var create_usec: int = Time.get_ticks_usec()-started
	started = Time.get_ticks_usec()
	var viewport: SubViewport = _surface(texture)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	row["cold"] = {"payload_prepare_usec":payload_usec,"image_prepare_usec":image_usec,
		"create_texture_api_usec":create_usec,"surface_and_two_callbacks_usec":Time.get_ticks_usec()-started,
		"readback":_readback(texture,initial),"memory":_memory()}
	initial = PackedByteArray()
	for index: int in range(WARMUP_SAMPLES):
		row.warmup.append(await _update(image,texture,side,index))
	for index: int in range(sample_count):
		row.samples.append(await _update(image,texture,side,index+WARMUP_SAMPLES))
	var last_seed: int = row.samples[-1].seed
	row["warm_readback"] = _readback(texture,_payload(side,last_seed))
	row["after_uploads"] = _memory()
	row["distribution_usec"] = {}
	for key: String in ["payload_prepare_usec","image_prepare_usec","texture_prepare_usec","update_api_usec","two_draw_callback_wait_usec"]:
		var samples: Array = []
		for sample: Dictionary in row.samples: samples.append(sample[key])
		row.distribution_usec[key] = _distribution(samples)
	row["ok"] = row.cold.readback.exact and row.warm_readback.exact
	if not row.ok: report.failures.append(format_name+" strict texture readback mismatch at side "+str(side))
	viewport.queue_free()
	viewport = null
	image = null
	texture = null
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	row["after_retirement"] = _memory()
	report.upload_trials.append(row)
	_publish()


func _finish() -> void:
	report.ok = report.failures.is_empty()
	report.terminal = true
	report.phase = "complete"
	_publish()
	var file := FileAccess.open(output_path,FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"\t"))
		file.close()
	print("WEB_UPLOAD_LAB "+JSON.stringify(report))
	if not OS.has_feature("web"): get_tree().quit(0 if report.ok else 1)


func _run() -> void:
	_configure()
	report["engine"] = Engine.get_version_info()
	report["web"] = OS.has_feature("web")
	report["display_server"] = DisplayServer.get_name()
	report["renderer"] = RenderingServer.get_current_rendering_driver_name()
	report["adapter"] = RenderingServer.get_video_adapter_name() if DisplayServer.get_name() != "headless" else "unavailable"
	report["source_manifest"] = JSON.parse_string(FileAccess.get_file_as_string("res://source-manifest.json"))
	if DisplayServer.get_name() == "headless": report.failures.append("Actual texture/rendering backend is required; headless cannot qualify upload")
	if report.failures.is_empty():
		report.phase = format_name.to_lower()+"_texture_upload"
		_publish()
		for side: int in [512,1024,2048]:
			if selected_side == 0 or side == selected_side: await _trial(side)
	_finish()
