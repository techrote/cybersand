extends SceneTree

## Continuous camera algebra, physical-pixel presentation and ordinary mounted
## PAINT/Art gestures. Cell identity is read back from the native World, never
## inferred from a rendered colour. No provider request is made.
const Camera = preload("res://scripts/pixel_camera_transform.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const ROTATING_FOLLOW_INITIAL_SPEED: float = 28.0
const ROTATING_FOLLOW_MIN_SPEED: float = 14.0

class FocusHost extends "res://scripts/main.gd":
	func _actor_window_has_focus() -> bool: return true

class FollowFrameProbe extends Node:
	var observe: Callable
	func _process(_delta: float) -> void: observe.call()

var checks: int = 0
var failures: Array[String] = []
var host: Control
var bench: Control
var editor: Control
var native_receipts: Array[Dictionary] = []
var moving_follow_receipts: Array[Dictionary] = []
var root_stretch_receipts: Array[Dictionary] = []
var geometry_receipts: Array[Dictionary] = []
var pointer_boundary_receipts: Array[Dictionary] = []
var mounted_bounds_receipt: Dictionary = {}
var moving_follow_invalid := false
var rotating_follow_enabled: bool = OS.get_environment("CYBERSAND_TEST_ROTATING_FOLLOW") == "1"
var fast_rotation_samples: int = 0
var verified_rotating_overlay_samples: int = 0
var execution_watchdogs: Dictionary = {}
var main_ack_limit_ms: int = 0
var wait_observations: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("NATIVE_PIXEL_CAMERA " + label)
	return ok


func near(a: Vector2, b: Vector2, tolerance: float = 0.0002) -> bool:
	return (a - b).abs().x <= tolerance and (a - b).abs().y <= tolerance


func renderer_screen_transform() -> Transform2D:
	# Independent renderer-side oracle: the viewport's final root stretch is
	# outside the CanvasItem's global-with-canvas transform. Do not call Main's
	# helper or CanvasItem.get_screen_transform(), which omitted this stretch.
	return host.world_view.get_viewport().get_final_transform() \
		* host.world_view.get_global_transform_with_canvas()


func rendered_interior_cell(screen_point: Vector2) -> Vector2i:
	# These mounted cases keep the camera away from World clamps. Derive the
	# actual fragment sample directly from the renderer's content rectangle,
	# requested camera and physical basis, independently of Main/PixelCamera.
	var screen := renderer_screen_transform()
	var content: Rect2 = host.view_content_rect()
	var physical_size := content.size * Vector2(screen.x.x,screen.y.y)
	var physical_content := Rect2(screen*content.position,physical_size)
	var sample := screen_point.floor()+Vector2(0.5,0.5)
	if not physical_content.has_point(sample): return Vector2i(-1,-1)
	var pixels_per_cell := physical_size/Vector2(host.current_view_size)
	var phase: Vector2 = (physical_content.position-host.camera_origin*pixels_per_cell).round()
	return Vector2i(((sample-phase)*(Vector2.ONE/pixels_per_cell)).floor())


func transforms() -> void:
	# Canvas scale and screen position are independent of world magnification.
	# The non-integral content origin also covers fitted/odd-width viewports.
	for dpi: float in [1.0, 1.25, 1.5, 2.0]:
		for zoom: float in [2.0, 2.5, 4.0, 8.0, 1.0]:
			var view := Vector2i(241, 137)
			var content := Rect2(Vector2(17.25, 21.5), Vector2(view) * zoom)
			var screen := Transform2D(Vector2(dpi, 0), Vector2(0, dpi), Vector2(31, 47))
			var requested := Vector2(63.137, 64.879)
			var presented: Vector2 = Camera.presentation_origin(requested, view, content, screen)
			var physical_scale := Vector2(zoom * dpi, zoom * dpi)
			var phase: Vector2 = screen * content.position - presented * physical_scale
			var label := "scale=%s zoom=%s" % [dpi, zoom]
			check(near(phase, phase.round(), 0.001), "integer physical translation " + label)
			check(((presented-requested)*physical_scale).abs().x <= 0.501
				and ((presented-requested)*physical_scale).abs().y <= 0.501,
				"presentation changes by at most half a display pixel " + label)
			for uv: Vector2 in [Vector2(0.01,0.02), Vector2(0.23,0.77), Vector2(0.5,0.5), Vector2(0.99,0.98)]:
				var point: Vector2 = content.position + uv * content.size
				var world: Vector2 = Camera.local_to_world(point, presented, view, content)
				check(near(Camera.world_to_local(world, presented, view, content), point, 0.003),
					"screen/world inverse " + label + " " + str(uv))
				check(Camera.local_to_cell(point, presented, view, content) == Vector2i(world.floor()),
					"integer cell conversion follows continuous addition " + label)
			# One physical pixel must move the presentation exactly once even at
			# fractional zoom. No request is written back with presentation rounding.
			for delta: Vector2 in [Vector2(1,0), Vector2(0,1), Vector2(-1,-1), Vector2(7,-3)]:
				var moved: Vector2 = Camera.presentation_origin(requested + delta/physical_scale,
					view, content, screen)
				check(near((moved-presented)*physical_scale, delta, 0.002),
					"display-pixel movement " + label + " " + str(delta))
			var slow_phases: Array[Vector2] = []
			for index: int in range(25):
				var slow: Vector2 = Camera.presentation_origin(requested + Vector2(index*0.1,0)/physical_scale,
					view, content, screen)
				slow_phases.append((slow-presented)*physical_scale)
			var advanced := 0
			for index: int in range(1,slow_phases.size()):
				var step: float = slow_phases[index].x - slow_phases[index-1].x
				check(absf(step) < 0.002 or absf(step-1.0) < 0.002,
					"slow accumulation never jumps an enlarged cell " + label)
				if step > 0.5: advanced += 1
			check(advanced >= 2, "slow accumulated input makes progress " + label)

	var area := Rect2(13.5, 17.25, 1280, 720)
	var original := Vector2(63.75, 64.5)
	var point := area.position + Vector2(0.6,0.6)*4.0
	check(Camera.local_to_cell(point,original,Vector2i(320,180),area) == Vector2i(64,65),
		"fractional camera plus local fraction carries into the next world cell")
	check(Vector2i(original.floor()) + Vector2i(((point-area.position)/4.0).floor()) != Vector2i(64,65),
		"legacy separately floored conversion is a discriminating negative control")
	var anchor_local := area.position + Vector2(0.73,0.31)*area.size
	var anchor: Vector2 = Camera.local_to_world(anchor_local,original,Vector2i(320,180),area)
	for new_view: Vector2i in [Vector2i(160,90),Vector2i(240,135),Vector2i(321,181)]:
		var changed := Rect2(31.25,22.5,1231,694)
		var next: Vector2 = Camera.origin_for_anchor(anchor,anchor_local,new_view,changed)
		check(near(Camera.local_to_world(anchor_local,next,new_view,changed),anchor),
			"zoom anchor survives changed fitted rectangle " + str(new_view))

	# Input integration stays in floating-point world coordinates; presentation
	# rounding is an output, never the next frame's camera accumulator.
	var speed := Vector2(7.75,-3.25)
	for frames: int in [30,60,144]:
		var accumulated := Vector2(100,100)
		for frame: int in range(frames): accumulated += speed/float(frames)
		check(near(accumulated,Vector2(100,100)+speed,0.002),
			"time-scaled pan is frame-rate independent " + str(frames))
	var repeat := Vector2(100.125,200.375)
	for index: int in range(1000):
		repeat += Vector2(0.03125,-0.0625)
		Camera.presentation_origin(repeat,Vector2i(320,180),area,Transform2D.IDENTITY)
		repeat -= Vector2(0.03125,-0.0625)
	check(repeat == Vector2(100.125,200.375), "1000 pan/reverse pairs do not feed snapped output back into camera")
	physical_sample_mapping()


func physical_sample_mapping() -> void:
	var view := Vector2i(240,128)
	var content := Rect2(0,0,600,320)
	var first: Transform2D = Camera.presentation_screen_transform(Vector2(63.137,60.137),view,content)
	var next: Transform2D = Camera.presentation_screen_transform(Vector2(63.537,60.137),view,content)
	check(first.origin == Vector2(-158,-150) and next.origin == Vector2(-159,-150),
		"2.5x mapping retains exact integer physical phase before inverse camera rounding")
	check(first.x == Vector2(2.5,0) and first.y == Vector2(0,2.5),
		"physical mapping retains exact pixels-per-world-cell basis")
	check(Camera.world_units_per_screen_pixel(first) == Vector2(0.4,0.4),
		"CPU and shader share one precomputed world-per-display-pixel reciprocal")
	check(Camera.screen_to_cell(Vector2(349,100),first) == Vector2i(203,100)
		and Camera.screen_to_cell(Vector2(348,100),next) == Vector2i(203,100),
		"adversarial pixel349 to348 tie addresses world203 identically")
	for x: int in range(1,600):
		var old_point := Vector2(x+0.5,100.5)
		var new_point := old_point-Vector2(1,0)
		check(Camera.screen_to_world(old_point,first) == Camera.screen_to_world(new_point,next),
			"realistic 2.5x translated rays retain identical float bits at column "+str(x))
	check(Camera.screen_to_cell(Vector2(349.01,100.01),first)
		== Camera.screen_to_cell(Vector2(349.99,100.99),first),
		"all pointer positions inside one physical pixel address its one fragment sample")
	# Retain the exact 960x720 root-stretch boundary exposed by the full
	# cumulative campaign. A literal fractional point and an integer OS mouse
	# coordinate on the other side of it address different framebuffer pixels.
	# Main's generic geometry API must not assume the former was an OS event.
	var recorded := Transform2D(Vector2(3.16666674613953,0),Vector2(0,3.16666674613953),Vector2(24,131))
	check(Camera.screen_to_cell(Vector2(498.999969482422,406.112487792969),recorded) == Vector2i(149,87),
		"recorded near-integer literal point retains its containing physical pixel")
	check(Camera.screen_to_cell(Vector2(499,406.112487792969),recorded) == Vector2i(150,87),
		"recorded integer OS pixel is a distinct reconstruction control")
	for dpi: float in [1.0,1.25,1.5,2.0]:
		var screen := Transform2D(Vector2(dpi,0),Vector2(0,dpi),Vector2(93,57))
		var fitted := Rect2(13.7,9.7,600,320)
		var requested := Vector2(61.137,63.137)
		var mapping: Transform2D = Camera.presentation_screen_transform(requested,view,fitted,screen)
		var shifted: Transform2D = Camera.presentation_screen_transform(
			requested+Vector2(1.0/(2.5*dpi),0),view,fitted,screen)
		check(mapping.origin == mapping.origin.round() and shifted.origin == mapping.origin-Vector2(1,0),
			"fitted display scaling keeps exact physical phase "+str(dpi))
		var point := Vector2(389.5,198.5)
		check(Camera.screen_to_world(point,mapping) == Camera.screen_to_world(point-Vector2(1,0),shifted),
			"display scaling preserves translated sample identity "+str(dpi))
	var fitted := Rect2(13.7,9.7,600,320)
	var maximum := Vector2(272.1,128.1)
	var at_start: Transform2D = Camera.presentation_screen_transform(Vector2.ZERO,view,fitted,
		Transform2D.IDENTITY,maximum)
	var at_end: Transform2D = Camera.presentation_screen_transform(maximum,view,fitted,
		Transform2D.IDENTITY,maximum)
	check(near(Camera.screen_to_world(fitted.position,at_start),Vector2.ZERO,0.00003),
		"outer left/top bound wins over fractional fitted-edge rounding")
	check(near(Camera.screen_to_world(fitted.position,at_end),maximum,0.00003),
		"outer right/bottom bound wins over fractional fitted-edge rounding")
	var one_bound: Transform2D = Camera.presentation_screen_transform(Vector2(60,0),view,fitted,
		Transform2D.IDENTITY,maximum)
	check(one_bound.origin.x == roundf(one_bound.origin.x) and one_bound.origin.y == fitted.position.y,
		"clamping one axis preserves the other axis's physical pixel phase")
	fractional_pointer_boundaries()
	physical_sample_bounds()


func fractional_pointer_boundaries() -> void:
	# Retain the two exact boundaries observed in the hosted native-window
	# layout. Reconstructing an inverse camera origin rounds their coordinates
	# up to 27/39, while the fragment shader's subtract-then-multiply arithmetic
	# remains below those integers. Expected cells are fixed independently.
	var content := Rect2(0,4.25,1400,787.5)
	var screen := Transform2D(0,Vector2(20,188))
	var view := Vector2i(240,135)
	var requested := Vector2(24.75,20.75)
	var physical_size := content.size*Vector2(screen.x.x,screen.y.y)
	var pixels_per_cell := physical_size/Vector2(view)
	var phase := (screen*content.position-requested*pixels_per_cell).round()
	var reciprocal := Vector2.ONE/pixels_per_cell
	var reconstructed_origin := (screen*content.position-phase)*reciprocal
	var mapping: Transform2D = Camera.presentation_screen_transform(requested,view,content,screen)
	for witness: Dictionary in [
			{"index":10,"expected":Vector2i(31,26),"legacy":Vector2i(31,27)},
			{"index":28,"expected":Vector2i(38,30),"legacy":Vector2i(39,30)}]:
		var index: int = witness.index
		var pointer := content.position+Vector2(17.13+index*2.371,24.77+index*1.117)
		var sample := (screen*pointer).floor()+Vector2(0.5,0.5)
		var fragment_world := (sample-phase)*reciprocal
		var reconstructed_world := reconstructed_origin \
			+(screen.affine_inverse()*sample-content.position)*Vector2(view)/content.size
		var expected: Vector2i = witness.expected
		check(Vector2i(fragment_world.floor()) == expected,
			"independent fragment arithmetic retains recorded boundary "+str(index))
		check(Camera.screen_to_cell(screen*pointer,mapping) == expected,
			"physical mapping selects the exact recorded boundary cell "+str(index))
		check(Vector2i(reconstructed_world.floor()) == witness.legacy and witness.legacy != expected,
			"inverse-camera rounding is a discriminating negative control "+str(index))
		pointer_boundary_receipts.append({"index":index,"sample":[sample.x,sample.y],
			"phase":[phase.x,phase.y],"pixels_per_cell":[pixels_per_cell.x,pixels_per_cell.y],
			"fragment_world":[fragment_world.x,fragment_world.y],
			"reconstructed_world":[reconstructed_world.x,reconstructed_world.y],
			"expected_cell":[expected.x,expected.y],"legacy_cell":[witness.legacy.x,witness.legacy.y]})


func physical_sample_bounds() -> void:
	var content := Rect2(2.8,2.8,160,96)
	var screen := Transform2D(Vector2(1.25,0),Vector2(0,1.25),Vector2(17,17))
	var first := Vector2(20.5,20.5)
	var end := Vector2(220.5,140.5)
	check(screen*content.position == first,
		"fractional fitted edge lands exactly on an included physical sample")
	var rounding_fit := Rect2(52.3333435,0,325.333313,183)
	var rounding_screen := Transform2D(Vector2(1.5,0),Vector2(0,1.5),Vector2(251,17))
	var rounding_sample := Vector2(329.5,30.5)
	check(not rounding_fit.has_point(rounding_screen.affine_inverse()*rounding_sample)
		and Camera.content_contains_screen_sample(rounding_sample,rounding_fit,rounding_screen),
		"1.5x inverse-local clipping is a discriminating rounding-error control")
	check(Camera.content_contains_screen_sample(first,content,screen),
		"physical clipping includes the exact left/top sample without inverse rounding")
	check(Camera.content_contains_screen_sample(Vector2(first.x,80.5),content,screen)
		and Camera.content_contains_screen_sample(Vector2(80.5,first.y),content,screen),
		"physical clipping includes each exact near edge independently")
	check(not Camera.content_contains_screen_sample(Vector2(end.x,80.5),content,screen)
		and not Camera.content_contains_screen_sample(Vector2(80.5,end.y),content,screen),
		"physical clipping excludes exact right/bottom samples under half-open bounds")
	check(Camera.content_contains_screen_sample(end-Vector2.ONE,content,screen),
		"physical clipping retains the final interior pixel on both axes")
	check(not Camera.content_contains_screen_sample(first-Vector2(1,0),content,screen)
		and not Camera.content_contains_screen_sample(first-Vector2(0,1),content,screen),
		"physical clipping rejects samples in the adjacent letterbox pixels")


func readiness_observation() -> Dictionary:
	# Boundary-only diagnostics. Read accepted/cached state; never ask for a
	# native edit, worker reset or alternative startup route.
	if not is_instance_valid(host): return {"host_valid":false}
	var paint: Dictionary = host.simulation_worker.paint_state()
	var snapshot: Variant = host.latest_snapshot
	return {"host_valid":true,"applied":not bench.applied.is_empty(),
		"workbench_busy":bench.busy(),"editor_busy":editor.busy(),
		"pending_apply":not host.pending_microscenario_apply.is_empty(),
		"pending_serial":int(host.pending_microscenario_apply.get("serial",-1)),
		"pending_route":str(host.pending_microscenario_apply.get("route","")),
		"paint_busy":bool(paint.get("busy",false)),"native_generation":int(paint.get("generation",-1)),
		"native_revision":int(paint.get("revision",-1)),"native_tick":int(paint.get("tick",-1)),
		"native_failed":host.simulation_worker.has_failed(),
		"snapshot_failed":bool(snapshot.simulation_failed) if snapshot != null else false,
		"snapshot_tick_error":str(snapshot.last_tick_error) if snapshot != null else "",
		"owner_refusal":str(host.tower_context.get("workbench_refusal","")),
		"microscenario_error":str(host.microscenario_error),
		"physical_frame_error":str(host._workbench_frame_error),"workbench_message":str(bench.message)}


func record_wait(row: Dictionary, started: int, completed: bool, stop_reason: String) -> void:
	row["elapsed_ms"] = Time.get_ticks_msec()-started
	row["completed"] = completed
	row["stop_reason"] = stop_reason
	row["readiness_after"] = readiness_observation()
	wait_observations.append(row)


func until(predicate: Callable, label: String, limit_ms: int = 30000,
		watchdog: String = "fixed_fixture_30000_ms") -> bool:
	var started := Time.get_ticks_msec()
	var deadline := started+limit_ms
	var row := {"operation":label,"watchdog":watchdog,"limit_ms":limit_ms,
		"readiness_before":readiness_observation()}
	var stop_reason := "deadline"
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			record_wait(row,started,true,"predicate")
			return true
		if host != null and host.simulation_worker.has_failed():
			stop_reason = "native_failure"
			break
		await process_frame
	record_wait(row,started,false,stop_reason)
	return check(false,label)


func wait_receipts_valid() -> bool:
	var cold_admissions := 0
	for row: Dictionary in wait_observations:
		if not row.has_all(["operation","watchdog","limit_ms","elapsed_ms","completed",
				"stop_reason","readiness_before","readiness_after"]): return false
		if int(row.elapsed_ms) < 0 or bool(row.completed) != (row.stop_reason == "predicate"): return false
		if row.stop_reason not in ["predicate","native_failure","deadline"]: return false
		if row.stop_reason == "native_failure" and not bool(row.readiness_after.get("native_failed",false)): return false
		if row.operation == "ordinary Workbench ready":
			cold_admissions += 1
			if row.watchdog != "main_ack_seconds" or int(row.limit_ms) != main_ack_limit_ms: return false
		elif row.watchdog != "fixed_fixture_30000_ms" or int(row.limit_ms) != 30000:
			return false
	return cold_admissions == 1 and main_ack_limit_ms > 0


func ready() -> bool:
	return not bench.applied.is_empty() and not bench.busy() and not editor.busy() \
		and host.pending_microscenario_apply.is_empty() and not host.simulation_worker.paint_state().busy


func local(cell: Vector2i) -> Vector2:
	return Camera.world_to_local(Vector2(cell)+Vector2(0.5,0.5),host.presentation_camera_origin(),
		host.current_view_size,host.view_content_rect())


func presented_geometry_current() -> bool:
	var frame: Dictionary = host.workbench_presentation_frame
	return frame.has_all(["camera_requested","view_size","content_rect","screen_transform"]) \
		and frame.camera_requested == host.camera_origin and frame.view_size == host.current_view_size \
		and frame.content_rect == host.view_content_rect() \
		and frame.screen_transform.is_equal_approx(renderer_screen_transform())


func await_presented_geometry(label: String) -> bool:
	# Setup changes can queue both Container layout and a new presentation.
	# A process_frame resumes before those nodes run. Wait for a real rendered
	# frame whose submitted geometry matches the coordinates this fixture will
	# generate; never combine an old presented camera with a newer live rect.
	var deadline := Time.get_ticks_msec()+10000
	var graphical: bool = DisplayServer.get_name() != "headless"
	var draws: Array[int] = [0]
	var observe_draw := func() -> void: draws[0] += 1
	if graphical: RenderingServer.frame_post_draw.connect(observe_draw)
	var inspected_draw := 0
	var coherent := false
	while Time.get_ticks_msec() < deadline:
		# A withheld render still lets this process-frame deadline progress.
		# Inspect each actual draw at most once; a stale draw cannot qualify
		# geometry that the renderer has not subsequently submitted.
		await process_frame
		if graphical and draws[0] == inspected_draw: continue
		inspected_draw = draws[0]
		if presented_geometry_current():
			var frame: Dictionary = host.workbench_presentation_frame
			geometry_receipts.append({"case":label,"draws_waited":draws[0],"graphical":graphical,
				"window":[root.size.x,root.size.y],"root_scale_size":[root.content_scale_size.x,root.content_scale_size.y],
				"requested_camera":str(host.camera_origin),"submitted_camera_request":str(frame.camera_requested),
				"current_view":str(host.current_view_size),"submitted_view":str(frame.view_size),
				"current_content":str(host.view_content_rect()),"submitted_content":str(frame.content_rect),
				"current_screen":str(renderer_screen_transform()),"submitted_screen":str(frame.screen_transform)})
			coherent = true
			break
		if host.simulation_worker.has_failed(): break
	if graphical: RenderingServer.frame_post_draw.disconnect(observe_draw)
	return check(coherent,label+" receives coherent presented camera and layout within its bound")


func gesture(tool: String, first: Vector2i, last: Vector2i, material_id: int = 58,
		button: int = MOUSE_BUTTON_LEFT) -> void:
	editor.select_tool(tool)
	editor.select_material(material_id)
	bench._tool.select(0)
	if not await await_presented_geometry(tool+" target setup"): return
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = local(first)
	bench._world_input(press)
	var move := InputEventMouseMotion.new()
	move.position = local(last)
	move.relative = move.position - press.position
	bench._world_input(move)
	var release := InputEventMouseButton.new()
	release.button_index = button
	release.position = local(last)
	bench._world_input(release)
	await until(ready, tool + " completes at fractional camera")


func capture(region: Rect2i) -> PackedInt32Array:
	var worker: RefCounted = host.simulation_worker
	var state: Dictionary = worker.paint_state()
	var admission: Dictionary = worker.paint_queue({"kind":"capture","region":region,
		"expected_generation":int(state.generation),"expected_revision":int(state.revision),"expected_tick":int(state.tick)})
	if not check(admission.get("status") == "queued", "independent native capture admitted"): return PackedInt32Array()
	if not await until(func()->bool: return worker.paint_state().receipt_ready,"native readback arrives"): return PackedInt32Array()
	var receipt: Dictionary = worker.paint_take_result()
	check(receipt.get("status") == "completed", "independent native readback completed")
	var values: PackedInt32Array = receipt.get("materials",PackedInt32Array())
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(values.to_byte_array())
	native_receipts.append({"region":[region.position.x,region.position.y,region.size.x,region.size.y],
		"materials_sha256":digest.finish().hex_encode(),"generation":receipt.get("generation"),
		"revision":receipt.get("revision"),"backend":receipt.get("backend")})
	return values


func mounted() -> void:
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	root.size = Vector2i(1440,1000)
	bench = host.shared_workbench
	editor = bench.paint_editor
	if not await until(ready,"ordinary Workbench ready",main_ack_limit_ms,"main_ack_seconds"): return
	var fresh: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	if not check(bench.apply(fresh),"blank native 512 World admitted"): return
	if not await until(ready,"blank native World installed"): return
	bench._camera.select(0)
	host.camera_follow_enabled = false
	bench._zoom = 1
	bench._set_view(Vector2(24.75,20.5),Vector2i(480,270))
	if not await await_presented_geometry("initial mounted camera"): return
	var area: Rect2 = host.view_content_rect()
	var anchor_local: Vector2 = area.position + area.size*Vector2(0.73,0.31)
	var anchor_before: Vector2 = Camera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,area)
	var presented_before: Vector2 = host.world_position_from_local_point(anchor_local)
	var original_camera: Vector2 = host.camera_origin
	var click_local: Vector2 = area.position + area.size*Vector2(0.23,0.61)
	var submitted_cell: Vector2i = host.world_cell_from_local_point(click_local,true)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = anchor_local
	bench._world_input(wheel)
	check(host.current_view_size == Vector2i(240,135),"ordinary wheel changes magnification")
	var same_batch_click := InputEventMouseButton.new()
	same_batch_click.button_index = MOUSE_BUTTON_LEFT
	same_batch_click.pressed = true
	same_batch_click.position = click_local
	check(submitted_cell.x >= 0 and editor._pixel(same_batch_click) == submitted_cell \
		and host.world_cell_from_local_point(click_local) != submitted_cell,
		"same-batch wheel and PAINT click use the last submitted terrain mapping")
	check(editor.cursor == host.world_cell_from_local_point(anchor_local),
		"wheel updates PAINT preview target immediately without another mouse event")
	check(near(Camera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,host.view_content_rect()),
		anchor_before,0.0003),"wheel preserves continuous world anchor immediately")
	var pixels_per_cell: Vector2 = host.view_content_rect().size/Vector2(host.current_view_size)
	var screen: Transform2D = renderer_screen_transform()
	pixels_per_cell *= Vector2(screen.x.length(),screen.y.length())
	check(((host.world_position_from_local_point(anchor_local)-presented_before)*pixels_per_cell).abs().x <= 1.51
		and ((host.world_position_from_local_point(anchor_local)-presented_before)*pixels_per_cell).abs().y <= 1.51,
		"displayed zoom anchor is bounded by old/new physical-pixel rounding")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	bench._world_input(wheel)
	check(near(host.camera_origin,original_camera,0.0003),"wheel in/out has no accumulating camera drift")
	hover_without_motion()
	await mounted_sample_bounds()

	bench._set_view(Vector2(24.75,20.75),Vector2i(240,135))
	check(not presented_geometry_current(),"geometry fence rejects an unsubmitted camera request")
	if not await await_presented_geometry("restored fractional camera"): return
	var ready_size: Vector2 = host.world_view.size
	host.world_view.size = ready_size-Vector2(7,5)
	check(not presented_geometry_current(),"geometry fence rejects live layout changed after the last submitted frame")
	host.world_view.size = ready_size
	check(not host.presentation_camera_origin().is_equal_approx(host.presentation_camera_origin().floor()),
		"mounted camera retains a fractional presented origin")
	# Test the actual physical pixel addressed by the mouse, including the
	# shader's centre-of-pixel sampling convention at a fractional zoom.
	area = host.view_content_rect()
	screen = renderer_screen_transform()
	for index: int in range(32):
		var pointer: Vector2 = area.position + Vector2(17.13+index*2.371,24.77+index*1.117)
		# Derive the fragment sample independently from the renderer's integer
		# screen phase. Inverting a camera float first changes boundary cells.
		var expected: Vector2i = rendered_interior_cell(screen*pointer)
		check(host.world_cell_from_local_point(pointer) == expected,"Main pointer uses displayed pixel " + str(index))
		check(editor.local_to_cell(pointer) == expected,"PAINT pointer uses same displayed pixel " + str(index))
	check(host.world_cell_from_local_point(area.position-Vector2.ONE) == Vector2i(-1,-1),
		"letterbox/outside pointer is rejected")

	bench._brush.value = 0
	await gesture("Rectangle",Vector2i(63,63),Vector2i(65,65))
	var block: PackedInt32Array = await capture(Rect2i(62,62,5,5))
	var expected_block := PackedInt32Array()
	for y: int in range(5):
		for x: int in range(5): expected_block.append(58 if x in [1,2,3] and y in [1,2,3] else 0)
	check(block == expected_block,"fractional-camera rectangle writes exact cells across x/y chunk64 boundary")
	# Art is intentionally lazy. Exercise the actual owner action before using
	# its panel; direct show() on an unopened panel aborts this coroutine.
	bench.open_art_batches()
	if not check(is_instance_valid(bench.art_batches),"ordinary Art action constructs the lazy panel"): return
	await gesture("Select",Vector2i(65,65),Vector2i(63,63))
	check(editor.selection == Rect2i(63,63,3,3),"reverse Select retains exact inclusive world bounds")
	check(bench.art_batches.rectangle(bench.art_batches.fields) == editor.selection,
		"Art Focus X/Y/W/H matches visible fractional-camera Select")
	bench.art_batches.hide()
	check(editor.copy_selection(),"native Copy admitted")
	await until(ready,"native Copy completes")
	await gesture("Paste",Vector2i(90,80),Vector2i(90,80))
	var pasted: PackedInt32Array = await capture(Rect2i(90,80,3,3))
	check(pasted.size() == 9 and pasted.count(58) == 9,"clipboard gesture lands at displayed target")
	await gesture("Brush",Vector2i(75,75),Vector2i(75,75),131)
	check(await capture(Rect2i(75,75,1,1)) == PackedInt32Array([131]),"Brush native target matches displayed cell")
	# These distinct input paths previously had only integer-camera coverage.
	# Check the entire surrounding region, including untouched cells, through
	# native readback rather than comparing the preview with its own mapping.
	await gesture("Line",Vector2i(63,100),Vector2i(69,106),77)
	var line_region := Rect2i(62,99,9,9)
	var expected_line := PackedInt32Array()
	for y: int in range(9):
		for x: int in range(9): expected_line.append(77 if x == y and x >= 1 and x <= 7 else 0)
	check(await capture(line_region) == expected_line,
		"fractional-camera Line writes exact diagonal cells across chunk64 and leaves neighbours untouched")
	await gesture("Brush",Vector2i(66,103),Vector2i(66,103),77,MOUSE_BUTTON_RIGHT)
	expected_line[4*9+4] = 0
	check(await capture(line_region) == expected_line,
		"fractional-camera right-button erase clears only its displayed native cell")
	await gesture("Outline",Vector2i(110,90),Vector2i(116,96))
	editor.selection = Rect2i()
	await gesture("Fill",Vector2i(113,93),Vector2i(113,93),2)
	var fill: PackedInt32Array = await capture(Rect2i(110,90,7,7))
	var expected_fill := PackedInt32Array()
	for y: int in range(7):
		for x: int in range(7): expected_fill.append(58 if x in [0,6] or y in [0,6] else 2)
	check(fill == expected_fill,"Fill seed and boundary remain aligned at fractional camera")

	var pre_pan: Vector2 = host.camera_origin
	var shown_pre_pan: Vector2 = host.presentation_camera_origin()
	area = host.view_content_rect()
	screen = renderer_screen_transform()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_MIDDLE
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	press.position = area.get_center()
	bench._world_input(press)
	var drag := InputEventMouseMotion.new()
	# Mirror a real held middle drag; a zero mask means the button was released.
	drag.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	drag.position = press.position
	drag.relative = Vector2(1.0/screen.x.length(),0)
	bench._world_input(drag)
	var expected_delta: Vector2 = -drag.relative*Vector2(host.current_view_size)/area.size
	check(near(host.camera_origin-pre_pan,expected_delta),"one-pixel mouse drag preserves continuous input without frame delay")
	check(editor.cursor == host.world_cell_from_local_point(drag.position),
		"middle pan updates PAINT preview target in the same input event")
	pixels_per_cell = area.size/Vector2(host.current_view_size)*Vector2(screen.x.length(),screen.y.length())
	check(near((host.presentation_camera_origin()-shown_pre_pan)*pixels_per_cell,Vector2(-1,0),0.002),
		"one physical drag pixel moves displayed world by one physical pixel")
	press.pressed = false
	press.button_mask = 0
	bench._world_input(press)
	bench._set_view(Vector2(-100,-100),Vector2i(240,135))
	check(host.camera_origin == Vector2.ZERO,"negative camera clamps to World origin")
	bench._set_view(Vector2(1000,1000),Vector2i(240,135))
	check(host.camera_origin == Vector2(272,377),"camera clamps to far World edge without changing view size")
	await root_canvas_stretch()
	await follow_same_frame()
	await follow_moving_actor()


