extends RefCounted

# One gyro and three two-link legs. The centre shin also carries the tool
# socket. Keeping this joint integral leaves all six links free to make contact.
const Settings = preload("res://scripts/cableworks_settings.gd")
const FEET := [2, 4, 6]
const COIL := 0.15
const KICK := 0.06
const BURN := 0.095
const TUCK := 0.27

static func definition(base: Dictionary) -> Dictionary:
	var data := base.duplicate(true)
	data.id = &"cw_trihex"
	data.name = "Trihex"
	data.description = "Seven-body tripod with a 10 × 8 rectangular hull under a hexagonal shell. Leap from two feet, catch one claw and vault."
	data.controls = "A/D stride · W leap or burst · S hold a foot · Space rope · X/Z reel · M tool"
	data.profile.merge({"movement":"tripod", "primary":"rope", "secondary":"rope_release",
		"auxiliary":"rope_release", "rope":true, "gyro":18.0, "gyro_kp":19.0,
		"damping":5.8, "play":0.025, "angular_drag":0.47}, true)
	data.parts[0].merge({"size":Vector2(10,8), "mass":2.0, "color":Color("35bfb5")}, true)
	for i in 3:
		var side := float(i - 1)
		var hip := Vector2(side * 3.9, 2.5)
		var thigh := Vector2(side * 3.9, 4.0)
		var shin := Vector2(-side * 1.6, 5.4)
		var knee := hip + thigh
		data.parts[1 + i * 2].merge({"offset":hip + thigh * 0.5, "size":Vector2(2.1, thigh.length()),
			"angle":Vector2.DOWN.angle_to(thigh), "mass":0.33, "color":Color("639397")}, true)
		data.parts[2 + i * 2].merge({"offset":knee + shin * 0.5, "size":Vector2(2.8, shin.length()),
			"angle":Vector2.DOWN.angle_to(shin), "mass":0.23, "friction":1.0, "bounce":0.0,
			"color":Color("f0af56")}, true)
		data.joints[i * 2].merge({"anchor":hip, "limits":Vector2(-1.24,1.24), "motor_speed":9.0}, true)
		data.joints[i * 2 + 1].merge({"anchor":knee, "limits":Vector2(-1.4,1.4), "motor_speed":11.0}, true)
	data.bounds = Rect2(-10,-4,20,17)
	data.body_size = data.bounds.size
	data.spawn_floor_clearance = 15.0
	data.mounts[0].held_part = 4
	return data

var _phase := "reach"
var _age := 0.0
var _reserve: float = Settings.settings("cw_trihex").reserve
var _wait := 0.0
var _capacity_known := false
var _was_up := false
var _was_down := false
var _seek := 0.0
var _direction := 0.0
var _thrust := 0.0
var _purchase := 0.0
var _scrabble := 0.0
var _feet := 0
var _struck := false
var _lip := -1
var _claw := -1
var _hold := Vector2.ZERO
var _normal := Vector2.ZERO
var _moving := false
var _body: RigidBody2D
var _local := Vector2.ZERO
var _face := Vector2.ZERO
var _toe := Vector2.ZERO
var _pull := Vector2.ZERO

func observation() -> Dictionary:
	return {"phase":_phase, "feet":_feet, "claw":_claw, "hold":_hold if _claw >= 0 else null,
		"thrust":_thrust, "reserve":_reserve, "grip_impulse":_pull, "moving":_moving,
		"struck":_struck, "lip":_lip, "scrabble":_scrabble}

func _release() -> void:
	_claw = -1
	_body = null
	_moving = false
	_pull = Vector2.ZERO

func cancel() -> void:
	_release()
	_phase = "reach"
	_age = 0.0
	_purchase = 0.0
	_scrabble = 0.0
	_thrust = 0.0
	_was_up = false
	_was_down = false
	_seek = 0.0
	_struck = false
	_lip = -1
	_feet = 0

func _begin(phase: String) -> void:
	_phase = phase
	_age = 0.0

