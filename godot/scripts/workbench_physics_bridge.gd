extends "res://scripts/rapier_owned_session.gd"

# Each physical part has one response owner; authored actors retain independent
# stable identity above this bounded body map. Compound proxies own occupancy
# only, never duplicate inertia, drive, history or impulse authority.
const Capacity = preload("res://scripts/workbench_sandbox_capacity.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const FlotationDamping = preload("res://scripts/pixelboat_flotation_damping.gd")
const MaterialAircraftRig = preload("res://scripts/pixelflyers/aircraft_rig.gd")
const AircraftCatalogue = preload("res://scripts/pixelflyers/catalogue.gd")
const TrackedRig = preload("res://scripts/pixeltanks/workbench_tracked_rig.gd")
const TrackEnvironment = preload("res://scripts/pixeltanks/workbench_track_environment.gd")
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
var _hydromechanical_observations: Array[Dictionary] = []
var _track_sections := PackedInt32Array()
var _track_frames: Dictionary = {}
var _track_queries: Dictionary = {}
var _track_step: int = -1
var _track_generation: int = -1
var _track_tick: int = -1
var _track_revision: int = -1
var production_owned_requested: bool = false
var _configuring_instances: bool = false


func initialize(space: RID, bodies: Array[RigidBody2D], body_sizes: PackedVector2Array) -> Error:
	# One adapter owns this space in either route; compatibility keeps the old step.
	if production_owned_requested:
		return super.initialize(space, bodies, body_sizes)
	return initialize_compatibility(space, bodies, body_sizes)


func production_owner_active() -> bool:
	return production_owned_requested and is_initialized()


# Retain the original body and sample identities during a paused handoff.
# The native material participant becomes the sole stepper and terrain owner.
var _shared_space: bool = false
var _shared_step: int = 0
var _shared_generation: int = 0

func transfer_identity() -> Dictionary:
	if not _on_owner_thread() or _stepping or not _initialized or _shared_space \
			or not _space.is_valid() or _lease_space_id != _space.get_id() or not _live_members() \
			or _members.is_empty() or _members.size() != _body_rids.size() or not _terrain_unreleased.is_empty() \
			or pending_hard_surface_chunks() != 0 or not _hard_surface_install_failure.is_empty() \
			or int(Engine.get_main_loop().get_meta(LEASES_META,{}).get(_lease_space_id,-1)) != _generation:
		return {}
	return {"session":_session,"epoch":_epoch,"members":_members.size(),"serial":_serial,
		"space":_space.get_id(),"proxies":_geometry.size()/4}

func transfer_to_structures(identity: Dictionary) -> bool:
	if identity.is_empty() or transfer_identity()!=identity: return false
	_destroy_hard_surface_collider()
	if not _terrain_unreleased.is_empty(): return false
	_release_space_lease_if_retired()
	_shared_space = true
	_clear_track_observations()
	return true

func observe_shared_step(owner: RefCounted, final: bool = true) -> bool:
	if not _on_owner_thread() or not _initialized or not _shared_space or _stepping or not _live_members() \
			or owner._space != _space or owner._lease_space_id != _space.get_id() \
			or owner.manual_step_count()!=_shared_step+1 \
			or int(Engine.get_main_loop().get_meta(LEASES_META,{}).get(_space.get_id(),-1)) != owner.generation() \
			or (_shared_generation!=0 and owner.generation()!=_shared_generation): return false
	_shared_generation = owner.generation()
	_shared_step += 1
	if final: _manual_step_count += 1
	refresh_all_states()
	return true

func can_advance() -> Dictionary:
	if _shared_space: return {"accepted":false,"reason":"material_owner_active"}
	return super.can_advance()

func step_compatibility() -> Dictionary:
	if _shared_space: return {"accepted":false,"reason":"material_owner_active"}
	return super.step_compatibility()

func step() -> void:
	if _shared_space: return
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
	var hydro_rigs: Array = []
	var track_sections := PackedInt32Array()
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
		var material_geometry: bool = rig is MaterialAircraftRig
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
				or not rectangles is Array or rectangles.is_empty() or rectangles.size() > (128 if material_geometry else 8) \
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
			if material_geometry: members[-1]["material_geometry"] = true
			# Keep the cumulative roster transactional: maritime metadata and rig
			# callbacks become visible only with the fully validated successor.
			var authored: Variant = rig.get("_definition")
			if not is_instance_valid(rig) or rig.is_queued_for_deletion(): return ERR_INVALID_DATA
			var physical_definition: Dictionary = authored if authored is Dictionary else {}
			var hydro: Variant = AircraftCatalogue.record(str(physical_definition.get("id",""))).get("hydromechanics",null) if material_geometry else options.get("hydromechanics",physical_definition.get("hydromechanics",null))
			if rig is TrackedRig:
				# Only real drive sections can request a terrain observation.
				# Equipment and the original sampled Scout keep their own guards.
				var spec: Dictionary = physical_definition.vehicle
				var virtual_section: bool = spec.track_architecture == "raycast_virtual" and part < int(spec.section_count)
				if virtual_section:
					if track_sections.size() >= TrackEnvironment.MAX_SECTIONS: return ERR_OUT_OF_MEMORY
					track_sections.append(body_index)
				elif physical_definition.has("tracked_equipment"):
					match str(physical_definition.parts[part].id):
						"bucket": members[-1]["tracked_bucket"] = true
						"blade": members[-1]["tracked_blade"] = true
						"left_foot", "right_foot": members[-1]["tracked_foot"] = true
				# Like PixelTanks' dedicated bridge, bind the authored propulsor
				# to the chassis alone. Vehicle profile owns this declaration.
				hydro = spec.get("hydromechanics") if virtual_section and part == 0 else null
				if hydro != null:
					var mount: Variant = physical_definition.get("propulsor_mount")
					if not hydro is Dictionary or hydro.size() != 3 or not mount is Vector2 \
							or not mount.is_finite() or absf(mount.x) > 128.0 or absf(mount.y) > 128.0:
						return ERR_INVALID_DATA
			if hydro != null:
				if not BoatProfile.validate_hydro(hydro).is_empty(): return ERR_INVALID_DATA
				members[-1]["hydromechanics"] = hydro.duplicate(true)
				if part != 0: members[-1].hydromechanics.erase("planing")
				members[-1]["hydromechanical_probe"] = Vector2(physical_definition.get("propulsor_mount",Vector2.ZERO)) if part == 0 else Vector2.ZERO
				if part == 0 and StringName(str(physical_definition.get("id",""))) in BoatProfile.IDS:
					if not rig.has_method("pixelboat_flood_settings") or not rig.has_method("accept_pixelboat_flooding"): return ERR_INVALID_DATA
					members[-1]["dynamic_mass"] = true
				if not rig.has_method("accept_hydromechanical_observation"): return ERR_INVALID_DATA
				# Explicit opt-in calm control; absent or zero is the unchanged response.
				var calm: Variant = options.get("flotation_damping", 0.0)
				var calm_pitch: Variant = options.get("flotation_pitch_damping", 0.0)
				if not FlotationDamping.valid_tau(calm) or not FlotationDamping.valid_tau(calm_pitch): return ERR_INVALID_DATA
				if float(calm) > 0.0 or float(calm_pitch) > 0.0:
					members[-1]["flotation_damping"] = float(calm)
					members[-1]["flotation_pitch_damping"] = float(calm_pitch)
					members[-1]["waterline_length"] = FlotationDamping.waterline_length(rectangles)
			hydro_rigs.append(rig if hydro != null else null)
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
	_hydro_rigs = hydro_rigs
	_track_sections = track_sections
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
	_hydromechanical_observations.resize(_members.size())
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


# Sustained aiming under joint load can accumulate radial float roundoff
# across thousands of Rapier substeps. Only reproject a live proper rotation
# that is already within the admission bound. Never repair a refused pose,
# shear, unequal axes or reflection. Publication itself stays read-only.
static func needs_rotation_refresh(pose: Transform2D) -> bool:
	return absf(pose.x.length_squared() - 1.0) > RIGID_BASIS_TOLERANCE * 0.3 \
		and pose.y == Vector2(-pose.x.y, pose.x.x) and admissible_rigid_basis(pose)


func refresh_rotations_before_step() -> void:
	if not _on_owner_thread() or not _initialized or _stepping or not _live_members(): return
	for rid: RID in _body_rids:
		var direct := PhysicsServer2D.body_get_direct_state(rid)
		if direct == null or direct.sleeping: continue
		var pose: Transform2D = direct.transform
		if needs_rotation_refresh(pose):
			PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM,
				Transform2D(pose.get_rotation(), pose.origin))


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
		var actual_pose: Transform2D = direct.transform
		if not admissible_rigid_basis(actual_pose): return {}
		# One canonical rigid sample supplies COM, proxies, display and response
		# history. Never alter the authoritative PhysicsServer pose or momentum.
		var pose:=Transform2D(actual_pose.get_rotation(),actual_pose.origin)
		display_poses.append(pose)
		var changing_mass: bool = bool(_members[slot].get("dynamic_mass",false)) or bool(_members[slot].get("material_geometry",false)) or _members[slot].has("tracked_bucket")
		var local_com: Vector2 = _bodies[slot].center_of_mass if changing_mass and _bodies[slot].center_of_mass_mode == RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM else direct.center_of_mass_local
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
		if member.has("hydromechanics"):
			member["hydromechanical_probe"]=Vector2(member.hydromechanical_probe)-local_com
			member["hydromechanical_com_offset"]=local_com
			if bool(member.get("dynamic_mass",false)):
				member["pixelboat_flood"]=_hydro_rigs[slot].pixelboat_flood_settings()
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
	var packet := {"session":_session, "epoch":_epoch, "states":states, "geometry":geometry, "bodies":bodies, "display_poses":display_poses}
	if not _track_sections.is_empty(): packet["track_sections"] = _track_sections.duplicate()
	return packet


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
	_clear_track_observations()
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
	if not _track_sections.is_empty() and snapshot_serial > _last_snapshot:
		_clear_track_observations()

	if not packet.get("valid",false):
		if not _track_sections.is_empty() and packet.get("reason","") == "tracked_surface_unavailable":
			return _refuse("tracked_surface_unavailable")
		return _refuse("native_refusal")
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
		if not row.get("material_geometry",false) is bool or row.get("material_geometry",false)!=member.get("material_geometry",false): return _refuse("material_identity")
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
		var dynamic_mass: bool = bool(member.get("dynamic_mass",false)) or bool(member.get("material_geometry",false)) or member.has("tracked_bucket")
		var current_mass: float = float(PhysicsServer2D.body_get_param(_body_rids[slot], PhysicsServer2D.BODY_PARAM_MASS))
		var current_inertia: float = float(PhysicsServer2D.body_get_param(_body_rids[slot], PhysicsServer2D.BODY_PARAM_INERTIA))
		if (PhysicsServer2D.body_get_mode(_body_rids[slot]) != sample.mode
				or (not dynamic_mass and (current_mass != sample.mass or current_inertia != sample.inertia
				or direct.center_of_mass_local != sample.local_com))):
			# Refuse only this body's stale authority, as for age/geometry. The
			# complete batch remains validated before any valid peer is applied,
			# and the refused body does not spend its retained sample identity.
			actions.append({"id":row.id, "sample":serial, "refusal":"mass_properties"})
			continue
		var pose: Transform2D = direct.transform
		if not pose.is_finite(): return _refuse("nonfinite_pose")
		var current_com: Vector2 = _bodies[slot].center_of_mass if dynamic_mass and _bodies[slot].center_of_mass_mode == RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM else direct.center_of_mass_local
		var properties_scale: float=1.0
		if dynamic_mass:
			var mass_ratio: float = current_mass/float(sample.mass)
			var inertia_ratio: float = current_inertia/float(sample.inertia)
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
		var calm := {}
		if member.has("waterline_length") and row.get("hydromechanics") is Dictionary:
			# Uses the actual current Rapier state, not the pre-integration sample.
			calm = FlotationDamping.response(row.hydromechanics, direct.linear_velocity, direct.angular_velocity,
				current_mass, current_inertia, float(row.gravity), float(member.hydromechanics.density),
				float(member.waterline_length), float(member.flotation_damping), 1.0/float(Engine.physics_ticks_per_second),
				float(member.flotation_pitch_damping))
		var calm_impulse: Vector2 = calm.get("impulse", Vector2.ZERO)
		var calm_torque: float = float(calm.get("torque", 0.0))
		actions.append({"id":row.id, "instance_id":member.instance_id, "sample":serial, "age":age,
			"impulse":row.impulse * scale + calm_impulse, "torque":torque * scale + calm_torque, "flotation_damping":calm,
			"correction":correction, "dynamic_properties_scale":properties_scale,
			"hydromechanics":row.get("hydromechanics",{}).duplicate(true),"flooding":row.get("flooding",{}).duplicate(true)})
	# Validate the complete batch before mutating any RID. A stale peer does
	# not spend another body's independently retained sample authority.
	# Shared Structures has only one publication frontier. No peer may
	# spend a wrench or accept a flood receipt on a refused shared turn.
	if _shared_space:
		for action: Dictionary in actions:
			if action.has("refusal"):
				last_application.bodies = actions
				return _refuse("body %s: %s" % [action.id,action.refusal])

	_last_snapshot = snapshot_serial
	_last_results_applied = 0
	var surfaces: Variant = packet.get("track_surfaces")
	if surfaces is Dictionary and not _track_sections.is_empty(): _track_step = manual_step_count()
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
		if _track_step >= 0 and _track_sections.has(slot):
			var record: Dictionary = _history[int(action.sample) % _history.size()]
			var frame: Variant = surfaces.get(slot)
			if TrackEnvironment.matches(frame,_members[slot],record.bodies[slot].pose,packet,action.sample) \
					and (_track_generation < 0 or frame.world_generation == _track_generation) \
					and frame.tick >= _track_tick and frame.revision >= _track_revision:
				_track_frames[slot] = frame
				_track_generation = frame.world_generation
				_track_tick = frame.tick
				_track_revision = frame.revision
		if slot<_hydro_rigs.size() and _hydro_rigs[slot]!=null and not action.hydromechanics.is_empty():
			_hydro_rigs[slot].accept_hydromechanical_observation(action.hydromechanics,int(_members[slot].part_index))
			if _hydro_rigs[slot] is TrackedRig:
				var receipt: Dictionary = action.hydromechanics.duplicate()
				receipt.merge({"sample":action.sample,"session":_session,"accepted":true},true)
				_hydro_rigs[slot].water_drive(receipt)
		_hydromechanical_observations[slot] = {"sample":action.sample,"snapshot":snapshot_serial,
			"age":action.age,"response_scale":float(action.dynamic_properties_scale)/(1.0+float(action.age)*0.25),
			"fixed_delta":fixed_delta(),"native":action.hydromechanics.duplicate(true)} if not action.hydromechanics.is_empty() else {}
	last_application.bodies = actions
	last_application.accepted = actions.any(func(row: Dictionary) -> bool: return not row.has("refusal"))
	return _last_results_applied


