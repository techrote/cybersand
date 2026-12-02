extends SceneTree
const Runtime = preload("res://scripts/joint_machinery/motion_work_runtime.gd")
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func _counts(runtime: Node) -> Array:
	var crop: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i.ZERO, Vector2i(512,512))
	if not bool(crop.get("ok", false)): return [-1,-1]
	var cells: PackedByteArray = crop.cells
	return [cells.count(2),cells.count(13)]

func _step(runtime: Node, input: Dictionary) -> bool:
	var prior: int = runtime.tick
	var native_tick: int = int(runtime.world.get_tick_index())
	var physics_tick: int = runtime.bridge.manual_step_count()
	runtime.step(input, true)
	return not runtime.failed and runtime.tick == prior + 1 and int(runtime.world.get_tick_index()) == native_tick + 1 and runtime.bridge.manual_step_count() == physics_tick + 1

func _run() -> void:
	for enabled: bool in [false,true]:
		await _case(enabled)
	_finish()

func _case(enabled: bool) -> void:
	var label: String = "powered_tool" if enabled else "disabled_tool"
	var runtime = Runtime.new()
	root.add_child(runtime)
	var admitted: bool = runtime.configure({"vehicle": "terraformer", "architecture": "sampled",
		"environment": "granular", "extent": Vector2i(512,512), "workers": 1})
	_check(admitted, label + ": actual native and Rapier World admitted")
	if not admitted:
		runtime.close()
		runtime.free()
		return
	# Mixed native Powder material, authored once before measurement.
	_check(bool(runtime.world.diagnostic_fill_rect(Vector2i(165,328),Vector2i(30,12),13)), label + ": movable Stone cutting bank authored")
	var initial: Array = _counts(runtime)
	_check(initial[0] > 0 and initial[1] > 0, label + ": initial native Sand and Stone inventory")
	var completed: int = 0
	var healthy: bool = true
	for tick: int in range(180):
		if not _step(runtime, {"brake":true}):
			healthy = false
			break
		completed += 1
	for tick: int in range(120 if healthy else 0):
		if not _step(runtime, {"brake":true,"tool":true}):
			healthy = false
			break
		completed += 1
	var idle: Dictionary = runtime.equipment.refresh_observation().motion_work
	_check(int(idle.requests) == 0 and int(idle.moved_cells) == 0, label + ": held tool without drive cannot spend motion credit")
	var start: Vector2 = Body.pose(runtime.vehicle.chassis_body()).origin
	var tool_steps: int = 0
	for tick: int in range(720 if healthy else 0):
		if not _step(runtime, {"drive":1.0,"tool":enabled}):
			healthy = false
			break
		completed += 1
		tool_steps += 1
	var final: Dictionary = runtime.equipment.refresh_observation()
	var motion: Dictionary = final.motion_work
	var cargo: Dictionary = final.excavation
	var final_count: Array = _counts(runtime)
	var end: Vector2 = Body.pose(runtime.vehicle.chassis_body()).origin
	_check(healthy and completed == 1020 and tool_steps == 720, label + ": complete coupled native/rigid progression: " + runtime.last_error)
	_check(end.x - start.x > 20.0, label + ": actual forward motion")
	_check(initial == final_count, label + ": complete native Sand and Stone material counts conserved")
	_check(bool(cargo.accounting_verified) and int(cargo.carried) == 0 and int(cargo.pushed) == int(motion.moved_cells), label + ": native tool receipt custody")
	_check(not bool(motion.pending) and int(motion.moved_cells) <= int(motion.proposed_cells), label + ": no unresolved or excessive transfer")
	_check(float(motion.proposed_cells) <= float(motion.observed_forward_travel) * 2.0 + 0.001, label + ": transfer budget earned by observed motion")
	_check(float(motion.peak_proxy_force) <= 240.01, label + ": application-point proxy force ceiling")
	if enabled:
		_check(int(motion.requests) > 0 and int(motion.moved_cells) > 0, label + ": actual native transfers")
		_check(float(motion.proxy_impulse_sum) > 0.0, label + ": actual resisting impulse applied")
	else:
		_check(int(motion.requests) == 0 and float(motion.proxy_impulse_sum) == 0.0, label + ": inactive tool produces no extra native edits or proxy impulse")
	rows.append({"case": label, "semantic_ticks": completed, "native_ticks": int(runtime.world.get_tick_index()),
		"actual_steps": runtime.bridge.manual_step_count(), "initial_material_counts": initial, "final_material_counts": final_count,
		"forward_displacement": end.x - start.x, "motion": motion, "native_custody": cargo,
		"scope": "actual evolving World with existing native response plus bounded tool-specific reaction proxy; no closed grain momentum"})
	var ids: Array[int] = []
	for part: RigidBody2D in runtime._bodies: ids.append(part.get_instance_id())
	runtime.close()
	runtime.free()
	await process_frame
	for id: int in ids: _check(not is_instance_id_valid(id), label + ": owner body retired")

func _finish() -> void:
	var result: Dictionary = {"checks": checks, "failures": failures, "rows": rows, "owner_physically_qualified": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--machinery-output="):
			var file := FileAccess.open(arg.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if file == null: failures.append("Could not write evidence")
			else:
				file.store_string(JSON.stringify(result) + "\n")
				file.close()
	print("JOINT_MACHINERY_NATIVE_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
