class_name CyberPlayerVehicleController
extends RefCounted

# A local actuator owned by the rig, reached only after the normal session's
# observation/lease admission. It never sets a transform or velocity directly.
var _previous_primary: bool = false
var _previous_auxiliary: bool = false
var _preload: float = 0.0
var _preload_armed: bool = false
var _drift: bool = false
var _mode: String = "idle"
var _throttle: float = 0.0
var _lean: float = 0.0
var _righting: float = 0.0
var _thrust: float = 0.0
var _burst_ready: bool = false
var _grip: Vector2 = Vector2.ZERO
var _hot: RefCounted = null # The held throttle of an overpowered setup.
var _heat: float = 0.0


func advance(rig, action: Dictionary, dt: float, effort: float) -> void:
	var move: Vector2 = action.get("move", Vector2.ZERO)
	var primary: bool = bool(action.get("primary", false))
	var auxiliary: bool = bool(action.get("auxiliary", false))
	_throttle = clampf(-move.y, -1.0, 1.0)
	_lean = clampf(move.x + float(action.get("trim", 0.0)), -1.0, 1.0)
	_thrust = 0.0
	if rig.rig_id in [&"stuntbuggy", &"trialsbike"]:
		_ground_vehicle(rig, action, dt, effort, primary, auxiliary)
	elif rig.rig_id == &"gyrocube":
		_cube(rig, action, dt, effort, primary, auxiliary)
	else:
		_flight(rig, action, dt, effort, primary, auxiliary)
	_previous_primary = primary
	_previous_auxiliary = auxiliary


