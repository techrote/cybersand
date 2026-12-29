extends "res://tests/test_object_shard_sleep_load.gd"

# OBJECTSHARD-SUPPORTED-REST-001 M3 first witness (independent probe).
# Gallery "Loaded Levers" settled as in test_object_shard_sleep_load.gd (49
# native carriers resting on levers 1 and 2; lever 3 unloaded; caps in place).
# Then the SAME horizontal impulse is applied to lever 1 (loaded) and lever 3
# (empty) in one interval through the gameplay impulse command. Records the
# accepted velocity change and displacement per interval, the incumbent
# sleep-load ledger status and supported-rest status. No support is removed.
# User args: --segments=N --impulse=I (cells/s per unit mass) --rest=0|1 --arm=awake|legacy|wake|rest
# Writes $CYBERSAND_REST_OUT.

func _arg(name: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return fallback


func _direct(id: int) -> Dictionary:
	var rid: RID = workshop._owner._material_bodies[id].node.get_rid()
	var t: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	var v: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"x": t.origin.x, "y": t.origin.y, "rotation": t.get_rotation(), "vx": v.x, "vy": v.y,
		"omega": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
		"mass": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS)),
		"force": [PhysicsServer2D.body_get_constant_force(rid).x, PhysicsServer2D.body_get_constant_force(rid).y]}


func run() -> void:
	segments = int(_arg("segments", "4"))
	var speed: float = float(_arg("impulse", "8"))
	var arm_name: String = _arg("arm", "rest")
	var arm: Dictionary = {}
	for a: Dictionary in ARMS:
		if a.name == arm_name:
			arm = a
	var result: Dictionary = {"segments": segments, "impulse_speed": speed, "arm": arm_name, "rest": int(_arg("rest", "0"))}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = Gallery.scenario_for_key("loaded-levers")
	workshop._debris_sleep = arm.sleep
	workshop._sleep_load_mode = arm.mode
	workshop._jam_mode = 1
	workshop._replace_world()
	workshop._segments = segments
	await process_frame
	await process_frame
	var session: Object = workshop._owner
	if session.has_method("set_supported_rest"):
		result["set_rest"] = session.set_supported_rest(int(_arg("rest", "0")))
	var ids: Dictionary = _lever_ids()
	result["ids"] = ids
	for load_key: String in ["load1", "load2"]:
		result[load_key + "_released"] = await cut_and_release(int(ids[load_key]), false)
	var settled: int = 0
	for i: int in range(SETTLE_INTERVALS + QUIET_INTERVALS):
		if not workshop._step():
			break
		settled += 1
	result["settled"] = settled
	result["debris"] = _debris()
	result["load_status"] = session.debris_sleep_load_status(true)
	var l1: int = int(ids.lever1)
	var l3: int = int(ids.lever3)
	result["before"] = {"lever1": _direct(l1), "lever3": _direct(l3)}
	var m1: float = float(result.before.lever1.mass)
	var m3: float = float(result.before.lever3.mass)
	var commands: Array[Dictionary] = [
		{"kind":"impulse","body_id":l1,"impulse":Vector2(speed * m1, 0.0),"torque":0.0},
		{"kind":"impulse","body_id":l3,"impulse":Vector2(speed * m3, 0.0),"torque":0.0}]
	result["commanded"] = {"lever1": speed * m1, "lever3": speed * m3, "dv": speed}
	if session.has_method("set_motion_trace"):
		var traced: Array[int] = [l1, l3]
		session.set_motion_trace(traced)
	var series: Array = []
	for i: int in range(30):
		var none: Array[Dictionary] = []
		var ok: bool = workshop._step(commands if i == 0 else none)
		series.append({"interval": i, "ok": ok, "lever1": _direct(l1), "lever3": _direct(l3), "debris": _debris()})
		if not ok:
			break
	result["series"] = series
	result["trace"] = session.motion_trace() if session.has_method("motion_trace") else []
	result["rest_status"] = session.supported_rest_status() if session.has_method("supported_rest_status") else {}
	result["stopped"] = workshop._stopped
	result["reason"] = str(workshop._terminal_interval_failure.get("reason", ""))
	var out: String = OS.get_environment("CYBERSAND_REST_OUT")
	var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	workshop._retire_world()
	workshop.free()
	quit(0)
