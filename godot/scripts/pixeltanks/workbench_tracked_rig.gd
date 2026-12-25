extends "res://scripts/physical_actor_rig.gd"

# Borrow the actual drive assembly. Vehicle owns each part and constraint,
# while the Workbench bridge owns the sole Rapier step and native World.
const Tracked = preload("res://scripts/pixeltanks/workbench_tracked_profile.gd")
const Vehicle = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
const Articulated = preload("res://scripts/pixeltanks/pixeltanks_articulated_vehicle.gd")
const TrackedEquipment = preload("res://scripts/pixeltanks/workbench_tracked_equipment.gd")

var material_probe: Callable = Callable()
var _vehicle: Vehicle
var _sections: Array[Vehicle] = []
var _equipment: TrackedEquipment
var _tune: Dictionary = {}
var _throttle: RefCounted = null
var _heat := 0.0 # 0 idle, 1 about to shove, 2 full power.
var _airborne := 0
var _latch_down := false

var _rollers: Array[PackedVector2Array] = []
var _tracks := {}
var _water_receipt := {}
var _virtual := false


func configure(definition: Dictionary, origin: Vector2, slot: int = 0, incarnation: int = 1,
		review_fleet_index: int = -1, review_options: Dictionary = {},
		workbench_physical: bool = false, starting_angle: float = 0.0) -> Error:
	if configured: return ERR_ALREADY_IN_USE
	var model := str(definition.get("id", ""))
	if not workbench_physical or not is_inside_tree() or review_fleet_index != -1 \
			or not origin.is_finite() or not is_finite(starting_angle) or slot < 0 \
			or slot >= SandboxCapacity.MAX_ACTORS or incarnation < 1 \
			or not valid_review_options(review_options) or not Tracked.has_model(model) \
			or definition != Tracked.definition(model):
		return ERR_INVALID_PARAMETER
	_definition = PowerTune.applied(definition) if review_options.has("tune") else definition.duplicate(true)
	_tune = _definition.vehicle.get("tune",{})
	_definition.vehicle.erase("tune")
	_throttle = PowerTune.Throttle.new(_tune.throttle) if not _tune.is_empty() else null
	_profile = _definition.profile
	_part_defs = _definition.parts
	rig_id = StringName(model)
	actor_slot = slot
	epoch = incarnation
	_gravity = float(_profile.gravity)
	_virtual = str(_definition.vehicle.track_architecture) == "raycast_virtual"
	var trial := _virtual and bool(review_options.get("track_trial", false))
	_vehicle = Articulated.new() if int(_definition.vehicle.section_count) == 2 else Vehicle.new()
	_vehicle._trial_enabled = trial
	_vehicle.visible = false
	add_child(_vehicle)
	var error := _vehicle.configure(_definition.vehicle, origin, get_world_2d().space)
	if error != OK:
		fault = _vehicle.fault
		close()
		return error
	_parts = _vehicle.bodies()
	_sections.append(_vehicle)
	if _vehicle is Articulated:
		var train := _vehicle as Articulated
		_sections.append(train._rear)
		var hinge: Dictionary = _definition.joints[0].duplicate()
		hinge.merge({"node":train._hinge, "anchor_a_local":train._front_anchor,
			"anchor_b_local":train._rear_anchor, "initial_relative_angle":0.0,
			"enabled":true, "target":0.0})
		_joints.append(hinge)
	if trial and (not _vehicle.set_approach_run(1.0) or not _vehicle.set_traction_control(1.0)):
		fault = "Virtual track trial refused."
		close()
		return ERR_INVALID_DATA
	for section: Vehicle in _sections:
		section._trial_enabled = trial
		section.set_visual_belt(_virtual)
		var rollers := PackedVector2Array()
		for mount: Vector2 in section._mounts:
			rollers.append(mount + Vector2.DOWN * float(section.definition.suspension_travel))
		_rollers.append(rollers)
	if review_options.has("support_friction"):
		if not _definition.get("tracked_equipment",{}).get("outriggers",false):
			close()
			return ERR_INVALID_DATA
		_definition.tracked_equipment.support_friction = float(review_options.support_friction)
	if _definition.has("tracked_equipment"):
		_equipment = TrackedEquipment.new()
		_equipment.visible = false
		add_child(_equipment)
		error = _equipment.configure(_vehicle, _definition, _parts, slot, incarnation)
		if error != OK or not _equipment.fault.is_empty():
			fault = _equipment.fault
			close()
			return ERR_INVALID_DATA if error == OK else error
		_joints.append_array(_equipment.joints())
	if not _register_assembly(origin, starting_angle, review_options):
		fault = "Tracked assembly does not match its Workbench definition."
		close()
		return ERR_INVALID_DATA
	_tracks = _vehicle.refresh_observation()
	configured = true
	fault = ""
	refresh_observation()
	return OK


