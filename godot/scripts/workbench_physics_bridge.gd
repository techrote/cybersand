extends "res://scripts/rapier_owned_session.gd"

# Each physical part has one response owner; authored actors retain independent
# stable identity above this bounded body map. Compound proxies own occupancy
# only, never duplicate inertia, drive, history or impulse authority.
const Capacity = preload("res://scripts/workbench_sandbox_capacity.gd")
const MAX_AGE: int = 1
const MAX_CORNER_TRAVEL: float = 0.5
const MAX_SESSION: int = 9007199254740991
# Godot 4.7's static-variable script lifetime can retain unrelated preloaded
# scripts or fault while retiring a stepped Rapier session. The main loop owns
# this scalar counter instead. It survives bridge/scene replacement without
# retaining any script, callable, node, resource or physics owner.
const SESSION_META: StringName = &"_cybersand_workbench_session_serial_v1"
var _session: int = 0
var _epoch: int = 0
var _response: String = ""
var _serial: int = 0
var _geometry := PackedFloat64Array()
var _members: Array[Dictionary] = []
var _actor_body_offsets := PackedInt32Array()
var _actor_body_counts := PackedInt32Array()
var _actor_instance_ids := PackedInt64Array()
var _rects: Array = []
var _history: Array[Dictionary] = []
var _accepted_samples := PackedInt64Array()
var _last_snapshot: int = -1
var last_application: Dictionary = {}
var production_owned_requested: bool = false
var _configuring_instances: bool = false


func initialize(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array) -> Error:
	# One adapter owns this space in either route; compatibility keeps the old step.
	if production_owned_requested:
		return super.initialize(space, bodies, body_sizes)
	return initialize_compatibility(space, bodies, body_sizes)


func production_owner_active() -> bool:
	return production_owned_requested and is_initialized()


func step() -> void:
	if production_owned_requested:
		super.step()
	else:
		step_compatibility()


func configure_instances(definitions: Array, rigs: Array, epoch: int) -> Error:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return ERR_INVALID_DATA
	if _configuring_instances: return ERR_BUSY
	_configuring_instances = true
	var result: Error = _prepare_instance_roster(definitions, rigs, epoch)
	_configuring_instances = false
	return result


