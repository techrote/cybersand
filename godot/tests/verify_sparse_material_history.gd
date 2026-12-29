extends SceneTree

## Vulkan-only readback of Main's ordinary large Workbench publisher. Keep
## simulation paused while exercising its six-word upload boundary. Neither
## picture is recreated between edits. Readbacks are outside timing captures.
const Maps := preload("res://scripts/workbench_exemplar_maps.gd")
const EXTENT := Vector2i(4096, 2048)
const EMPTY := Color8(0, 0, 0, 0)
var host: Control
var reference: Image
var records := []
var failure := ""


func _initialize() -> void:
	run.call_deferred()


func require(ok: bool, label: String) -> bool:
	if not ok and failure.is_empty():
		failure = label
		push_error(label)
	return ok


func ready_when(condition: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec() + 120000
	while not condition.call():
		if not require(Time.get_ticks_msec() < deadline, label): return false
		await process_frame
	return true


func matches(texture: Texture2D, expected: PackedByteArray, label: String) -> bool:
	var actual := texture.get_image()
	return require(actual != null and actual.get_format() == Image.FORMAT_RGBA8 \
		and actual.get_size() == EXTENT and actual.get_data() == expected, label + " RGBA8 readback")


func publish(label: String, area: Rect2i, color: Color, mode: String) -> bool:
	var preceding := reference.get_data()
	reference.fill_rect(area, color)
	var patch := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
	patch.fill(color)
	var regions := PackedInt32Array([area.position.x, area.position.y, area.size.x, area.size.y, 0, area.size.x * 4])
	if not require(host.upload_texture_patches(regions, patch.get_data(), host.last_uploaded_revision + 1, 4),
			label + " publication"): return false
	await RenderingServer.frame_post_draw
	var status: Dictionary = host.material_publication_status()
	records.append([label, status.mode, status.submitted_bytes])
	if not require(status.requested_mode == "auto" and status.backend == "spans" and status.fallback_reason.is_empty(),
			label + " keeps the default sparse publisher"): return false
	if not require(status.mode == mode and status.submitted_bytes > 0, label + " uses " + mode): return false
	if mode == "spans" and not require(status.submitted_bytes < 4096, label + " stays sparse"): return false
	return matches(host.texture, reference.get_data(), label + " current") \
		and matches(host.previous_texture, preceding, label + " previous")


func exercise() -> bool:
	if not require(RenderingServer.get_current_rendering_driver_name() == "vulkan" \
			and RenderingServer.get_rendering_device() != null, "Vulkan device required"): return false
	if not require(OS.get_environment("CYBERSAND_MATERIAL_PUBLICATION").is_empty() \
			and OS.get_environment("CYBERSAND_DIAG_FULL_IMAGE_SLOTS").is_empty() \
			and not OS.get_cmdline_user_args().has("--compact-spans"), "default publication settings required"): return false
	set_meta("cybersand_feature", "shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	if not await ready_when(func() -> bool: return host.shared_workbench != null \
			and not host.shared_workbench.applied.is_empty() and not host.shared_workbench.busy(), "Workbench ready"): return false
	var wb: Control = host.shared_workbench
	var row: Dictionary = Maps.read("shutter")
	row.start_breakable = true
	if not require(wb.ensure_strata().load_document(Maps.make(row, wb.session_policy()), false), "Shutter loaded"): return false
	Maps._present.call_deferred(wb, row, wb._pending_request_serial)
	if not await ready_when(func() -> bool: return wb.breakable.awake and host.paused \
			and host.world_extent == EXTENT and host.material_relief.visible, "lit Tower XL paused"): return false
	await RenderingServer.frame_post_draw
	var initial: Dictionary = host.material_publication_status()
	print("Tower XL ", host.world_extent, " publication=", initial.requested_mode, " backend=", initial.backend)
	if not require(initial.backend == "spans" and initial.requested_mode == "auto" \
			and host.texture is Texture2DRD and host.previous_texture is Texture2DRD \
			and host.texture != host.previous_texture and host.render_channels == 4,
			"default large RGBA8 Workbench uses two sparse histories"): return false
	reference = host.image.duplicate()
	if not matches(host.texture, reference.get_data(), "initial current"): return false
	if not matches(host.previous_texture, host._material_previous_cpu_image().get_data(), "initial previous"): return false

	# The other slot still owes the initial map. Change its far corner,
	# then straddle a 64-cell tile boundary and retain the high material byte.
	if not await publish("corner", Rect2i(4095, 2047, 1, 1), Color8(54, 37, 1, 255), "tiles"): return false
	if not await publish("seam", Rect2i(1791, 573, 3, 1), Color8(55, 19, 1, 255), "spans"): return false
	# This partial update exceeds the packet budget. The next sparse input
	# still owes that rectangle to the other slot. Only then can spans resume.
	if not await publish("dense", Rect2i(64, 960, 2048, 640), Color8(56, 22, 1, 255), "tiles"): return false
	if not await publish("erase seam", Rect2i(1791, 573, 3, 1), EMPTY, "tiles"): return false
	if not await publish("erase dense", Rect2i(127, 1023, 2, 2), EMPTY, "spans"): return false
	return await publish("erase corner", Rect2i(4095, 2047, 1, 1), EMPTY, "spans")


func run() -> void:
	var ok := await exercise()
	print("SPARSE_MATERIAL_HISTORY ", JSON.stringify({"ok":ok, "failure":failure, "edits":records,
		"adapter":RenderingServer.get_video_adapter_name(), "driver":RenderingServer.get_current_rendering_driver_name()}))
	if is_instance_valid(host):
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if ok else 1)