func _register_assembly(origin: Vector2, angle: float, options: Dictionary) -> bool:
	if _parts.size() != _part_defs.size() or _joints.size() != _definition.joints.size(): return false
	var scale_mass := float(options.get("mass_multiplier", 1.0))
	var scale_inertia := scale_mass * float(options.get("inertia_multiplier", 1.0))
	for i: int in _parts.size():
		var body := _parts[i]
		var part: Dictionary = _part_defs[i]
		var offset: Vector2 = part.offset
		# Validate the author's actual unrotated assembly before orienting it
		# as a single unit. A mismatch cannot be repaired by moving a part.
		if not is_equal_approx(body.mass, float(part.mass)) \
				or not body.global_position.is_equal_approx(origin + offset) \
				or not is_equal_approx(body.global_rotation, float(part.get("angle", 0.0))):
			return false
		if i < _sections.size():
			if _vehicle.body_sizes()[i] != part.size: return false
		else:
			var collider := body.get_child(0) as CollisionShape2D
			if collider == null or not collider.shape is RectangleShape2D or collider.shape.size != part.size:
				return false
		if angle != 0.0:
			body.global_transform = Transform2D(angle + body.global_rotation, origin + offset.rotated(angle))
		if i < _sections.size():
			_sections[i]._previous_position = body.global_position
		body.mass *= scale_mass
		body.inertia *= scale_inertia
		PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
		_sizes.append(part.size)
		_exclusions.append(body.get_rid())
	refresh_mass_properties()
	_transforms.resize(_parts.size())
	_velocities.resize(_parts.size())
	_angular_velocities.resize(_parts.size())
	return true


# Re-read live mass once when a native equipment receipt changes the load.
func refresh_mass_properties() -> void:
	_total_mass = 0.0
	_assembly_inertia = 0.0
	_inertias.resize(_parts.size())
	for index: int in _parts.size():
		var body := _parts[index]
		_inertias[index] = body.inertia
		_total_mass += body.mass
		_assembly_inertia += body.inertia + body.mass * Vector2(_part_defs[index].offset).length_squared()


# The bridge calls this only for an accepted response. A delayed force must
# never be replayed with successive commands after the contact disappears.
func water_drive(receipt: Dictionary) -> void:
	if configured and _definition.has("hydromechanics") and receipt.get("accepted", false):
		_water_receipt = receipt.duplicate()


