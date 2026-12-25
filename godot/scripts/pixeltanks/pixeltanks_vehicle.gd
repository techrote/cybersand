class_name CyberPixelTanksVehicle
extends Node2D

# Real Rapier chassis; no target-velocity chassis movement or parallel solver.
# advance() is called once before the owner's admitted semantic Rapier step.
# Model values use cells, seconds and authored game mass.
signal topology_changed
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const LinkedTrack = preload("res://scripts/pixeltanks/pixeltanks_linked_track.gd")
const RaycastTrack = preload("res://track_lab/models/raycast_track.gd")
const DriveAssist = preload("res://scripts/pixeltanks/pixeltanks_drive_assist.gd")
const VirtualTreads = preload("res://scripts/pixeltanks/pixeltanks_virtual_treads.gd")
const MAX_DELTA: float = 1.0 / 30.0
const MAX_RELEASED_PAYLOADS: int = 4
const MAX_HISTORY: int = 360
const TERRAIN_MASK: int = 1

var configured: bool = false
var fault: String = ""
var show_overlay: bool = true
var definition: Dictionary = {}
var ballast_mass: float = 0.0
var trim: float = 0.0
var ride_offset: float = 0.0
# A latched mechanical brake survives released input, mode changes and save/reopen.
# It reuses the ordinary finite brake force, never a frozen body or pose clamp.
var tune_slew: float = -1.0
var tune_brake: float = 0.0
var brake_latched: bool = false
# TRACKED-GROUND-003 live track-run strength (0 = original contact model). The
# definition's approach_run is only the authored default; continuation stores
# this value explicitly so a rebuilt vehicle restores it.
var _approach_run: float = 0.0
# TRACKED-GROUND-002 optional traction control (0..1, raycast only).
var _traction_control: float = 0.0
var effective_gravity_multiplier: float = 1.0
var _linked_track: RefCounted
var _raycast_track: RefCounted
var _raycast_rows: Array[Dictionary] = []
# TRACKED-GROUND-002: what the terrain adapter receives (runs folded into stations).
var _raycast_terrain_rows: Array[Dictionary] = []
var _coupled_suspension: bool = false
var _space: RID
var _chassis: RigidBody2D
var _bodies: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _equipment_bodies: Array[RigidBody2D] = []
var _equipment_gravity: Dictionary = {}
var _wheels: Array[RigidBody2D] = []
var _joints: Array[Joint2D] = []
var _released: Array[RigidBody2D] = []
var _mounts := PackedVector2Array()
var _exclusions: Array[RID] = []
var _wheel_rows: Array[Dictionary] = []
var _history: Array[Dictionary] = []
var _observation: Dictionary = {}
var _last_input: Dictionary = {}
# The review launcher selects the physical package at construction. No
# replacement of mounts while a machine is carrying a load. The reference
# light and articulated carriers already have adequate reduction.
const TRAVEL_KITS := {
	"proteus": {"span": 0.94},
	"mammoth": {"pad": 9.0},
	"recovery_crawler": {"span": 0.94, "pad": 9.0},
	"terraformer": {"pad": 9.0},
	"grading_dozer": {"pad": 9.0},
	"excavator": {"pad": 9.0},
	"front_loader": {"span": 0.94, "pad": 6.0},
	"precision_excavator": {"span": 0.94, "pad": 9.0, "angle": 36.0, "reach": 0.84},
	"atlas": {"span": 1.0, "pad": 9.0, "high_lift": true}
}
var _travel_kit: Dictionary = {}

var _wrap_belt := OS.get_environment("CYBERSAND_TRACK_WRAP") == "1"
var _visual_travel := PackedFloat32Array()
var _trial_enabled := OS.get_environment("CYBERSAND_TRACK_TRIAL") == "1"
var _belt_omega: float = 0.0
var _belt_phase: float = 0.0
var _tread_phase: float = 0.0
var _terrain_assist_scale: float = 1.0
var _terrain_assist_active: bool = false
var _kick_time: float = 0.0
var _kick_cooldown: float = 0.0
var _kick_direction: float = 1.0
var _unweight_time: float = 0.0
var _unweight_cooldown: float = 0.0
var _suspension_input_offset: float = 0.0
var _suspension_input_pitch: float = 0.0
var _manoeuvre: String = "neutral"
var _ballast_refused: bool = false
var _tick: int = 0
var _completed_tick: int = 0
var _motor_torque: float = 0.0
var _applied_traction: float = 0.0
var _ray_queries: int = 0
var _native_queries: int = 0
var _surface_frame_samples: int = 0
var _surface_height_samples: int = 0
var _last_step_usec: int = 0
var _last_delta: float = 1.0 / 60.0
var _previous_velocity := Vector2.ZERO
var _previous_position := Vector2.ZERO
var _transport_velocity := Vector2.ZERO
var _acceleration := Vector2.ZERO
var _brace: bool = false
var _water_observation: Dictionary = {}
var _last_water_sample_key: String = ""

func configure(specification: Dictionary, origin: Vector2, space: RID = RID()) -> Error:
	if configured or not is_inside_tree():
		return ERR_ALREADY_IN_USE
	fault = Definitions.validate(specification)
	if not fault.is_empty() or not origin.is_finite():
		return ERR_INVALID_DATA
	definition = specification.duplicate(true)
	_travel_kit = TRAVEL_KITS.get(definition.id,{}) if _trial_enabled and definition.track_architecture == "raycast_virtual" else {}
	_tick = 0
	_completed_tick = 0
	_water_observation.clear()
	_last_water_sample_key = ""
	_belt_omega = 0.0
	_belt_phase = 0.0
	_tread_phase = 0.0
	_terrain_assist_scale = 1.0
	_terrain_assist_active = false
	# Optional constructor stock is an authored finite inventory. Ordinary
	# driving controls can release it, but cannot replenish or erase it.
	ballast_mass = float(definition.get("initial_ballast_mass", 0.0))
	trim = 0.0
	ride_offset = 0.0
	brake_latched = false
	_approach_run = clampf(float(definition.get("approach_run", 0.0)), 0.0, 1.0) if str(definition.get("track_architecture","")) == "raycast_virtual" else 0.0
	_traction_control = clampf(float(definition.get("traction_control", 0.0)), 0.0, 1.0) if str(definition.get("track_architecture","")) == "raycast_virtual" else 0.0
	_previous_velocity = Vector2.ZERO
	_previous_position = origin
	_transport_velocity = Vector2.ZERO
	_acceleration = Vector2.ZERO
	_space = space if space.is_valid() else get_world_2d().space
	if not _space.is_valid():
		fault = "no physics space"
		return ERR_UNAVAILABLE
	_chassis = _make_body(Vector2(definition.chassis_size), float(definition.chassis_mass), origin, false)
	_chassis.name = "Chassis"
	_chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	_set_mass_properties()
	var count: int = int(definition.wheel_count)
	var span: float = _support_span()
	for index: int in range(count):
		var mount := Vector2(lerpf(-span * 0.5, span * 0.5, float(index) / float(count - 1)), Vector2(definition.chassis_size).y * 0.25)
		_mounts.append(mount)
		_wheel_rows.append({})
		if str(definition.track_architecture) in ["suspended_wheels", "linked_tracks"]:
			_create_suspended_wheel(index, origin, mount)
	for a: int in range(_bodies.size()):
		for b: int in range(a + 1, _bodies.size()):
			_bodies[a].add_collision_exception_with(_bodies[b])
			_bodies[b].add_collision_exception_with(_bodies[a])
	if str(definition.track_architecture) == "linked_tracks":
		_linked_track = LinkedTrack.new()
		var link_error: Error = _linked_track.configure(self, _chassis, _wheels, definition, origin)
		if link_error != OK:
			fault = "linked track construction failed"
			shutdown()
			return link_error
	if str(definition.track_architecture) == "raycast_virtual":
		_configure_raycast_track()
	configured = true
	_apply_loading(1.0)
	refresh_observation()
	queue_redraw()
	return OK

func _support_span() -> float:
	var ratio: float = float(definition.get("support_span_ratio", 0.72)) if str(definition.track_architecture)=="raycast_virtual" else 0.72
	ratio = maxf(float(_travel_kit.get("span",ratio)),ratio)
	return Vector2(definition.chassis_size).x * ratio

func _make_body(size: Vector2, body_mass: float, origin: Vector2, circle: bool) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = to_local(origin)
	body.mass = body_mass
	body.inertia = maxf(0.01, body_mass * size.length_squared() / 12.0)
	body.gravity_scale = float(definition.gravity) / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.03
	body.angular_damp = 0.15 if circle else 0.25
	body.max_contacts_reported = 8
	body.contact_monitor = true
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.collision_layer = TERRAIN_MASK
	body.collision_mask = TERRAIN_MASK
	var material := PhysicsMaterial.new()
	material.friction = minf(1.0, float(definition.traction)) if circle else float(definition.get("deck_friction",0.20))
	material.bounce = 0.0
	body.physics_material_override = material
	var collider := CollisionShape2D.new()
	if circle:
		var shape := CircleShape2D.new()
		shape.radius = size.x * 0.5
		collider.shape = shape
		body.inertia = maxf(0.01, body_mass * shape.radius * shape.radius * 0.5)
	else:
		var bevel: float = _chassis_bevel() if _bodies.is_empty() else 0.0
		if bevel > 0.0:
			var shape := ConvexPolygonShape2D.new()
			shape.points = _chassis_outline(size, bevel)
			collider.shape = shape
		else:
			var shape := RectangleShape2D.new()
			shape.size = size
			collider.shape = shape
	body.add_child(collider)
	add_child(body)
	PhysicsServer2D.body_set_space(body.get_rid(), _space)
	_bodies.append(body)
	_sizes.append(size)
	_exclusions.append(body.get_rid())
	return body