func _ground_vehicle(rig, action: Dictionary, dt: float, effort: float,
		primary: bool, auxiliary: bool) -> void:
	var bike: bool = rig.rig_id == &"trialsbike"
	var brake: bool = bool(action.get("secondary", false))
	var grounded: bool = not rig._support.is_empty()
	var velocity: Vector2 = rig._velocities[0]
	var effective: float = 0.0 if brake else _throttle
	var tune: Dictionary = rig._profile.get("tune", {}).get("vehicle", {})
	var law: Dictionary = {}
	if not tune.is_empty():
		if _hot == null: _hot = rig.PowerTune.Throttle.new(rig._profile.tune.throttle)
		law = _hot.step(effective, velocity.x, float(rig._profile.speed), false, dt)
		effective = law.drive
		brake = brake or law.brake > 0.5
		_heat = law.heat
	_mode = "brake" if brake else "ride" if grounded else "air"
	# Real axle motors carry traction; a bounded ground-only assist makes the
	# small game-scale wheels climb pixel stairs without requiring simulation fidelity.
	for joint: Dictionary in rig._joints:
		if str(joint.get("role", "")) == "wheel":
			var rear: bool = str(joint.id).ends_with("-1")
			rig._player_wheel_speeds[str(joint.id)] = effective * (27.0 if bike else 23.0) if rear or not bike else 0.0
			# A free front axle must roll, not act as a second brake.
			if bike and not rear and not brake:
				rig._player_free_joints[str(joint.id)] = true
	rig._player_joint_targets["rider_lean"] = _lean * 0.70
	if grounded:
		var normal: Vector2 = rig._support.get("normal", Vector2.UP)
		var tangent: Vector2 = Vector2(-normal.y, normal.x)
		if tangent.x < 0.0:
			tangent = -tangent
		var target: float = effective * float(rig._profile.speed) * effort
		var acceleration: float = 420.0 if brake else 100.0 if bike else 135.0
		if not tune.is_empty():
			# The rate the demand may build is the feel; the climb figure only
			# has to beat gravity, so slopes and rubble never bog it down.
			acceleration = float(tune.brake) if brake else minf(float(law.slew) + 156.0 * absf(tangent.y), float(tune.climb))
		var change: float = clampf(target - velocity.dot(tangent), -acceleration * dt, acceleration * dt)
		if absf(effective) > 0.01 or brake:
			var impulse: Vector2 = tangent * change * rig._total_mass
			rig._apply_rig_impulse(impulse)
			rig._react_support(-impulse)
	if not tune.is_empty() and not brake and absf(effective) > 0.05: _bite_face(rig, tune, signf(effective), effective, dt)
	if not tune.is_empty() and grounded and _heat > 1.0 and not brake and velocity.length() > 20.0:
		# The shove always lifts the nose, by the same amount. Lean is the answer.
		rig._apply_angular_impulse(0, -signf(effective) * float(tune.lift) * (_heat - 1.0) * rig._assembly_inertia * dt)
	# Neutral steering leaves natural rotation; explicit lean remains strong in air.
	if not tune.is_empty() and _right_self(rig, velocity, dt):
		_mode = "recover"
	elif absf(_lean) > 0.01 and not tune.is_empty():
		rig._angular_target(_lean * float(tune.lean), dt, float(tune.lean_accel))
	elif absf(_lean) > 0.01:
		rig._angular_target(_lean * (6.5 if bike else 5.0), dt, 34.0 if bike else 24.0)
	elif brake:
		rig._angular_target(0.0, dt, 30.0)
	elif grounded:
		var slope: float = Vector2(rig._support.get("normal", Vector2.UP)).angle() + PI * 0.5
		rig._gyro(clampf(slope, -0.75, 0.75), dt, 0.18)
	if auxiliary:
		_mode = "recover"
		rig._gyro(0.0, dt, 1.5)
		if not _previous_auxiliary and grounded and absf(wrapf(rig._transforms[0].get_rotation(), -PI, PI)) > 1.0 and rig.cooldown <= 0.0:
			rig._apply_rig_impulse(Vector2.UP * 26.0 * rig._total_mass)
			rig.cooldown = 0.65
	if bike:
		if primary and grounded and rig.cooldown <= 0.0:
			_preload_armed = true
			_preload = minf(1.0, _preload + dt / 0.42)
			_mode = "preload"
		elif not primary and _previous_primary and _preload_armed:
			if grounded and rig.cooldown <= 0.0:
				var lift: float = (28.0 + _preload * 38.0) * effort
				if not tune.is_empty():
					lift = float(tune.hop) + _preload * float(tune.preload)
					# The last sixth of the charge is too much, and it goes over backwards.
					var over := smoothstep(0.84, 1.0, _preload)
					rig._apply_angular_impulse(0, -signf(velocity.x if absf(velocity.x) > 4.0 else 1.0) * float(tune.flip) * over * rig._assembly_inertia)
				rig._apply_rig_impulse(Vector2(effective * 13.0, -lift) * rig._total_mass)
				rig.cooldown = 0.5
			_preload = 0.0
			_preload_armed = false
		elif not grounded:
			# Unsupported charge cannot become a delayed launch after landing.
			_preload = 0.0
			_preload_armed = false
	else:
		if primary and not _previous_primary and grounded and rig.cooldown <= 0.0:
			rig._apply_rig_impulse(Vector2(effective * 11.0, -(float(tune.hop) if not tune.is_empty() else 43.0) * effort) * rig._total_mass)
			rig.cooldown = 0.50
			_mode = "hop"
	if _preload_armed:
		for joint: Dictionary in rig._joints:
			if str(joint.get("role", "")) == "suspension":
				rig._player_joint_targets[str(joint.id)] = -_preload * 1.2


# On its roof a wheeled machine has nothing to push with. Holding either lean key
# kicks it off the ground and turns it wheels down, so a bad landing costs time
# and not the run. It needs the machine down and slow, so it is no flip trick.
func _right_self(rig, velocity: Vector2, dt: float) -> bool:
	var angle: float = wrapf(rig._transforms[0].get_rotation(), -PI, PI)
	if _righting > 0.0:
		_righting = 0.0 if absf(angle) < 0.35 else _righting - dt
		rig._angular_target(clampf(-angle * 9.0, -11.0, 11.0), dt, 160.0)
		return true
	if absf(_lean) < 0.01 or absf(angle) < 1.0 or velocity.length() > 30.0 or rig.cooldown > 0.0: return false
	if float(rig._sensors.get("ground_distance", 30.0)) > 14.0 and rig._support.is_empty(): return false
	rig._apply_rig_impulse(Vector2.UP * 46.0 * rig._total_mass)
	rig.cooldown = 0.8
	_righting = 0.6
	return true