func advance(action: Dictionary, delta: float, allowed: bool = true) -> void:
	if not configured or not fault.is_empty(): return
	if not is_finite(delta) or delta <= 0.0 or delta > Vehicle.MAX_DELTA:
		cancel()
		return
	_refresh_states()
	if not fault.is_empty(): return
	_action = action.duplicate(true) if allowed else {}
	var move: Vector2 = _action.get("move", Vector2.ZERO)
	var latch := bool(_action.get("latch",false))
	if latch and not _latch_down: _vehicle.set_brake_latched(not _vehicle.brake_latched)
	_latch_down = latch
	var braking := move.y > 0.0 or _vehicle.brake_latched
	var controls := {"drive":0.0 if braking else move.x, "brake":braking}
	if _virtual:
		# No topology changes, ballast release or synthetic load creation.
		for key: String in ["ride", "brace", "unweight", "pump", "kick", "terrain_assist",
				"tool", "winch", "anchor", "outriggers", "reel"]:
			if _action.has(key): controls[key] = _action[key]
	if _throttle != null: _advance_tune(move.x,braking,controls,delta)
	if is_instance_valid(_equipment):
		_equipment.advance(_action, delta)
		if not _equipment.fault.is_empty():
			fault = _equipment.fault
			cancel()
			return
	# Passive suspension and freewheeling still work after a lease expires.
	_vehicle.advance(controls, delta, material_probe if _virtual else Callable())
	if not _vehicle.fault.is_empty():
		fault = _vehicle.fault
		cancel()
		return
	_last_impulse = Vector2.ZERO
	_last_torque_impulse = 0.0
	if _definition.has("hydromechanics"):
		if _vehicle.apply_water_drive(controls, delta, _water_receipt):
			var water: Dictionary = _vehicle._water_observation
			_last_impulse = water.thrust_impulse
			_last_torque_impulse = (Vector2(water.propulsor_world) - _transforms[0].origin).cross(_last_impulse)
		_water_receipt = {}
	# Only tangential contact transmits drive. A spinning belt in the air
	# and ordinary suspension support must never count as authored thrust.
	for i: int in _sections.size():
		var section := _sections[i]
		var local := _transforms[i].affine_inverse()
		var wheels: Array[Dictionary] = section._wheel_rows
		var rollers: PackedVector2Array = _rollers[i]
		for j: int in wheels.size():
			var row: Dictionary = wheels[j]
			rollers[j] = section._mounts[j] + Vector2.DOWN * section._visual_travel[j] \
				if _virtual else local * Vector2(row.center)
			if not braking and is_zero_approx(move.x): continue
			var tangent := Vector2(-row.normal.y, row.normal.x)
			if tangent.dot(_transforms[i].x) < 0.0: tangent = -tangent
			var transmitted := tangent * float(row.traction_force) * delta
			_last_impulse += transmitted
			_last_torque_impulse += (Vector2(row.point) - _transforms[0].origin).cross(transmitted)
	_tick += 1


# Power with consequences that always look the same: the throttle builds, the
# nose lifts, then the tracks let go. In the air the drive key pitches the nose
# up and the brake levels it. On its roof either drive key rolls it back over.
func _advance_tune(axis: float, braking: bool, controls: Dictionary, delta: float) -> void:
	var body := _parts[0]
	var pose := _transforms[0]
	var along := _velocities[0].dot(pose.x)
	var law: Dictionary = _throttle.step(0.0 if braking else axis,along,float(_definition.vehicle.target_speed),bool(controls.get("brace",false)),delta)
	controls["drive"] = law.drive
	if is_instance_valid(_equipment) and _equipment._gear != null: _equipment._gear.soft_line = true
	_vehicle.tune_slew = law.slew
	_vehicle.tune_brake = law.brake
	_heat = law.heat
	var touching := false
	for section: Vehicle in _sections:
		for row: Dictionary in section._wheel_rows: touching = touching or bool(row.get("contact",false))
	_airborne = 0 if touching else _airborne+1
	var tilt := wrapf(pose.get_rotation(),-PI,PI)
	var spin := _angular_velocities[0]
	var wanted := 0.0
	# Hard braking dips the nose and holds it there: it must stop the machine,
	# not throw it over. The limit follows the ground, so slopes keep their feel.
	if _airborne < 6:
		var normal := Vector2.ZERO
		for row: Dictionary in _vehicle._wheel_rows:
			if row.get("contact",false): normal += Vector2(row.normal)*maxf(float(row.normal_load),1.0)
		var ground := clampf(normal.angle()+PI*0.5,-0.9,0.9) if normal.length_squared() > 0.0 else 0.0
		var dip := wrapf(tilt-ground,-PI,PI)
		if (braking or law.brake > 0.5) and dip*signf(along) > 0.16:
			wanted = clampf(-(dip-0.16*signf(along))*22.0-spin*3.4,-3.0,3.0)*float(_tune.air)
		elif not braking and _heat < 1.0:
			# Below the shove the suspension carries the hull level with the
			# ground, so a careful load rides flat. The shove lets it go.
			wanted = clampf(-dip*7.0-spin*0.9,-1.0,1.0)*float(_tune.air)*(1.0-smoothstep(0.8,1.0,_heat))
		if wanted != 0.0: PhysicsServer2D.body_apply_torque_impulse(body.get_rid(),wanted*body.inertia*delta)
		return
	if absf(tilt) > 1.35 and _velocities[0].length() < 26.0:
		if absf(axis) > 0.05: wanted = clampf(-signf(tilt)*5.2-spin,-1.0,1.0)*float(_tune.righting)
	elif braking: wanted = clampf(-tilt*7.0-spin*1.6,-1.0,1.0)*float(_tune.air)*1.6
	elif absf(axis) > 0.05: wanted = -signf(axis)*float(_tune.air)*0.5 if spin*-signf(axis) < 3.4 else 0.0
	if wanted != 0.0: PhysicsServer2D.body_apply_torque_impulse(body.get_rid(),wanted*body.inertia*delta)
	# A hull lying on its roof needs a little room to turn on its corner.
	if absf(tilt) > 1.35 and absf(axis) > 0.05 and _airborne%40 == 8 and _velocities[0].length() < 8.0:
		PhysicsServer2D.body_apply_central_impulse(body.get_rid(),Vector2.UP*46.0*body.mass)