func _chassis_bevel() -> float:
	if str(definition.get("track_architecture", "")) != "raycast_virtual": return 0.0
	var height: float = Vector2(definition.chassis_size).y
	var value: Variant = definition.get("hull_bevel", minf(4.0, height * 0.4))
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)): return 0.0
	return clampf(float(value), 0.0, height * 0.5)

func _chassis_outline(size: Vector2, bevel: float) -> PackedVector2Array:
	var half: Vector2 = size * 0.5
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y - bevel), Vector2(half.x - bevel, half.y), Vector2(-half.x + bevel, half.y), Vector2(-half.x, half.y - bevel)])

func _create_suspended_wheel(index: int, origin: Vector2, mount: Vector2) -> void:
	var radius: float = float(definition.wheel_radius)
	var rest: float = float(definition.suspension_rest)
	var wheel := _make_body(Vector2.ONE * radius * 2.0, float(definition.wheel_mass), origin + mount + Vector2.DOWN * rest, true)
	wheel.name = "RoadWheel%d" % index
	_wheels.append(wheel)
	var groove := GrooveJoint2D.new()
	groove.name = "SuspensionRail%d" % index
	groove.position = to_local(origin + mount + Vector2.DOWN * 0.5)
	groove.length = float(definition.suspension_travel) - 0.5
	groove.initial_offset = clampf(rest - 0.5, 0.0, groove.length)
	groove.disable_collision = true
	add_child(groove)
	groove.node_a = groove.get_path_to(_chassis)
	groove.node_b = groove.get_path_to(wheel)
	PhysicsServer2D.joint_set_param(groove.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 100000.0)
	_joints.append(groove)

func chassis_body() -> RigidBody2D:
	return _chassis

func bodies() -> Array[RigidBody2D]:
	return _bodies.duplicate()

func assembly_bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	for body: RigidBody2D in _bodies:
		if is_instance_valid(body) and body not in _released:
			result.append(body)
	for body: RigidBody2D in _equipment_bodies:
		if is_instance_valid(body) and body not in result:
			result.append(body)
	return result

func body_sizes() -> PackedVector2Array:
	return _sizes.duplicate()

func collision_rects(part_index: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if part_index >= 0 and part_index < _sizes.size():
		# Circular Rapier wheels retain an explicitly conservative square native
		# occupancy proxy, matching the existing physical actor convention.
		result.append({"center": Vector2.ZERO, "size": _sizes[part_index]})
	return result

func register_equipment_bodies(parts: Array[RigidBody2D]) -> void:
	# Stable assembly registration is common twice per semantic tick.
	if parts == _equipment_bodies: return
	var replacement: Array[RigidBody2D] = []
	for body: RigidBody2D in parts:
		if not is_instance_valid(body) or body == _chassis or body in _wheels or body in replacement: continue
		replacement.append(body)
	var retained_gravity: Dictionary = {}
	for previous: RigidBody2D in _equipment_bodies:
		if is_instance_valid(previous) and previous not in replacement:
			previous.gravity_scale = float(_equipment_gravity.get(previous.get_instance_id(), 1.0))
			for owned: RigidBody2D in _bodies:
				if is_instance_valid(owned) and owned != previous:
					owned.remove_collision_exception_with(previous)
					previous.remove_collision_exception_with(owned)
	for body: RigidBody2D in replacement:
		retained_gravity[body.get_instance_id()] = float(_equipment_gravity.get(body.get_instance_id(), body.gravity_scale))
		for owned: RigidBody2D in _bodies:
			if owned == body: continue
			if owned in _released and owned not in replacement:
				# Historical ownership is not current assembly membership.
				# A free payload must still collide with working apparatus.
				owned.remove_collision_exception_with(body)
				body.remove_collision_exception_with(owned)
			else:
				owned.add_collision_exception_with(body)
				body.add_collision_exception_with(owned)
	_equipment_bodies = replacement
	_equipment_gravity = retained_gravity
	_rebuild_exclusions()
	_apply_loading(effective_gravity_multiplier)

func _rebuild_exclusions() -> void:
	_exclusions.clear()
	for body: RigidBody2D in assembly_bodies(): _exclusions.append(body.get_rid())

func _physical_body_count() -> int:
	var result: int = _bodies.size()
	for body: RigidBody2D in _equipment_bodies:
		if is_instance_valid(body) and body not in _bodies: result += 1
	return result

func advance(input: Dictionary, delta: float, material_probe: Callable = Callable()) -> void:
	if not configured:
		return
	if not is_finite(delta) or delta <= 0.0 or delta > MAX_DELTA:
		fault = "vehicle requires finite semantic delta <= 1/30s"
		clear_actions()
		return
	var start: int = Time.get_ticks_usec()
	_last_delta = delta
	var drive: float = _finite_axis(input.get("drive", 0.0))
	var brake: bool = brake_latched or bool(input.get("brake", false))
	var pump: bool = bool(input.get("pump", false))
	var unweight: bool = bool(input.get("unweight", false))
	var mechanogenesis: bool = _raycast_track != null
	_brace = bool(input.get("brace", false))
	var loading: float = 1.0
	if not mechanogenesis:
		if pump and not unweight: loading = float(definition.pump_multiplier)
		if unweight and not pump: loading = float(definition.unweight_multiplier)
	_apply_loading(loading)
	_chassis.angular_damp = 1.5 if _brace and not mechanogenesis else 0.25
	var changed_mass: bool = false
	_ballast_refused = mechanogenesis and _pressed(input, "ballast")
	if _pressed(input, "ballast") and not mechanogenesis:
		var capacity: float = float(definition.ballast_capacity)
		ballast_mass = 0.0 if ballast_mass >= capacity - 0.001 else minf(capacity, ballast_mass + capacity * 0.25)
		changed_mass = true
	var new_trim: float = clampf(trim + _finite_axis(input.get("trim", 0.0)) * delta * 0.6, -1.0, 1.0)
	if not is_equal_approx(new_trim, trim):
		trim = new_trim
		changed_mass = not mechanogenesis or ballast_mass > 0.0
	if changed_mass: _set_mass_properties()
	ride_offset = clampf(ride_offset + _finite_axis(input.get("ride", 0.0)) * delta * 5.0, -3.0, 4.0)
	_kick_cooldown = maxf(0.0, _kick_cooldown - delta)
	_kick_time = maxf(0.0, _kick_time - delta)
	if _pressed(input, "kick") and _kick_cooldown <= 0.0:
		_kick_time = 0.18
		_kick_cooldown = 0.85
		_kick_direction = signf(drive) if absf(drive) > 0.001 else 1.0
	if mechanogenesis: _advance_suspension_controls(input, pump, unweight, delta)
	if _pressed(input, "drop_weight"): release_ballast()
	_motor_torque = 0.0
	_applied_traction = 0.0
	_ray_queries = 0
	_native_queries = 0
	_surface_frame_samples = 0
	_surface_height_samples = 0
	if str(definition.track_architecture) in ["suspended_wheels", "linked_tracks"]:
		_physical_wheel_tick(drive, brake, delta, material_probe)
	elif _raycast_track != null:
		# Do not give independently governed demands to a shared hinge.
		_terrain_assist_active = bool(input.get("terrain_assist",false)) and not _coupled_suspension and int(definition.get("section_count",1))==1
		_terrain_assist_scale = 1.0
		if _terrain_assist_active:
			_terrain_assist_scale = DriveAssist.demand_scale(drive,brake,_locomotion_mass(),float(definition.chassis_mass),_completed_tick>0 and _completed_tick==_tick,_wheel_rows,_transport_velocity.dot(_pose(_chassis).x))
		# Work commands keep the normal reduction. Terrain assist governs its
		# own demand during a haul; do not stack a second speed controller.
		var travel_drive := not _travel_kit.is_empty() and _approach_run > 0.0 and _traction_control > 0.0 \
			and not (_brace or _terrain_assist_active or brake or bool(input.get("tool",false)) \
				or bool(input.get("winch",false)) or bool(input.get("anchor",false)) \
				or bool(input.get("outriggers",false)) or absf(float(input.get("reel",0.0))) > 0.001)
		_raycast_track_tick(drive*_terrain_assist_scale, brake, delta, material_probe, travel_drive)
		_tread_phase = fposmod(_tread_phase+_belt_omega*float(definition.wheel_radius)*delta/VirtualTreads.PITCH,1.0)
	else:
		_sampled_track_tick(drive, brake, delta, material_probe)
	_belt_phase = fposmod(_belt_phase + _belt_omega * delta, TAU)
	_last_input = input.duplicate()
	_tick += 1
	_last_step_usec = Time.get_ticks_usec() - start
	queue_redraw()

func _advance_suspension_controls(input: Dictionary, pump: bool, unweight: bool, delta: float) -> void:
	# Control only bounded strut rest targets. The model supplies contact
	# reactions and accounts actuator work; air has no suspension reaction.
	_unweight_cooldown = maxf(0.0, _unweight_cooldown - delta)
	_unweight_time = maxf(0.0, _unweight_time - delta)
	if _pressed(input, "unweight") and not pump and _unweight_cooldown <= 0.0:
		_unweight_time = 0.44
		_unweight_cooldown = 0.95
	_suspension_input_offset = 0.0
	_suspension_input_pitch = 0.0
	_manoeuvre = "neutral"
	var travel: float = float(definition.suspension_travel)
	if pump and unweight:
		_unweight_time = 0.0
	elif pump:
		_suspension_input_offset = -minf(2.5, travel * 0.25)
		_manoeuvre = "pump_crouch"
	elif _unweight_time > 0.0:
		_suspension_input_offset = minf(3.0, travel * 0.30) if _unweight_time > 0.22 else -minf(1.5, travel * 0.15)
		_manoeuvre = "unweight_extend" if _unweight_time > 0.22 else "unweight_retract"
	if _kick_time > 0.0:
		_suspension_input_offset = maxf(_suspension_input_offset, minf(1.5, travel * 0.15))
		_suspension_input_pitch = _kick_direction * minf(1.5, travel * 0.15)
		_manoeuvre = "leading_strut_kick"
	if _brace and _manoeuvre == "neutral": _manoeuvre = "brace_damping"

func accepts_track_strength(value: float) -> bool:
	return is_finite(value) and value >= 0.0 and value <= 1.0 and str(definition.get("track_architecture","")) == "raycast_virtual"

# Live, bounded control for the optional approach/departure track runs. It is
# stored in the vehicle definition so continuation/configuration carry it.
func set_approach_run(value: float) -> bool:
	if not accepts_track_strength(value): return false
	_approach_run = value
	if is_instance_valid(_chassis): PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	return true

func approach_run() -> float:
	return _approach_run

# TRACKED-GROUND-002: live, bounded traction control for the virtual tracks.
# 0 is the unchanged drive law. Stored like the track runs: explicit state,
# written to continuation only when it differs from the authored default.
func set_traction_control(value: float) -> bool:
	if not accepts_track_strength(value): return false
	_traction_control = value
	if is_instance_valid(_chassis): PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	return true

func traction_control() -> float:
	return _traction_control

func set_brake_latched(engaged: bool) -> void:
	brake_latched = engaged
	if is_instance_valid(_chassis):
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	if configured: refresh_observation()

func _finite_axis(value: Variant) -> float:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)): return 0.0
	return clampf(float(value), -1.0, 1.0)