# Read the last completed Rapier step. The main rig's support sensor has
# a tolerance for small gaps. Only actual contacts count as planted feet.
func _contacts(rig) -> int:
	var mask := 0
	_struck = false
	_lip = -1
	for part in 7:
		var state := PhysicsServer2D.body_get_direct_state(rig._parts[part].get_rid())
		if state == null: continue
		for hit in mini(state.get_contact_count(), rig.MAX_CONTACTS_PER_PART):
			if state.get_contact_collider(hit) in rig._exclusions: continue
			# Rapier reports predictive contacts as well. Only a real impulse
			# counts. The normal on the local body is already in space axes.
			if state.get_contact_impulse(hit).length_squared() < 0.000001: continue
			var normal := state.get_contact_local_normal(hit)
			if part in FEET and normal.y < -0.4: mask |= 1 << part
			if normal.y > 0.35 or absf(normal.x) > 0.7:
				_struck = true
				if part in FEET: _lip = part
	return mask

func _catch(rig) -> void:
	var aim: Vector2 = rig._aim
	var foot: int = 4 if absf(aim.x) < 0.25 else (2 if aim.x < 0.0 else 6)
	var pose: Transform2D = rig._transforms[foot]
	var hit: Dictionary = rig._ray(pose.origin, pose.origin + aim * 6.0)
	if hit.is_empty():
		hit = rig._ray(pose.origin, pose.origin + Vector2.DOWN * 4.5)
	if hit.is_empty() or not rig._holds(hit): return
	_claw = foot
	_hold = hit.position
	_normal = hit.normal
	_toe = pose.affine_inverse() * _hold
	_toe = _toe.clamp(-rig._sizes[foot] * 0.5, rig._sizes[foot] * 0.5)
	_moving = not rig._static_hit(hit)
	if _moving:
		_body = hit.collider
		var anchor: Transform2D = PhysicsServer2D.body_get_state(hit.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		_local = anchor.affine_inverse() * _hold
		_face = anchor.basis_xform_inv(_normal)

# The short compliant grip acts on one shin. It has its own local points
# and never writes the shared hook, line length or long-rope cooldown.
func _grip(rig, dt: float, gain: float) -> void:
	var velocity := Vector2.ZERO
	var arm := Vector2.ZERO
	if _moving:
		if not is_instance_valid(_body) or _body.freeze or _body.is_queued_for_deletion() \
				or not _body.is_inside_tree() or (_body.collision_layer & rig.TERRAIN_MASK) == 0 \
				or PhysicsServer2D.body_get_space(_body.get_rid()) != rig.get_world_2d().space:
			_release()
			return
		var rid := _body.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		_hold = pose * _local
		_normal = pose.basis_xform(_face)
		arm = _hold - pose.origin
		velocity = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		velocity += Vector2(-arm.y,arm.x) * float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var hit: Dictionary = rig._ray(_hold + _normal, _hold - _normal)
	if hit.is_empty() or (_moving and hit.get("collider") != _body) or (not _moving and not rig._static_hit(hit)) \
			or _hold.distance_to(hit.position) > 0.45:
		_release()
		return
	var foot: Transform2D = rig._transforms[_claw]
	var offset := foot.basis_xform(_toe)
	var error := _hold - foot.origin - offset
	if error.length() > 6.0:
		_release()
		return
	var slip: Vector2 = velocity - rig._velocities[_claw] - Vector2(-offset.y,offset.x) * rig._angular_velocities[_claw]
	var impulse: Vector2 = (error * 620.0 + slip * 19.0).limit_length(1300.0 * gain) * dt
	_pull = rig._apply_part_impulse(_claw,impulse,offset)
	rig._last_impulse += _pull
	if _moving: PhysicsServer2D.body_apply_impulse(_body.get_rid(),-_pull,arm)

func advance(rig, action: Dictionary, dt: float, effort: float) -> void:
	var tuning := Settings.resolve("cw_trihex",action)
	var move: Vector2 = action.get("move",Vector2.ZERO)
	var up := move.y < -0.3
	var down := move.y > 0.3
	var pressed := up and not _was_up
	_age += dt
	_wait = maxf(0.0,_wait - dt)
	_scrabble = maxf(0.0,_scrabble - dt)
	_thrust = 0.0
	var planted := _contacts(rig)
	_feet = 0
	for foot in FEET:
		if planted & (1 << foot): _feet += 1
	var grounded: bool = _feet >= 2 and rig._velocities[0].y > -10.0
	if grounded and _phase not in ["kick","burst"]:
		_purchase = 0.085
	else:
		_purchase = maxf(0.0,_purchase - dt)
	if _struck and rig._sensors.ceiling_distance < 18.0:
		_scrabble = 0.22
	if not _capacity_known:
		_reserve = tuning.reserve
		_capacity_known = true
	_reserve = minf(_reserve,tuning.reserve)
	if grounded and _wait == 0.0: _reserve = minf(tuning.reserve,_reserve + dt * float(tuning.recharge))
	if down and not _was_down: _seek = 0.18
	if down and _seek > 0.0:
		_catch(rig)
		_seek = maxf(0.0,_seek - dt) if _claw < 0 else 0.0
	if not down: _release()
	elif _claw >= 0: _grip(rig,dt,tuning.grab)
	_was_up = up
	_was_down = down
	if pressed and _wait == 0.0 and _phase not in ["coil","kick","burst"]:
		_direction = move.x
		if _purchase > 0.0 and _scrabble == 0.0:
			_begin("coil")
		elif _reserve >= 1.0:
			_direction = move.x if absf(move.x) > 0.1 else rig._facing
			_begin("twist")
			_reserve -= 1.0
			_wait = 0.32
	if _phase == "coil" and _age >= COIL:
		if _purchase > 0.0:
			_begin("kick")
			_purchase = 0.0
			_wait = 0.32
			var push: Vector2 = Vector2(0.73 * _direction,-1.0).normalized() * 86.0 * rig._total_mass * minf(effort,1.0)
			rig._apply_rig_impulse(push)
			rig._react_support(-push)
		else: _begin("reach")
	if _phase == "kick" and _age >= KICK:
		if _reserve >= 1.0:
			_reserve -= 1.0
			_begin("burst")
		else: _begin("tuck")
	if _phase in ["burst","twist"]:
		var twist := _phase == "twist"
		var direction := Vector2(_direction,-0.52 if twist else -1.2).normalized()
		var dose := minf(dt,maxf(0.0,BURN - _age))
		_thrust = dose / dt
		rig._apply_rig_impulse(direction * float(tuning.boost) * rig._total_mass * dose / BURN)
		if twist: rig._apply_angular_impulse(0, _direction * rig._assembly_inertia * 18.0 * dose)
		if _age >= BURN: _begin("tuck")
	if _phase == "tuck" and (_age >= TUCK or _struck): _begin("reach")
	if _phase not in ["coil","kick","burst","twist","tuck"]:
		_phase = "hold" if _claw >= 0 else ("scrabble" if _scrabble > 0.0 else ("brace" if grounded else "reach"))
	if _phase in ["brace","scrabble","hold"] and _feet > 0:
		var change := clampf(move.x * 39.0 - rig._velocities[0].x,-300.0 * dt,300.0 * dt)
		var drive: Vector2 = Vector2.RIGHT * change * rig._total_mass
		rig._apply_rig_impulse(drive)
		rig._react_support(-drive)
	var aid := 0.2 if _phase in ["hold","twist","scrabble"] else 1.0
	rig._gyro(0.12 * move.x,dt,aid * float(tuning.gyro))
	_legs(rig,move.x,planted,dt)

func _legs(rig, stride: float, planted: int, dt: float) -> void:
	if absf(stride) > 0.1:
		rig.gait_phase = fmod(rig.gait_phase + dt * 11.0, TAU)
	for i in 3:
		var side := float(i - 1)
		var foot: int = FEET[i]
		var hip := 0.0
		var knee := 0.0
		match _phase:
			"coil","tuck":
				var fold: float = side if side else rig._facing
				hip = -0.55 * fold
				knee = 1.10 * fold
			"kick","burst":
				hip = 0.45 * side + 0.18 * _direction
				knee = -0.85 * side
			"reach","scrabble":
				if not (planted & (1 << foot)):
					hip = -0.43 * stride - 0.27 * side
					knee = 0.55 * side
					if _phase == "scrabble":
						hip += 0.32 * sin(rig.gait_phase + i * TAU / 3.0)
			"brace":
				if absf(stride) > 0.1:
					var wave: float = rig.gait_phase + i * TAU / 3.0
					hip = cos(wave) * stride * 0.28
					knee = maxf(0.0,sin(wave) - 0.5) * (side if side else stride) * 0.72
			"hold":
				if foot != _claw: hip = -0.32 * stride
		rig._player_joint_targets["hip_%d" % i] = hip
		rig._player_joint_targets["knee_%d" % i] = knee