func _clear_track_observations() -> void:
	_track_frames.clear()
	_track_queries.clear()
	_track_step = -1


func track_probe(from: Vector2, to: Vector2, actor_slot: int) -> Dictionary:
	if not _on_owner_thread() or not _initialized or _track_step != manual_step_count(): return {}
	var start := actor_body_index(actor_slot)
	if start < 0 or not _track_frames.has(start): return {}
	# A Centipede borrows the same callable for the two independent
	# suspension sections. Both rows must belong to the same accepted pose.
	var paired: bool = actor_body_count(actor_slot) > 1 and _track_sections.has(start + 1)
	if paired and not _track_frames.has(start + 1): return {}
	var calls := int(_track_queries.get(actor_slot,0))
	if calls >= TrackEnvironment.RAYS_PER_SECTION * (2 if paired else 1): return {}
	_track_queries[actor_slot] = calls + 1
	var frame: Dictionary = _track_frames[start]
	if paired:
		var rear: Dictionary = _track_frames[start + 1]
		if rear.sample != frame.sample or rear.tick != frame.tick or rear.revision != frame.revision: return {}
		if from.distance_squared_to(rear.pose.origin) < from.distance_squared_to(frame.pose.origin): frame = rear
	return TrackEnvironment.probe(frame,from,to)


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