func _pressed(input: Dictionary, key: String) -> bool:
	return bool(input.get(key, false)) and not bool(_last_input.get(key, false))

func _apply_loading(multiplier: float) -> void:
	effective_gravity_multiplier = clampf(multiplier, 0.05, 3.0)
	var base_scale: float = float(definition.get("gravity", 156.0)) / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	for body: RigidBody2D in assembly_bodies():
		body.gravity_scale = base_scale * effective_gravity_multiplier
		if not is_equal_approx(effective_gravity_multiplier, 1.0):
			PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)

func _ballast_point() -> Vector2:
	var size: Vector2 = definition.chassis_size
	# Fitted stock has a fixed mounting point. Selected Trim acts through the
	# active struts; it does not relocate a lumped mass without a mechanism.
	var mount_x: float = float(definition.get("initial_ballast_offset_x", 0.0)) if definition.has("initial_ballast_mass") else trim * size.x * 0.35
	return Vector2(mount_x, -size.y * 0.5 - 3.0)

func _set_mass_properties() -> void:
	if not is_instance_valid(_chassis): return
	var dry: float = float(definition.chassis_mass)
	var total: float = dry + ballast_mass
	var point: Vector2 = _ballast_point()
	var com: Vector2 = point * (ballast_mass / total)
	var inertia: float = dry * Vector2(definition.chassis_size).length_squared() / 12.0 + dry * com.length_squared()
	inertia += ballast_mass * ((point - com).length_squared() + 8.0 / 3.0)
	_chassis.mass = total
	_chassis.center_of_mass = com
	_chassis.inertia = maxf(0.01, inertia)
	PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)

func set_ballast(value: float) -> bool:
	if not configured or not is_finite(value) or value < 0.0 or value > float(definition.ballast_capacity): return false
	if definition.has("initial_ballast_mass") and not is_equal_approx(value, ballast_mass): return false
	ballast_mass = value
	_set_mass_properties()
	return true

func set_trim(value: float) -> bool:
	if not configured or not is_finite(value) or absf(value) > 1.0: return false
	trim = value
	_set_mass_properties()
	return true

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func _omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))

func _point_velocity(body: RigidBody2D, point: Vector2) -> Vector2:
	var pose: Transform2D = _pose(body)
	# Independent payloads may use automatic COM derived from offset colliders.
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	var local_com: Vector2 = state.center_of_mass_local if state != null else body.center_of_mass
	var relative: Vector2 = point - pose * local_com
	return _velocity(body) + Vector2(-relative.y, relative.x) * _omega(body)

func _impulse(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	if impulse.is_finite() and impulse.length_squared() > 0.00000001:
		PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - _pose(body).origin)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)

func _contact(from: Vector2, to: Vector2, material_probe: Callable) -> Dictionary:
	var chosen: Dictionary = {}
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_space)
	if state != null:
		var query := PhysicsRayQueryParameters2D.create(from, to, TERRAIN_MASK, _exclusions)
		var hit: Dictionary = state.intersect_ray(query)
		_ray_queries += 1
		if not hit.is_empty():
			chosen = {"hit": true, "position": Vector2(hit.position), "normal": Vector2(hit.normal),
				"friction": 1.0, "material_id": -1, "support": 1.0, "source": "rapier", "velocity": Vector2.ZERO}
			var collider: Variant = hit.get("collider")
			chosen["collider"] = collider
			if collider is RigidBody2D:
				chosen["velocity"] = _point_velocity(collider, Vector2(hit.position))
				if not collider.freeze: chosen["reaction_body"] = collider
	if material_probe.is_valid():
		var cell_result: Variant = material_probe.call(from, to)
		_native_queries += 1
		if cell_result is Dictionary and bool(cell_result.get("hit", false)):
			var point: Variant = cell_result.get("position")
			var normal: Variant = cell_result.get("normal")
			if point is Vector2 and point.is_finite() and normal is Vector2 and normal.is_finite() and normal.length_squared() > 0.01:
				var segment: Vector2 = to - from
				var t: float = (point - from).dot(segment) / maxf(segment.length_squared(), 0.001)
				if t >= 0.0 and t <= 1.001 and (chosen.is_empty() or from.distance_squared_to(point) <= from.distance_squared_to(Vector2(chosen.position)) + 0.25):
					chosen = cell_result.duplicate()
					chosen["source"] = "cellular"
					chosen["velocity"] = Vector2.ZERO
	if chosen.is_empty(): return chosen
	chosen["normal"] = Vector2(chosen.normal).normalized()
	if str(definition.track_architecture) == "raycast_virtual" and str(chosen.get("source", "")) == "cellular" and (bool(definition.get("rigid_footprint_normals",false)) or bool(chosen.get("displaceable", false)) or int(chosen.get("material_id", -1)) in [56, 103, 105, 109]) and bool(definition.get("footprint_normals", true)):
		_refine_native_surface_frame(chosen, material_probe, from, to)
	var friction: Variant = chosen.get("friction", 1.0)
	chosen["friction"] = clampf(float(friction), 0.01, 2.0) if typeof(friction) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(friction)) else 1.0
	var support: Variant = chosen.get("support", 1.0)
	chosen["support"] = clampf(float(support), 0.05, 1.0) if typeof(support) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(support)) else 1.0
	return chosen

func _refine_native_surface_frame(hit: Dictionary, material_probe: Callable, from: Vector2, to: Vector2) -> void:
	# The native single-cell gradient quantizes a gentle stepped slope to
	# horizontal or 45-degree normals. A virtual track pad observes a finite
	# footprint. Fit only its upward-facing native soil surface from two bounded
	# native support witnesses; walls, ceilings and missing shoulders retain
	# their original normal and the model's gravity-frame rejection.
	# Existing PackedEarth/RawClay/PackedSnow/RammedEarth are native soil
	# profiles despite being ineligible for cargo excavation. Their geometry
	# needs the same estimate after native pressure relocation; no material
	# parameter or native ownership is changed here.
	if Vector2(hit.normal).dot(Vector2.UP) < RaycastTrack.MIN_UP_DOT: return
	var width: float = clampf(_support_span() / int(definition.wheel_count), 4.0, 12.0)
	var point: Vector2 = hit.position
	var shoulders := PackedVector2Array()
	for side: float in [-0.5, 0.5]:
		var origin: Vector2 = point + Vector2(width * side, -width)
		var sample: Variant = material_probe.call(origin, origin + Vector2(0.0, width * 2.0))
		_native_queries += 1
		if not sample is Dictionary or not bool(sample.get("hit", false)): return
		var position: Variant = sample.get("position")
		var normal: Variant = sample.get("normal")
		if not position is Vector2 or not position.is_finite() or not normal is Vector2 or not normal.is_finite() or normal.dot(Vector2.UP) < RaycastTrack.MIN_UP_DOT: return
		if absf(position.x - origin.x) > 0.01 or absf(position.y - point.y) > width: return
		shoulders.append(position)
	var tangent: Vector2 = shoulders[1] - shoulders[0]
	if tangent.x <= 0.001: return
	var normal := Vector2(tangent.y, -tangent.x).normalized()
	if normal.dot(Vector2.UP) < RaycastTrack.MIN_UP_DOT: return
	hit["normal"] = normal
	_surface_frame_samples += 1
	_refine_native_support_height(hit, material_probe, from, to)

