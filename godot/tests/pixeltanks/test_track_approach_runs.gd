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
	print("TRACK_APPROACH_RESULT ", JSON.stringify({"checks":checks,"failures":failures}))
	quit(1 if failures else 0)
