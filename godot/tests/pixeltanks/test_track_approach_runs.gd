extends SceneTree

# TRACKED-GROUND-003 focused contract for the optional inclined track runs.
# Ordinary production runtime, synchronous native/Rapier turns at 1/60 s.
const Runtime = preload("res://scripts/pixeltanks/pixeltanks_runtime.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
var checks := 0
var failures := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("TRACK_APPROACH "+label)
	print("TRACK_APPROACH_CHECK ",label," ",ok)

func _initialize() -> void:
	_run.call_deferred()

func make(model: String, architecture: String, environment: String) -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	expect(runtime.configure({"vehicle":model,"architecture":architecture,"environment":environment,
		"extent":Vector2i(1024,512),"workers":1}), model+" constructs in "+environment)
	return runtime

func drive(runtime: Node, count: int, action: Dictionary) -> Dictionary:
	var peak := 0.0
	var max_traction := 0.0
	for i: int in range(count):
		runtime.step(action, true)
		if runtime.failed: break
		var v: Dictionary = runtime.observation(false).vehicle
		peak = maxf(peak, absf(float(v.rotation)))
		max_traction = maxf(max_traction, float(v.get("track_lab",{}).get("traction_absolute",0.0)))
	var final: Dictionary = runtime.observation(false)
	return {"x":Vector2(final.position).x, "peak":peak, "max_traction":max_traction, "failed":runtime.failed}

func close(runtime: Node) -> void:
	runtime.close()
	runtime.free()

func _run() -> void:
	# Definition bounds: optional keys are admitted only within range.
	var definition: Dictionary = Definitions.entry("scout","raycast_virtual")
	expect(Definitions.validate(definition).is_empty(), "authored definition unchanged and valid")
	for pair: Array in [["approach_run",0.5,true],["approach_run",1.5,false],["approach_angle",40.0,true],
			["approach_angle",80.0,false],["approach_reach",1.0,true],["approach_reach",2.0,false]]:
		var candidate: Dictionary = definition.duplicate(true)
		candidate[pair[0]] = pair[1]
		expect(Definitions.validate(candidate).is_empty() == pair[2], "bounded %s=%s" % [pair[0], pair[1]])

	# Original model fails the bank (retained reference); default is off.
	var off: Node = make("scout","raycast_virtual","granular")
	expect(off.vehicle.approach_run() == 0.0, "track runs are off by default")
	drive(off, 120, {"brake":true})
	var off_result: Dictionary = drive(off, 600, {"drive":0.65})
	expect(off_result.x < 160.0 and off_result.peak > 1.5, "original Scout still overturns at the first bank (reference retained)")
	close(off)

	# Controls: refused outside range and on other architectures.
	var sampled: Node = make("scout","sampled","granular")
	expect(not sampled.vehicle.set_approach_run(1.0), "sampled architecture refuses track runs")
	close(sampled)

	var on: Node = make("scout","raycast_virtual","granular")
	expect(not on.vehicle.set_approach_run(-0.1) and not on.vehicle.set_approach_run(1.2) and not on.vehicle.set_approach_run(NAN), "out-of-range strengths refused")
	expect(on.vehicle.set_approach_run(1.0), "track runs enabled on raycast Scout")
	drive(on, 120, {"brake":true})
	var settled: Dictionary = on.observation(false).vehicle
	expect(float(settled.track_lab.get("approach_load",-1.0)) < 1.0, "level machine at rest does not load its track runs")
	# Save/restore: the live strength is explicit vehicle state.
	var saved: Dictionary = on.vehicle.capture_state()
	expect(is_equal_approx(float(saved.get("approach_run",-1.0)), 1.0), "continuation records the live strength")
	expect(on.vehicle.set_approach_run(0.0) and on.vehicle.can_restore_state(saved) and on.vehicle.restore_state(saved) \
		and is_equal_approx(on.vehicle.approach_run(), 1.0), "restore returns the saved strength")
	var climb: Dictionary = drive(on, 600, {"drive":0.65})
	var maximum_force: float = float(on.vehicle.definition.drive_torque)/float(on.vehicle.definition.wheel_radius)
	# TRACKED-GROUND-002: the loose bank now receives the runs' load and shear.
	# Runs alone hold Scout upright past its original overturn point; the
	# earlier x > 200 depended on a bank that never yielded under them.
	expect(not climb.failed and climb.x > 160.0 and climb.peak < 1.2, "Scout passes its overturn point upright on the coupled bank (x=%.1f, peak=%.2f)" % [climb.x, climb.peak])
	expect(climb.max_traction <= maximum_force * 1.001, "total traction stays within the rated track force (%.0f <= %.0f)" % [climb.max_traction, maximum_force])
	close(on)
	# With traction control the same coupled runs carry Scout over the bank.
	var controlled: Node = make("scout","raycast_virtual","granular")
	expect(controlled.vehicle.set_approach_run(1.0) and controlled.vehicle.set_traction_control(1.0), "runs and traction control enabled")
	drive(controlled, 120, {"brake":true})
	var controlled_climb: Dictionary = drive(controlled, 600, {"drive":0.65})
	expect(not controlled_climb.failed and controlled_climb.x > 200.0 and controlled_climb.peak < 1.2, "Scout climbs the coupled bank with traction control (x=%.1f, peak=%.2f)" % [controlled_climb.x, controlled_climb.peak])
	expect(controlled_climb.max_traction <= maximum_force * 1.001, "traction control stays within the rated track force (%.0f <= %.0f)" % [controlled_climb.max_traction, maximum_force])
	close(controlled)

	# A rebuilt vehicle (new runtime, authored definition) admits the saved state.
	var rebuilt: Node = make("scout","raycast_virtual","granular")
	expect(rebuilt.vehicle.can_restore_state(saved), "rebuilt vehicle admits the saved track-run state")
	var plain: Dictionary = rebuilt.vehicle.capture_state()
	expect(not plain.has("approach_run"), "default-off saves omit the field (unchanged bytes)")
	var bad: Dictionary = saved.duplicate(true)
	bad.approach_run = 3.0
	expect(not rebuilt.vehicle.can_restore_state(bad), "malformed saved strength refused")
	close(rebuilt)
	# A Workshop toggle acts on the entire articulated vehicle, including
	# the section that leads on a reverse climb. Preserve old split saves.
	var train: Node = make("centipede","raycast_virtual","granular")
	expect(train.vehicle.set_approach_run(0.75) and train.vehicle.set_traction_control(0.5), "articulated controls accepted")
	var both: Dictionary = train.vehicle.capture_state()
	expect(both.rear_section.get("approach_run",0.0) == 0.75 and both.rear_section.get("traction_control",0.0) == 0.5, "rear section receives both strengths")
	expect(not train.vehicle.set_traction_control(NAN) and not train.vehicle.set_approach_run(-1.0) and train.vehicle.capture_state() == both, "refusal leaves both sections unchanged")
	close(train)
	var restored: Node = make("centipede","raycast_virtual","granular")
	expect(restored.vehicle.restore_state(both) and restored.vehicle._rear.approach_run() == 0.75 and restored.vehicle._rear.traction_control() == 0.5, "rear strengths survive fresh runtime")
	both.rear_section.erase("approach_run")
	both.rear_section.erase("traction_control")
	expect(restored.vehicle.restore_state(both) and restored.vehicle._rear.approach_run() == 0.0 and restored.vehicle.approach_run() == 0.75, "legacy split state loads without rewriting")
	expect(restored.vehicle.set_approach_run(0.0) and restored.vehicle.set_traction_control(0.0) and not restored.vehicle.capture_state().rear_section.has("traction_control"), "disabling restores stock control")
	close(restored)

	# Full forward demand on yielding ground must not command reverse
	# belt motion even when a loaded crawler rolls back down a bank.
	var heavy: Node = make("mammoth","raycast_virtual","granular")
	expect(heavy.vehicle.set_approach_run(1.0) and heavy.vehicle.set_traction_control(1.0), "Mammoth assists enabled")
	drive(heavy,120,{"brake":true})
	var loaded := 0
	var wrong_way := 0
	var peak_power := 0.0
	var spec: Dictionary = heavy.vehicle.definition
	var rated: float = float(spec.drive_torque) * float(spec.target_speed) / float(spec.wheel_radius)
	for tick: int in range(600):
		heavy.step({"drive":0.65},true)
		if heavy.failed: break
		peak_power = maxf(peak_power,float(heavy.observation(false).vehicle.track_lab.drive_power_bound_used))
		for row: Dictionary in heavy.vehicle._raycast_rows:
			if float(row.normal_load) > 0.01:
				loaded += 1
				if float(row.belt_speed) < -0.0001: wrong_way += 1
	expect(not heavy.failed and loaded > 600 and wrong_way == 0, "traction control never reverses a loaded forward belt (%d/%d)" % [wrong_way,loaded])
	expect(peak_power > 0.0 and peak_power <= rated * 1.001, "Mammoth respects rated power")
	close(heavy)
	print("TRACK_APPROACH_RESULT ", JSON.stringify({"checks":checks,"failures":failures}))
	quit(1 if failures else 0)