func _refine_native_support_height(hit: Dictionary, material_probe: Callable, from: Vector2, to: Vector2) -> void:
	# The finite pad samples two actual adjacent column centers. Interpolate
	# only a one-cell rise: otherwise a tiny crossing of a raster boundary
	# changes spring compression by a full cell and can sustain chatter.
	# This bounded subcell support estimate changes the spring distance only.
	# The genuine primary point still owns force application, material identity
	# and native soil pressure. No primary/shoulder means no estimate, and
	# larger steps retain their exact obstruction and original contact law.
	var point: Vector2 = hit.position
	var adjacent := PackedVector2Array()
	var left_center: float = floorf(point.x - 0.5) + 0.5
	for x: float in [left_center, left_center + 1.0]:
		var origin := Vector2(x, point.y - 2.0)
		var sample: Variant = material_probe.call(origin, origin + Vector2(0, 4))
		_native_queries += 1
		if not sample is Dictionary or not bool(sample.get("hit", false)): return
		var position: Variant = sample.get("position")
		var facing: Variant = sample.get("normal")
		if not position is Vector2 or not position.is_finite() or not facing is Vector2 or not facing.is_finite() or facing.dot(Vector2.UP) < RaycastTrack.MIN_UP_DOT: return
		if absf(position.x - x) > 0.01 or absf(position.y - point.y) > 1.001: return
		adjacent.append(position)
	if absf(adjacent[1].y - adjacent[0].y) > 1.001: return
	var direction: Vector2 = (to - from).normalized()
	var grade: float = (adjacent[1].y - adjacent[0].y) / (adjacent[1].x - adjacent[0].x)
	var denominator: float = direction.y - grade * direction.x
	if denominator < 0.25: return
	var distance: float = (adjacent[0].y + grade * (from.x - adjacent[0].x) - from.y) / denominator
	var offset: float = distance - from.distance_to(point)
	if distance < 0.0 or distance > from.distance_to(to) or absf(offset) > 0.75: return
	hit["support_distance_offset"] = offset
	_surface_height_samples += 1

func _desired_motor_torque(drive: float, brake: bool, omega: float, count: int = 1, shared_budget: bool = false) -> float:
	var radius: float = float(definition.wheel_radius)
	var maximum: float = float(definition.drive_torque) * (1.8 if _kick_time > 0.0 else 1.0) / (1.0 if shared_budget else float(count))
	var torque: float = 0.0
	if absf(drive) > 0.001:
		var target: float = drive * float(definition.target_speed) / radius
		torque = clampf((target - omega) * float(definition.track_inertia) * 12.0 / float(count), -maximum, maximum)
	if brake:
		torque = clampf(-omega * float(definition.track_inertia) * 12.0 / float(count), -maximum * 1.6, maximum * 1.6)
	return torque

# Opt-in Track Lab winner. Genesis still owns the chassis, native/Rapier
# arbitration, equipment and the sole bridge step. Only the donor applies
# impulses; consolidated rows below are observations for UI/native exchange.
func _configure_raycast_track() -> void:
	if _raycast_track != null: _raycast_track.shutdown()
	_raycast_track = RaycastTrack.new()
	_visual_travel.clear()
	_raycast_rows.clear()
	_raycast_terrain_rows.clear()
	_raycast_track.configure(self, _chassis, {
		"wheel_count": int(definition.wheel_count),
		"mount_span": _support_span(),
		"projected_wheel_radius": bool(definition.get("projected_wheel_radius",false)),
		"chassis_size": Vector2(definition.chassis_size),
		"radius": float(definition.wheel_radius),
		"travel": float(definition.suspension_travel),
		"rest_length": float(definition.suspension_rest),
		"mass_total": _locomotion_mass(),
		"gravity": float(definition.gravity),
		"max_speed": float(definition.target_speed),
		"spring_rate": float(definition.spring_stiffness),
		"drive_controller": "grade_transport",
		"drive_response": definition.get("drive_response", 14.0),
		"brake_response": definition.get("brake_response", 18.0),
		"drive_slew": definition.get("drive_slew", float(definition.target_speed) * 2.0),
		"active_suspension": true,
		"terrain_mu": float(definition.traction),
		"approach_angle": float(definition.get("approach_angle", _travel_kit.get("angle", 40.0))),
		"high_lift": bool(_travel_kit.get("high_lift",false)),
		"travel_pad": float(_travel_kit.get("pad",0.0)),
		"track_width": 3.0})

func _raycast_track_tick(drive: float, brake: bool, delta: float, material_probe: Callable, travel_drive: bool) -> void:
	var pose: Transform2D = _pose(_chassis)
	var radius: float = float(definition.wheel_radius)
	var travel: float = float(definition.suspension_travel)
	var maximum_force: float = float(definition.get("drive_force",float(definition.drive_torque) / radius))
	var weight: float = _locomotion_mass() * float(definition.gravity)
	# Preserve roughly the authored damping ratio when real attached load
	# increases supported inertia. This is a bounded dissipative damper, not
	# an orientation servo or an additional load/traction reaction.
	var load_damping: float = sqrt(clampf(_locomotion_mass() / float(definition.chassis_mass), 1.0, 16.0)) if bool(definition.get("load_sensitive_damping", true)) else 1.0
	var operating: Dictionary = {
		"mass_total": _locomotion_mass(),
		"allow_explicit_sleep": _equipment_bodies.is_empty() and int(definition.get("section_count", 1)) == 1 and not _coupled_suspension,
		"gravity": float(definition.gravity),
		"rest_length": clampf(float(definition.suspension_rest) + ride_offset + _suspension_input_offset, 0.5, travel),
		"rest_pitch": trim * minf(2.0, travel * 0.20) + _suspension_input_pitch,
		"suspension_actuator_speed": definition.get("suspension_actuator_speed", 8.0),
		"suspension_actuator_force": definition.get("suspension_actuator_force", weight * 2.0),
		"suspension_actuator_power": definition.get("suspension_actuator_power", weight * 8.0),
		"damping": float(definition.spring_damping) * float(definition.get("damping_scale",1.0)) * load_damping * (3.0 if _brace else 1.0),
		"max_force": maximum_force,
		"max_brake_force": definition.get("brake_force", maximum_force * 2.0),
		"max_brake_power": definition.get("brake_power", maximum_force * float(definition.target_speed) * 2.0),
		"max_power": maximum_force * float(definition.target_speed),
		# TRACKED-GROUND-003: optional inclined track runs; 0 is the unchanged model.
		"approach_run": _approach_run,
		"approach_reach": float(definition.get("approach_reach", _travel_kit.get("reach", 1.0))),
		# TRACKED-GROUND-002: "coupled" folds run load on native soil into the
		# end station's terrain row; "rigid" lets runs bear only on rigid supports.
		"approach_terrain": str(definition.get("approach_terrain", "coupled")),
		"traction_control": _traction_control,
		"climb_trial": travel_drive}
	# A tuned throttle sets how fast demand may build and how hard a coasting
	# engine holds back. Stock hulls never set either.
	if tune_slew >= 0.0: operating["drive_slew"] = tune_slew
	_raycast_rows = _raycast_track.step(delta, {"left": drive, "right": drive, "brake": 1.0 if brake else tune_brake}, Callable(self, "_contact").bind(material_probe), operating)
	_raycast_terrain_rows = _raycast_track.terrain_rows()
	var diagnostics: Dictionary = _raycast_track.diagnostics()
	if not str(diagnostics.get("fault", "")).is_empty() or _raycast_rows.size() != _mounts.size() * 2:
		fault = "Track Lab raycast step refused: " + str(diagnostics.get("fault", "incomplete rows"))
		return
	var belt_speed: float = 0.0
	for index: int in range(_mounts.size()):
		var a: Dictionary = _raycast_rows[index * 2]
		var b: Dictionary = _raycast_rows[index * 2 + 1]
		var load: float = float(a.normal_load) + float(b.normal_load)
		var traction: float = float(a.traction_applied) + float(b.traction_applied)
		var point: Vector2 = a.position
		var normal: Vector2 = a.normal
		var mount: Vector2 = pose * _mounts[index]
		_wheel_rows[index] = {
			"mount": mount, "point": point, "normal": normal,
			"center": mount + pose.y.normalized() * float(a.extension) if bool(definition.get("projected_wheel_radius",false)) else (point + normal * radius if bool(a.geometric_contact) else mount + pose.y.normalized() * travel),
			"contact": bool(a.contact), "normal_load": load,
			"spring_force": float(a.spring_force) + float(b.spring_force),
			"damping_force": float(a.damping_force) + float(b.damping_force),
			"compression": float(a.compression), "extension": float(a.extension),
			"traction_force": traction, "slip_ratio": float(a.slip),
			"material_id": int(a.material_id), "source": str(a.source),
			"pressure_estimate": load / maxf(1.0, Vector2(a.footprint).x),
			"displaceable": bool(a.displaceable), "native_bearing_suppressed": bool(a.native_bearing_suppressed),
			"dynamic_support": bool(a.dynamic_support)}
		_applied_traction += traction
		belt_speed += float(a.belt_speed)
	if _wrap_belt:
		VirtualTreads.update_strokes(_visual_travel, _wheel_rows, delta)
	_belt_omega = belt_speed / float(_mounts.size()) / radius
	_motor_torque = _applied_traction * radius

