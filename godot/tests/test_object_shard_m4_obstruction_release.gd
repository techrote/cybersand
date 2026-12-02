extends SceneTree

# Actual ordinary World / worker / Main-owned Rapier witness. A full native
# carrier field first proves repeated recoverable obstruction. An ordinary
# paused terrain erasure then creates space; no body pose or force is injected.
const Fixture = preload("res://tests/support/object_shard_m4_workbench_fixture.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
var f: RefCounted
var cases: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _body_rows() -> Dictionary:
	var result: Dictionary = {}
	for row: Dictionary in f.frame().get("shards",[]):
		if not row.get("has_body",false): continue
		var id: int = int(row.id)
		if not f.runtime().bridge.bodies.has(id): continue
		var actual: Dictionary = f.runtime().bridge.bodies[id]
		var pose: Transform2D = PhysicsServer2D.body_get_state(actual.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		result[id] = {"id":id,"generation":row.generation,"body_generation":row.body_generation,
			"geometry_revision":row.geometry_revision,"rid":actual.rid.get_id(),
			"position":[pose.origin.x,pose.origin.y],"rotation":pose.get_rotation(),
			"velocity":PhysicsServer2D.body_get_state(actual.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"sleeping":PhysicsServer2D.body_get_state(actual.rid,PhysicsServer2D.BODY_STATE_SLEEPING),
			"shapes":PhysicsServer2D.body_get_shape_count(actual.rid),
			"layer":PhysicsServer2D.body_get_collision_layer(actual.rid),
			"mask":PhysicsServer2D.body_get_collision_mask(actual.rid),
			"mode":PhysicsServer2D.body_get_mode(actual.rid),"space":PhysicsServer2D.body_get_space(actual.rid).get_id(),
			"native_position":[row.position_x,row.position_y],"pose_serial":row.pose_serial}
	return result

func _sample() -> Dictionary:
	return {"tick":f.tick(),"intervals":f.runtime().physical_intervals,"steps":f.runtime().physical_steps,
		"recoveries":f.runtime().motion_recoveries,"failures":f.runtime().motion_recovery_failures,
		"held_reason":f.runtime().held_reason,"bodies":_body_rows(),
		"acks":f.runtime().native_pose_acknowledgements,"echoes":f.runtime().native_pose_echo_checks}

func _step() -> bool:
	var tick: int = f.tick()
	var intervals: int = f.runtime().physical_intervals
	if not f.expect(f.bench.step_once(),"one ordinary native/physical interval admitted"): return false
	if not await f.until(func(): return f.tick()>=tick+1,"ordinary native interval completes"): return false
	if not await f.pause(): return false
	return f.expect(f.tick()==tick+1 and f.runtime().physical_intervals==intervals+1 \
		and f.runtime().native_pose_acknowledgements==f.runtime().native_pose_echo_checks,
		"exact semantic interval and all actual physical pose acknowledgements retained")

func _install(kind: String, count: int) -> bool:
	var previous: int = int(f.frame().world_generation)
	var data: Dictionary = Setup.fresh(PackedInt32Array(f.bench.applied.liquid_policy),Vector2i(512,512))
	var material: int = Setup.SAND if kind=="sand" else Setup.WATER
	data.edits = [[0,0,512,512,1],[3,3,506,397,material],[3,404,506,60,0]]
	if kind=="mixed": data.edits.append([3,160,506,240,Setup.SAND])
	for i: int in range(count): data.edits.append([220+i*32,160,3,3,Setup.WOOD])
	if not f.expect(f.bench.apply(data),"ordinary filled "+kind+" obstruction authored"): return false
	if not await f.until(f.installed,"authored obstruction World installed"): return false
	f.bench.set_camera(2)
	if not f.play(): return false
	if not await f.until(func(): return int(f.frame().get("world_generation",0))>previous \
		and f.runtime().owns_terrain() and f.body_count()==count,"actual coherent bodies promoted inside native obstruction"): return false
	return await f.pause()

func _erase_native_space(before: Dictionary) -> Dictionary:
	var positions: Array = []
	for row: Dictionary in before.bodies.values():
		var x: int = floori(float(row.position[0]))-4
		var y: int = floori(float(row.position[1]))+5
		for dy: int in range(24):
			for dx: int in range(12): positions.append(Vector2i(x+dx,y+dy))
	var groups: Dictionary = f.runtime().visible_edit_groups(positions,true)
	if not f.expect(groups.size()==1 and groups.get(0,[])==positions and positions.size()<=4096,
		"release edits target only bounded ordinary terrain, preserving coherent owners"): return {}
	if not f.expect(f.bench._object_shard_terrain_history_capacity(positions.size()),
		"ordinary authoring history reserves every release edit"): return {}
	var uploaded: Dictionary = {"world_generation":f.host.last_uploaded_world_generation,
		"world_revision":f.host.last_uploaded_revision,"render_serial":f.host.last_uploaded_render_snapshot_serial}
	var request: Dictionary = f.bench.object_shard_m4_port.queue_intent(
		f.host.simulation_worker,f.host.latest_snapshot,uploaded,f.runtime().visible_observation(),
		"erase",positions[0],{},Time.get_ticks_usec(),[],positions,
		{"probability_ppm":1000000,"seed":0,"material_filter":-1})
	if not f.expect(request.get("ok",false),"native terrain removal admitted"): return {}
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"release transaction drains"): return {}
	if not await f.pause(): return {}
	var receipt: Dictionary = {}
	for row: Dictionary in f.bench.object_shard_m4_port.results:
		if row.get("action_id")==request.action_id and row.get("port_generation")==request.port_generation:
			receipt=row.duplicate(true)
	var native: Dictionary = receipt.get("native_receipt",{})
	if not f.expect(receipt.get("outcome")=="Applied" and native.get("domain")=="terrain" \
		and native.get("source_terrain_cells")==positions and int(native.get("removed_cells",0))>0 \
		and f.tick()==before.tick and f.runtime().physical_steps==before.steps,
		"actual terrain deletion creates space without physical or semantic advancement"): return {}
	return receipt

func _capture(label: String) -> Dictionary:
	if DisplayServer.get_name()=="headless": return {"rendered":false,"reason":"headless development"}
	var directory: String = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if directory.is_empty(): return {"rendered":false,"reason":"no artifact directory requested"}
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if not f.expect(image!=null and not image.is_empty(),"actual graphical obstruction frame available"):
		return {"rendered":false}
	var png: PackedByteArray = image.save_png_to_buffer()
	if not f.expect(not png.is_empty(),"actual graphical obstruction PNG encoded"):
		return {"rendered":false}
	var capture: Dictionary = f._retain_inventory_bytes("obstruction-"+label+".png",png)
	capture["rendered"] = capture.get("retained",false)
	f.expect(capture.rendered,"actual graphical obstruction frame saved")
	return capture

func _mutate_obstructed(item: Dictionary) -> bool:
	var target: Dictionary = f.moving_target(Setup.WOOD)
	if not f.expect(not target.is_empty(),"current obstructed structural cell remains editable"): return false
	var before: Dictionary = _sample()
	var owner: int = int(target.owner)
	var wood: int = f.material_count(Setup.WOOD)
	var request: Dictionary = f.bench.object_shard_m4_action(target.position,"erase",f.runtime().visible_observation(),target)
	if not f.expect(request.get("ok",false),"geometry mutation admitted while materially obstructed"): return false
	if not await f.until(func(): return f.bench.object_shard_m4_port.pending_count()==0,"obstructed mutation drains"): return false
	if not await f.pause(): return false
	var receipt: Dictionary = {}
	for row: Dictionary in f.bench.object_shard_m4_port.results:
		if row.get("action_id")==request.action_id and row.get("port_generation")==request.port_generation:
			receipt=row.duplicate(true)
	var after: Dictionary = _sample()
	var body: Dictionary = after.bodies.get(owner,{})
	item["obstructed_mutation"]={"target":target,"before":before,"after":after,"receipt":receipt}
	if not f.expect(receipt.get("outcome")=="Applied" and not body.is_empty() \
		and body.rid==before.bodies[owner].rid and body.geometry_revision>before.bodies[owner].geometry_revision \
		and body.shapes>0 and f.material_count(Setup.WOOD)==wood-1 \
		and after.tick==before.tick and after.steps==before.steps,
		"obstructed geometry replaces its collider on the same physical owner with one exact material debit"): return false
	for i: int in range(8):
		if not await _step(): return false
		item.trace.append(_sample())
	f.validate_physics()
	return f.expect(f.runtime().motion_recovery_failures==0 and f.runtime().held_reason.is_empty(),
		"geometry mutation preserves continued bounded native/physical recovery")

func _case(kind: String, count: int) -> bool:
	if not await _install(kind,count): return false
	var item: Dictionary = {"kind":kind,"count":count,"start":_sample(),"trace":[]}
	cases.append(item)
	for i: int in range(12):
		if not await _step(): return false
		item.trace.append(_sample())
	var obstructed: Dictionary = _sample()
	item["obstructed"]=obstructed
	item["obstructed_capture"]=await _capture(kind+"-%d-before"%count)
	if not f.expect(int(obstructed.recoveries)>int(item.start.recoveries) and int(obstructed.failures)==0,
		"real native displacement exhaustion produces acknowledged bounded recovery"): return false
	if kind=="mixed":
		if not await _mutate_obstructed(item): return false
		obstructed=_sample()
		item["obstructed_after_mutation"]=obstructed
	var wood: int = f.material_count(Setup.WOOD)
	item["inventory_before"]=await f.validate_quantity_ledger()
	item["release_receipt"]=await _erase_native_space(obstructed)
	if item.release_receipt.is_empty(): return false
	var after_edit: Dictionary = _sample()
	for id: int in obstructed.bodies:
		var before: Dictionary = obstructed.bodies[id]
		var after: Dictionary = after_edit.bodies.get(id,{})
		if not f.expect(not after.is_empty() and after.rid==before.rid and after.position==before.position \
			and after.geometry_revision==before.geometry_revision and after.body_generation==before.body_generation,
			"terrain erasure preserves actual body identity, geometry and pose"): return false
	var maximum: Dictionary = {}
	for i: int in range(48):
		if not await _step(): return false
		var current: Dictionary = _sample()
		item.trace.append(current)
		for id: int in obstructed.bodies:
			var row: Dictionary = current.bodies.get(id,{})
			if row.is_empty(): continue
			var start: Array = obstructed.bodies[id].position
			var distance: float = Vector2(row.position[0],row.position[1]).distance_to(Vector2(start[0],start[1]))
			maximum[id]=maxf(float(maximum.get(id,0.0)),distance)
	var final: Dictionary = _sample()
	item["maximum_travel_after_release"]=maximum
	item["final"]=final
	item["released_capture"]=await _capture(kind+"-%d-after"%count)
	item["inventory_after"]=await f.validate_quantity_ledger()
	for id: int in obstructed.bodies:
		var row: Dictionary = final.bodies.get(id,{})
		var prior: Dictionary = obstructed.bodies[id]
		if not f.expect(float(maximum.get(id,0.0))>0.25 and not row.is_empty() \
			and row.rid==prior.rid and row.generation==prior.generation and row.body_generation==prior.body_generation \
			and row.shapes>0 and row.layer==1 and row.mask==1 and row.mode==PhysicsServer2D.BODY_MODE_RIGID \
			and row.space==f.runtime().bridge.space.get_id(),
			"previously obstructed body resumes actual motion with the same enabled physical identity"): return false
	f.validate_physics()
	return f.expect(f.material_count(Setup.WOOD)==wood and int(final.failures)==0 and str(final.held_reason).is_empty(),
		"release preserves all structural material and leaves no unresolved physical recovery")

func _run() -> void:
	f=Fixture.new(self)
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1920,1080)
	var passed: bool = await f.open("tower")
	if passed:
		for spec: Array in [["water",1],["sand",1],["mixed",1],["water",3]]:
			if not await _case(str(spec[0]),int(spec[1])):
				passed=false
				break
	await f.close()
	print(JSON.stringify({"schema":"objectshard-m4-obstruction-release-v1","checks":f.checks,
		"failures":f.failures,"cases":cases,"source_commit":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"display":DisplayServer.get_name(),"scope":"real ordinary terrain erasure and native/Godot/Rapier progression; no injected physical pose or force"}))
	quit(0 if passed and f.failures.is_empty() else 1)
