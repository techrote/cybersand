extends SceneTree
const Laboratory = preload("res://machinery_lab.tscn")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var captures: Array[String] = []
var output_dir: String = ""
var headless_smoke: bool = false
var lab: Control

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output-dir="): output_dir = argument.trim_prefix("--machinery-output-dir=")
		if argument == "--machinery-headless-smoke": headless_smoke = true
	var headless: bool = DisplayServer.get_name() == "headless"
	check(headless_smoke or not headless, "graphical qualification requires a real display and renderer")
	if not headless_smoke:
		check(not output_dir.is_empty() and DirAccess.make_dir_recursive_absolute(output_dir) == OK, "capture directory admitted")
	if not failures.is_empty():
		_finish(started, headless)
		return
	root.size = Vector2i(1280,800)
	lab = Laboratory.instantiate()
	root.add_child(lab)
	await process_frame
	check(lab.last_error.is_empty(), "default graphical specimen admitted: " + lab.last_error)
	var retired_ids: Array[int] = []
	for index: int in range(lab.SPECIMENS.size()):
		var kind: String = lab.SPECIMENS[index]
		check(lab.open_specimen(kind), kind + ": selectable specimen admitted")
		await process_frame
		for id: int in retired_ids: check(not is_instance_id_valid(id), kind + ": prior owner body retired")
		retired_ids.clear()
		if not lab.last_error.is_empty(): break
		check(lab.paused and lab.controls._held.is_empty(), kind + ": switching clears active controls")
		if kind in ["bulldozer","engineering"]:
			lab.set_grade(1)
			check(lab._grade.selected == 1, kind + ": visible preset matches programmatic grade")
		var work: Dictionary = {"peak_cargo":0,"deposited":0,"pushed":0,"tether_frames":0,"peak_tension":0.0,"hook_frames":0,"minimum_position":INF,"maximum_position":-INF,"payload_before":0.0,"payload_after":0.0}
		var duration: int = 1080
		for tick: int in range(duration):
			lab._demo_tick = tick
			lab.single_step(lab._demo_input())
			if not lab.last_error.is_empty():
				check(false, kind + ": operation remained accepted: " + lab.last_error)
				break
			observe_work(work,tick)
			if tick % 60 == 59: await process_frame
			if not headless_smoke and tick == (279 if kind == "excavator" else 599 if kind == "crane" else 479):
				await capture("%02d-%s-working.png" % [index + 1,kind])
		check(lab.last_error.is_empty(), kind + ": bounded scripted mechanism cycle")
		match kind:
			"excavator": check(work.peak_cargo > 0 and work.deposited > 0, "excavator actually carries and deposits native material")
			"bulldozer", "engineering": check(work.pushed > 0, kind + ": physical blade actually moves native material")
			"recovery": check(work.tether_frames > 0 and work.peak_tension > 1.0, "recovery uses a validated anchor and positive tension")
			"crane": check(work.hook_frames > 0 and work.payload_before - work.payload_after > 3.0, "crane hooks and physically lifts its independent load")
			_: check(work.maximum_position - work.minimum_position > (0.05 if kind.begins_with("turret") else 0.5), kind + ": actual actuator motion is visible")
		lab.save_state()
		check(not lab._saved.is_empty(), kind + ": UI saves semantic state")
		var before_tick: int = lab.runtime.tick if is_instance_valid(lab.runtime) else 0
		var replaced: Array[int] = owner_ids()
		for tick: int in range(45): lab.single_step({"drive":0.25,"equipment_axis":Vector3(0.2,0,0),"actuator":0.5,"trim":0.5})
		if kind in ["bulldozer","engineering"]: lab.set_grade(3)
		var valid_state: Dictionary = lab._saved
		lab._saved = valid_state.duplicate(true)
		lab._saved.schema = -1
		check(not lab.reconstruct() and not lab.last_error.is_empty(), kind + ": malformed UI state is refused")
		check(owner_ids() == replaced, kind + ": refused reconstruction keeps the current owner")
		lab._saved = valid_state
		var restored: bool = lab.reconstruct()
		check(restored and lab.last_error.is_empty(), kind + ": UI reconstructs state: " + lab.last_error)
		if kind in ["bulldozer","engineering"]:
			check(lab._grade.selected == 1, kind + ": reconstruction restores visible saved grade")
		await process_frame
		if restored:
			for id: int in replaced: check(not is_instance_id_valid(id),kind + ": reconstruction retires prior World, viewport and bodies")
		if is_instance_valid(lab.runtime):
			check(lab.runtime.tick == before_tick, kind + ": reconstruct retains completed semantic time")
		for tick: int in range(30): lab.single_step({})
		check(lab.last_error.is_empty(), kind + ": reconstructed specimen advances")
		if not headless_smoke: await capture("%02d-%s-complete.png" % [index + 1,kind])
		retired_ids = owner_ids()
		rows.append({"kind":kind,"telemetry":lab.telemetry.summary(),"state_saved":not lab._saved.is_empty(),
			"reconstructed":restored,"work":work})
		if not failures.is_empty(): break
	check(rows.size() == 9, "all nine graphical specimens operated and reconstructed")
	lab.close_specimen()
	lab.free()
	await process_frame
	for id: int in retired_ids: check(not is_instance_id_valid(id), "final graphical body retired")
	if not headless_smoke: check(captures.size() == 18, "working and completed capture for every specimen")
	_finish(started, headless)

