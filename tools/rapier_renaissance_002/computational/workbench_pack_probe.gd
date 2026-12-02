extends SceneTree
# Exact copied pack_sample and one local-property-cache experiment.
const SERVER: StringName = &"RapierPhysicsServer2D"
var config: Dictionary = {}
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func packet_hash(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--config="): config = JSON.parse_string(FileAccess.get_file_as_string(argument.substr(9)))
	var control: Variant = load("res://pack_control.gd").new()
	var cached: Variant = load("res://pack_cached.gd").new()
	var count: int = int(config.bodies)
	var proxies: int = int(config.proxies_per_body)
	var warmup: int = int(config.get("warmup",60))
	var measured: int = int(config.get("steps",300))
	if count < 1 or count > 128 or proxies not in [1,8] or measured < 1 or measured > 600:
		push_error("pack fixture bounds")
		quit(2)
		return
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var space: RID = viewport.world_2d.space
	PhysicsServer2D.space_set_active(space,false)
	var bodies: Array[RigidBody2D] = []
	var rects: Array = []
	var members: Array[Dictionary] = []
	var geometry := PackedFloat64Array()
	var first_proxy: int = 1
	for index: int in range(count):
		var body := RigidBody2D.new()
		body.mass = 1.0
		body.gravity_scale = 0.0
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		body.can_sleep = false
		body.collision_layer = 0
		body.collision_mask = 0
		body.position = Vector2((index%16)*24,(index/16)*24)
		body.rotation = 0.2*float(index%3-1)
		body.linear_velocity = Vector2(12,0.5)
		body.angular_velocity = 0.1
		var local_rects: Array = []
		for proxy: int in range(proxies):
			var size := Vector2(8.0/proxies,8.0)
			var centre := Vector2(-4.0+(proxy+0.5)*size.x,0)
			var shape := RectangleShape2D.new()
			shape.size = size
			var collider := CollisionShape2D.new()
			collider.shape = shape
			collider.position = centre
			body.add_child(collider)
			local_rects.append({"center":centre,"size":size})
			geometry.append_array(PackedFloat64Array([centre.x,centre.y,size.x,size.y]))
		viewport.add_child(body)
		body.force_update_transform()
		bodies.append(body)
		rects.append(local_rects)
		members.append({"id":index+1,"instance_id":index+1,"actor_instance_id":index+1,
			"actor_slot":index,"part_index":0,"generation":1,"first_proxy":first_proxy,"count":proxies,"budget":1.0})
		first_proxy += proxies
	for owner: Variant in [control,cached]:
		owner._bodies.assign(bodies)
		for body: RigidBody2D in bodies: owner._body_rids.append(body.get_rid())
		owner._members.assign(members.duplicate(true))
		owner._rects = rects.duplicate(true)
		owner._geometry = geometry.duplicate()
		owner._history.resize(2)
	var drives: Array[bool] = []
	drives.resize(count)
	drives.fill(false)
	var samples: Array = []
	var comparisons: int = 0
	var last_control_bytes := PackedByteArray()
	var last_cached_bytes := PackedByteArray()
	var measurement_start: int = 0
	var actual_shapes: int = 0
	for body: RigidBody2D in bodies: actual_shapes += PhysicsServer2D.body_get_shape_count(body.get_rid())
	if actual_shapes != count*proxies: failures.append("pack_actual_shapes_differ")
	for index: int in range(warmup+measured):
		if index == warmup: measurement_start = Time.get_ticks_usec()
		var step_start: int = Time.get_ticks_usec()
		ClassDB.class_call_static(SERVER,&"space_step",space,1.0/60.0)
		ClassDB.class_call_static(SERVER,&"space_flush_queries",space)
		var step_elapsed: int = Time.get_ticks_usec()-step_start
		control.step_count = index+1
		cached.step_count = index+1
		var a: Dictionary
		var b: Dictionary
		var a_usec: int
		var b_usec: int
		if index%2 == 0:
			var start: int = Time.get_ticks_usec()
			a = control.pack_sample(drives)
			a_usec = Time.get_ticks_usec()-start
			start = Time.get_ticks_usec()
			b = cached.pack_sample(drives)
			b_usec = Time.get_ticks_usec()-start
		else:
			var start: int = Time.get_ticks_usec()
			b = cached.pack_sample(drives)
			b_usec = Time.get_ticks_usec()-start
			start = Time.get_ticks_usec()
			a = control.pack_sample(drives)
			a_usec = Time.get_ticks_usec()-start
		var oracle_start: int = Time.get_ticks_usec()
		last_control_bytes = var_to_bytes(a)
		last_cached_bytes = var_to_bytes(b)
		if a.is_empty() or b.is_empty() or last_control_bytes != last_cached_bytes:
			failures.append("pack_byte_equivalence")
		elif a.states.size() != count*proxies*17:
			failures.append("pack_proxy_count")
		if control._history != cached._history: failures.append("pack_history_equivalence")
		comparisons += 1
		var oracle_elapsed: int = Time.get_ticks_usec()-oracle_start
		if index >= warmup: samples.append([step_elapsed,a_usec,b_usec,index%2,oracle_elapsed])
	var loop_elapsed: int = Time.get_ticks_usec()-measurement_start
	var final: Array = []
	for body: RigidBody2D in bodies:
		var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var omega: float = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		if not pose.is_finite() or not velocity.is_finite() or not is_finite(omega): failures.append("pack_nonfinite_state")
		final.append([pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,omega])
	var result: Dictionary = {"schema":"rr002-workbench-pack-v1","config":config,"pass":failures.is_empty(),"failures":failures,
		"scope":"Exact copied accepted pack_sample method in a field scaffold, real Godot bodies/Rapier, no native World or full Workbench transaction",
		"columns":["step_and_flush_usec","source_pack_usec","cached_properties_pack_usec","cached_first","equivalence_oracle_usec"],
		"samples":samples,"measurement_loop_wall_usec":loop_elapsed,"packet_byte_comparisons":comparisons,
		"actual_bodies":bodies.size(),"actual_shapes":actual_shapes,"actual_proxies":count*proxies,
		"final_control_packet_sha256":packet_hash(last_control_bytes),"final_cached_packet_sha256":packet_hash(last_cached_bytes),
		"final_authoritative_states":final,"physical_dt":1.0/60.0,
		"equivalence_scope":"Every warm-up and measured packet serialized bytes and every retained history compared after both timed calls",
		"order_scope":"Alternating first caller each step; both owners read identical current RID state without intervening integration"}
	control._bodies.clear()
	cached._bodies.clear()
	control = null
	cached = null
	bodies.clear()
	viewport.queue_free()
	await process_frame
	await process_frame
	var file := FileAccess.open(str(config.output),FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	print("RR002_PACK_RESULT ",JSON.stringify({"pass":result["pass"],"bodies":count,"proxies_per_body":proxies,"failures":failures}))
	quit(int(not failures.is_empty()))
