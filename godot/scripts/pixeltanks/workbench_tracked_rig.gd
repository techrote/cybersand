extends "res://scripts/physical_actor_rig.gd"

# The existing sampled drive owns its one chassis. Workbench borrows it just as
# it borrows other rig parts. Only the shared bridge advances the physics space.
const Tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
var _vehicle: Vehicle
var _rollers := PackedVector2Array()
var _tracks := {}

func configure(definition: Dictionary, origin: Vector2, slot: int = 0, incarnation: int = 1,
		review_fleet_index: int = -1, review_options: Dictionary = {},
		workbench_physical: bool = false, starting_angle: float = 0.0) -> Error:
	if configured: return ERR_ALREADY_IN_USE
	if not workbench_physical or not is_inside_tree() or review_fleet_index != -1 \
			or not origin.is_finite() or not is_finite(starting_angle) or slot < 0 \
			or slot >= SandboxCapacity.MAX_ACTORS or incarnation < 1 \
			or not valid_review_options(review_options) or definition != Tracked.definition():
		return ERR_INVALID_PARAMETER
	_definition = definition.duplicate(true)
	_profile = _definition.profile
	_part_defs = _definition.parts
	rig_id = StringName(Tracked.ID)
	actor_slot = slot
	epoch = incarnation
	_gravity = float(_profile.gravity)
	_vehicle = Vehicle.new()
	_vehicle.visible = false
	add_child(_vehicle)
	var error := _vehicle.configure(_definition.vehicle, origin, get_world_2d().space)
	if error != OK:
		fault = _vehicle.fault
		close()
		return error
	var body := _vehicle.chassis_body()
	body.rotation = starting_angle
	var scale_mass := float(review_options.get("mass_multiplier", 1.0))
	body.mass *= scale_mass
	body.inertia *= scale_mass * float(review_options.get("inertia_multiplier", 1.0))
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	_parts.append(body)
	_sizes.append(_part_defs[0].size)
	_inertias.append(body.inertia)
	_exclusions.append(body.get_rid())
	_total_mass = body.mass
	_assembly_inertia = body.inertia
	_transforms.resize(1)
	_velocities.resize(1)
	_angular_velocities.resize(1)
	_tracks = _vehicle.refresh_observation()
	for mount: Vector2 in _vehicle._mounts:
		_rollers.append(mount + Vector2.DOWN * float(_definition.vehicle.suspension_travel))
	configured = true
	fault = ""
	refresh_observation()
	return OK

func advance(action: Dictionary, delta: float, allowed: bool = true) -> void:
	if not configured or not fault.is_empty(): return
	if not is_finite(delta) or delta <= 0.0 or delta > Vehicle.MAX_DELTA:
		cancel()
		return
	_refresh_states()
	if not fault.is_empty(): return
	_action = action.duplicate(true) if allowed else {}
	var move: Vector2 = _action.get("move", Vector2.ZERO)
	var braking := move.y > 0.0
	# Keep passive suspension and freewheeling alive after a lease expires.
	_vehicle.advance({"drive":0.0 if braking else move.x, "brake":braking}, delta)
	if not _vehicle.fault.is_empty():
		fault = _vehicle.fault
		cancel()
		return
	# Only tangential contact transmits drive. A spinning belt in the air
	# and ordinary suspension support must never count as authored thrust.
	_last_impulse = Vector2.ZERO
	_last_torque_impulse = 0.0
	var local := _transforms[0].affine_inverse()
	var wheels := _vehicle.wheel_contacts()
	for i: int in wheels.size():
		var row: Dictionary = wheels[i]
		_rollers[i] = local * Vector2(row.center)
		if not braking and is_zero_approx(move.x): continue
		var tangent := Vector2(-row.normal.y, row.normal.x)
		if tangent.dot(_transforms[0].x) < 0.0: tangent = -tangent
		var transmitted := tangent * float(row.traction_force) * delta
		_last_impulse += transmitted
		_last_torque_impulse += (Vector2(row.point) - _transforms[0].origin).cross(transmitted)
	_tick += 1

func complete_step() -> void:
	if configured and fault.is_empty(): _tracks = _vehicle.complete_step()

func _publish_observation() -> void:
	super._publish_observation()
	_observation["pixeltanks"] = _tracks
	_observation["ray_queries"] += int(_tracks.get("ray_queries",0))
	for row: Dictionary in _tracks.get("wheels",[]):
		if row.get("contact",false):
			_observation.grounded = true
			_observation.contact_normal = row.normal
			break

# Local suspension samples follow the same receipt-approved chassis pose as
# the other Workbench overlays. No wheel owns a body, native mask or pick ID.
func decorate_chassis(part: Dictionary) -> void:
	part["markings"] = Tracked.ID
	part["rollers"] = _rollers.duplicate()
	part["radius"] = float(_definition.vehicle.wheel_radius)
	part["phase"] = _vehicle._belt_phase

func cancel() -> void:
	super.cancel()
	if is_instance_valid(_vehicle): _vehicle.clear_actions()
	_last_impulse = Vector2.ZERO
	_last_torque_impulse = 0.0

func close() -> void:
	if is_instance_valid(_vehicle):
		_vehicle.shutdown()
		_vehicle.free()
		_vehicle = null
	_parts.clear()
	_rollers.clear()
	_tracks.clear()
	super.close()