# The station rows the native terrain adapter receives. Without loaded track
# runs on soil they equal the physical station rows exactly.
func raycast_contact_rows() -> Array[Dictionary]:
	return _raycast_terrain_rows.duplicate(true)

func _sampled_track_tick(drive: float, brake: bool, delta: float, material_probe: Callable) -> void:
	var pose: Transform2D = _pose(_chassis)
	var down: Vector2 = pose.y.normalized()
	var radius: float = float(definition.wheel_radius)
	var travel: float = float(definition.suspension_travel)
	var rest: float = clampf(float(definition.suspension_rest) + ride_offset, 1.0, travel)
	var count: int = _mounts.size()
	var wheel_load_limit: float = _assembly_mass() * float(definition.gravity) * 6.0 / float(count)
	var reaction_torque: float = 0.0
	var belt_speed: float = _belt_omega * radius
	var support_points := PackedVector2Array()
	var support_impulses := PackedVector2Array()
	var reaction_bodies: Array[RigidBody2D] = []
	for index: int in range(count):
		var mount: Vector2 = pose * _mounts[index]
		var hit: Dictionary = _contact(mount, mount + down * (travel + radius), material_probe)
		var row: Dictionary = {"mount": mount, "center": mount + down * travel,
			"point": mount + down * (travel + radius), "normal": -down,
			"contact": false, "normal_load": 0.0, "spring_force": 0.0,
			"damping_force": 0.0, "compression": 0.0, "extension": travel,
			"traction_force": 0.0, "slip_ratio": 0.0, "material_id": -1,
			"pressure_estimate": 0.0, "source": "none", "displaceable": false}
		if not hit.is_empty():
			var point: Vector2 = hit.position
			var normal: Vector2 = hit.normal
			var distance: float = mount.distance_to(point)
			var extension: float = clampf(distance - radius, 0.0, travel)
			var compression: float = maxf(0.0, rest - extension)
			var relative_velocity: Vector2 = _point_velocity(_chassis, point) - Vector2(hit.get("velocity", Vector2.ZERO))
			var spring: float = float(definition.spring_stiffness) * float(hit.support) * compression
			var damping: float = -float(definition.spring_damping) * (3.0 if _brace else 1.0) * relative_velocity.dot(normal)
			var load: float = clampf(spring + damping, 0.0, wheel_load_limit)
			# Only admitted native granular bearing owns penetrating soft support.
			# Hard support belongs to Rapier's unilateral collider reaction:
			# springs must still extend after a hard landing bottoms the hull.
			var hull_penetration: bool = str(hit.get("source", "")) == "cellular" and distance <= Vector2(definition.chassis_size).y * 0.5 - _mounts[index].y
			var native_bearing: bool = bool(hit.get("native_granular_bearing", false))
			var bearing_suppressed: bool = hull_penetration and native_bearing
			if bearing_suppressed: load = 0.0
			var tangent := Vector2(-normal.y, normal.x)
			if tangent.dot(pose.x) < 0.0: tangent = -tangent
			var contact_speed: float = relative_velocity.dot(tangent)
			var slip_speed: float = belt_speed - contact_speed
			var mu: float = float(definition.traction) * float(hit.friction)
			var traction: float = clampf(slip_speed * float(definition.traction_stiffness), -mu * load, mu * load)
			support_points.append(point)
			support_impulses.append((normal * load + tangent * traction) * delta)
			reaction_bodies.append(hit.get("reaction_body") as RigidBody2D)
			reaction_torque += traction * radius
			_applied_traction += traction
			row.merge({"contact": load > 0.001, "point": point, "normal": normal,
				"center": point + normal * radius, "extension": extension,
				"compression": compression, "spring_force": spring, "damping_force": damping,
				"normal_load": load, "traction_force": traction,
				"slip_ratio": slip_speed / maxf(1.0, maxf(absf(belt_speed), absf(contact_speed))),
				"material_id": int(hit.get("material_id", -1)),
				"pressure_estimate": load / maxf(1.0, Vector2(definition.chassis_size).x * 0.72 / float(count)),
				"displaceable": bool(hit.get("displaceable", false)),
				"source": str(hit.get("source", "")), "hull_penetration": hull_penetration,
				"native_granular_bearing": native_bearing, "native_bearing_suppressed": bearing_suppressed,
				"dynamic_support": hit.get("reaction_body") is RigidBody2D}, true)
		_wheel_rows[index] = row
	# Every contact samples the same pre-command chassis state.
	for index: int in range(support_impulses.size()):
		_impulse(_chassis, support_impulses[index], support_points[index])
		# The same contact point supplies equal and opposite linear/angular
		# momentum to an independent dynamic support (payload, bridge, crawler).
		var supporting_body: RigidBody2D = reaction_bodies[index]
		if is_instance_valid(supporting_body):
			_impulse(supporting_body, -support_impulses[index], support_points[index])
	_motor_torque = _desired_motor_torque(drive, brake, _belt_omega)
	var drag_torque: float = _belt_omega * float(definition.track_inertia) * 0.04
	_belt_omega += (_motor_torque - reaction_torque - drag_torque) / float(definition.track_inertia) * delta
	if not is_finite(_belt_omega):
		fault = "nonfinite virtual track state"
		_belt_omega = 0.0

func _physical_wheel_tick(drive: float, brake: bool, delta: float, material_probe: Callable) -> void:
	var chassis_pose: Transform2D = _pose(_chassis)
	var down: Vector2 = chassis_pose.y.normalized()
	var rest: float = clampf(float(definition.suspension_rest) + ride_offset, 1.0, float(definition.suspension_travel))
	var radius: float = float(definition.wheel_radius)
	var total_omega: float = 0.0
	var maximum: float = _assembly_mass() * float(definition.gravity) * 6.0 / float(_wheels.size())
	# One bounded drivetrain budget is redistributed by wheel speed error.
	# Obstructed wheels may use torque that freely rolling neighbours do not.
	var torque_requests := PackedFloat64Array()
	var requested_total: float = 0.0
	for wheel: RigidBody2D in _wheels:
		var request: float = _desired_motor_torque(drive, brake, _omega(wheel) - _omega(_chassis), _wheels.size(), true)
		torque_requests.append(request)
		requested_total += absf(request)
	var torque_budget: float = float(definition.drive_torque) * (1.8 if _kick_time > 0.0 else 1.0) * (1.6 if brake else 1.0)
	var torque_scale: float = minf(1.0, torque_budget / maxf(requested_total, 0.000001))
	var spring_impulses := PackedVector2Array()
	var mount_points := PackedVector2Array()
	var wheel_points := PackedVector2Array()
	for index: int in range(_wheels.size()):
		var wheel: RigidBody2D = _wheels[index]
		var pose: Transform2D = _pose(wheel)
		var mount: Vector2 = chassis_pose * _mounts[index]
		var extension: float = (pose.origin - mount).dot(down)
		var relative_velocity: float = (_velocity(wheel) - _point_velocity(_chassis, mount)).dot(down)
		var spring: float = float(definition.spring_stiffness) * (rest - extension)
		var damping: float = -float(definition.spring_damping) * (3.0 if _brace else 1.0) * relative_velocity
		var spring_force: float = clampf(spring + damping, -maximum, maximum)
		spring_impulses.append(down * spring_force * delta)
		wheel_points.append(pose.origin)
		mount_points.append(mount)
		var relative_omega: float = _omega(wheel) - _omega(_chassis)
		var torque: float = torque_requests[index] * torque_scale
		_motor_torque += torque
		total_omega += relative_omega
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(wheel.get_rid())
		var contacts: int = direct.get_contact_count() if direct != null else 0
		var point: Vector2 = pose.origin + Vector2.DOWN * radius
		var hit: Dictionary = _contact(pose.origin, point + Vector2.DOWN * 2.0, material_probe)
		var normal: Vector2 = Vector2(hit.get("normal", Vector2.UP))
		var tangent := Vector2(-normal.y, normal.x)
		if not hit.is_empty():
			wheel.physics_material_override.friction = clampf(float(hit.friction) * float(definition.traction), 0.01, 1.0)
		var speed: float = _point_velocity(_chassis, point).dot(tangent)
		var belt_speed: float = relative_omega * radius
		var load: float = maxf(0.0, spring_force)
		_wheel_rows[index] = {"mount": mount, "center": pose.origin, "point": point,
			"normal": normal, "contact": contacts > 0, "solver_contact_count": contacts,
			"normal_load": load, "spring_force": spring, "damping_force": damping,
			"compression": maxf(0.0, rest - extension), "extension": extension,
			"traction_force": 0.0, "traction_measured": false, "motor_torque": torque,
			"slip_ratio": (belt_speed - speed) / maxf(1.0, maxf(absf(belt_speed), absf(speed))),
			"material_id": int(hit.get("material_id", -1)), "displaceable": bool(hit.get("displaceable", false)),
			"pressure_estimate": load / maxf(1.0, radius * 2.0), "source": "physical_wheel"}
	# Apply only after all suspension and motor commands have been measured.
	for index: int in range(_wheels.size()):
		_impulse(_wheels[index], spring_impulses[index], wheel_points[index])
		_impulse(_chassis, -spring_impulses[index], mount_points[index])
		var torque: float = torque_requests[index] * torque_scale
		PhysicsServer2D.body_apply_torque_impulse(_wheels[index].get_rid(), torque * delta)
		PhysicsServer2D.body_apply_torque_impulse(_chassis.get_rid(), -torque * delta)
	_belt_omega = total_omega / float(_wheels.size())