## The loose body on this machine's own winch line, for receipts and jobs.
func held_body() -> RigidBody2D:
	return _equipment.towed_body() if is_instance_valid(_equipment) else null


## What the power bar shows. Empty for a stock machine.
func power_state() -> Dictionary:
	return {"heat":_heat,"airborne":_airborne > 5} if _throttle != null else {}


func complete_step() -> void:
	if configured and fault.is_empty():
		_tracks = _vehicle.complete_step()


func _publish_observation() -> void:
	super._publish_observation()
	if is_instance_valid(_equipment):
		_tracks["equipment"] = _equipment.refresh_observation()
	_observation["pixeltanks"] = _tracks
	_observation["ray_queries"] += int(_tracks.get("ray_queries", 0))
	for row: Dictionary in _tracks.get("wheels", []):
		if row.get("contact", false):
			_observation.grounded = true
			_observation.contact_normal = row.normal
			break


# Each section follows its own receipt-approved body pose. Rollers own no
# additional body, native mask or pick ID.
func decorate_chassis(part: Dictionary, part_index: int = 0) -> void:
	if part_index < 0: return
	var equip: Dictionary = _tracks.get("equipment",{})
	if part_index >= _sections.size():
		if str(part.part_id)=="bucket": part["held_grains"] = int(equip.get("bucket_cells",0))
		return
	if part_index==0 and not equip.is_empty():
		var local := _transforms[0].affine_inverse()
		var line: Dictionary = equip.get("tether",{})
		if line.get("active",false): part["winch_line"] = [local*line.mount,line.point,line.tension]
		var legs := PackedVector2Array()
		for foot: Dictionary in equip.get("outriggers",[]):
			legs.append(local*foot.mount)
			legs.append(local*foot.foot_position)
		part["support_legs"] = legs
	var section := _sections[part_index]
	part["markings"] = Tracked.ID
	part["model"] = str(rig_id)
	part["rollers"] = _rollers[part_index].duplicate()
	part["mounts"] = section._mounts.duplicate()
	part["radius"] = float(section.definition.wheel_radius)
	part["phase"] = section._belt_phase
	part["tread_phase"] = section._tread_phase
	part["belt_rate"] = section._belt_omega
	part["bevel"] = section._chassis_bevel()
	part["trial"] = section._trial_enabled


func cancel() -> void:
	_water_receipt = {}
	if is_instance_valid(_equipment): _equipment.clear_actions()
	if is_instance_valid(_vehicle): _vehicle.clear_actions()
	_last_impulse = Vector2.ZERO
	_last_torque_impulse = 0.0
	super.cancel()


func close() -> void:
	# Children own their borrowed nodes. Do not free the same hinge or body
	# again in PhysicalActorRig.close().
	configured = false
	_joints.clear()
	_parts.clear()
	material_probe = Callable()
	if is_instance_valid(_equipment):
		_equipment.shutdown()
		_equipment.free()
		_equipment = null
	if is_instance_valid(_vehicle):
		_vehicle.shutdown()
		_vehicle.free()
		_vehicle = null
	_sections.clear()
	_rollers.clear()
	_tracks.clear()
	super.close()