func owner_ids() -> Array[int]:
	var ids: Array[int] = []
	var bodies: Array
	if is_instance_valid(lab.runtime):
		ids.append(lab.runtime.world.get_instance_id())
		ids.append(lab.runtime.viewport.get_instance_id())
		bodies = lab.runtime._bodies
	else:
		ids.append(lab.fixture.viewport.world_2d.get_instance_id())
		ids.append(lab.fixture.viewport.get_instance_id())
		bodies = lab.fixture._bodies
	for body: RigidBody2D in bodies: ids.append(body.get_instance_id())
	return ids

func observe_work(work: Dictionary, tick: int) -> void:
	if is_instance_valid(lab.runtime):
		var value: Dictionary = lab.runtime.equipment.refresh_observation()
		work.peak_cargo = maxi(int(work.peak_cargo),int(value.bucket_cells))
		work.deposited = maxi(int(work.deposited),int(value.excavation.get("deposited",0)))
		work.pushed = maxi(int(work.pushed),int(value.excavation.get("pushed",0)))
		work.tether_frames += int(bool(value.tether.active))
		work.peak_tension = maxf(float(work.peak_tension),float(value.tether.get("tension",0.0)))
		work.hook_frames += int(bool(value.grapple_attached))
		work.minimum_position = 0.0
		work.maximum_position = 0.0
		if lab.current == "crane" and lab.runtime.objects.bodies().size() == 1:
			var body: RigidBody2D = lab.runtime.objects.bodies()[0]
			var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
			if tick == 359: work.payload_before = pose.origin.y
			if tick == 659: work.payload_after = pose.origin.y
	else:
		var value: Dictionary = lab.fixture.observation()
		var position_value: float = float(value.get("angle",value.get("extension",0.0)))
		work.minimum_position = minf(float(work.minimum_position),position_value)
		work.maximum_position = maxf(float(work.maximum_position),position_value)

func capture(name_value: String) -> void:
	if is_instance_valid(lab.runtime): lab.runtime.refresh_render(true)
	lab._update_hud()
	await process_frame
	await RenderingServer.frame_post_draw
	var image_value: Image = root.get_texture().get_image()
	check(image_value != null and not image_value.is_empty() and image_value.get_width() >= 1200 and image_value.get_height() >= 700, name_value + ": rendered window extent")
	if image_value == null or image_value.is_empty(): return
	var texture: Texture2D = lab._texture.texture
	var apparatus: Image = texture.get_image() if texture != null else null
	check(apparatus != null and not apparatus.is_empty(), name_value + ": real apparatus render target exists")
	if apparatus != null and not apparatus.is_empty():
		var colours: Dictionary = {}
		for y: int in range(0,apparatus.get_height(),5):
			for x: int in range(0,apparatus.get_width(),5):
				colours[apparatus.get_pixel(x,y).to_rgba32()] = true
		check(colours.size() >= 3, name_value + ": apparatus contains rendered geometry")
	var destination: String = output_dir.path_join(name_value)
	check(image_value.save_png(destination) == OK, name_value + ": screenshot written")
	captures.append(name_value)

func _finish(started: int, headless: bool) -> void:
	print(("MACHINERY_UI_SMOKE " if headless_smoke else "MACHINERY_GRAPHICAL ") + JSON.stringify({
		"checks":checks,"failures":failures,"rows":rows,"headless":headless,
		"captures":captures,"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