func shutdown_compatibility() -> void:
	if not _shared_space: super.shutdown_compatibility()

func shutdown() -> void:
	if not _on_owner_thread(): return
	if _shared_space:
		# The owner alone may reactivate the space on shutdown.
		_initialized = false
		_shared_space = false
		_shared_step = 0
		_shared_generation = 0
	_session = 0
	_history.clear()
	_members.clear()
	_hydro_rigs.clear()
	_track_sections.clear()
	_clear_track_observations()
	_track_generation = -1
	_track_tick = -1
	_track_revision = -1
	_hydromechanical_observations.clear()
	_rects.clear()
	_geometry.clear()
	_actor_body_offsets.clear()
	_actor_body_counts.clear()
	_actor_instance_ids.clear()
	if production_owned_requested:
		super.shutdown()
	else:
		shutdown_compatibility()


func hydromechanical_observation(actor_slot: int) -> Dictionary:
	var slot := actor_body_index(actor_slot)
	return _hydromechanical_observations[slot].duplicate(true) if slot>=0 and slot<_hydromechanical_observations.size() else {}


func collider_counts() -> Dictionary:
	var count := 0
	for rectangles: Array in _rects: count += rectangles.size()
	return {"body_count":_body_rids.size(),"body_collider_count":count,
		"terrain_collider_count":hard_surface_shape_count(),"collider_count":count+hard_surface_shape_count()}