# A driven tyre pressed into a face drives up it, as a trials tyre does. Crawling
# noses over a kerb; the shove kicks the whole machine up a wall and off the top.
# The face gets the opposite push, so loose rubble can be shoved from under you.
func _bite_face(rig, tune: Dictionary, way: float, effective: float, dt: float) -> void:
	var half: float = float(rig._sizes[0].x) * 0.5 + 5.0
	for low: float in [5.0, 1.0]:
		var from: Vector2 = rig._transforms[0] * Vector2(way * half * 0.5, low)
		var hit: Dictionary = rig._ray(from, from + Vector2(way * half, 0.0))
		if hit.is_empty() or absf(Vector2(hit.normal).x) < 0.7: continue
		var climb: float = float(tune.face) * absf(effective)
		var rise: float = clampf(climb + rig._velocities[0].y, 0.0, 780.0 * dt)
		var impulse: Vector2 = Vector2(0.0, -rise) * float(rig._total_mass)
		rig._apply_rig_impulse(impulse)
		# The nose follows the tyre up, so a climb opens out instead of stubbing.
		if wrapf(rig._transforms[0].get_rotation(), -PI, PI) * way > -0.9:
			rig._angular_target(-way * 3.6, dt, 70.0)
		if hit.get("collider") is RigidBody2D:
			var pose: Transform2D = PhysicsServer2D.body_get_state(hit.rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
			PhysicsServer2D.body_apply_impulse(hit.rid, -impulse, Vector2(hit.position) - pose.origin)
		_mode = "climb"
		return


# The cube only ever spins; what it is pressed against decides where that takes it. Gripping, it can
# hold to any side: clockwise runs right along a floor, up a right-hand wall and back along the roof.
func _cube(rig, action: Dictionary, dt: float, effort: float, primary: bool, auxiliary: bool) -> void:
	var move: Vector2 = action.get("move", Vector2.ZERO)
	var velocity: Vector2 = rig._velocities[0]
	var grounded: bool = not rig._support.is_empty()
	var near: float = 11.0 if _grip != Vector2.ZERO else 8.5       # a turning cube stands off by its corner
	var sides: Array[Vector2] = []
	if grounded: sides.append(Vector2.UP)
	if float(rig._sensors.get("wall_right", 30.0)) < near: sides.append(Vector2.LEFT)
	if float(rig._sensors.get("ceiling_distance", 45.0)) < near: sides.append(Vector2.DOWN)
	if float(rig._sensors.get("wall_left", 30.0)) < near: sides.append(Vector2.RIGHT)
	var holding: bool = bool(action.get("secondary", false)) and not sides.is_empty()
	if not holding: _grip = Vector2.ZERO
	elif _grip not in sides: _grip = sides[0]
	# Meeting a corner, it carries on round the inside of it.
	if holding and absf(_lean) > 0.01:
		var ahead := -Vector2(-_grip.y, _grip.x) * signf(_lean)
		if ahead in sides: _grip = ahead
	var face: Vector2 = _grip if holding else Vector2(rig._support.get("normal", Vector2.UP))
	_mode = "grip" if holding else "roll" if grounded else "air"
	if holding or grounded: _burst_ready = true
	rig._angular_target(_lean * (11.0 if holding else 13.0), dt, 90.0 if holding or grounded else 60.0)
	if (holding or grounded) and (absf(_lean) > 0.01 or holding):
		var along := Vector2(-face.y, face.x)
		var target: float = _lean * float(rig._profile.speed) * (0.8 if holding else 1.0) * effort
		var change: float = clampf(target - velocity.dot(along), -260.0 * dt, 260.0 * dt)
		rig._apply_rig_impulse(along * change * rig._total_mass)
		if grounded and not holding: rig._react_support(-along * change * rig._total_mass)
	if holding:
		var weight: float = float(rig._profile.gravity)
		rig._apply_rig_impulse((Vector2.UP * weight - face * (260.0 + 9.0 * maxf(velocity.dot(face), 0.0))) * dt * rig._total_mass)
	if primary and (grounded or holding) and rig.cooldown <= 0.0:
		_preload = minf(1.0, _preload + dt / 0.55)
		_preload_armed = true
		_mode = "wind"
	elif _preload_armed and not primary:
		if rig.cooldown <= 0.0:
			var way: Vector2 = (face + move * 0.55).normalized() if move.length() > 0.1 else face
			rig._apply_rig_impulse(way * (56.0 + 84.0 * _preload) * effort * rig._total_mass)
			rig.cooldown = 0.22
		_preload = 0.0
		_preload_armed = false
	elif primary and not _previous_primary and not grounded and not holding and _burst_ready:
		var aim: Vector2 = move.normalized() if move.length() > 0.1 else Vector2.UP
		# The burst replaces falling speed, so it is worth the same at the end of a long drop.
		rig._apply_rig_impulse((aim * 96.0 - Vector2(0.0, maxf(velocity.y, 0.0)) * 0.9) * effort * rig._total_mass)
		_burst_ready = false
		_mode = "burst"
	if auxiliary and not _previous_auxiliary and not grounded:
		rig._apply_rig_impulse(Vector2(-velocity.x * 0.5, 190.0) * rig._total_mass)
		_mode = "slam"
	var excess: float = velocity.length() - 230.0
	if excess > 0.0: rig._apply_rig_impulse(-velocity.normalized() * minf(excess, 700.0 * dt) * rig._total_mass)
	rig._player_wheel_speeds["flywheel"] = (6.0 + 26.0 * _preload) * (signf(_lean) if absf(_lean) > 0.01 else 1.0)


func _flight(rig, action: Dictionary, dt: float, effort: float,
		primary: bool, auxiliary: bool) -> void:
	var barrel: bool = rig.rig_id == &"jetbarrel"
	var brake: bool = bool(action.get("secondary", false))
	if not barrel and auxiliary and not _previous_auxiliary:
		_drift = not _drift
	var velocity: Vector2 = rig._velocities[0]
	var angle: float = rig._transforms[0].get_rotation()
	var rotation_speed: float = 10.0 if barrel else 6.8
	var rotation_accel: float = 85.0 if barrel else 65.0
	if absf(_lean) > 0.01:
		rig._angular_target(_lean * rotation_speed, dt, rotation_accel)
	elif brake or not _drift:
		rig._angular_target(0.0, dt, rotation_accel)
	# On its back on the ground, turning alone cannot lift it off its own flat side: a small kick does.
	if absf(_lean) > 0.01 and cos(angle) < 0.2 and velocity.length() < 6.0 and float(rig._sensors.get("ground_distance", 30.0)) < 3.0 and rig.cooldown <= 0.0:
		rig._apply_rig_impulse(Vector2.UP * 34.0 * rig._total_mass)
		rig._apply_angular_impulse(0, _lean * 5.0 * rig._inertias[0])
		rig.cooldown = 0.6
	if barrel and auxiliary:
		rig._gyro(0.0, dt, 1.2)
	var throttle: float = maxf(_throttle, 1.0 if primary else 0.0)
	if _throttle < 0.0 and not primary:
		throttle = _throttle * 0.40
	_thrust = throttle
	if absf(throttle) > 0.001:
		var force: float = float(rig._profile.thrust) * throttle * effort
		rig._apply_rig_impulse(Vector2.UP.rotated(angle) * force * dt * rig._total_mass)
	var damping: float = 8.5 if brake else 0.32 if barrel else 0.08 if _drift else 1.4
	var drag: Vector2 = (-velocity * minf(1.0, damping * dt)).limit_length((650.0 if brake else 220.0) * dt)
	rig._apply_rig_impulse(drag * rig._total_mass)
	var excess: float = velocity.length() - float(rig._profile.speed)
	if excess > 0.0:
		rig._apply_rig_impulse(-velocity.normalized() * minf(excess, 700.0 * dt) * rig._total_mass)
	_mode = "airbrake" if brake else "jet" if barrel else "drift" if _drift else "damped"


func power_state() -> Dictionary:
	return {"heat":maxf(_heat, _preload * 2.0), "airborne":_mode == "air"} if _hot != null else {}


func cancel() -> void:
	if _hot != null: _hot.held = 0.0
	_heat = 0.0
	_previous_primary = false
	_previous_auxiliary = false
	_preload = 0.0
	_preload_armed = false
	_drift = false
	_mode = "idle"
	_throttle = 0.0
	_righting = 0.0
	_lean = 0.0
	_thrust = 0.0
	_burst_ready = false
	_grip = Vector2.ZERO


func observation() -> Dictionary:
	return {"controller": "player-vehicle/v1", "movement_mode": _mode,
		"preload": _preload, "preload_armed": _preload_armed, "drift": _drift,
		"throttle": _throttle, "lean": _lean, "thrust": _thrust}
