extends SceneTree

const MainBridge = preload("res://scripts/rapier_physics_bridge.gd")
var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func require_(ok: bool, label: String) -> void:
	if not ok:
		_errors.append(label)
		push_error(label)

func packet(rectangles: Array) -> PackedInt32Array:
	var out := PackedInt32Array([1,3,3+4*rectangles.size()])
	for r: Array in rectangles:
		out.append_array(PackedInt32Array(r))
	return out

func readback(bridge: Variant, expected: Array) -> Dictionary:
	var rid: RID = bridge._hard_surface_chunk_bodies[0]
	var actual: Dictionary = {}
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var rect := Rect2i(Vector2i(local.origin-half),Vector2i(half*2.0))
		actual[rect] = int(actual.get(rect,0))+1
	var wanted: Dictionary = {}
	for r: Array in expected:
		var rect := Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3]))
		wanted[rect] = int(wanted.get(rect,0))+1
	require_(actual==wanted,"actual static body rectangle multiset matches publication")
	return {"actual_shapes":PhysicsServer2D.body_get_shape_count(rid),"union_readback_matches":actual==wanted,
		"body_mode":PhysicsServer2D.body_get_mode(rid),"chunk_bodies":bridge._hard_surface_chunk_bodies.size()}

func queries(bridge: Variant, points: Array) -> Array:
	var direct: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(bridge._space)
	var out: Array = []
	for p: Array in points:
		var parameters := PhysicsPointQueryParameters2D.new()
		parameters.position = Vector2(float(p[0]),float(p[1]))
		parameters.collision_mask = 1
		parameters.collide_with_areas = false
		parameters.collide_with_bodies = true
		var hits: Array = direct.intersect_point(parameters,32)
		var found: bool = false
		for hit: Dictionary in hits:
			found = found or hit.rid == bridge._hard_surface_chunk_bodies[0]
		out.append({"point":p,"terrain_hit":found,"all_hits":hits.size()})
	return out

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2:quit(2);return
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var sentinel := RigidBody2D.new()
	sentinel.position = Vector2(-1000,-1000)
	sentinel.gravity_scale = 0.0
	sentinel.freeze = true
	viewport.add_child(sentinel)
	var bridge: Variant = MainBridge.new()
	var bodies: Array[RigidBody2D] = [sentinel]
	require_(bridge.initialize(viewport.world_2d.space,bodies,PackedVector2Array([Vector2.ONE]))==OK,"accepted main bridge initialized")
	var rows: Array = []
	for operation: Dictionary in spec.operations:
		var before: Array = []
		if not bridge._hard_surface_chunk_body_shape_rids.is_empty():before=bridge._hard_surface_chunk_body_shape_rids[0].duplicate()
		var packed: PackedInt32Array = packet(operation.rectangles)
		var started: int = Time.get_ticks_usec()
		var accepted: bool = bridge.queue_hard_surface_chunk_snapshot(packed)
		var queued_usec: int = Time.get_ticks_usec()-started
		require_(accepted,"chunk packet accepted")
		started = Time.get_ticks_usec()
		var processed: int = bridge.process_hard_surface_collider_budget(1,int(spec.budget_usec))
		var process_usec: int = Time.get_ticks_usec()-started
		var source_build_ms: float = bridge._last_hard_surface_build_time_ms
		# No shape readbacks or diagnostic spatial queries intervene before
		# these first eight steps; otherwise deferred work could move into them.
		var step_times: Array = []
		for step: int in range(8):
			started = Time.get_ticks_usec()
			bridge.step()
			step_times.append({"outer_usec":Time.get_ticks_usec()-started,
				"source_rapier_usec":bridge._last_step_time_ms*1000.0,
				"source_flush_usec":bridge._last_flush_time_ms*1000.0})
		var actual: Dictionary = readback(bridge,operation.rectangles)
		var retained: int = 0
		for rid: RID in before:
			if rid in bridge._hard_surface_chunk_body_shape_rids[0]:retained+=1
		var query_results: Array = queries(bridge,spec.query_points)
		for index: int in range(query_results.size()):
			require_(query_results[index].terrain_hit==operation.expected_hits[index],"post-step terrain query reflects current occupancy")
		rows.append({"operation":operation.name,"queue_usec":queued_usec,"process_usec":process_usec,
			"source_build_usec":source_build_ms*1000.0,"processed_chunks":processed,
			"remaining_chunks":bridge.pending_hard_surface_chunks(),"retained_rids":retained,
			"actual":actual,"steps":step_times,"queries_after_eight_steps":query_results})
	var start: int = Time.get_ticks_usec()
	bridge.shutdown()
	var shutdown_usec: int = Time.get_ticks_usec()-start
	viewport.free()
	var output: Dictionary = {"schema":"cybersand.rr002.structural.terrain.trace.v1","fixture":spec,
		"engine_version":Engine.get_version_info(),"processor_name":OS.get_processor_name(),"processor_count":OS.get_processor_count(),
		"rows":rows,"shutdown_usec":shutdown_usec,"errors":_errors,"ok":_errors.is_empty()}
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	if file!=null:file.store_string(JSON.stringify(output,"\t"));file.close()
	else:require_(false,"output write")
	print("RR002_TERRAIN ",JSON.stringify({"ok":_errors.is_empty(),"shapes":spec.shape_count,"errors":_errors}))
	quit(0 if _errors.is_empty() else 1)
