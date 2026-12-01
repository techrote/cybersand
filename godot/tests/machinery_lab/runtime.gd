extends SceneTree
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const LabEquipment = preload("res://scripts/machinery_lab/equipment.gd")
const Telemetry = preload("res://scripts/machinery_lab/telemetry.gd")
const BaseEquipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for kind: String in ["excavator", "bulldozer", "crane", "recovery"]:
		await run_machine(kind)
	await refused_receipt_stops_before_tick()
	check(rows.size() == 4, "all four native machinery owners exercised")
	check(semantic_ticks >= 960, "all expected coupled semantic steps completed")
	print("MACHINERY_RUNTIME " + JSON.stringify({"checks": checks, "failures": failures,
		"rows": rows, "semantic_ticks": semantic_ticks, "wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"owner_physically_qualified": false}))
	quit(0 if failures.is_empty() else 1)

func run_machine(kind: String) -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	var model: String = str({"excavator": "excavator", "bulldozer": "terraformer", "crane": "atlas", "recovery": "proteus"}[kind])
	check(runtime.configure({"vehicle": model, "architecture": "sampled", "environment": "articulation", "extent": Vector2i(512,512), "workers": 1}), kind + ": native owner admitted")
	if not runtime.active():
		runtime.free()
		return
	check(runtime.equipment.get_script() == LabEquipment, kind + ": lab equipment factory used")
	var epoch: int = runtime.machinery_generation
	var telemetry = Telemetry.new()
	for tick: int in range(180):
		var prior: int = runtime.tick
		var observed: Dictionary = runtime.step({"brake": true, "outriggers": tick == 40}, true)
		if runtime.failed or runtime.tick != prior + 1:
			check(false, kind + ": native/rigid transaction: " + runtime.last_error)
			break
		semantic_ticks += 1
		check(telemetry.record(float(observed.step_ms), float(observed.physics_ms), runtime._bodies,
			int(observed.equipment.joint_count)), kind + ": finite physics observation")
	runtime.set_paused(true)
	var saved: Dictionary = runtime.capture_state()
	check(bool(saved.get("ok", false)), kind + ": continuation captured")
	var before_tick: int = runtime.tick
	var restored: bool = runtime.restore_state(saved)
	check(restored, kind + ": fresh owner reconstructs: " + runtime.last_error)
	check(runtime.equipment.get_script() == LabEquipment, kind + ": continuation preserves lab equipment subtype")
	check(runtime.machinery_generation != epoch and runtime.tick == before_tick, kind + ": fresh World epoch and retained semantic clock")
	check(not bool(runtime.equipment.refresh_observation().tether.active), kind + ": no stale live tether after reconstruction")
	for tick: int in range(60 if restored else 0):
		var prior: int = runtime.tick
		runtime.step({}, true)
		if runtime.failed or runtime.tick != prior + 1:
			check(false, kind + ": reconstructed native/rigid progression: " + runtime.last_error)
			break
		semantic_ticks += 1
	var body_ids: Array[int] = []
	for body: RigidBody2D in runtime._bodies: body_ids.append(body.get_instance_id())
	rows.append({"kind": kind, "tick": runtime.tick, "telemetry": telemetry.summary(),
		"equipment": runtime.equipment.refresh_observation(), "native_generation": runtime.machinery_generation})
	runtime.close()
	check(not runtime.active() and runtime._bodies.is_empty(), kind + ": bridge and owner lists retired")
	runtime.free()
	await process_frame
	for id: int in body_ids: check(not is_instance_id_valid(id), kind + ": physical body retired")

func refused_receipt_stops_before_tick() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"excavator","environment":"articulation","extent":Vector2i(512,512),"workers":1}), "receipt refusal fixture admitted")
	if not runtime.active():
		runtime.free()
		return
	var bucket: RigidBody2D = runtime.equipment.bodies()[runtime.equipment._bucket_index]
	check(runtime.paint(Vector2i(BaseEquipment._pose(bucket) * Vector2(3,5)),2,6), "refusal fixture has native material at the tool")
	# Corrupt only the consumer acknowledgement cursor. The next native command
	# remains real, but its receipt must be refused before another solver step.
	runtime.equipment._receipt_serial = 1000000
	var failed_before_clock: bool = false
	for index: int in range(12):
		var before: int = runtime.tick
		var native_before: int = int(runtime.world.get_tick_index())
		runtime.step({"tool":true},true)
		if runtime.failed:
			failed_before_clock = runtime.tick == before and int(runtime.world.get_tick_index()) == native_before
			break
	check(runtime.failed and failed_before_clock,"refused material receipt stops both clocks before sampling")
	check(runtime.last_error.contains("receipt refused"),"receipt refusal has an explicit fault reason")
	var stopped: int = runtime.tick
	runtime.step({},true)
	check(runtime.tick == stopped,"failed transaction cannot silently resume")
	runtime.close()
	runtime.free()
	await process_frame