func _prepare_instance_roster(definitions: Array, rigs: Array, epoch: int) -> Error:
	var owner: MainLoop = Engine.get_main_loop()
	if owner == null: return ERR_INVALID_DATA
	var previous_session: int = int(owner.get_meta(SESSION_META,0))
	if not _initialized or definitions.size() != rigs.size() or rigs.is_empty() or rigs.size() > Capacity.MAX_ACTORS \
		or _session != 0 or previous_session < 0 or previous_session >= MAX_SESSION \
		or epoch < 1 or epoch > MAX_SESSION: return ERR_INVALID_DATA
	# Prepare every roster value privately. A late refusal must not leave a
	# prefix of members or consume the next global native-session identity.
	var members: Array[Dictionary] = []
	var rects: Array = []
	var geometry := PackedFloat64Array()
	var actor_offsets := PackedInt32Array()
	var actor_counts := PackedInt32Array()
	var actor_ids := PackedInt64Array()
	var identities: Dictionary = {}
	var response: String = ""
	var prepared_definitions: Array = definitions.duplicate(true)
	var prepared_rigs: Array = rigs.duplicate()
	var prepared_generation: int = generation()
	var first: int = 1
	var body_index: int = 0
	# Preserve the original single-body packet identities. Multipart sessions use
	# private bounded body identities; the immutable session/epoch and explicit
	# authored mapping disambiguate them from identities in every other session.
	var legacy_identity: bool = prepared_rigs.size() == _body_rids.size()
	for actor_slot: int in range(prepared_rigs.size()):
		if not prepared_definitions[actor_slot] is Dictionary: return ERR_INVALID_DATA
		var definition: Dictionary = prepared_definitions[actor_slot]
		if typeof(definition.get("instance_id")) != TYPE_INT or definition.instance_id < 1 \
			or definition.instance_id > MAX_SESSION or identities.has(definition.instance_id) \
			or not definition.get("workbench_options") is Dictionary: return ERR_INVALID_DATA
		var options: Dictionary = definition.workbench_options
		if not options.get("response") is String or options.response not in ["LA", "LA-EVENT-OFF", "LA-SELECTIVE", "RFT"] \
			or typeof(options.get("budget")) not in [TYPE_INT, TYPE_FLOAT]: return ERR_INVALID_DATA
		var budget: float = float(options.budget)
		if not is_finite(budget) or budget < 5.0 or budget > 80.0 \
			or (options.response == "RFT" and budget != 20.0) \
			or (not response.is_empty() and response != options.response): return ERR_INVALID_DATA
		response = options.response
		var instance_id: int = definition.instance_id
		identities[instance_id] = true
		var rig: Variant = prepared_rigs[actor_slot]
		if typeof(rig) != TYPE_OBJECT or not is_instance_valid(rig) or rig.is_queued_for_deletion() or not rig.has_method("bodies") \
			or not rig.has_method("collision_rects"): return ERR_INVALID_DATA
		var supplied_bodies: Variant = rig.bodies()
		if not is_instance_valid(rig) or rig.is_queued_for_deletion() or not supplied_bodies is Array \
			or supplied_bodies.is_empty() or supplied_bodies.size() > 8: return ERR_INVALID_DATA
		var rig_bodies: Array = supplied_bodies.duplicate()
		actor_offsets.append(body_index)
		actor_counts.append(rig_bodies.size())
		actor_ids.append(instance_id)
		for part: int in range(rig_bodies.size()):
			# A provider may retire another provider or registered part from a
			# callback. Validate lifetime before type tests and every callout:
			# GDScript's type test on a freed Object raises instead of returning false.
			if not is_instance_valid(rig) or rig.is_queued_for_deletion() or body_index >= _body_rids.size() \
				or not is_instance_valid(rig_bodies[part]) or not rig_bodies[part] is RigidBody2D \
				or rig_bodies[part].is_queued_for_deletion() or rig_bodies[part].get_rid() != _body_rids[body_index]: return ERR_INVALID_DATA
			var rectangles: Variant = rig.collision_rects(part)
			if not is_instance_valid(rig) or rig.is_queued_for_deletion() or not is_instance_valid(rig_bodies[part]) \
				or rig_bodies[part].is_queued_for_deletion() or rig_bodies[part].get_rid() != _body_rids[body_index] \
				or not rectangles is Array or rectangles.is_empty() or rectangles.size() > 8 \
				or first + rectangles.size() - 1 > Capacity.MAX_BODIES: return ERR_INVALID_DATA
			for rect: Variant in rectangles:
				if not rect is Dictionary or not rect.get("center") is Vector2 or not rect.get("size") is Vector2 \
					or not rect.center.is_finite() or not rect.size.is_finite() \
					or rect.size.x < 1.0 or rect.size.y < 1.0 or rect.size.x > 128.0 or rect.size.y > 128.0:
					return ERR_INVALID_DATA
			members.append({"id":body_index + 1,
				"instance_id":instance_id if legacy_identity else body_index + 1,
				"actor_instance_id":instance_id, "actor_slot":actor_slot, "part_index":part,
				"generation":epoch, "first_proxy":first, "count":rectangles.size(),
				"budget":budget})
			rects.append(rectangles.duplicate(true))
			for rect: Dictionary in rectangles:
				geometry.append_array(PackedFloat64Array([rect.center.x, rect.center.y, rect.size.x, rect.size.y]))
			first += rectangles.size()
			body_index += 1
	# Rig methods are application callouts. Their reentrant work cannot grant
	# this stale preparation a replaced lease or reuse another allocated serial.
	if body_index != _body_rids.size() or not _initialized or _session != 0 \
		or generation() != prepared_generation or int(owner.get_meta(SESSION_META,0)) != previous_session \
		or not _live_members(): return ERR_INVALID_DATA
	_members = members
	_rects = rects
	_geometry = geometry
	_actor_body_offsets = actor_offsets
	_actor_body_counts = actor_counts
	_actor_instance_ids = actor_ids
	_response = response
	_epoch = epoch
	_session = previous_session + 1
	owner.set_meta(SESSION_META,_session)
	_history.resize(MAX_AGE + 1)
	_accepted_samples.resize(_members.size())
	_accepted_samples.fill(-1)
	return OK


func actor_body_index(actor_slot: int) -> int:
	return _actor_body_offsets[actor_slot] if actor_slot >= 0 and actor_slot < _actor_body_offsets.size() else -1


func actor_body_count(actor_slot: int) -> int:
	return _actor_body_counts[actor_slot] if actor_slot >= 0 and actor_slot < _actor_body_counts.size() else 0