func hover_without_motion() -> void:
	# Keep the actual screen pointer fixed while toolbar navigation and layout
	# move the image underneath it. Refresh through the controller's ordinary
	# process callback, without synthesizing a second MouseMotion event.
	var saved_origin: Vector2 = host.camera_origin
	var saved_view: Vector2i = host.current_view_size
	var saved_zoom: int = bench._zoom
	var saved_size: Vector2 = host.world_view.size
	var saved_scale: Vector2 = host.world_view.scale
	var saved_position: Vector2 = host.world_view.position
	var native_before: Dictionary = host.simulation_worker.paint_state()
	var area: Rect2 = host.view_content_rect()
	editor.select_tool("Rectangle")
	var hover := InputEventMouseMotion.new()
	hover.position = area.position + area.size*Vector2(0.73,0.31)
	bench._world_input(hover)
	var screen_point: Vector2 = renderer_screen_transform()*hover.position
	var old_cursor: Vector2i = editor.cursor
	bench.zoom_by(-1)
	editor._process(0.0)
	var remapped: Vector2 = renderer_screen_transform().affine_inverse()*screen_point
	check(editor.cursor == host.world_cell_from_local_point(remapped) and editor.cursor != old_cursor,
		"stationary hover follows toolbar zoom without a mouse event")
	check(editor._pointer_screen == screen_point,"toolbar zoom preserves pointer screen position")

	host.world_view.scale = saved_scale*Vector2(1.25,0.9)
	host.world_view.position = saved_position+Vector2(21,13)
	host.world_view.size = saved_size-Vector2(37,19)
	editor._process(0.0)
	remapped = renderer_screen_transform().affine_inverse()*screen_point
	check(editor.cursor == host.world_cell_from_local_point(remapped) and editor.cursor.x >= 0,
		"stationary hover follows changed viewport transform and fitted size")
	check(editor._pointer_screen == screen_point,"layout changes do not reinterpret stored pointer as local coordinates")
	host.world_view.scale = saved_scale
	host.world_view.position = saved_position
	host.world_view.size = saved_size
	editor._process(0.0)
	check(editor.cursor == host.world_cell_from_local_point(hover.position),
		"restored layout returns hover to the same screen sample")

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = hover.position
	bench._world_input(press)
	var drag_anchor: Vector2i = editor.anchor
	var drag_cursor: Vector2i = editor.cursor
	check(editor.dragging,"active rectangle preview admitted for hover isolation")
	bench._set_view(host.camera_origin+Vector2(0.25,0.5),host.current_view_size)
	editor._process(0.0)
	check(editor.anchor == drag_anchor and editor.cursor == drag_cursor,
		"stationary refresh cannot retarget an active drag anchor or endpoint")
	host.world_view.mouse_exited.emit()
	check(editor.dragging and editor.anchor == drag_anchor and editor.cursor == drag_cursor,
		"mouse exit preserves active drag geometry")
	editor.cancel_preview()
	host.world_view.mouse_exited.emit()
	check(editor.cursor == Vector2i(-1,-1) and not editor._pointer_screen.is_finite(),
		"mouse exit clears idle hover preview")
	editor._process(0.0)
	check(editor.cursor == Vector2i(-1,-1),"later frames cannot resurrect an exited pointer")
	bench._zoom = saved_zoom
	bench._set_view(saved_origin,saved_view)
	check(host.simulation_worker.paint_state().revision == native_before.revision,
		"hover, toolbar zoom and cancelled preview do not mutate native cells")


