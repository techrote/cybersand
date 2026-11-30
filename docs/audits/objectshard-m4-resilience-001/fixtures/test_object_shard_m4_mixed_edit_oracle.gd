extends "res://tests/test_object_shard_m4_resilience.gd"

func _run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	input=InputFixture.new(self)
	f=input.f
	if not await f.open("tower"):
		await _finish(); return
	for delay: float in [0.0,0.12,0.12]:
		if not await _editing_and_restore(delay): break
		print("EDITOR_ORACLE_ITERATION ",JSON.stringify({"delay":delay,
			"erosion":evidence.live_erosion,"painting":evidence.editing}))
	await _finish()

func _finish() -> void:
	if f!=null and not f.failures.is_empty() and f.runtime()!=null:
		var bridge: RefCounted = f.runtime().bridge
		var bodies: Array = []
		for id: int in bridge.bodies:
			var body: Dictionary = bridge.bodies[id]
			var actual: Transform2D = PhysicsServer2D.body_get_state(body.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var sample: Dictionary = {"id":id,"rid":body.rid.get_id(),"actual_transform":actual,
				"actual_origin":[actual.origin.x,actual.origin.y],"actual_angle":actual.get_rotation(),
				"mass":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_MASS),
				"inertia":PhysicsServer2D.body_get_param(body.rid,PhysicsServer2D.BODY_PARAM_INERTIA),
				"actual_bounds":bridge._compound_bounds(body,actual)}
			for key: String in ["rectangles","motion_reference","motion_radius","rotation_radius","rotation","geometry_revision"]:
				sample[key]=body.get(key)
			bodies.append(sample)
		var terrain: Array = []
		for id: int in bridge.terrain:
			var record: Dictionary = bridge.terrain[id]
			terrain.append({"id":id,"rid":record.rid.get_id(),"rectangles":record.get("constraint_rectangles"),
				"revision":record.get("revision"),"digest":record.get("digest"),
				"installed_after_step":record.get("installed_after_step")})
		print("EDITOR_ORACLE_FAILURE_GEOMETRY ",JSON.stringify({"frame":f.frame(),"bodies":bodies,
			"terrain":terrain,"bridge_steps":bridge.steps,"diagnostics":f.diagnostics()}))
	await super._finish()