func proxy_for_body(body_index: int) -> int:
	return int(_members[body_index].first_proxy) if body_index >= 0 and body_index < _members.size() else 0


func actor_proxy_range(actor_slot: int) -> Dictionary:
	var start: int = actor_body_index(actor_slot)
	var count: int = actor_body_count(actor_slot)
	if start < 0 or count == 0: return {}
	var last: Dictionary = _members[start + count - 1]
	return {"first_proxy":int(_members[start].first_proxy),
		"count":int(last.first_proxy) + int(last.count) - int(_members[start].first_proxy)}


func equipment_parts(actor_slot: int) -> Array:
	# Native ACT-005 hit checks consume mask IDs. Compound flyers may reserve
	# several masks before a later actor's physical equipment body, so copying
	# generic RID indices here would grant/refuse the wrong body's material hit.
	var result: Array = []
	var start: int = actor_body_index(actor_slot)
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or start < 0: return result
	for body_index: int in range(start, start + actor_body_count(actor_slot)):
		# The active-body cache is refreshed before Rapier flush and may omit a
		# sleeping part. Use the same current RID state as pack_sample: equipment
		# mounts, parts and native occupancy must describe one physical pose.
		var direct := PhysicsServer2D.body_get_direct_state(_body_rids[body_index])
		if direct == null: return []
		var pose: Transform2D = direct.transform
		if not pose.is_finite(): return []
		var proxy: int = proxy_for_body(body_index)
		for rectangle: Dictionary in _rects[body_index]:
			result.append({"body_id":proxy, "position":pose * Vector2(rectangle.center),
				"rotation":pose.get_rotation(), "half_extents":Vector2(rectangle.size) * 0.5})
			proxy += 1
	return result


func pack_sample(drives: Array[bool]) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0 or drives.size() != _members.size(): return {}
	# A Node can be reparented into another World between native boundaries.
	# An old lease must neither sample its new space nor deliver into it.
	if not _live_members(): return {}
	var serial: int = (_serial + 1) % SAMPLE_SERIAL_LIMIT
	var states := PackedFloat64Array()
	var geometry := _geometry.duplicate()
	var bodies: Array[Dictionary] = []
	var history: Array[Dictionary] = []
	var display_poses: Array[Transform2D] = []
	for slot: int in range(_members.size()):
		var rid: RID = _body_rids[slot]
		var direct := PhysicsServer2D.body_get_direct_state(rid)
		if direct == null: return {}
		var pose: Transform2D = direct.transform
		display_poses.append(pose)
		var local_com: Vector2 = direct.center_of_mass_local
		var com: Vector2 = pose * local_com
		# Frozen provisional bodies have zero inverse mass. Read the authored
		# server properties directly, also for a hull with a custom COM.
		var mass: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_MASS)
		var inertia: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA)
		var friction: float = PhysicsServer2D.body_get_param(rid, PhysicsServer2D.BODY_PARAM_FRICTION)
		var gravity: float = float(ProjectSettings.get_setting("physics/2d/default_gravity")) * _bodies[slot].gravity_scale
		if not pose.is_finite() or not com.is_finite() or not direct.linear_velocity.is_finite() or not is_finite(direct.angular_velocity): return {}
		if not is_finite(mass) or not is_finite(inertia) or not is_finite(gravity) or not is_finite(friction) or mass <= 0 or inertia <= 0: return {}
		var member: Dictionary = _members[slot].duplicate()
		member.merge({"gravity":gravity, "external_drive":drives[slot], "local_com":local_com})
		bodies.append(member)
		# Retain authored backend properties and static/frozen mode. The selected
		# backend's direct inverse-inertia cache can lag edits to a fixed body;
		# native response authority therefore uses the same raw getters as this
		# sample. Local COM also determines occupancy origin and moment arm.
		history.append({"pose":pose, "com":com, "mass":mass, "inertia":inertia, "gravity":gravity, "external_drive":drives[slot],
			"local_com":local_com,"mode":PhysicsServer2D.body_get_mode(rid)})
		var proxy_id: int = member.first_proxy
		for rectangle: Dictionary in _rects[slot]:
			var center: Vector2 = pose * Vector2(rectangle.center)
			# Rig rectangles remain body-origin coordinates. Native geometry is
			# relative to the authored COM whose world point accompanies each
			# proxy, including rotated bodies and compound occupancy shapes.
			var relative_center: Vector2 = Vector2(rectangle.center) - local_com
			geometry[(proxy_id - 1) * 4] = relative_center.x
			geometry[(proxy_id - 1) * 4 + 1] = relative_center.y
			states.append_array(PackedFloat64Array([proxy_id, center.x, center.y, pose.get_rotation(),
				rectangle.size.x, rectangle.size.y, direct.linear_velocity.x, direct.linear_velocity.y,
				direct.angular_velocity, mass, serial, inertia, com.x, com.y, friction, fixed_delta(), _session]))
			proxy_id += 1
	_serial = serial
	_history[serial % _history.size()] = {"serial":serial, "bodies":history, "step":manual_step_count()}
	return {"session":_session, "epoch":_epoch, "states":states, "geometry":geometry, "bodies":bodies, "display_poses":display_poses}