func mounted_sample_bounds() -> void:
	# This ordinary aspect fit is a real inverse-rounding counterexample:
	# local x=52.3333435 maps to physical x=329.5, but the inverse returns
	# x=52.333328 and formerly discarded the visible first content column.
	# Preserve that exact float32 fixture at unit root stretch: a fractional
	# Control position can otherwise round its anchor-derived width. Actual
	# nonunit root stretch is exercised separately by root_canvas_stretch().
	var saved_window: Vector2i = root.size
	var saved_origin: Vector2 = host.camera_origin
	var saved_view: Vector2i = host.current_view_size
	var saved_size: Vector2 = host.world_view.size
	var saved_scale: Vector2 = host.world_view.scale
	var saved_position: Vector2 = host.world_view.position
	root.size = Vector2i(1920,1080)
	await process_frame
	await process_frame
	check(root.get_final_transform().is_equal_approx(Transform2D.IDENTITY),
		"registered inverse-clipping fixture has an actual unit root transform")
	host.current_view_size = Vector2i(240,135)
	host.camera_origin = Vector2(63.137,60.137)
	host.world_view.scale = Vector2(1.5,1.5)
	host.world_view.global_position = Vector2(251,17)
	host.world_view.size = Vector2(430,183)
	var content: Rect2 = host.view_content_rect()
	var screen: Transform2D = renderer_screen_transform()
	var pointer := Vector2(52.5,9)
	var sample: Vector2 = (screen*pointer).floor()+Vector2(0.5,0.5)
	var inverse_sample: Vector2 = screen.affine_inverse()*sample
	mounted_bounds_receipt = {"physical_basis":[screen.x.x,screen.y.y],
		"physical_origin":[screen.origin.x,screen.origin.y],
		"content":[content.position.x,content.position.y,content.size.x,content.size.y],
		"sample":[sample.x,sample.y],"inverse_sample":[inverse_sample.x,inverse_sample.y]}
	check(near(screen.origin,Vector2(251,17),0.00001) and sample.x == 329.5,
		"mounted fractional-scale fixture reaches the registered physical edge")
	check(content.has_point(pointer) and not content.has_point(screen.affine_inverse()*sample),
		"mounted first-column sample discriminates the previous inverse clipping")
	var mapping: Transform2D = host.presentation_camera_screen_transform()
	var expected: Vector2i = Camera.screen_to_cell(screen*pointer,mapping)
	check(expected.x >= 0 and host.world_cell_from_local_point(pointer) == expected,
		"Main picks the rendered first column at a fractional display scale")
	check(editor.local_to_cell(pointer) == expected,
		"PAINT shares Main's included fractional fitted-edge sample")
	var pixel_corner := Vector2(content.position.x-0.05,pointer.y)
	check(not content.has_point(pixel_corner)
		and host.world_cell_from_local_point(pixel_corner) == expected,
		"a pointer just outside the mathematical fit still picks its visible physical pixel")
	check(host.world_cell_from_local_point(Vector2(content.end.x-0.01,pointer.y)) == Vector2i(-1,-1),
		"Main rejects an inside pointer whose pixel centre equals the half-open right edge")
	check(host.world_cell_from_local_point(Vector2(pointer.x,content.end.y-0.01)) == Vector2i(-1,-1),
		"Main rejects an inside pointer whose pixel centre equals the half-open bottom edge")
	host.current_view_size = saved_view
	host.camera_origin = saved_origin
	host.world_view.scale = saved_scale
	host.world_view.position = saved_position
	host.world_view.size = saved_size
	root.size = saved_window
	await await_presented_geometry("restored native-window layout after inverse-clipping probe")