func _assembly_mass() -> float:
	var total: float = 0.0
	for body: RigidBody2D in assembly_bodies(): total += body.mass
	return total

func assembly_center_of_mass() -> Vector2:
	# Include real tools, native cargo mass and mechanically attached payloads.
	# The older center_of_mass field remains the chassis-only measurement.
	var weighted := Vector2.ZERO
	var total: float = 0.0
	for body: RigidBody2D in assembly_bodies():
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		var local_com: Vector2 = direct.center_of_mass_local if direct != null else body.center_of_mass
		weighted += (_pose(body) * local_com) * body.mass
		total += body.mass
	return weighted / total if total > 0.0 else Vector2.ZERO

func _locomotion_mass() -> float:
	# A hinged vehicle overrides assembly_bodies() to expose both sections.
	# Its front controller must not count the separately supported rear mass
	# again. Payloads attached to this section remain actual local load.
	var total: float = 0.0
	for body: RigidBody2D in _bodies:
		if is_instance_valid(body) and body not in _released: total += body.mass
	for body: RigidBody2D in _equipment_bodies:
		if is_instance_valid(body) and (body not in _bodies or body in _released): total += body.mass
	return total

func set_visual_belt(enabled: bool) -> void:
	_wrap_belt = enabled
	_visual_travel.clear()
	queue_redraw()

func wheel_contacts() -> Array[Dictionary]:
	return _wheel_rows.duplicate(true)

func refresh_observation() -> Dictionary:
	if not configured: return {}
	var pose: Transform2D = _pose(_chassis)
	var velocity: Vector2 = _velocity(_chassis)
	var contacts: int = 0
	var slip: float = 0.0
	var load: float = 0.0
	for row: Dictionary in _wheel_rows:
		if bool(row.get("contact", false)):
			contacts += 1
			slip += absf(float(row.get("slip_ratio", 0.0)))
			load += float(row.get("normal_load", 0.0))
	_observation = {
		"schema_version": 1, "vehicle_id": str(definition.id), "architecture": str(definition.track_architecture),
		"tick": _completed_tick, "submitted_step": _tick, "position": pose.origin, "rotation": pose.get_rotation(),
		"linear_velocity": velocity, "angular_velocity": _omega(_chassis),
		"transport_velocity": _transport_velocity, "travel_speed": _transport_velocity.dot(pose.x),
		"native_contact_queries": _native_queries, "surface_frame_samples": _surface_frame_samples,
		"surface_height_samples": _surface_height_samples, "native_contact_query_limit": (_raycast_track.probe_limit() if _raycast_track != null else _mounts.size()) * 5,
		"acceleration_estimate": _acceleration, "mass": _assembly_mass(),
		"chassis_mass": _chassis.mass, "center_of_mass": pose * _chassis.center_of_mass,
		"assembly_center_of_mass": assembly_center_of_mass(),
		"chassis_inertia": _chassis.inertia, "ballast_mass": ballast_mass, "trim": trim,
		"initial_ballast_mass": float(definition.get("initial_ballast_mass", 0.0)),
		"ride_offset": ride_offset, "brake_latched": brake_latched, "effective_gravity_multiplier": effective_gravity_multiplier,
		"manoeuvre": _manoeuvre if _raycast_track != null else "legacy_loading", "ballast_refused": _ballast_refused,
		"effective_weight": _assembly_mass() * float(definition.gravity) * effective_gravity_multiplier,
		"motor_torque": _motor_torque, "kick_active": _kick_time > 0.0, "track_speed": _belt_omega * float(definition.wheel_radius),
		"chassis_speed": velocity.dot(pose.x), "slip_ratio": slip / float(maxi(1, contacts)),
		"terrain_assist_active": _terrain_assist_active, "terrain_assist_scale": _terrain_assist_scale,
		"approach_run": approach_run(),
		"traction_control": traction_control(),
		"contact_count": contacts, "normal_load_estimate": load, "traction_force_model": _applied_traction,
		# Reconstructed poses do not fabricate a controller contact sample.
		# This describes the last completed turn, not a fresh paused-world ray.
		"contact_observation_valid": _completed_tick > 0 and _completed_tick == _tick,
		"body_count": _physical_body_count(), "joint_count": _joints.size() + (_linked_track.joint_count() if _linked_track != null else 0),
		"track_lab": _linked_track.observation() if _linked_track != null else (_raycast_track.diagnostics() if _raycast_track != null else {}),
		"ray_queries": _ray_queries, "mechanics_usec": _last_step_usec,
		"wheels": _wheel_rows.duplicate(true), "fault": fault,
		"water": _water_observation.duplicate(true),
		"units": "cell, second, game-mass; pressure is force per 2D contact length, not Pa",
		"measurement_notes": "spring/traction/load/pressure are model outputs; RID poses/velocities measured; physical-wheel traction impulse unavailable",
	}
	queue_redraw()
	return _observation.duplicate(true)

func complete_step() -> Dictionary:
	# Sole observation-history boundary, called AFTER the actual Rapier step.
	# UI and before-step reads cannot consume acceleration or fabricate ticks.
	if not configured: return {}
	if _completed_tick != _tick:
		var velocity: Vector2 = _velocity(_chassis)
		var position: Vector2 = _pose(_chassis).origin
		_transport_velocity = (position - _previous_position) / _last_delta
		_previous_position = position
		_acceleration = (velocity - _previous_velocity) / _last_delta
		_previous_velocity = velocity
		_completed_tick = _tick
		var observed: Dictionary = refresh_observation()
		_history.append({"tick": _completed_tick, "speed": velocity.length(),
			"slip": observed.slip_ratio, "load": observed.normal_load_estimate,
			"torque": _motor_torque, "mechanics_usec": _last_step_usec})
		if _history.size() > MAX_HISTORY: _history.pop_front()
	return refresh_observation()

func observation() -> Dictionary:
	return _observation.duplicate(true)

func history() -> Array[Dictionary]:
	return _history.duplicate(true)

func clear_actions() -> void:
	_terrain_assist_active = false
	_terrain_assist_scale = 1.0
	_water_observation["thrust_force"] = 0.0
	_water_observation["control_active"] = false
	_last_input.clear()
	_kick_time = 0.0
	_kick_cooldown = 0.0
	_unweight_time = 0.0
	_unweight_cooldown = 0.0
	_suspension_input_offset = 0.0
	_suspension_input_pitch = 0.0
	_manoeuvre = "neutral"
	_ballast_refused = false
	_brace = false
	if configured:
		_apply_loading(1.0)
		_chassis.angular_damp = 0.25

func release_ballast() -> bool:
	if not configured or ballast_mass <= 0.001 or _released.size() >= MAX_RELEASED_PAYLOADS: return false
	var pose: Transform2D = _pose(_chassis)
	var amount: float = ballast_mass
	var released_at: Vector2 = pose * _ballast_point()
	var payload_velocity: Vector2 = _point_velocity(_chassis, released_at)
	var old_com: Vector2 = pose * _chassis.center_of_mass
	var omega: float = _omega(_chassis)
	var velocity: Vector2 = _velocity(_chassis)
	ballast_mass = 0.0
	_set_mass_properties()
	var com_delta: Vector2 = pose * _chassis.center_of_mass - old_com
	var retained_velocity: Vector2 = velocity + Vector2(-com_delta.y, com_delta.x) * omega
	var payload := _make_body(Vector2(4, 4), amount, released_at, false)
	payload.name = "ReleasedBallast%d" % _released.size()
	_released.append(payload)
	_rebuild_exclusions()
	# Mass-split initialization: both COMs retain the old rigid-motion point
	# velocities. This preserves momentum; it is never a propulsion action.
	PhysicsServer2D.body_set_state(payload.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(pose.get_rotation(), released_at))
	PhysicsServer2D.body_set_state(payload.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, payload_velocity)
	PhysicsServer2D.body_set_state(payload.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, omega)
	PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, retained_velocity)
	topology_changed.emit()
	return true

