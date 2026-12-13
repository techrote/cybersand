extends SceneTree
## Actual evaluator scene and UI callbacks; graphical appearance is separate.
const Evaluator = preload("res://track_lab/evaluator.tscn")
const Fixture = preload("res://track_lab/fixture.gd")
const Scenarios = preload("res://track_lab/scenarios.gd")
var checks: int = 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var scene: Control = Evaluator.instantiate()
	root.add_child(scene)
	scene.set_process(false)
	await process_frame
	check(scene._arch_buttons.size() == 5, "all five architecture switches exist")
	check(scene._paused and scene._fixture.tick_count == 180, "scene opens paused after exactly 180 actual settling steps")
	check(scene._view.size.x > 0 and scene._view.size.y > 0, "clipped render viewport has positive layout")
	var count_values: Array[int] = []
	for index: int in range(scene._wheel_count.item_count):
		count_values.append(int(scene._wheel_count.get_item_metadata(index)))
	check(count_values == [2,4,6], "UI offers only wheel counts admitted by every variable-wheel model")
	_check_micro_schedule(scene)
	for architecture: int in range(5):
		scene._arch_buttons[architecture].emit_signal("pressed")
		await process_frame
		check(scene._fixture.initialized and scene._fixture.failure.is_empty(), "architecture " + str(architecture) + " reconstructs a live owned fixture")
		check(scene._paused and scene._elapsed == 0, "architecture switch clears run history and pauses")
		check(is_equal_approx(float(scene._fixture.initial_assembly.mass),6.0), "architecture switch preserves total assembly mass")
		check(scene._fixture.course.id == "bumps" and scene._fixture.course.material == "rock", "architecture switch preserves selected course and material")
		scene._paused = false
		scene._process(1.0)
		check(scene._elapsed > 0 and scene._elapsed <= 8, "long display frame admits at most eight real physics steps")
		var expected_slip: String = ["Command-relative slip","Measured wheel slip","Measured wheel slip","Command-relative slip","Measured link slip"][architecture]
		var unavailable: bool = architecture in [1,2,4]
		check(scene._slip_label.text == expected_slip and scene._contact_semantics.text.contains("unavailable") == unavailable, "visible slip and traction measurement semantics match the selected architecture")
		var current: Dictionary = scene._fixture.latest
		var expected_error: String = "%5.1f%%" % (100.0 * float(current.command_speed_error_abs_mean)) if int(current.footprint_contacts) > 0 and bool(current.command_speed_error_active) else ("— (coasting)" if not bool(current.command_speed_error_active) else "— (no contacts)")
		check(scene._metrics.command_error.text == expected_error, "common command-speed error displays the actual contact observation")
		scene._paused = true
		var paused_tick: int = scene._fixture.tick_count
		scene._process(1.0)
		check(scene._fixture.tick_count == paused_tick, "pause does not advance physics")
		observations.append({"architecture":scene._fixture.architecture,"bodies":scene._fixture.assembly.size(),"joints":scene._fixture.model.joints().size(),"mass":scene._fixture.initial_assembly.mass,"elapsed":scene._elapsed})
	# Exercise the former short-travel admission failure through real UI state.
	scene._travel.value = 5.0
	for architecture: int in range(5):
		scene._arch_buttons[architecture].emit_signal("pressed")
		await process_frame
		check(scene._fixture.initialized and scene._fixture.failure.is_empty(), "five-cell travel remains admitted for architecture " + str(architecture))
		check(is_equal_approx(float(scene._fixture.cfg.rest_length),3.5) and scene._rest_label.text.contains("3.5"), "short travel has explicit matching 3.5-cell unloaded extension")
	# The bounded link reference fixes four wheels and does not lose a six-wheel preference.
	scene._arch_buttons[0].emit_signal("pressed")
	await process_frame
	scene._wheel_count.select(2)
	scene._wheel_count.emit_signal("item_selected",2)
	scene._schedule_reset()
	await process_frame
	check(int(scene._fixture.cfg.wheel_count) == 6, "six-station selection reaches actual model configuration")
	scene._arch_buttons[4].emit_signal("pressed")
	await process_frame
	check(scene._wheel_count.disabled and int(scene._fixture.cfg.wheel_count) == 4 and scene._wheel_note.text.contains("four"), "articulated reference visibly enforces four physical wheels")
	scene._arch_buttons[0].emit_signal("pressed")
	await process_frame
	check(not scene._wheel_count.disabled and int(scene._fixture.cfg.wheel_count) == 6, "switching back restores prior six-station preference")
	# Failure indication is a UI-only injected witness, not a claimed physics defect.
	scene._fixture.failure = "injected_gui_witness"
	scene._paused = false
	scene._process(1.0)
	check(scene._paused and scene._status.text.contains("injected_gui_witness"), "observed fixture fault pauses and displays its actual reason")
	scene._schedule_reset()
	await process_frame
	check(scene._fixture.failure.is_empty() and scene._elapsed == 0 and scene._damage_name == "intact", "fresh reset clears the prior fixture fault and damage state")
	await _disturbance_parity(scene)
	scene.free()
	await process_frame
	var report: Dictionary = {"schema_version":1,"checks":checks,"failures":failures,"observations":observations,"render_appearance_qualified":false,"physical_owner_qualification":false}
	var destination: String = OS.get_environment("TRACK_LAB_EVALUATOR_REPORT")
	if not destination.is_empty():
		var file: FileAccess = FileAccess.open(destination,FileAccess.WRITE)
		if file == null:
			check(false,"requested evaluator report cannot be opened")
			report.checks = checks
			report.failures = failures
		else:
			file.store_string(JSON.stringify(report,"\t")+"\n")
			file.close()
	print("TRACK_LAB_EVALUATOR " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _disturbance_parity(scene: Control) -> void:
	# Execute UI and batch paths sequentially because the accepted bridge owns the
	# whole Rapier space. Keeping both assemblies alive would contaminate the trial.
	scene._preferred_wheel_count = 4
	scene._travel.value = 10.0
	scene._profile.select(6)
	scene._profile.emit_signal("item_selected",6)
	await process_frame
	var config: Dictionary = scene._fixture.cfg.duplicate(true)
	var course: String = str(scene._fixture.course.id)
	var material: String = str(scene._fixture.course.material)
	scene._paused = false
	for _tick: int in range(320): scene._process(Fixture.DT)
	scene._paused = true
	var ui_steps: int = scene._elapsed
	var ui_final: Dictionary = scene._fixture.latest.duplicate(true)
	check(ui_steps == 320 and str(ui_final.fault).is_empty(), "graphical disturbance profile advances through its actual tick-300 event")
	scene._fixture.shutdown()
	scene._fixture.free()
	scene._fixture = null
	var reference := Fixture.new()
	root.add_child(reference)
	var admitted: Error = reference.configure("raycast",course,material,config)
	check(admitted == OK, "matching batch disturbance reference is admitted")
	if admitted == OK:
		for _tick: int in range(180): reference.advance({})
		for tick: int in range(ui_steps):
			var disturbance: Dictionary = Scenarios.event("disturb",tick)
			if not disturbance.is_empty(): reference.disturb(disturbance.impulse,float(disturbance.spin))
			reference.advance(Scenarios.command("disturb",tick))
		var batch: Dictionary = reference.latest
		var position_error: float = Vector2(ui_final.position).distance_to(Vector2(batch.position))
		var velocity_error: float = Vector2(ui_final.velocity).distance_to(Vector2(batch.velocity))
		var pitch_error: float = absf(float(ui_final.pitch)-float(batch.pitch))
		check(position_error < 0.0001 and velocity_error < 0.0001 and pitch_error < 0.0001, "UI and batch commands plus shared disturbance yield the same Rapier trajectory")
		observations.append({"case":"scripted_disturbance_parity","ticks":ui_steps,"position_error":position_error,"velocity_error":velocity_error,"pitch_error":pitch_error})
	reference.shutdown()
	reference.free()

func _check_micro_schedule(scene: Control) -> void:
	var selectable: bool = false
	for index: int in range(scene._profile.item_count):
		if str(scene._profile.get_item_metadata(index)) == "micro": selectable = true
	check(selectable, "bounded move-and-stop profile is selectable in the actual evaluator")
	for boundary: Array in [[0,0.0,1.0],[119,0.0,1.0],[120,0.02,0.0],[131,0.02,0.0],[132,0.0,1.0],[299,0.0,1.0],[300,-0.02,0.0],[311,-0.02,0.0],[312,0.0,1.0],[599,0.0,1.0]]:
		var expected: Dictionary = {"left":boundary[1],"right":boundary[1],"brake":boundary[2]}
		check(Scenarios.command("micro",int(boundary[0])) == expected, "micro pulse/brake boundary at tick " + str(boundary[0]))
	observations.append({"case":"micro_input_schedule","ticks":600,"schedule":Scenarios.schedule("micro",600),"scope":"exact inputs; displacement qualification belongs to the common campaign"})