func root_canvas_stretch() -> void:
	# The production Workbench now reflows at native window size. Retain the
	# historical camera stretch regression as an explicit, isolated oracle:
	# scaling a child Control alone misses the Window's canvas_items transform.
	var saved_window: Vector2i = root.size
	var saved_scale_size: Vector2i = root.content_scale_size
	var saved_scale_mode: Window.ContentScaleMode = root.content_scale_mode
	var saved_origin: Vector2 = host.camera_origin
	var saved_view: Vector2i = host.current_view_size
	var native_before: Dictionary = host.simulation_worker.paint_state()
	var windows: Array[Vector2i] = [Vector2i(960,720),Vector2i(1280,960),Vector2i(1920,1080)]
	check(saved_scale_size == Vector2i.ZERO, "production Workbench uses native window reflow before the explicit stretch oracle")
	root.content_scale_size = Vector2i(1920,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await process_frame
	await process_frame
	check(root.content_scale_size == Vector2i(1920,1080)
		and root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,
		"isolated root oracle explicitly exercises historical 1920x1080 canvas_items stretch")
	var shared_content := Rect2()
	for index: int in range(windows.size()):
		root.size = windows[index]
		await process_frame
		await process_frame
		bench._set_view(Vector2(24.137,20.137),Vector2i(240,135))
		await process_frame
		await process_frame
		var label := "actual root window " + str(windows[index])
		var final: Transform2D = root.get_final_transform()
		var expected_scale := float(windows[index].x)/1920.0
		check(near(final.x,Vector2(expected_scale,0)) and near(final.y,Vector2(0,expected_scale))
			and near(final.origin,Vector2(0,(windows[index].y-1080.0*expected_scale)*0.5)),
			label+" applies physical stretch and aspect-preserving margins")
		var screen := renderer_screen_transform()
		var content: Rect2 = host.view_content_rect()
		var physical_size := content.size*Vector2(screen.x.x,screen.y.y)
		var physical_content := Rect2(screen*content.position,physical_size)
		shared_content = physical_content if index == 0 else shared_content.intersection(physical_content)
		var physical_basis := physical_size/Vector2(host.current_view_size)
		var phase: Vector2 = (physical_content.position-host.camera_origin*physical_basis).round()
		var mapping: Transform2D = host.presentation_camera_screen_transform()
		check(near(mapping.x,Vector2(physical_basis.x,0)) and near(mapping.y,Vector2(0,physical_basis.y)),
			label+" camera basis includes the actual root stretch exactly once")
		check(near(mapping.origin,phase) and mapping.origin == mapping.origin.round(),
			label+" camera translation snaps to physical framebuffer pixels")
		check(near(host.world_shader.get_shader_parameter("world_zero_screen"),phase)
			and near(host.world_shader.get_shader_parameter("content_screen_origin"),physical_content.position)
			and near(host.world_shader.get_shader_parameter("content_screen_size"),physical_size),
			label+" actual terrain uniforms use the renderer's physical content and phase")
		var legacy_screen: Transform2D = host.world_view.get_screen_transform()
		var legacy_mapping: Transform2D = Camera.presentation_screen_transform(host.camera_origin,
			host.current_view_size,content,legacy_screen,Vector2(host.world_extent-host.current_view_size))
		var legacy_mismatches := 0
		for sample_index: int in range(8):
			var pointer: Vector2 = content.position+content.size*Vector2(0.17+sample_index*0.071,0.23+sample_index*0.053)
			var physical: Vector2 = screen*pointer
			var expected := rendered_interior_cell(physical)
			check(expected.x >= 0 and host.world_cell_from_local_point(pointer) == expected,
				label+" Main picks the independent physical fragment sample "+str(sample_index))
			check(editor.local_to_cell(pointer) == expected,
				label+" PAINT picks the independent physical fragment sample "+str(sample_index))
			if Camera.screen_to_cell(physical,legacy_mapping) != expected: legacy_mismatches += 1
		if expected_scale != 1.0:
			check(not near(legacy_mapping.x,mapping.x) and legacy_mismatches > 0,
				label+" explicit previous screen helper is a discriminating negative control")
		else:
			check(near(legacy_mapping.x,mapping.x) and legacy_mismatches == 0,
				label+" unit root stretch retains the previously correct mapping")
		root_stretch_receipts.append({"window":[root.size.x,root.size.y],
			"root_scale":[final.x.x,final.y.y],"root_offset":[final.origin.x,final.origin.y],
			"physical_content":[physical_content.position.x,physical_content.position.y,physical_size.x,physical_size.y],
			"physical_basis":[physical_basis.x,physical_basis.y],"world_zero":[mapping.origin.x,mapping.origin.y],
			"legacy_sample_mismatches":legacy_mismatches,"sample_count":8})

	# Deliver one controlled pointer event through the ordinary Workbench
	# handler. Window resizing can independently deliver a desktop mouse
	# event, so isolate the test point while the normal controller remaps it.
	check(shared_content.has_area(),"all root sizes retain a shared interior physical hover sample")
	var fixed_point := shared_content.get_center()+Vector2(0.17,0.23)
	var input_was_disabled: bool = root.gui_disable_input
	editor.select_tool("Rectangle")
	var hover := InputEventMouseMotion.new()
	hover.position = renderer_screen_transform().affine_inverse()*fixed_point
	var ambient := InputEventMouseMotion.new()
	ambient.position = Vector2(512,384)
	ambient.global_position = ambient.position
	bench._world_input(hover)
	root.push_input(ambient)
	check(near(editor._pointer_screen,ambient.position)
		and editor.cursor == rendered_interior_cell(ambient.position)
		and editor.cursor != rendered_interior_cell(fixed_point),
		"ordinary viewport mouse input replaces the unisolated synthetic hover")
	root.gui_disable_input = true
	bench._world_input(hover)
	check(near(editor._pointer_screen,fixed_point) and editor.cursor == rendered_interior_cell(fixed_point),
		"root-resize hover stores the actual physical pointer and addressed cell")
	var previous_cursor: Vector2i = editor.cursor
	for dimensions: Vector2i in windows:
		root.size = dimensions
		await process_frame
		await process_frame
		root.push_input(ambient)
		editor._process(0.0)
		var expected := rendered_interior_cell(fixed_point)
		check(expected.x >= 0 and editor.cursor == expected and editor.cursor != previous_cursor,
			"stationary physical hover follows actual root resize to "+str(dimensions))
		check(near(editor._pointer_screen,fixed_point),
			"root resize preserves physical pointer without synthesizing motion "+str(dimensions))
		previous_cursor = editor.cursor
		root_stretch_receipts.append({"hover_window":[dimensions.x,dimensions.y],
			"stationary_physical_pointer":[fixed_point.x,fixed_point.y],
			"observed_physical_pointer":[editor._pointer_screen.x,editor._pointer_screen.y],
			"expected_cursor":[expected.x,expected.y],"cursor":[editor.cursor.x,editor.cursor.y],
			"attempted_ambient_window_pointer":[ambient.position.x,ambient.position.y],
			"ambient_gui_input_disabled":root.gui_disable_input})
	host.world_view.mouse_exited.emit()
	root.gui_disable_input = input_was_disabled
	check(root.gui_disable_input == input_was_disabled,"root viewport input is restored after the fixed hover probe")
	root.content_scale_size = saved_scale_size
	root.content_scale_mode = saved_scale_mode
	root.size = saved_window
	await process_frame
	await process_frame
	check(root.content_scale_size == saved_scale_size and root.content_scale_mode == saved_scale_mode,
		"production Workbench reflow is restored after the explicit root-stretch oracle")
	bench._set_view(saved_origin,saved_view)
	check(host.simulation_worker.paint_state().revision == native_before.revision,
		"actual root resize and stationary hover do not mutate native cells")


func follow_same_frame() -> void:
	# A paused real Rapier actor supplies the followed pose. Invoke one parent
	# presentation callback explicitly, with the child callback disabled: this
	# discriminates the previous order that moved the camera only afterward.
	var follow_setup: Dictionary = Setup.fresh(PackedInt32Array(bench.applied.liquid_policy),Vector2i(512,512))
	follow_setup.actors = [Setup.instance(Setup.BARREL,1,Vector2(300.75,260.5))]
	follow_setup.next_id = 2
	follow_setup.selected = 1
	if not check(bench.apply(follow_setup),"paused follow actor admitted"): return
	if not await until(ready,"paused follow actor installed"): return
	# Installation can precede a valid visible material receipt. Follow must
	# use the selected presentation pose; wait for that real safety decision.
	if not await until(func() -> bool: return host.workbench_presentation_frame.get("poses",{}).has(0),
		"paused follow actor has a certified displayed pose"): return
	var state: Dictionary = bench.body_state(1)
	if not check(not state.is_empty(),"real selected actor supplies follow pose"): return
	host.set_process(false)
	bench.set_process(false)
	bench._set_view(Vector2(10.25,10.25),Vector2i(240,135))
	bench._camera.select(1)
	var old_origin: Vector2 = host.camera_origin
	host._process(1.0/60.0)
	var selected: Vector2 = host.workbench_presentation_frame.follow_target
	var desired: Vector2 = host.clamped_camera_origin(selected-Vector2(host.current_view_size)*0.5)
	check(near(host.camera_origin,desired) and not near(host.camera_origin,old_origin),
		"parent frame resolves displayed-body follow before child processing")
	var presented: Vector2 = host.presentation_camera_origin()
	check(near(host.world_shader.get_shader_parameter("camera_origin_px"),presented),
		"terrain uniform contains this frame's followed camera")
	for overlay: Control in [host.physical_actor_overlay,host.actor_prototype_overlay,host.usable_overlay]:
		check(near(overlay._origin,presented),"overlay shares same-frame followed origin: "+overlay.get_class())
	bench._process(1.0/60.0)
	check(near(host.camera_origin,desired) and near(host.world_shader.get_shader_parameter("camera_origin_px"),
		host.presentation_camera_origin()),"child processing cannot move camera behind published terrain")
	bench._camera.select(0)
	bench.set_process(true)
	host.set_process(true)


func observe_moving_follow(first_step: int) -> void:
	if moving_follow_receipts.size() >= 12 or moving_follow_invalid: return
	var step: int = host.rapier_bridge.manual_step_count()
	if step <= first_step or (not moving_follow_receipts.is_empty()
			and step == int(moving_follow_receipts[-1].physics_step)): return
	var state: Dictionary = bench.body_state(1)
	if not check(not state.is_empty(),"moving follow retains the selected actual Rapier actor"):
		moving_follow_invalid = true
		return
	var position: Vector2 = state.position
	var fast_rotation: bool = rotating_follow_enabled and absf(float(state.angular_velocity)) > ROTATING_FOLLOW_MIN_SPEED
	if fast_rotation: fast_rotation_samples += 1
	var selected: Vector2 = host.workbench_presentation_frame.follow_target
	var desired: Vector2 = host.clamped_camera_origin(selected-Vector2(host.current_view_size)*0.5) \
		if selected.is_finite() else host.camera_origin
	var presented: Vector2 = host.presentation_camera_origin()
	var terrain: Vector2 = host.world_shader.get_shader_parameter("camera_origin_px")
	var label := "moving follow physics step " + str(step)
	check(near(host.camera_origin,desired),label+" camera follows the actual selected presentation pose")
	var poses: Dictionary = host.workbench_presentation_frame.poses
	if poses.has(0):
		check(near(selected,poses[0].origin),label+" Follow target equals the submitted actor pose")
		if fast_rotation:
			var parts: Array = host.physical_actor_overlay._parts
			if check(not parts.is_empty(),label+" rotating Follow pose has a submitted overlay"):
				var actual: Transform2D = parts[0].transform
				var chosen: Transform2D = poses[0]
				var angle_error: float = absf(wrapf(actual.get_rotation()-chosen.get_rotation(),-PI,PI))
				if check(near(actual.origin,chosen.origin) and angle_error < 0.001,
						label+" overlay uses the same selected rotating pose as terrain and Follow"):
					verified_rotating_overlay_samples += 1
	check(near(terrain,presented),label+" terrain contains this frame's presented origin")
	for overlay: Control in [host.physical_actor_overlay,host.actor_prototype_overlay,host.usable_overlay]:
		check(near(overlay._origin,presented),label+" overlay shares the terrain origin: "+overlay.get_class())
	moving_follow_receipts.append({"physics_step":step,"position":[position.x,position.y],
		"selected":[selected.x,selected.y] if selected.is_finite() else null,
		"source":host.workbench_presentation_frame.sources.get(0,"hidden"),
		"camera_origin":[host.camera_origin.x,host.camera_origin.y],
		"presented_origin":[presented.x,presented.y],"terrain_origin":[terrain.x,terrain.y]})
	if rotating_follow_enabled:
		moving_follow_receipts[-1]["rapier_angle_radians"] = state.rotation
		moving_follow_receipts[-1]["rapier_angular_velocity_radians_per_second"] = state.angular_velocity


func follow_moving_actor() -> void:
	# The earlier paused/manual-callback check isolates ordering. This phase
	# leaves both production callbacks enabled and lets the real Rapier barrel
	# fall under gravity. A late observer records completed presentation after
	# Main and its children, once per distinct actual physics step.
	var state: Dictionary = bench.body_state(1)
	if not check(host.paused and not state.is_empty(),"moving follow begins with the paused installed actor"): return
	var initial_position: Vector2 = state.position
	if rotating_follow_enabled:
		# Set one starting velocity on the sole fixture body. Every sampled
		# rotation after this point comes from a normal completed Rapier step.
		var bodies: Array[RID] = host.rapier_bridge._body_rids
		if not check(bodies.size() == 1 and bodies[0].is_valid(),"rotating Follow has one owned body"): return
		PhysicsServer2D.body_set_state(bodies[0],PhysicsServer2D.BODY_STATE_SLEEPING,false)
		PhysicsServer2D.body_set_state(bodies[0],PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,ROTATING_FOLLOW_INITIAL_SPEED)
	var first_step: int = host.rapier_bridge.manual_step_count()
	bench._camera.select(1)
	var probe := FollowFrameProbe.new()
	probe.process_priority = 100
	probe.observe = observe_moving_follow.bind(first_step)
	root.add_child(probe)
	if not check(bench.toggle_pause() and not host.paused,"moving follow starts through ordinary Workbench Play"):
		probe.queue_free()
		return
	await until(func() -> bool: return moving_follow_invalid or moving_follow_receipts.size() >= 12,
		"moving follow records twelve distinct actual physics steps",30000)
	probe.set_process(false)
	probe.queue_free()
	check(bench.toggle_pause() and host.paused,"moving follow returns through ordinary Workbench Pause")
	await until(func() -> bool: return bool(host.simulation_worker.paint_state().paused),
		"moving follow native owner acknowledges Pause")
	check(moving_follow_receipts.size() == 12,"all twelve moving-follow presentation samples completed")
	if not moving_follow_receipts.is_empty():
		var last_position := Vector2(moving_follow_receipts[-1].position[0],moving_follow_receipts[-1].position[1])
		check(last_position.y-initial_position.y > 0.1,"followed Rapier actor actually moves under gravity")
		var changes := 0
		for index: int in range(1,moving_follow_receipts.size()):
			if moving_follow_receipts[index].position != moving_follow_receipts[index-1].position: changes += 1
		check(changes >= 8,"moving follow observes changing poses across multiple presentation frames")
	bench._camera.select(0)


func run() -> void:
	execution_watchdogs = Watchdogs.identity()
	var policy_admitted: bool = bool(execution_watchdogs.get("ok",false)) \
		and float(execution_watchdogs.get("watchdogs",{}).get("main_ack_seconds",0.0)) \
			== 600.0*float(execution_watchdogs.get("scale",0.0)) \
		and not str(execution_watchdogs.get("sha256","")).is_empty()
	if policy_admitted:
		main_ack_limit_ms = ceili(float(execution_watchdogs.watchdogs.main_ack_seconds)*1000.0)
	check(policy_admitted,"cold Main acknowledgement uses the admitted execution policy")
	transforms()
	if policy_admitted: await mounted()
	# A script error in an awaited helper must not leave a successful-looking
	# footer after only the early camera algebra/paint assertions executed.
	check(root_stretch_receipts.size() == 6,"all root-stretch and stationary-hover phases completed")
	check(moving_follow_receipts.size() == 12,"all genuine moving-Follow observations completed")
	check(wait_receipts_valid(),"wait receipts retain the admitted cold bound and unchanged later bounds")
	if rotating_follow_enabled:
		check(fast_rotation_samples >= 3,"Follow observed at least three fast completed Rapier rotations")
		check(verified_rotating_overlay_samples >= 3,"Follow verified at least three rapidly rotating overlays")
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	var source_hashes: Dictionary = {}
	for path: String in ["res://tests/test_native_pixel_camera.gd",
			"res://tests/support/ci_execution_policy.gd","res://tests/support/ci_execution_policy.json","res://scripts/main.gd",
			"res://scripts/pixel_camera_transform.gd","res://scripts/shared_workbench.gd",
			"res://scripts/workbench_paint_editor_controller.gd","res://scripts/workbench_paint_editor_overlay.gd",
			"res://shaders/material_palette.gdshader"]:
		source_hashes[path] = FileAccess.get_sha256(path)
	var native_path: String = "res://addons/cybersand_native/bin/" + (
		"cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so")
	var result := {"schema":"native-pixel-camera-v1","checks":checks,"failures":failures,
		"platform":OS.get_name(),"engine":Engine.get_version_info(),
		"display_server":DisplayServer.get_name(),"headless":DisplayServer.get_name()=="headless",
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"transform_sha256":FileAccess.get_sha256("res://scripts/pixel_camera_transform.gd"),
		"source_hashes":source_hashes,"native_runtime_sha256":FileAccess.get_sha256(native_path),
		"native_receipts":native_receipts,"moving_follow_receipts":moving_follow_receipts,
		"root_stretch_receipts":root_stretch_receipts,"mounted_bounds_receipt":mounted_bounds_receipt,
		"geometry_receipts":geometry_receipts,"pointer_boundary_receipts":pointer_boundary_receipts,
		"wait_observations":wait_observations,"execution_watchdogs":execution_watchdogs}
	if rotating_follow_enabled:
		result["rotating_follow"] = {"initial_speed_radians_per_second":ROTATING_FOLLOW_INITIAL_SPEED,
			"threshold_radians_per_second":ROTATING_FOLLOW_MIN_SPEED,"fast_steps":fast_rotation_samples,
			"verified_overlay_steps":verified_rotating_overlay_samples}
	var folder := OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if not folder.is_empty() and DirAccess.make_dir_recursive_absolute(folder) == OK:
		var receipt := FileAccess.open(folder.path_join("native-pixel-camera.json"),FileAccess.WRITE)
		if receipt != null: receipt.store_string(JSON.stringify(result,"\t")+"\n")
	print("NATIVE_PIXEL_CAMERA_RESULT ",JSON.stringify(result))
	quit(int(not failures.is_empty()))