# Copied sample geometry for comparing a published result with the actual
# cellular mask it used. The live pose may already be one Rapier step newer.
func display_pose(slot: int, frame: Dictionary) -> Transform2D:
	# Only display transforms use this path. The actor/input/physics owners
	# still read the authoritative main-thread RID.
	if slot >= 0 and slot < _members.size() and frame.get("session") == _session and frame.get("epoch") == _epoch:
		var member: Dictionary = _members[slot]
		var entry: Dictionary = frame.instances.get(member.instance_id,{})
		if entry.get("generation") == member.generation and entry.get("pose") is Transform2D:
			return entry.pose
	return body_transform(slot)


func retire_provisional_samples() -> void:
	for slot: int in range(_history.size()): _history[slot] = {}


func sampled_pose(instance_id: int, serial: int) -> Dictionary:
	if not _initialized or serial < 0 or _history.is_empty(): return {}
	var frame: Dictionary = _history[serial % _history.size()]
	if frame.get("serial") != serial: return {}
	for slot: int in range(_members.size()):
		if _members[slot].actor_instance_id == instance_id and int(_members[slot].part_index) == 0:
			return {"pose":frame.bodies[slot].pose, "session":_session, "epoch":_epoch, "sample":serial}
	return {}


func _refuse(reason: String) -> int:
	last_application["refusal"] = reason
	return 0


