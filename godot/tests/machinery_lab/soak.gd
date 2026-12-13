extends SceneTree
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Telemetry = preload("res://scripts/machinery_lab/telemetry.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const LIFETIMES: int = 20
const STEPS_PER_LIFETIME: int = 6000
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var semantic_ticks: int = 0
var reconstructions: int = 0
var retired_body_count: int = 0
var peak_memory: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	for lifetime: int in range(LIFETIMES):
		await lifetime_case(lifetime)
		if not failures.is_empty(): break
	check(rows.size() == LIFETIMES, "all twenty native owner lifetimes completed")
	check(semantic_ticks == LIFETIMES * STEPS_PER_LIFETIME, "all120000 coupled steps completed")
	check(reconstructions == LIFETIMES * 3, "all sixty fresh owner reconstructions completed")
	if failures.is_empty(): await fleet_stress()
	print("MACHINERY_SOAK " + JSON.stringify({"checks":checks,"failures":failures,"rows":rows,
		"lifetimes":mini(rows.size(),LIFETIMES),
		"semantic_ticks":semantic_ticks,"required_semantic_ticks":LIFETIMES * STEPS_PER_LIFETIME,
		"reconstructions":reconstructions,"retired_body_count":retired_body_count,
		"peak_godot_static_memory_bytes":peak_memory,
		"memory_scope":"Godot tracked static allocations; not process RSS or a complete native leak proof",
		"wall_ms":(Time.get_ticks_usec()-started)/1000.0,"owner_physically_qualified":false}))
	quit(0 if failures.is_empty() else 1)

func lifetime_case(index: int) -> void:
	var model: String = ["excavator","terraformer","atlas","proteus"][index % 4]
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":model,"environment":"articulation","extent":Vector2i(512,512),"workers":1}), "lifetime%d configured" % index)
	if not runtime.active():
		runtime.free()
		return
	var telemetry = Telemetry.new()
	var local_steps: int = 0
	var refusal_atomic: bool = true
	var pending_retired: Array[int] = []
	for step: int in range(STEPS_PER_LIFETIME):
		var phase: int = step % 1200
		var axes := Vector3.ZERO
		if phase < 300: axes[int(step / 1200) % 3] = 0.22
		elif phase >= 600 and phase < 900: axes[int(step / 1200) % 3] = -0.22
		var before: int = runtime.tick
		var observed: Dictionary = runtime.step({"brake":true,"equipment_axis":axes,"outriggers":step == 120}, true)
		if runtime.failed or runtime.tick != before + 1:
			check(false,"lifetime%d step%d: %s" % [index,step,runtime.last_error])
			break
		local_steps += 1
		semantic_ticks += 1
		if not telemetry.record(float(observed.step_ms),float(observed.physics_ms),runtime._bodies,int(observed.equipment.joint_count) + int(observed.vehicle.get("joint_count",0))):
			check(false,"lifetime%d step%d nonfinite state" % [index,step])
			break
		if step in [1499,2999,4499]:
			runtime.set_paused(true)
			var saved: Dictionary = runtime.capture_state()
			var old_world: int = runtime.world.get_instance_id()
			var damaged: Dictionary = saved.duplicate(true)
			damaged.equipment.machinery_grade.points = [[10,10],[9,12]]
			var accepted_bad: bool = runtime.restore_state(damaged)
			refusal_atomic = refusal_atomic and not accepted_bad and runtime.world.get_instance_id() == old_world and runtime.tick == before + 1
			check(not accepted_bad,"malformed profile refused before adoption")
			pending_retired.append(old_world)
			pending_retired.append(runtime.viewport.get_instance_id())
			for body: RigidBody2D in runtime._bodies: pending_retired.append(body.get_instance_id())
			if not runtime.restore_state(saved):
				check(false,"valid reconstruction failed: " + runtime.last_error)
				break
			check(runtime.world.get_instance_id() != old_world,"reconstruction creates a fresh native owner")
			reconstructions += 1
		if step % 120 == 119:
			await process_frame
			for retired: int in pending_retired: check(not is_instance_id_valid(retired),"replacement retires each prior World and physical body")
			pending_retired.clear()
			peak_memory = maxi(peak_memory,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			if runtime.failed: break
	check(local_steps == STEPS_PER_LIFETIME,"lifetime%d completed every prescribed step" % index)
	check(refusal_atomic,"lifetime%d malformed continuation retains live owner and clock" % index)
	check(runtime.tick == int(runtime.world.get_tick_index()),"lifetime%d native and physical clocks agree" % index)
	check(runtime._bodies.size() <= 6,"lifetime%d bounded body population" % index)
	var ids: Array[int] = []
	ids.append(runtime.world.get_instance_id())
	ids.append(runtime.viewport.get_instance_id())
	for body: RigidBody2D in runtime._bodies: ids.append(body.get_instance_id())
	rows.append({"lifetime":index,"model":model,"steps":local_steps,"telemetry":telemetry.summary(),
		"refusal_atomic":refusal_atomic,"equipment":runtime.equipment.refresh_observation()})
	runtime.close()
	runtime.free()
	await process_frame
	for id: int in ids:
		check(not is_instance_id_valid(id),"retired owner releases physical body")
		retired_body_count += 1

func fleet_stress() -> void:
	var runtime = Runtime.new()
	root.add_child(runtime)
	check(runtime.configure({"vehicle":"atlas","environment":"articulation","extent":Vector2i(2048,512),"workers":1}),"fleet stress owner admitted")
	if not runtime.active():
		runtime.free()
		return
	var definition: Dictionary = Definitions.entry("atlas","sampled")
	for index: int in range(1,4):
		check(runtime.spawn_vehicle(definition,Vector2(200+420*index,328)),"stress crane admitted: " + runtime.last_error)
	for index: int in range(16):
		check(runtime.spawn_object("crate",Vector2(450+70*index,245)),"stress payload admitted")
	var telemetry = Telemetry.new()
	var completed: int = 0
	for step: int in range(2400):
		if step % 120 == 0: runtime.select_vehicle(int(step / 120) % 4)
		var before: int = runtime.tick
		var state: Dictionary = runtime.step({"brake":true,"outriggers":step < 480 and step % 120 == 0,
			"equipment_axis":Vector3(0.1 if step % 600 < 300 else -0.1,0,0)},true)
		if runtime.failed or runtime.tick != before + 1:
			check(false,"fleet stress failed: " + runtime.last_error)
			break
		if not telemetry.record(float(state.step_ms),float(state.physics_ms),runtime._bodies,_fleet_joints(runtime)):
			check(false,"fleet stress nonfinite sample")
			break
		completed += 1
		if step % 120 == 119: await process_frame
	check(completed == 2400,"complete four-crane sixteen-payload stress schedule")
	check(runtime._bodies.size() == 40,"exact forty-body stress roster")
	rows.append({"case":"four_cranes_sixteen_payloads","steps":completed,"telemetry":telemetry.summary()})
	var retired: Array[int] = [runtime.world.get_instance_id(),runtime.viewport.get_instance_id()]
	for body: RigidBody2D in runtime._bodies: retired.append(body.get_instance_id())
	runtime.close()
	runtime.free()
	await process_frame
	for id: int in retired: check(not is_instance_id_valid(id),"fleet stress World, viewport and body retire")

func _fleet_joints(runtime: Node) -> int:
	var result: int = 0
	for member: Dictionary in runtime.fleet: result += int(member.equipment.refresh_observation().joint_count) + int(member.vehicle.refresh_observation().get("joint_count",0))
	return result
