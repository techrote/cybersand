extends "res://tests/test_object_shard_m4_constraint_bridge.gd"

func _run() -> void:
	for angle: float in [0.0,0.00002]:
		for velocity: float in [-1.0,-2.0]:
			clear_floor_step(angle,velocity)
	_finish()

func clear_floor_step(angle: float, vertical: float) -> void:
	session += 1
	var space: RID = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space,false)
	var bridge = Bridge.new()
	bridge.initialize(session,space)
	var floor_data: Array = [
		{"session":session,"id":1,"revision":1,"digest":"clear-left-floor","rectangles":PackedInt32Array([128,464,64,48])},
		{"session":session,"id":2,"revision":1,"digest":"clear-right-floor","rectangles":PackedInt32Array([192,464,64,48])}]
	expect(bridge.install_terrain(floor_data).get("ok",false),"pre-step qualified native floor installed")
	var one: Dictionary = box(1,Vector2(173,419),Vector2(0,vertical),angle,.001)
	one.merge({"rectangles":PackedInt32Array([1,1,48,12,1,13,12,20,37,13,12,20,1,33,48,12]),
		"width":50,"height":46,"mass":1632.0,"com_x":25.0,"com_y":23.0,"inertia":707200.0},true)
	expect(bridge.reserve_body(one).get("ok",false) and bridge.activate(one).get("ok",false),"real hollow frame activated")
	var before: Array = bridge.sample_poses()
	one.pose_serial=before[0].pose_serial
	var old_transform: Transform2D = PhysicsServer2D.body_get_state(bridge.bodies[1].rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	ClassDB.class_call_static(RAPIER,&"space_step",space,DELTA)
	ClassDB.class_call_static(RAPIER,&"space_flush_queries",space)
	var sampled: Dictionary = bridge.capture_completed_main_step(1,DELTA)
	expect(sampled.get("ok",false),"real completed interval captured")
	var actual_transform: Transform2D = PhysicsServer2D.body_get_state(bridge.bodies[1].rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var actual_bounds: Rect2=bridge._compound_bounds(bridge.bodies[1],actual_transform)
	var old_bounds: Rect2=bridge._compound_bounds(bridge.bodies[1],old_transform)
	expect(actual_bounds.end.y<=464.0,"actual completed solver pose is already clear of the floor")
	var result: Dictionary = bridge.constrain_completed_main_motion(refusal(before[0],sampled.poses[0]),
		{"session":session,"tick":17,"shards":[one]},sampled.poses,1,roster(space))
	expect(result.get("ok",false),"already-clear current state admits the bounded monotone floor-avoiding target")
	evidence.append({"case":"actual-clear-floor","initial_angle":angle,"initial_vertical_velocity":vertical,
		"before":before,"attempted":sampled.poses,"actual_bounds_bottom":actual_bounds.end.y,
		"previous_bounds_bottom":old_bounds.end.y,"result":result})
	bridge.shutdown();PhysicsServer2D.free_rid(space)