func capture_state() -> Dictionary:
	var parts: Array = []
	for index: int in range(_bodies.size()):
		var body: RigidBody2D = _bodies[index]
		var pose: Transform2D = _pose(body)
		var velocity: Vector2 = _velocity(body)
		parts.append({"state": [pose.origin.x, pose.origin.y, pose.get_rotation(), velocity.x, velocity.y, _omega(body)],
			"size": [_sizes[index].x, _sizes[index].y], "mass": body.mass, "released": body in _released})
	var result: Dictionary = {"schema_version": 1, "definition": Definitions.portable(definition),
		"ballast_mass": ballast_mass, "trim": trim, "ride_offset": ride_offset, "brake_latched": brake_latched,
		"belt_omega": _belt_omega, "parts": parts}
	if _raycast_track != null: result["raycast_actuation"] = _raycast_track.capture_actuation_state()
	# Written only when it differs from the authored default: unchanged saves keep their bytes.
	if not is_equal_approx(_approach_run, float(definition.get("approach_run", 0.0))): result["approach_run"] = _approach_run
	if not is_equal_approx(_traction_control, float(definition.get("traction_control", 0.0))): result["traction_control"] = _traction_control
	return result

func can_restore_state(value: Dictionary) -> bool:
	if not configured or value.get("schema_version") != 1 or not value.get("parts") is Array: return false
	if not value.get("definition") is Dictionary or Definitions.from_portable(value.definition) != definition: return false
	if value.has("raycast_actuation") and (_raycast_track == null or not _raycast_track.can_restore_actuation_state(value.raycast_actuation)): return false
	if value.has("brake_latched") and not value.brake_latched is bool: return false
	if value.has("approach_run") and (typeof(value.approach_run) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value.approach_run)) \
		or float(value.approach_run) < 0.0 or float(value.approach_run) > 1.0 or str(definition.get("track_architecture","")) != "raycast_virtual"): return false
	if value.has("traction_control") and (typeof(value.traction_control) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value.traction_control)) \
		or float(value.traction_control) < 0.0 or float(value.traction_control) > 1.0 or str(definition.get("track_architecture","")) != "raycast_virtual"): return false
	var parts: Array = value.parts
	var fixed_parts: int = _bodies.size() - _released.size()
	# In-place restoration cannot remove live owned payloads; the runtime
	# reconstructs a fresh candidate when topology shrinks. The total payload
	# population, rather than just this call's appended bodies, remains bounded.
	if parts.size() < _bodies.size() or parts.size() > fixed_parts + MAX_RELEASED_PAYLOADS: return false
	for key: String in ["ballast_mass", "trim", "ride_offset", "belt_omega"]:
		if typeof(value.get(key)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value[key])): return false
	if float(value.ballast_mass) < 0.0 or float(value.ballast_mass) > float(definition.ballast_capacity) or absf(float(value.trim)) > 1.0 or float(value.ride_offset) < -3.0 or float(value.ride_offset) > 4.0 or absf(float(value.belt_omega)) > 10000.0: return false
	for index: int in range(parts.size()):
		var row: Variant = parts[index]
		if not row is Dictionary or not row.get("state") is Array or row.state.size() != 6 or not row.get("size") is Array or row["size"].size() != 2: return false
		for number: Variant in row.state:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)) or absf(float(number)) > 1000000.0: return false
		for number: Variant in row["size"]:
			if typeof(number) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(number)): return false
		if typeof(row.get("mass")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(row.mass)) or float(row.mass) <= 0.0: return false
		if not row.get("released") is bool or bool(row.released) != (index >= fixed_parts): return false
		if index < fixed_parts:
			var expected_mass: float = float(definition.chassis_mass) + float(value.ballast_mass) if index == 0 else _bodies[index].mass
			if not is_equal_approx(float(row.mass), expected_mass): return false
		elif float(row.mass) > float(definition.ballast_capacity):
			return false
		elif index < _bodies.size() and not is_equal_approx(float(row.mass), _bodies[index].mass):
			return false
		if index < _sizes.size():
			if Vector2(float(row["size"][0]), float(row["size"][1])) != _sizes[index]: return false
		elif not bool(row.get("released", false)) or Vector2(float(row["size"][0]), float(row["size"][1])) != Vector2(4, 4): return false
	if definition.has("initial_ballast_mass"):
		# The stock has exactly two legal custody states: fitted, or one whole
		# owned released body. Validate before any candidate body is changed.
		var stock: float = float(definition.initial_ballast_mass)
		if is_equal_approx(float(value.ballast_mass), stock):
			if parts.size() != fixed_parts: return false
		elif is_zero_approx(float(value.ballast_mass)) and stock > 0.0:
			if parts.size() != fixed_parts + 1 or not is_equal_approx(float(parts[-1].mass), stock): return false
		else:
			return false
	return true

func restore_state(value: Dictionary) -> bool:
	if not can_restore_state(value): return false
	var parts: Array = value.parts
	ballast_mass = float(value.ballast_mass)
	trim = float(value.trim)
	ride_offset = float(value.ride_offset)
	brake_latched = bool(value.get("brake_latched", false))
	_approach_run = float(value.get("approach_run", definition.get("approach_run", 0.0))) if str(definition.get("track_architecture","")) == "raycast_virtual" else 0.0
	_traction_control = float(value.get("traction_control", definition.get("traction_control", 0.0))) if str(definition.get("track_architecture","")) == "raycast_virtual" else 0.0
	_belt_omega = float(value.belt_omega)
	_set_mass_properties()
	for index: int in range(parts.size()):
		var row: Dictionary = parts[index]
		if index >= _bodies.size():
			var released_body := _make_body(Vector2(4, 4), float(row.mass), Vector2(float(row.state[0]), float(row.state[1])), false)
			_released.append(released_body)
			_rebuild_exclusions()
		var body: RigidBody2D = _bodies[index]
		# A saved moving body cannot retain a newly constructed sleep flag when
		# the cumulative bridge reacquires its space without a physical step.
		if float(row.state[3])!=0.0 or float(row.state[4])!=0.0 or float(row.state[5])!=0.0:
			PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(float(row.state[2]), Vector2(float(row.state[0]), float(row.state[1]))))
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(float(row.state[3]), float(row.state[4])))
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, float(row.state[5]))
	clear_actions()
	if _raycast_track != null:
		_configure_raycast_track()
		if value.has("raycast_actuation") and not _raycast_track.restore_actuation_state(value.raycast_actuation): return false
	_tick = 0
	_completed_tick = 0
	_previous_velocity = _velocity(_chassis)
	_previous_position = _pose(_chassis).origin
	_transport_velocity = Vector2.ZERO
	_acceleration = Vector2.ZERO
	_history.clear()
	refresh_observation()
	return true

func export_state() -> Dictionary:
	return capture_state()

func shutdown() -> void:
	clear_actions()
	register_equipment_bodies([])
	if _raycast_track != null:
		_raycast_track.shutdown()
		_raycast_track = null
	_raycast_rows.clear()
	_raycast_terrain_rows.clear()
	if _linked_track != null:
		_linked_track.shutdown()
		_linked_track = null
	for joint: Joint2D in _joints:
		if is_instance_valid(joint): joint.free()
	_joints.clear()
	for body: RigidBody2D in _bodies:
		if is_instance_valid(body): body.free()
	_bodies.clear()
	_wheels.clear()
	_released.clear()
	_equipment_bodies.clear()
	_equipment_gravity.clear()
	_sizes.clear()
	_mounts.clear()
	_exclusions.clear()
	_wheel_rows.clear()
	_history.clear()
	_observation.clear()
	_chassis = null
	configured = false

