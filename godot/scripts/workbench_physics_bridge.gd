extends "res://scripts/rapier_physics_bridge.gd"

# Each physical part has one response owner; authored actors retain independent
# stable identity above this bounded body map. Compound proxies own occupancy
# only, never duplicate inertia, drive, history or impulse authority.
const Capacity = preload("res://scripts/workbench_sandbox_capacity.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const MAX_AGE: int = 1
const MAX_CORNER_TRAVEL: float = 0.5
# Delayed wrenches remain usable during smooth COM motion, but large loading
# jumps must wait for a sample of the new plant.
const MAX_DYNAMIC_PROPERTY_FRACTION: float = 0.05
const MAX_DYNAMIC_COM_TRAVEL: float = 0.25
# Same dimensionless rigid-basis bound as presentation coherence. Rapier's
# float rotation basis can accumulate a few ulps of scale during long motion;
# the native packet represents rotation by angle and cannot encode that drift.
const RIGID_BASIS_TOLERANCE: float = 0.0001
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
var _hydro_rigs: Array = []


func configure_instances(definitions: Array, rigs: Array, epoch: int) -> Error:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return ERR_INVALID_DATA
	var owner: MainLoop = Engine.get_main_loop()
	if owner == null: return ERR_INVALID_DATA
	var previous_session: int = int(owner.get_meta(SESSION_META,0))
	if not _initialized or definitions.size() != rigs.size() or rigs.is_empty() or rigs.size() > Capacity.MAX_ACTORS \
		or _session != 0 or previous_session < 0 or previous_session >= MAX_SESSION: return ERR_INVALID_DATA
	var first: int = 1
	var body_index: int = 0
	# Preserve the original single-body packet identities. Multipart sessions use
	# private bounded body identities; the immutable session/epoch and explicit
	# authored mapping disambiguate them from identities in every other session.
	var legacy_identity: bool = rigs.size() == _body_rids.size()
	for actor_slot: int in range(rigs.size()):
		var rig_bodies: Array = rigs[actor_slot].bodies()
		if rig_bodies.is_empty() or rig_bodies.size() > 8: return ERR_INVALID_DATA
		var definition: Dictionary = definitions[actor_slot]
		_actor_body_offsets.append(body_index)
		_actor_body_counts.append(rig_bodies.size())
		_actor_instance_ids.append(int(definition.instance_id))
		for part: int in range(rig_bodies.size()):
			var rectangles: Array = rigs[actor_slot].collision_rects(part)
			if body_index >= _body_rids.size() or rig_bodies[part].get_rid() != _body_rids[body_index] \
				or rectangles.is_empty() or rectangles.size() > 8 or first + rectangles.size() - 1 > Capacity.MAX_BODIES: return ERR_INVALID_DATA
			_members.append({"id":body_index + 1,
				"instance_id":int(definition.instance_id) if legacy_identity else body_index + 1,
				"actor_instance_id":int(definition.instance_id), "actor_slot":actor_slot, "part_index":part,
				"generation":epoch, "first_proxy":first, "count":rectangles.size(),
				"budget":float(definition.workbench_options.budget)})
			var physical_definition: Dictionary = rigs[actor_slot]._definition
			var hydro: Variant = definition.workbench_options.get("hydromechanics",physical_definition.get("hydromechanics",null))
			if hydro != null:
				if not BoatProfile.validate_hydro(hydro).is_empty(): return ERR_INVALID_DATA
				_members[-1]["hydromechanics"]=hydro.duplicate(true)
				if part!=0:
					_members[-1].hydromechanics.erase("planing")
				_members[-1]["hydromechanical_probe"]=Vector2(physical_definition.get("propulsor_mount",Vector2.ZERO)) if part==0 else Vector2.ZERO
				if part==0 and StringName(str(physical_definition.id)) in BoatProfile.IDS: _members[-1]["dynamic_mass"]=true
			_hydro_rigs.append(rigs[actor_slot] if hydro!=null else null)
			_rects.append(rectangles)
			for rect: Dictionary in rectangles:
				_geometry.append_array(PackedFloat64Array([rect.center.x, rect.center.y, rect.size.x, rect.size.y]))
			first += rectangles.size()
			body_index += 1
	if body_index != _body_rids.size(): return ERR_INVALID_DATA
	_response = definitions[0].workbench_options.response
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


static func admissible_rigid_basis(pose: Transform2D) -> bool:
	return pose.is_finite() and absf(pose.x.length_squared()-1.0)<=RIGID_BASIS_TOLERANCE \
		and absf(pose.y.length_squared()-1.0)<=RIGID_BASIS_TOLERANCE \
		and absf(pose.x.dot(pose.y))<=RIGID_BASIS_TOLERANCE and pose.x.cross(pose.y)>0.0


func pack_sample(drives: Array[bool]) -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id() or not _initialized or _session == 0 or drives.size() != _members.size(): return {}
	var serial: int = (_serial + 1) % SAMPLE_SERIAL_LIMIT
	var states := PackedFloat64Array()
	var geometry := PackedFloat64Array()
	var bodies: Array[Dictionary] = []
	var history: Array[Dictionary] = []
	var display_poses: Array[Transform2D] = []
	for slot: int in range(_members.size()):
		var rid: RID = _body_rids[slot]
		var direct := PhysicsServer2D.body_get_direct_state(rid)
		if direct == null: return {}
		var actual_pose: Transform2D = direct.transform
		if not admissible_rigid_basis(actual_pose): return {}
		# One canonical rigid sample supplies COM, proxies, display and response
		# history. Never alter the authoritative PhysicsServer pose or momentum.
		var pose:=Transform2D(actual_pose.get_rotation(),actual_pose.origin)
		display_poses.append(pose)
		var local_com: Vector2 = _bodies[slot].center_of_mass if _bodies[slot].center_of_mass_mode==RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM else direct.center_of_mass_local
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
		member.merge({"gravity":gravity, "external_drive":drives[slot]})
		if member.has("hydromechanics"):
			member["hydromechanical_probe"]=Vector2(member.hydromechanical_probe)-local_com
			member["hydromechanical_com_offset"]=local_com
			if bool(member.get("dynamic_mass",false)):
				member["pixelboat_flood"]=_hydro_rigs[slot].pixelboat_flood_settings()
		bodies.append(member)
		history.append({"pose":pose, "com":com, "local_com":local_com, "mass":mass, "inertia":inertia, "gravity":gravity, "external_drive":drives[slot]})
		var proxy_id: int = member.first_proxy
		for rectangle: Dictionary in _rects[slot]:
			var relative: Vector2=Vector2(rectangle.center)-local_com
			geometry.append_array(PackedFloat64Array([relative.x,relative.y,rectangle.size.x,rectangle.size.y]))
			var center: Vector2 = pose * Vector2(rectangle.center)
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
	if packet.get("epoch") != _epoch or packet.get("session") != _session or packet.get("response") != _response: return _refuse("owner_or_response")
	if not packet.get("valid",false): return _refuse("native_refusal")
	if snapshot_serial <= _last_snapshot: return _refuse("duplicate_snapshot")
	var rows: Variant = packet.get("rows")
	if not rows is Array or rows.size() != _members.size(): return _refuse("layout")
	var seen: Dictionary = {}
	var actions: Array[Dictionary] = []
	var flooding_receipts: Array[Dictionary] = []
	for row: Variant in rows:
		if not row is Dictionary or not row.get("id") is int: return _refuse("body")
		var slot: int = row.id - 1
		if slot < 0 or slot >= _members.size() or seen.has(slot): return _refuse("body")
		seen[slot] = true
		var member: Dictionary = _members[slot]
		if row.get("instance_id") != member.instance_id or row.get("generation") != member.generation or row.get("budget") != member.budget: return _refuse("identity")
		if member.has("hydromechanics"):
			var hydro: Variant=row.get("hydromechanics")
			var model: String=str(member.hydromechanics.get("model","wet-surface-v1"))
			if not hydro is Dictionary or hydro.get("version")!=1 or hydro.get("model")!="displaced-volume/"+model: return _refuse("hydromechanics")
			for key: String in ["wet_area","area","wetted_surface","propulsor_wetness","capacity_scale","resistance_scale","torque"]:
				if not (hydro.get(key) is int or hydro.get(key) is float) or not is_finite(float(hydro[key])): return _refuse("hydromechanics")
			if float(hydro.propulsor_wetness)<0.0 or float(hydro.propulsor_wetness)>1.0+0.000000001 \
				or float(hydro.wet_area)<0.0 or float(hydro.wet_area)>float(hydro.area)+0.00001: return _refuse("hydromechanics")
			for key: String in ["impulse","buoyancy_impulse","resistance_impulse","mean_flow"]:
				if not hydro.get(key) is Vector2 or not Vector2(hydro[key]).is_finite(): return _refuse("hydromechanics")
			if hydro.has("propulsor_flow") and (not hydro.propulsor_flow is Vector2 or not Vector2(hydro.propulsor_flow).is_finite()): return _refuse("hydromechanics")
			if member.hydromechanics.has("planing"):
				if not hydro.get("planing_impulse") is Vector2 or not Vector2(hydro.planing_impulse).is_finite(): return _refuse("hydromechanics_planing")
				if not (hydro.get("planing_torque") is float or hydro.get("planing_torque") is int) or not is_finite(float(hydro.planing_torque)): return _refuse("hydromechanics_planing")
				if not (hydro.get("planing_coefficient") is float or hydro.get("planing_coefficient") is int) or not is_equal_approx(float(hydro.planing_coefficient),float(member.hydromechanics.planing)): return _refuse("hydromechanics_planing")
			if model=="maritime-v2":
				for key: String in ["entry_torque","immersion","hull_length","hull_depth","froude_number","sampled_water_work","resistance_energy_change","resistance_dissipation"]:
					if not (hydro.get(key) is int or hydro.get(key) is float) or not is_finite(float(hydro[key])): return _refuse("hydromechanics_maritime")
				for key: String in ["entry_impulse","wave_resistance_impulse","center_of_buoyancy"]:
					if not hydro.get(key) is Vector2 or not Vector2(hydro[key]).is_finite(): return _refuse("hydromechanics_maritime")
				if float(hydro.immersion)<0.0 or float(hydro.immersion)>1.0 or float(hydro.froude_number)<0.0 \
					or float(hydro.hull_length)<=0.0 or float(hydro.hull_depth)<=0.0: return _refuse("hydromechanics_maritime")
		elif row.has("hydromechanics"):
			return _refuse("hydromechanics")
		if row.has("flooding"):
			if not bool(member.get("dynamic_mass",false)) or not _valid_flood_receipt(row.flooding) or row.flooding.instance_id!=member.instance_id: return _refuse("flooding")
			flooding_receipts.append({"slot":slot,"value":row.flooding.duplicate(true)})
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
		var pose: Transform2D = direct.transform
		if not pose.is_finite(): return _refuse("nonfinite_pose")
		var current_com: Vector2=_bodies[slot].center_of_mass if _bodies[slot].center_of_mass_mode==RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM else direct.center_of_mass_local
		var properties_scale: float=1.0
		if bool(member.get("dynamic_mass",false)):
			var mass_ratio: float=_bodies[slot].mass/float(sample.mass)
			var inertia_ratio: float=_bodies[slot].inertia/float(sample.inertia)
			if absf(mass_ratio-1.0)>MAX_DYNAMIC_PROPERTY_FRACTION or absf(inertia_ratio-1.0)>MAX_DYNAMIC_PROPERTY_FRACTION or current_com.distance_to(sample.local_com)>MAX_DYNAMIC_COM_TRAVEL:
				actions.append({"id":row.id,"sample":serial,"refusal":"mass_properties_changed"})
				continue
			properties_scale=minf(1.0,minf(mass_ratio,inertia_ratio))
		if not _within_sample_geometry(slot, sample.pose, pose):
			actions.append({"id":row.id, "sample":serial, "refusal":"geometry"})
			continue
		var correction: Vector2 = row.correction
		if correction.length_squared() <= MOTION_EPSILON_SQUARED: correction = Vector2.ZERO
		var torque: float = float(row.torque) + (row.com - pose * current_com - correction).cross(row.impulse)
		var scale: float = properties_scale / (1.0 + float(age) * 0.25)
		if not is_finite(torque) or not (Vector2(row.impulse) * scale).is_finite(): return _refuse("wrench")
		actions.append({"id":row.id, "instance_id":member.instance_id, "sample":serial, "age":age,
			"impulse":row.impulse * scale, "torque":torque * scale, "correction":correction, "dynamic_properties_scale":properties_scale,
			"hydromechanics":row.get("hydromechanics",{}).duplicate(true),"flooding":row.get("flooding",{}).duplicate(true)})
	# Validate the complete batch before mutating any RID. A stale peer does
	# not spend another body's independently retained sample authority.
	_last_snapshot = snapshot_serial
	_last_results_applied = 0
	# Owned Water changes independently of whether an old force is still safe.
	# Delivery is staged until the whole packet validates, and revision-deduped
	# by the rig. Never lose mass accounting behind a wrench freshness guard.
	for receipt: Dictionary in flooding_receipts:
		var slot: int=receipt.slot
		if slot<_hydro_rigs.size() and _hydro_rigs[slot]!=null:
			_hydro_rigs[slot].accept_pixelboat_flooding(receipt.value)
	for action: Dictionary in actions:
		if action.has("refusal"): continue
		var slot: int = action.id - 1
		_accepted_samples[slot] = action.sample
		_apply(slot, action)
		if slot<_hydro_rigs.size() and _hydro_rigs[slot]!=null and not action.hydromechanics.is_empty():
			_hydro_rigs[slot].accept_hydromechanical_observation(action.hydromechanics,int(_members[slot].part_index))
	last_application.bodies = actions
	last_application.accepted = actions.any(func(row: Dictionary) -> bool: return not row.has("refusal"))
	return _last_results_applied


func _valid_flood_receipt(value: Variant) -> bool:
	if not value is Dictionary or value.get("version")!=1 or not value.get("instance_id") is int: return false
	for key: String in ["generation","revision","quantity","quantity_per_cell","ingress_total","discharge_total"]:
		if not value.get(key) is int or int(value[key])<0: return false
	if int(value.quantity_per_cell)<=0 or int(value.ingress_total)-int(value.discharge_total)!=int(value.quantity): return false
	if not BoatProfile._range(value.get("mass"),0.0,32.0) or not BoatProfile._range(value.get("inertia"),0.0,10000.0): return false
	for key: String in ["center_of_mass_local","incoming_velocity"]:
		if not value.get(key) is Vector2 or not Vector2(value[key]).is_finite(): return false
	return Vector2(value.center_of_mass_local).length()<=64.0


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
	_hydro_rigs.clear()
	_rects.clear()
	_geometry.clear()
	_actor_body_offsets.clear()
	_actor_body_counts.clear()
	_actor_instance_ids.clear()
	super.shutdown()

