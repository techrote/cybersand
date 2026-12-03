extends "res://scripts/object_shard_owned_session.gd"

# A planning view over the existing same-World material owner. Native inventory,
# geometry installation, fragment admission and solver advancement stay entirely
# with the inherited owner. This is not native material reconstruction/capture.
const ConsumerSemantic = preload("res://scripts/rapier_semantic_reconstruction.gd")
var _consumer_material_frame: Dictionary = {}
var _consumer_configuration: Dictionary = {}

func consumer_identity() -> Dictionary:
	return {"world_generation": _native_generation, "roster_revision": _roster_revision}

func consumer_command_boundary() -> Dictionary:
	var boundary: Dictionary = interval_status()
	var delta: float = fixed_delta()
	if boundary.get("phase") == "prepared":
		var count: int = int(boundary.get("segment_count", 0))
		var completed: int = int(boundary.get("completed_segments", -1))
		if count > 0 and completed >= 0 and completed < count:
			delta = float(boundary.interval_delta) - float(boundary.consumed_delta) if completed + 1 == count \
				else float(boundary.interval_delta) / count
		else:
			delta = 0.0
	boundary["command_delta"] = delta
	return boundary

func consumer_material_frame() -> Dictionary:
	return _consumer_material_frame.duplicate(true)

# Force planning needs the material bodies; callers receive detached values without
# copying the unrelated terrain/accounting portion of the last completed read.
func consumer_material_bodies() -> Array:
	return _consumer_material_frame.get("shards", []).duplicate(true)

func consumer_configuration() -> Dictionary:
	return _consumer_configuration.duplicate(true)

func _consumer_refuse(reason: String) -> Dictionary:
	_consumer_material_frame.clear()
	_consumer_configuration.clear()
	return {"ok": false, "reason": reason}

func capture_for_commands() -> Dictionary:
	if (not _on_owner_thread() or not _initialized or not _native_is_current()
		or _interval_phase not in ["idle", "prepared"] or _stepping or _interval_dispatch
		or not _material_fault.is_empty() or not _cohort_fault.is_empty()):
		return _consumer_refuse("material_consumer_boundary")
	var before: Dictionary = command_status()
	var boundary: Dictionary = consumer_command_boundary()
	var observation: Dictionary = observe()
	if (before.retained_count != 0 or before.accepted_sequence != before.settled_sequence
		or before.generation != _generation or observation.get("generation") != _generation
		or before.completed_step != observation.get("step") or before.published_step != observation.get("step")
		or before.published_sequence != before.dispatched_sequence
		or before.published_sequence != observation.get("applied_sequence")
		or before.roster_revision != observation.get("roster_revision")):
		return _consumer_refuse("material_consumer_frontier")
	var frame: Dictionary = material_snapshot(false)
	if (not frame.get("ok", false) or frame.get("session") != _material_session
		or frame.get("world_incarnation") != _material_incarnation
		or frame.get("promotion", {}).get("present", false)
		or frame.get("reabsorption", {}).get("present", false)):
		return _consumer_refuse("material_population_not_synchronized")
	var by_id: Dictionary = {}
	for shard: Dictionary in frame.get("shards", []):
		# A Draining record can still own residual native inventory after its
		# collider retires. It is never a mechanical force recipient.
		if shard.get("has_body", false):
			by_id[int(shard.id)] = shard
	var bodies: Array = []
	var native_revisions: Array = []
	var ids: PackedInt64Array = observation.get("body_ids", PackedInt64Array())
	if ids.is_empty():
		return _consumer_refuse("empty_material_roster")
	if by_id.size() != ids.size():
		return _consumer_refuse("material_mechanical_roster_disagreement")
	for id: int in ids:
		if not _material_bodies.has(id) or not by_id.has(id):
			return _consumer_refuse("material_body_identity")
		var record: Dictionary = _material_bodies[id]
		var shard: Dictionary = by_id[id]
		for key: String in ["id", "session", "generation", "body_generation"]:
			if record.native.get(key) != shard.get(key):
				return _consumer_refuse("material_native_body_generation")
		native_revisions.append([id, shard.generation, shard.body_generation, shard.material_revision,
			shard.geometry_revision, shard.applied_physics_revision, shard.pose_serial])
		if (not record.active or not shard.get("owns_inventory", false)
			or shard.get("geometry_pending", true) or int(shard.structural) <= 0
			or int(shard.geometry_revision) != int(record.revision)
			or int(shard.applied_physics_revision) != int(record.revision)
			or int(observation.geometry_revisions.get(id, -1)) != int(record.revision)):
			return _consumer_refuse("material_geometry_not_acknowledged")
		var node: RigidBody2D = record.node
		if not is_instance_valid(node) or not node.is_inside_tree() or node.is_queued_for_deletion():
			return _consumer_refuse("material_node_retired")
		var rid: RID = node.get_rid()
		if (PhysicsServer2D.body_get_space(rid) != _space
			or PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID
			or MemberRoster.configuration(rid, node) != _member_configurations.get(id, [])
			or not _material_mass_matches(node, shard) or not _material_shapes_match(rid, shard.rectangles)):
			return _consumer_refuse("material_live_properties_changed")
		var shapes: Array = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid, index)
			if PhysicsServer2D.shape_get_type(shape) != PhysicsServer2D.SHAPE_RECTANGLE:
				return _consumer_refuse("material_rectangle_contract")
			shapes.append({"kind": "rectangle", "data": Vector2(PhysicsServer2D.shape_get_data(shape)) * 2.0,
				"pose": PhysicsServer2D.body_get_shape_transform(rid, index), "disabled": false})
		for child: Node in node.get_children():
			if child is CollisionShape2D and child.disabled:
				return _consumer_refuse("material_disabled_shape")
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		bodies.append({"id": id, "rest_pose": pose, "pose": pose,
			"velocity": PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"omega": float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
			"sleeping": bool(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)),
			"can_sleep": node.can_sleep, "static": false,
			"mass": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS)),
			"inertia": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA)),
			"com": PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS),
			"gravity": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE)),
			"linear_damp": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_LINEAR_DAMP)),
			"angular_damp": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_ANGULAR_DAMP)),
			"friction": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION)),
			"bounce": float(PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_BOUNCE)),
			"layer": PhysicsServer2D.body_get_collision_layer(rid), "mask": PhysicsServer2D.body_get_collision_mask(rid),
			"ccd": PhysicsServer2D.body_get_continuous_collision_detection_mode(rid), "shapes": shapes})
	var state: Dictionary = {"schema": 1, "source_generation": observation.generation,
		"source_step": observation.step, "fixed_delta": observation.fixed_delta, "bodies": bodies, "joints": []}
	var validation: String = ConsumerSemantic.validate(state)
	if not validation.is_empty():
		return _consumer_refuse("material_planning_values_" + validation)
	if (command_status() != before or consumer_command_boundary() != boundary
		or not _native_is_current() or _native_world.get_tick_index() != frame.tick):
		return _consumer_refuse("material_changed_during_capture")
	# material_snapshot returned fresh detached native values. Retain that private
	# read directly; both public material views still detach nested/packed values.
	# Every native, live-property and frontier validation above runs on each call.
	_consumer_material_frame = frame
	_consumer_configuration = state.duplicate(true)
	return {"ok": true, "state": state,
		"consumer_frontier": {"native_instance_id": _native_instance, "native_generation": _native_generation,
			"material_session": frame.session, "world_incarnation": frame.world_incarnation,
			"native_tick": frame.tick, "native_revisions": native_revisions},
		"scope": "completed public mechanics for force planning; no native inventory reconstruction or foreign joint admission"}
