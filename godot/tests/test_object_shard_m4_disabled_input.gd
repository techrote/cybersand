extends SceneTree

# Ordinary launch control. No opt-in argument, attached material owner or direct
# erase API is used; real mouse events traverse the mounted canvas signal.
const Setup = preload("res://scripts/workbench_setup.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var host: Control
var bench: Control
var checks: int = 0
var failures: Array[String] = []
var evidence: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("M4_DISABLED_INPUT: "+label)
	return value

func _until(predicate: Callable, label: String) -> bool:
	var deadline: int = Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await process_frame
	return _check(predicate.call(),label)

func _installed() -> bool:
	return host.shared_workbench!=null and not host.shared_workbench.applied.is_empty() \
		and not host.shared_workbench.busy() and host.pending_microscenario_apply.is_empty() \
		and host.image!=null

func _local(position: Vector2i) -> Vector2:
	var screen: Vector2 = host.presentation_camera_screen_transform()*(Vector2(position)+Vector2(0.5,0.5))
	return host._world_view_screen_transform().affine_inverse()*screen

func _pointer_mapping(position: Vector2i, local: Vector2) -> bool:
	# Independently read the uniforms used by the terrain shader. The injector
	# uses the submitted camera; its oracle does not invert that camera helper.
	var shader: ShaderMaterial = host.world_shader
	var origin: Vector2 = shader.get_shader_parameter("world_zero_screen")
	var units: Vector2 = shader.get_shader_parameter("world_units_per_screen_pixel")
	var screen: Vector2 = host._world_view_screen_transform()*local
	var sample: Vector2 = screen.floor()+Vector2(0.5,0.5)
	var mapped: Vector2i = Vector2i(((sample-origin)*units).floor())
	var submitted: Vector2i = host.world_cell_from_local_point(local,true)
	evidence.pointer_mapping = {"requested":position,"event_local":local,"physical_sample":sample,
		"shader_origin":origin,"shader_units":units,"shader_cell":mapped,"submitted_cell":submitted,
		"viewport_extent":root.size,"content_rect":host.view_content_rect(),
		"world_generation":host.last_uploaded_world_generation,"world_revision":host.last_uploaded_revision,
		"render_serial":host.last_uploaded_render_snapshot_serial,
		"scope":"actual shader/input sample; headless viewport geometry is not renderer qualification"}
	return _check(mapped==position and submitted==position,
		"ordinary injected pointer independently addresses the requested shader cell")

func _cell(position: Vector2i) -> int:
	if host.image==null or not Rect2i(Vector2i.ZERO,host.image.get_size()).has_point(position): return -1
	return roundi(host.image.get_pixelv(position).r*255.0)

func _run() -> void:
	# At Godot's default 64x64 headless size, most World cells have no physical
	# sample. Use the same representative input geometry as the live-input tests.
	if DisplayServer.get_name()=="headless": root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	if not await _until(_installed,"ordinary Workbench installed without Structures flag"):
		await _finish(); return
	bench = host.shared_workbench
	_check(not bench.object_shard_m4_port.enabled and not host.object_shard_m4_runtime.enabled,
		"ordinary launch has no enabled structural editing authority")
	var setup: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	setup.edits = [[0,464,512,48,1],[236,236,40,40,1]]
	if not _check(bench.apply(setup),"ordinary authored Wall control admitted") \
		or not await _until(_installed,"ordinary Wall control installed"):
		await _finish(); return
	bench.set_camera(2)
	await process_frame
	await process_frame
	# Overview can show fewer physical pixels than World cells on a small
	# window. Preserve the exact target; use the ordinary zoom control before
	# asking the GUI to address a cell that may have no Overview pixel sample.
	var before_local: Vector2 = _local(Vector2i(256,256))
	var before_sample: Vector2 = (host._world_view_screen_transform()*before_local).floor()+Vector2(0.5,0.5)
	var before_origin: Vector2 = host.world_shader.get_shader_parameter("world_zero_screen")
	var before_units: Vector2 = host.world_shader.get_shader_parameter("world_units_per_screen_pixel")
	evidence.overview_pointer_mapping = {"requested":Vector2i(256,256),"event_local":before_local,
		"physical_sample":before_sample,"shader_origin":before_origin,"shader_units":before_units,
		"shader_cell":Vector2i(((before_sample-before_origin)*before_units).floor()),
		"submitted_cell":host.world_cell_from_local_point(before_local,true),
		"viewport_extent":root.size,"view_size":host.current_view_size,
		"submitted_view_size":host.workbench_presentation_frame.get("view_size",Vector2i.ZERO)}
	bench.zoom_by(-1,before_local)
	if not await _until(func(): return host.workbench_presentation_frame.get("view_size",Vector2i.ZERO)==host.current_view_size,
		"ordinary supported zoom reaches the submitted camera before exact-cell input"):
		await _finish(); return
	evidence.zoomed_camera = {"viewport_extent":root.size,"view_size":host.current_view_size,
		"submitted_view_size":host.workbench_presentation_frame.get("view_size",Vector2i.ZERO)}
	_check(_cell(Vector2i(256,256))==1,"ordinary target starts as actual Wall material")
	bench._tool.select(0)
	bench._brush.value = 4
	if not _pointer_mapping(Vector2i(256,256),_local(Vector2i(256,256))):
		await _finish(); return
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = _local(Vector2i(256,256))
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
		host.world_view.gui_input.emit(event)
		await process_frame
	await _until(func(): return _cell(Vector2i(256,256))==0,"ordinary right-button eraser applies through production input")
	_check(_cell(Vector2i(270,256))==1,"ordinary erase preserves material outside its radius")
	_check(not bench.object_shard_m4_port.enabled and not host.object_shard_m4_runtime.enabled,
		"ordinary pointer use does not silently enable Structures")
	_check(host.object_shard_m4_runtime.bridge.bodies.is_empty(),"ordinary erase creates no hidden material bodies")
	await _finish()

func _finish() -> void:
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	print(JSON.stringify({"schema":"objectshard-m4-disabled-input-v1","checks":checks,"failures":failures,"evidence":evidence,
		"scope":"actual ordinary native Workbench with Structures disabled and injected production canvas input"}))
	quit(0 if failures.is_empty() else 1)
