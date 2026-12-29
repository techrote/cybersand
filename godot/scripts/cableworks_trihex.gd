extends RefCounted

# One gyro and three two-link legs. The centre shin also carries the tool
# socket. Keeping this joint integral leaves all six links free to make contact.
const Settings = preload("res://scripts/cableworks_settings.gd")
const FEET := [2, 4, 6]
const COIL := 0.15
const KICK := 0.06
const TUCK := 0.27
const GRIP_REACH := 6.0
const REARM := 0.34

static func definition(base: Dictionary) -> Dictionary:
	var data := base.duplicate(true)
	data.id = &"cw_trihex"
	data.name = "Trihex"
	data.description = "Seven-body tripod with a 10 × 8 rectangular hull under a hexagonal shell. Leap from two feet, catch one claw and vault."
	data.controls = "A/D stride · W leap or twist · S seek and hold one foot · Q/E rotate · Space rope · X/Z reel · M tool"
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
var _thrust_dir := Vector2.ZERO
var _burn := 0.0
var _dose := 0.0
var _boost := 0.0
var _leap := 0.0
var _twist := 0.0
var _purchase := 0.0
var _scrabble := 0.0
var _rearm := 0.0
var _scrape := Vector2.ZERO
var _snag := -1
var _planted := 0
var _toes := PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var _contact_faces := PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
var _grip_point := Vector2.ZERO
var _seeking := -1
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
		"thrust_dir":_thrust_dir, "planted":_planted, "toes":_toes.duplicate(),
		"seeking":_seeking, "snag":_snag, "grip_point":_grip_point,
		"struck":_struck, "lip":_lip, "scrabble":_scrabble}