func apply_packet(snapshot_serial: int, packet: Dictionary) -> int:
	last_application = {"accepted":false, "refusal":"", "snapshot":snapshot_serial, "bodies":[]}
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0: return _refuse("retired")
	if not _live_members(): return _refuse("retired_body")
	if packet.get("epoch") != _epoch or packet.get("session") != _session or packet.get("response") != _response: return _refuse("owner_or_response")
	if not packet.get("valid",false): return _refuse("native_refusal")
	if snapshot_serial <= _last_snapshot: return _refuse("duplicate_snapshot")
	var rows: Variant = packet.get("rows")
	if not rows is Array or rows.size() != _members.size(): return _refuse("layout")
	var seen: Dictionary = {}
	var actions: Array[Dictionary] = []
	for row: Variant in rows:
		if not row is Dictionary or not row.get("id") is int: return _refuse("body")
		var slot: int = row.id - 1
		if slot < 0 or slot >= _members.size() or seen.has(slot): return _refuse("body")
		seen[slot] = true
		var member: Dictionary = _members[slot]
		if row.get("instance_id") != member.instance_id or row.get("generation") != member.generation or row.get("budget") != member.budget: return _refuse("identity")
		if not row.get("sample") is int or row.sample < 0 or row.sample >= SAMPLE_SERIAL_LIMIT: return _refuse("sample")
		for key: String in ["impulse","correction","com"]:
			if not row.get(key) is Vector2 or not Vector2(row[key]).is_finite(): return _refuse("wrench")
		if not (row.get("torque") is int or row.get("torque") is float) or not is_finite(float(row.torque)): return _refuse("wrench")
		var serial: int = row.sample
		var age: int = posmod(_serial - serial, SAMPLE_SERIAL_LIMIT)
		var record: Dictionary = _history[serial % _history.size()]
		if age > MAX_AGE or record.get("serial") != serial or manual_step_count() - int(record.step) > MAX_AGE:
			actions.append({"id":row.id, "sample":serial, "refusal":"age"})
			continue
		var previous: int = _accepted_samples[slot]
		var forward: int = posmod(serial - previous, SAMPLE_SERIAL_LIMIT)
		if previous >= 0 and (forward == 0 or forward > SAMPLE_SERIAL_LIMIT / 2):
			actions.append({"id":row.id, "sample":serial, "refusal":"duplicate"})
			continue
		var sample: Dictionary = record.bodies[slot]
		if sample.com != row.com or sample.gravity != row.get("gravity") or sample.external_drive != row.get("external_drive") or not is_equal_approx(sample.mass, float(row.get("mass",-1))) or not is_equal_approx(sample.inertia,float(row.get("inertia",-1))): return _refuse("sample_properties")
		var direct := PhysicsServer2D.body_get_direct_state(_body_rids[slot])
		if direct == null: return _refuse("retired")
		if (float(PhysicsServer2D.body_get_param(_body_rids[slot], PhysicsServer2D.BODY_PARAM_MASS)) != sample.mass
				or float(PhysicsServer2D.body_get_param(_body_rids[slot], PhysicsServer2D.BODY_PARAM_INERTIA)) != sample.inertia
				or direct.center_of_mass_local != sample.local_com
				or PhysicsServer2D.body_get_mode(_body_rids[slot]) != sample.mode):
			# Refuse only this body's stale authority, as for age/geometry. The
			# complete batch remains validated before any valid peer is applied,
			# and the refused body does not spend its retained sample identity.
			actions.append({"id":row.id, "sample":serial, "refusal":"mass_properties"})
			continue
		var pose: Transform2D = direct.transform
		if not pose.is_finite(): return _refuse("nonfinite_pose")
		if not _within_sample_geometry(slot, sample.pose, pose):
			actions.append({"id":row.id, "sample":serial, "refusal":"geometry"})
			continue
		var correction: Vector2 = row.correction
		if correction.length_squared() <= MOTION_EPSILON_SQUARED: correction = Vector2.ZERO
		var torque: float = float(row.torque) + (row.com - pose * direct.center_of_mass_local - correction).cross(row.impulse)
		var scale: float = 1.0 / (1.0 + float(age) * 0.25)
		if not is_finite(torque) or not (Vector2(row.impulse) * scale).is_finite(): return _refuse("wrench")
		actions.append({"id":row.id, "instance_id":member.instance_id, "sample":serial, "age":age,
			"impulse":row.impulse * scale, "torque":torque * scale, "correction":correction})
	# Validate the complete batch before mutating any RID. A stale peer does
	# not spend another body's independently retained sample authority.
	_last_snapshot = snapshot_serial
	_last_results_applied = 0
	for action: Dictionary in actions:
		if action.has("refusal"): continue
		var slot: int = action.id - 1
		_accepted_samples[slot] = action.sample
		_apply(slot, action)
	last_application.bodies = actions
	last_application.accepted = actions.any(func(row: Dictionary) -> bool: return not row.has("refusal"))
	return _last_results_applied


func _within_sample_geometry(slot: int, sampled: Transform2D, current: Transform2D) -> bool:
	for rect: Dictionary in _rects[slot]:
		for sign_x: float in [-1.0,1.0]:
			for sign_y: float in [-1.0,1.0]:
				var corner: Vector2 = rect.center + rect.size * Vector2(sign_x, sign_y) * 0.5
				if (current * corner).distance_to(sampled * corner) > MAX_CORNER_TRAVEL: return false
	return true


func _apply(slot: int, action: Dictionary) -> void:
	var rid: RID = _body_rids[slot]
	var correction: Vector2 = action.correction
	if correction != Vector2.ZERO:
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		pose.origin += correction
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, pose)
		_transforms[slot] = pose
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		if velocity.x * correction.x < 0: velocity.x = 0
		if velocity.y * correction.y < 0: velocity.y = 0
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, velocity)
	if action.impulse != Vector2.ZERO: PhysicsServer2D.body_apply_central_impulse(rid, action.impulse)
	if action.torque != 0.0: PhysicsServer2D.body_apply_torque_impulse(rid, action.torque)
	if correction != Vector2.ZERO or action.impulse != Vector2.ZERO or action.torque != 0.0:
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING, false)
		_last_results_applied += 1


func shutdown() -> void:
	_session = 0
	_history.clear()
	_members.clear()
	_rects.clear()
	_geometry.clear()
	_actor_body_offsets.clear()
	_actor_body_counts.clear()
	_actor_instance_ids.clear()
	if production_owned_requested:
		super.shutdown()
	else:
		shutdown_compatibility()