func _draw() -> void:
	if not configured or not is_instance_valid(_chassis): return
	var local_from_world: Transform2D = global_transform.affine_inverse()
	var pose: Transform2D = _pose(_chassis)
	var tint: Color = definition.get("tint", Color(0.4, 0.78, 0.67))
	var size: Vector2 = definition.chassis_size
	draw_set_transform_matrix(local_from_world * pose)
	if _chassis_bevel() > 0.0:
		draw_colored_polygon(_chassis_outline(size + Vector2.ONE * 2.0, _chassis_bevel()), Color(0.07, 0.09, 0.11))
		draw_colored_polygon(_chassis_outline(size, _chassis_bevel()), tint)
	else:
		draw_rect(Rect2(-size * 0.5 - Vector2.ONE, size + Vector2.ONE * 2.0), Color(0.07, 0.09, 0.11))
		draw_rect(Rect2(-size * 0.5, size), tint)
	draw_rect(Rect2(Vector2(-size.x * 0.20, -size.y * 0.5 - 5.0), Vector2(size.x * 0.30, 5.0)), tint.darkened(0.25))
	draw_rect(Rect2(Vector2(-size.x * 0.15, -size.y * 0.5 - 4.0), Vector2(size.x * 0.12, 3.0)), Color(0.44, 0.85, 0.95))
	draw_rect(Rect2(Vector2(size.x * 0.5 - 3.0, -2.0), Vector2(3.0, 2.0)), Color(1.0, 0.90, 0.49))
	if definition.has("hydromechanics"):
		var propulsor: Vector2 = water_propulsor_mount()
		draw_rect(Rect2(propulsor - Vector2(1.5, 1.0), Vector2(3, 2)), Color(0.25, 0.75, 0.91))
		var thrust: float = float(_water_observation.get("thrust_force", 0.0))
		if absf(thrust) > 1.0:
			draw_line(propulsor, propulsor - Vector2(signf(thrust) * minf(12.0, absf(thrust) * 0.04), 0.0), Color(0.45, 0.87, 0.98), 1.0)
	if ballast_mass > 0.001:
		draw_rect(Rect2(_ballast_point() - Vector2(2, 2), Vector2(4, 4)), Color(0.32, 0.34, 0.42))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var radius: float = float(definition.wheel_radius)
	var centers := PackedVector2Array()
	for index: int in range(_mounts.size()):
		var row: Dictionary = _wheel_rows[index]
		var fallback: Vector2 = pose * (_mounts[index] + Vector2.DOWN * float(definition.suspension_rest))
		if _wrap_belt and _raycast_track != null:
			# Wheels stay on their struts in the completed chassis frame. A
			# change in the terrain normal must not move an axle sideways.
			var stroke := _visual_travel[index] if index < _visual_travel.size() else float(definition.suspension_rest)
			centers.append(local_from_world * (pose * (_mounts[index] + Vector2.DOWN * stroke)))
		else:
			centers.append(local_from_world * Vector2(row.get("center", fallback)))
	if centers.size()>1 and _raycast_track!=null:
		var forward: Vector2=((local_from_world*(pose.origin+pose.x))-(local_from_world*pose.origin)).normalized()
		if _wrap_belt:
			var mounts_local := PackedVector2Array()
			for mount: Vector2 in _mounts:
				mounts_local.append(local_from_world * (pose * mount))
			VirtualTreads.draw_wrap(self, centers, mounts_local, forward, radius, tint, _tread_phase)
			radius = minf(radius - 1.55, _mounts[0].distance_to(_mounts[1]) * 0.45)
		else:
			var belt: PackedVector2Array=VirtualTreads.outline(centers,forward,radius+1.0)
			if belt.size()>1:
				draw_polyline(belt,Color(0.12,0.15,0.17),3.0,false)
				for mark: Vector4 in VirtualTreads.marks(belt,_tread_phase):
					draw_line(Vector2(mark.x,mark.y),Vector2(mark.z,mark.w),Color(0.39,0.43,0.45),0.8,false)
	elif centers.size() > 1 and _linked_track == null:
		var outline := PackedVector2Array()
		for center: Vector2 in centers:
			outline.append(center + Vector2.UP * (radius + 1.0))
		for index: int in range(centers.size() - 1, -1, -1):
			outline.append(centers[index] + Vector2.DOWN * (radius + 1.0))
		outline.append(outline[0])
		draw_polyline(outline, Color(0.12, 0.15, 0.17), 3.0, false)
	for index: int in range(centers.size()):
		var center: Vector2 = centers[index]
		var row: Dictionary = _wheel_rows[index]
		draw_circle(center, radius, Color(0.15, 0.19, 0.22))
		draw_arc(center, radius - 0.5, 0.0, TAU, 12, tint.darkened(0.4), 1.0)
		var angle: float = _pose(_wheels[index]).get_rotation() if index < _wheels.size() else _belt_phase
		draw_line(center - Vector2.RIGHT.rotated(angle) * (radius - 1.0), center + Vector2.RIGHT.rotated(angle) * (radius - 1.0), tint, 1.0)
		if _wrap_belt and _raycast_track != null:
			draw_circle(center, 1.2, tint.lightened(0.22))
		if show_overlay:
			draw_line(local_from_world * (pose * _mounts[index]), center, Color(0.35, 0.80, 0.93), 1.0)
			if bool(row.get("contact", false)):
				var point: Vector2 = local_from_world * Vector2(row.point)
				draw_circle(point, 1.3, Color(0.96, 0.84, 0.26))
				draw_line(point, point + Vector2(row.normal) * minf(18.0, float(row.normal_load) * 0.025), Color(0.45, 0.95, 0.58), 1.0)
	# TRACKED-GROUND-003: loaded approach/departure runs, orange, scaled by load.
	if show_overlay and _raycast_track != null and approach_run() > 0.0:
		for row: Dictionary in _raycast_track.approach_rows():
			if not bool(row.get("contact", false)) or str(row.get("track_side","")) != "left": continue
			var hit: Vector2 = local_from_world * Vector2(row.position)
			draw_circle(hit, 1.5, Color(1.0, 0.55, 0.15))
			draw_line(hit, hit + Vector2(row.normal) * minf(18.0, float(row.normal_load) * 0.05), Color(1.0, 0.55, 0.15), 1.2)
			draw_line(hit, hit + Vector2(row.tangent) * clampf(float(row.traction_applied) * 0.05, -10.0, 10.0), Color(1.0, 0.85, 0.3), 1.0)
	if show_overlay and _observation.has("assembly_center_of_mass"):
		var com: Vector2 = local_from_world * Vector2(_observation.assembly_center_of_mass)
		draw_circle(com, 1.4, Color(0.3,0.9,1.0))
		draw_line(com-Vector2(3,0), com+Vector2(3,0), Color(0.3,0.9,1.0), 0.8)
		draw_line(com-Vector2(0,3), com+Vector2(0,3), Color(0.3,0.9,1.0), 0.8)
	if _linked_track != null:
		for link: RigidBody2D in _linked_track.links():
			var index: int = _bodies.find(link)
			if index >= 0:
				draw_set_transform_matrix(local_from_world * _pose(link))
				draw_rect(Rect2(-_sizes[index] * 0.5, _sizes[index]), Color(0.27, 0.30, 0.33))
				draw_line(Vector2(-_sizes[index].x * 0.35, 0), Vector2(_sizes[index].x * 0.35, 0), tint.darkened(0.2), 0.7)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for body: RigidBody2D in _released:
		if is_instance_valid(body):
			draw_set_transform_matrix(local_from_world * _pose(body))
			draw_rect(Rect2(Vector2(-2, -2), Vector2(4, 4)), Color(0.43, 0.45, 0.53))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func hydromechanics_profile() -> Dictionary:
	return Dictionary(definition.get("hydromechanics", {})).duplicate(true)

func water_propulsor_mount() -> Vector2:
	var setting: Dictionary = definition.get("water_propulsor", {})
	return Vector2(float(setting.get("local_x", 0.0)), float(setting.get("local_y", 0.0)))

func apply_water_drive(input: Dictionary, delta: float, receipt: Dictionary) -> bool:
	# Called only after the accepted native response and before the same Rapier
	# step. The native probe measures actual Water outside the masked hull.
	_water_observation["thrust_force"] = 0.0
	_water_observation["control_active"] = false
	if not configured or not definition.has("hydromechanics"): return false
	if not is_finite(delta) or delta <= 0.0 or delta > MAX_DELTA: return false
	if not bool(receipt.get("accepted", false)) or typeof(receipt.get("sample")) != TYPE_INT or typeof(receipt.get("session")) != TYPE_INT: return false
	var key: String = "%d:%d" % [int(receipt.session), int(receipt.sample)]
	if key == _last_water_sample_key: return false
	var wet_value: Variant = receipt.get("propulsor_wetness")
	var flow: Variant = receipt.get("mean_flow")
	if typeof(wet_value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(wet_value)) or float(wet_value) < 0.0 or float(wet_value) > 1.0: return false
	if not flow is Vector2 or not flow.is_finite(): return false
	_last_water_sample_key = key
	var wet: float = float(wet_value)
	var setting: Dictionary = definition.water_propulsor
	var drive: float = _finite_axis(input.get("drive", 0.0))
	var brake: bool = brake_latched or bool(input.get("brake", false))
	var pose: Transform2D = _pose(_chassis)
	var axis: Vector2 = pose.x.normalized()
	var relative_speed: float = (_velocity(_chassis) - Vector2(flow)).dot(axis)
	var thrust: float = 0.0
	if wet > 0.0 and (absf(drive) > 0.001 or brake):
		var target: float = 0.0 if brake else drive * float(setting.target_speed)
		thrust = clampf((target - relative_speed) * float(setting.gain), -float(setting.maximum_force), float(setting.maximum_force)) * wet
	var point: Vector2 = pose * water_propulsor_mount()
	_impulse(_chassis, axis * thrust * delta, point)
	_water_observation = receipt.duplicate(true)
	_water_observation.merge({"enabled": true, "control_active": absf(thrust) > 0.000001,
		"thrust_force": thrust, "thrust_impulse": axis * thrust * delta,
		"propulsor_world": point, "relative_speed": relative_speed,
		"reaction_semantics": "modeled water reaction; no conserved fluid momentum field is authored"}, true)
	return true