func refresh_feet(rig) -> void:
	for i in 3:
		var foot: int = FEET[i]
		_toes[i] = rig._transforms[foot] * Vector2(0.0,rig._sizes[foot].y * 0.5)
	if _claw >= 0:
		_grip_point = rig._transforms[_claw] * _toe
		if _moving and is_instance_valid(_body) and _body.is_inside_tree():
			var pose: Transform2D = PhysicsServer2D.body_get_state(_body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
			_hold = pose * _local

func _release() -> void:
	_claw = -1
	_body = null
	_moving = false
	_pull = Vector2.ZERO
	_grip_point = Vector2.ZERO

func cancel() -> void:
	_release()
	_phase = "reach"
	_age = 0.0
	_purchase = 0.0
	_scrabble = 0.0
	_rearm = 0.0
	_snag = -1
	_planted = 0
	_thrust = 0.0
	_thrust_dir = Vector2.ZERO
	_dose = 0.0
	_was_up = false
	_was_down = false
	_seek = 0.0
	_seeking = -1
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
	var strongest := 0.0
	_contact_faces.fill(Vector2.ZERO)
	for part in 7:
		var state := PhysicsServer2D.body_get_direct_state(rig._parts[part].get_rid())
		if state == null: continue
		for hit in mini(state.get_contact_count(), rig.MAX_CONTACTS_PER_PART):
			if state.get_contact_collider(hit) in rig._exclusions: continue
			# Rapier reports predictive contacts as well. Only a real impulse
			# counts. The normal on the local body is already in space axes.
			var strength := state.get_contact_impulse(hit).length_squared()
			if strength < 0.000001: continue
			var normal := state.get_contact_local_normal(hit)
			if part in FEET:
				if normal.y < -0.4: mask |= 1 << part
				var i := FEET.find(part)
				if _contact_faces[i] == Vector2.ZERO or normal.dot(rig._aim) < _contact_faces[i].dot(rig._aim):
					_contact_faces[i] = normal
			if normal.y > 0.35 or absf(normal.x) > 0.7:
				_struck = true
				if part in FEET: _lip = part
				if strength > strongest:
					strongest = strength
					_scrape = normal
	return mask

# A direct reach wins. On a miss, use a real contact facing the pilot's
# aim, then a planted foot if one is available. Still verify the surface
# with a short ray. The seeker and the witness cost at most three rays.
func _catch(rig) -> void:
	var aim: Vector2 = rig._aim
	var foot: int = 4 if absf(aim.x) < 0.25 else (2 if aim.x < 0.0 else 6)
	var pose: Transform2D = rig._transforms[foot]
	_seeking = foot
	var hit: Dictionary = rig._ray(pose.origin, pose.origin + aim * GRIP_REACH)
	if hit.is_empty():
		var best := -INF
		var direction := Vector2.DOWN
		for i in 3:
			var face := _contact_faces[i]
			if face == Vector2.ZERO: continue
			var score := -face.dot(aim) + (0.2 if FEET[i] == _seeking else 0.0)
			if score > best:
				best = score
				foot = FEET[i]
				direction = -face
		pose = rig._transforms[foot]
		hit = rig._ray(pose.origin, pose.origin + direction * 4.5)
	if hit.is_empty() or not rig._holds(hit): return
	_claw = foot
	_seeking = -1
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
		var from_com := _hold - pose * _body.center_of_mass
		velocity += Vector2(-from_com.y,from_com.x) * float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var hit: Dictionary = rig._ray(_hold + _normal, _hold - _normal)
	if hit.is_empty() or (_moving and hit.get("collider") != _body) or (not _moving and not rig._static_hit(hit)) \
			or _hold.distance_to(hit.position) > 0.45:
		_release()
		return
	var foot: Transform2D = rig._transforms[_claw]
	var offset := foot.basis_xform(_toe)
	var error := _hold - foot.origin - offset
	if error.length() > GRIP_REACH:
		_release()
		return
	var slip: Vector2 = velocity - rig._velocities[_claw] - Vector2(-offset.y,offset.x) * rig._angular_velocities[_claw]
	var impulse: Vector2 = (error * (620.0 * gain) + slip * (19.0 * sqrt(gain))).limit_length(1300.0 * gain) * dt
	_pull = rig._apply_part_impulse(_claw,impulse,offset)
	rig._last_impulse += _pull
	if _moving: PhysicsServer2D.body_apply_impulse(_body.get_rid(),-_pull,arm)

# Meter one charge over a committed burn. Edits during the manoeuvre take
# effect on the next ignition. Shortening the burn changes its punch, not
# the total speed budget, even for durations between solver steps.
func _ignite(twist: bool, tuning: Dictionary) -> void:
	_begin("twist" if twist else "burst")
	_reserve -= 1.0
	_burn = tuning.burn
	_dose = _burn
	_boost = tuning.boost
	_twist = tuning.twist if twist else 0.0

func _fire(rig,dt: float) -> void:
	if _dose <= 0.000001:
		_begin("tuck")
		return
	var twist := _phase == "twist"
	# The reaction jet is gimballed, but rolling the hull still redirects
	# a burst. In a confined twist, lean harder into the actual rotation.
	var hull: float = wrapf(rig._transforms[0].get_rotation(), -PI, PI)
	var tilt := clampf(hull * (0.42 if twist else 0.18),-0.65,0.65)
	_thrust_dir = Vector2(_direction,-0.52 if twist else -1.2).normalized().rotated(tilt)
	var dose := minf(dt,_dose)
	_dose -= dose
	_thrust = dose / dt
	rig._apply_rig_impulse(_thrust_dir * _boost * rig._total_mass * dose / _burn)
	if twist: rig._apply_angular_impulse(0, _direction * rig._assembly_inertia * (1.71 * _twist) * dose / _burn)

func advance(rig, action: Dictionary, dt: float, effort: float) -> void:
	var tuning := Settings.resolve("cw_trihex",action)
	var move: Vector2 = action.get("move",Vector2.ZERO)
	var trim := clampf(float(action.get("trim",0.0)),-1.0,1.0)
	var up := move.y < -0.3
	var down := move.y > 0.3
	var pressed := up and not _was_up
	_age += dt
	_wait = maxf(0.0,_wait - dt)
	_scrabble = maxf(0.0,_scrabble - dt)
	_rearm = maxf(0.0,_rearm - dt)
	if _scrabble == 0.0: _snag = -1
	_thrust = 0.0
	_thrust_dir = Vector2.ZERO
	var was_struck := _struck
	var was_lip := _lip
	_planted = _contacts(rig)
	_feet = 0
	for foot in FEET:
		if _planted & (1 << foot): _feet += 1
	var grounded: bool = _feet >= 2 and rig._velocities[0].y > -10.0
	# Folding two legs often unloads one of them. Keep a charged coil
	# while a real contact still carries that weight. A single foot
	# alone can neither prime a new leap nor kick from an empty ledge.
	var loaded := _phase == "coil" and _purchase > 0.0 and _feet > 0
	if loaded or (grounded and _phase not in ["kick","burst"]):
		_purchase = 0.085
	else:
		_purchase = maxf(0.0,_purchase - dt)
	# A fresh collision under an overhang can start one short, asymmetric
	# flurry. Resting against the wall or holding on never repeats it.
	if _struck and (not was_struck or (_lip >= 0 and was_lip != _lip)) and rig._sensors.ceiling_distance < 18.0:
		if _lip >= 0: _snag = _lip
		if _rearm == 0.0 and _claw < 0 and tuning.aggression > 0.0:
			_scrabble = 0.16 + 0.06 * float(tuning.aggression)
			_rearm = REARM
	if not _capacity_known:
		_reserve = tuning.reserve
		_capacity_known = true
	_reserve = minf(_reserve,tuning.reserve)
	if grounded and _wait == 0.0: _reserve = minf(tuning.reserve,_reserve + dt * float(tuning.recharge))
	if down and not _was_down: _seek = tuning.seek
	if down and _seek > 0.0:
		_catch(rig)
		_seek = maxf(0.0,_seek - dt) if _claw < 0 else 0.0
		if _seek == 0.0: _seeking = -1
	if not down:
		_seek = 0.0
		_seeking = -1
		_release()
	elif _claw >= 0: _grip(rig,dt,tuning.grab)
	_was_up = up
	_was_down = down
	if pressed and _wait == 0.0 and _phase not in ["coil","kick","burst"]:
		_direction = move.x
		if _purchase > 0.0 and _feet > 0 and _scrabble == 0.0:
			_leap = minf(rig.MAX_IMPULSE_PER_MASS,tuning.leap)
			_begin("coil")
		elif _reserve >= 1.0:
			_direction = move.x if absf(move.x) > 0.1 else (trim if absf(trim) > 0.1 else rig._facing)
			_ignite(true,tuning)
			_wait = 0.32
	if _phase == "coil" and _age >= COIL:
		if _purchase > 0.0 and _feet > 0:
			_begin("kick")
			_purchase = 0.0
			_wait = 0.32
			var push: Vector2 = Vector2(0.73 * _direction,-1.0).normalized() * _leap * rig._total_mass * minf(effort,1.0)
			rig._apply_rig_impulse(push)
			rig._react_support(-push)
		else: _begin("reach")
	if _phase == "kick" and _age >= KICK:
		if _reserve >= 1.0: _ignite(false,tuning)
		else: _begin("tuck")
	if _phase in ["burst","twist"]: _fire(rig,dt)
	if _phase == "tuck" and (_age >= TUCK or _struck): _begin("reach")
	if _phase not in ["coil","kick","burst","twist","tuck"]:
		_phase = "hold" if _claw >= 0 else ("scrabble" if _scrabble > 0.0 else ("brace" if grounded else "reach"))
	if _phase in ["brace","scrabble","hold"] and _feet > 0:
		var change := clampf(move.x * 39.0 - rig._velocities[0].x,-300.0 * dt,300.0 * dt)
		var drive: Vector2 = Vector2.RIGHT * change * rig._total_mass
		rig._apply_rig_impulse(drive)
		rig._react_support(-drive)
	# Q/E trims the chassis, including around a held claw or rope. Unload
	# the gyro during steering, swinging and tumbling so inertia matters.
	var aid := 0.2 if _phase in ["hold","twist","scrabble"] else 1.0
	if rig.rope_attached or (_feet == 0 and absf(rig._angular_velocities[0]) > 2.0): aid *= 0.5
	if trim != 0.0:
		aid *= 0.2
		var rate: float = rig._angular_velocities[0] * signf(trim)
		var authority := clampf(1.0 - maxf(rate,0.0) / 5.0,0.0,1.0)
		rig._apply_angular_impulse(0,trim * rig._assembly_inertia * (4.0 if grounded else 10.0) * float(tuning.twist) * authority * dt)
	rig._gyro(0.12 * move.x,dt,aid * float(tuning.gyro))
	_legs(rig,move.x,trim,float(tuning.aggression),dt)
	refresh_feet(rig)

func _legs(rig, stride: float, trim: float, aggression: float, dt: float) -> void:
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
				if not (_planted & (1 << foot)):
					hip = -0.43 * stride - 0.27 * side
					knee = 0.55 * side
					if _phase == "scrabble":
						# The snagged link folds away; the free pair scissor
						# out of phase, even with the movement stick neutral.
						var wave: float = _scrabble * 24.0 + i * TAU / 3.0
						var direction := side if side else float(rig._facing)
						if _snag == foot:
							hip -= direction * aggression * 0.42
							knee += direction * aggression * 0.54
						else:
							hip += aggression * (0.36 * sin(wave) - _scrape.x * 0.25)
							knee += aggression * 0.46 * cos(wave)
			"twist":
				var leading := side * _direction > 0.0
				hip = _direction * (0.52 if leading else -0.74)
				knee = _direction * (-0.86 if leading else 0.72)
			"brace":
				if absf(stride) > 0.1:
					var wave: float = rig.gait_phase + i * TAU / 3.0
					hip = cos(wave) * stride * 0.28
					knee = maxf(0.0,sin(wave) - 0.5) * (side if side else stride) * 0.72
			"hold":
				if foot != _claw:
					hip = -0.32 * stride - trim * 0.55
					knee = trim * 0.72
		if _seeking == foot:
			var local: Vector2 = rig._transforms[0].basis_xform_inv(rig._aim)
			hip = clampf(-0.9 * local.x - 0.25 * side,-0.95,0.95)
			knee = 0.5 * side - 0.35 * local.x
		rig._player_joint_targets["hip_%d" % i] = hip
		rig._player_joint_targets["knee_%d" % i] = knee
