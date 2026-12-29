extends RefCounted

# One motor per participating rig. The rig alone owns the Rapier bodies and
# issues impulses. This class has no actor reference beyond the current call.
const Settings = preload("res://scripts/cableworks_settings.gd")
const MAX_BENDS := 3
const CLEARANCE := 0.20
const HIT_EPSILON := 0.36
const JET_LOCK := 0.12

var profile: String
var slot: int
var tune: Dictionary
var reserve: float
var capacity: float
var _jet_wait := 0.0
var _jet := 0
var _cast_buffer := 0.0
var _event := ""
var _event_time := 0.0
var _event_point := Vector2.ZERO
var _serial := 0
var _taut := false
var _limited := false
var _moving := false
var _pivots := PackedVector2Array() # From player to hook.
var _inward := PackedVector2Array()
var _length := 0.0
var _next := Vector2.INF
var _pull := Vector2.ZERO
var _reaction := Vector2.ZERO


func _init(model: String) -> void:
	profile = model
	slot = Settings.QUICK.find(model) + 1
	tune = Settings.settings(profile)
	capacity = tune.reserve
	reserve = capacity


func _signal_event(kind: String, point: Vector2) -> void:
	_event = kind
	_event_time = 0.24
	_event_point = point
	_serial += 1


func cancel() -> void:
	_event = ""
	_event_time = 0.0
	_next = Vector2.INF
	_cast_buffer = 0.0
	_jet = 0


func detach(rig, deliberate: bool) -> void:
	if rig.rope_attached:
		if deliberate:
			_signal_event("release", rig.anchor)
		rig.cooldown = tune.rehook
	_pivots.clear()
	_inward.clear()
	_taut = false
	_limited = false
	_length = 0.0
	_moving = false
	_pull = Vector2.ZERO
	_reaction = Vector2.ZERO
	rig._anchor_body = null
	rig._anchor_local = Vector2.ZERO


func _break(rig, point: Vector2) -> void:
	_signal_event("broken", point)
	rig.release_rope(false)


func cast(rig, direction: Vector2) -> bool:
	var start: Vector2 = rig.centre()
	var end: Vector2 = start + direction.normalized() * rig.MAX_ROPE_LENGTH
	var hit: Dictionary = rig._ray(start, end)
	if hit.is_empty() or not rig._holds(hit):
		rig.cooldown = tune.cast
		_signal_event("miss", hit.get("position", end))
		return false
	if rig.rope_attached:
		rig.release_rope(false)
	rig._hold_to(hit)
	_moving = rig._anchor_body != null
	_length = start.distance_to(rig.anchor)
	rig.rope_length = clampf(_length, rig.MIN_ROPE_LENGTH, rig.MAX_ROPE_LENGTH)
	rig.rope_attached = true
	rig.tension = 0.0
	rig.cooldown = 0.0
	_signal_event("cast", rig.anchor)
	return true


func advance(rig, action: Dictionary, dt: float, pressed: Vector3i, released: bool) -> void:
	_pull = Vector2.ZERO
	_reaction = Vector2.ZERO
	_event_time = maxf(0.0, _event_time - dt)
	_jet_wait = maxf(0.0, _jet_wait - dt)
	if _jet_wait == 0.0:
		_jet = 0
	var requested: int = action.get("cw_slot", 0)
	var swapped := slot > 0 and requested > 0 and requested != slot
	if swapped:
		_cast_buffer = 0.0
		slot = requested
		profile = Settings.QUICK[slot - 1]
	tune = Settings.resolve(profile, action)
	# Preserve the one Sidejet tank through both inactive profiles, even
	# if the selected profile has different tuning for an unused jet.
	if profile == "cw_sidejet":
		capacity = tune.reserve
		reserve = minf(capacity, reserve)
		if not swapped and _jet_wait == 0.0:
			reserve = minf(capacity, reserve + float(tune.recharge) * dt)
	var release := pressed.y != 0 or pressed.z != 0 or (released and not bool(action.get("cw_latch", false)))
	if release:
		_cast_buffer = 0.0
		rig.release_rope(true)
	elif pressed.x != 0 and not swapped:
		# A fresh press in the last few ticks of a cooldown is accepted once.
		# Held input never retries a miss and a release cancels this intention.
		_cast_buffer = 0.085
	if _cast_buffer > 0.0:
		if rig.cooldown <= 0.0 and not swapped:
			_cast_buffer = 0.0
			cast(rig, rig._aim)
		else:
			_cast_buffer = maxf(0.0, _cast_buffer - dt)
	if not swapped and profile == "cw_sidejet":
		var side: int = action.get("cw_jet", 0)
		if side != 0 and (rig.rope_attached or rig._support.is_empty()):
			if reserve >= 1.0 and _jet_wait == 0.0:
				_jet = side
				_jet_wait = JET_LOCK
				reserve -= 1.0
				rig._apply_rig_impulse(Vector2.RIGHT * side * tune.jet * rig._total_mass)
				_signal_event("jet", rig.centre())
			else:
				_signal_event("empty", rig.centre())
	if profile in ["cw_hauler", "cw_winchbug"] and not rig._support.is_empty() \
			and Vector2(action.get("move", Vector2.ZERO)).y > 0.5:
		var tangent := Vector2(rig._support.normal).orthogonal()
		var slip: float = tangent.dot(rig._velocities[0])
		var decel := 850.0 if profile == "cw_winchbug" else 420.0
		var brake: Vector2 = -tangent * clampf(slip, -decel * dt, decel * dt) * rig._total_mass
		rig._apply_rig_impulse(brake)
		rig._react_support(-brake)
	if rig.rope_attached and _route(rig):
		_pull_line(rig, action, dt)
	_next = Vector2.INF
	if rig._ray_count < rig.MAX_RAYS:
		var hit: Dictionary = rig._ray(rig.centre(), rig.centre() + rig._aim * rig.MAX_ROPE_LENGTH)
		if rig._holds(hit): _next = hit.position


func _refresh_anchor(rig) -> bool:
	if not _moving:
		return true
	if not is_instance_valid(rig._anchor_body):
		return false
	var body: RigidBody2D = rig._anchor_body
	if body.freeze or body.is_queued_for_deletion() or not body.is_inside_tree() \
			or body.collision_layer & rig.TERRAIN_MASK == 0 \
			or PhysicsServer2D.body_get_space(body.get_rid()) != rig.get_world_2d().space:
		return false
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	rig.anchor = pose * rig._anchor_local
	return true


# Return a corner on the actual struck face, inset into free space. A hit on
# an unsupported collider or a moving obstruction must never become a pin in
# empty air. Recheck the corner and both legs before applying any tension.
func _bend(rig, hit: Dictionary, a: Vector2, b: Vector2, index: int) -> bool:
	if _pivots.size() == MAX_BENDS or not rig._static_hit(hit):
		return false
	var rid: RID = hit.rid
	var shape: RID = PhysicsServer2D.body_get_shape(rid, hit.shape)
	if PhysicsServer2D.shape_get_type(shape) != PhysicsServer2D.SHAPE_RECTANGLE:
		return false
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
	pose *= PhysicsServer2D.body_get_shape_transform(rid, hit.shape)
	var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
	var normal: Vector2 = pose.basis_xform_inv(hit.normal).round()
	var best := INF
	var pin := Vector2.ZERO
	var inward := Vector2.ZERO
	for side: float in [-1.0, 1.0]:
		var corner := normal + side * normal.orthogonal()
		var candidate := pose * (corner * (half + Vector2.ONE * CLEARANCE))
		if candidate.distance_squared_to(a) < 0.05 or candidate.distance_squared_to(b) < 0.05:
			continue
		var detour := a.distance_to(candidate) + candidate.distance_to(b)
		if detour < best:
			best = detour
			pin = candidate
			inward = -pose.basis_xform(corner)
	if not is_finite(best):
		return false
	_pivots.insert(index, pin)
	_inward.insert(index, inward)
	_signal_event("wrap", pin)
	return true


func _route(rig) -> bool:
	if not _refresh_anchor(rig):
		_break(rig, rig.anchor)
		return false
	var start: Vector2 = rig.centre()
	# Check support before unwinding so a destroyed lip visibly breaks the
	# line, instead of turning its old tension into a straight-through pull.
	for i: int in _pivots.size():
		var contact: Dictionary = rig._ray(_pivots[i], _pivots[i] + _inward[i] * 0.55)
		if contact.is_empty() or not rig._static_hit(contact):
			_break(rig, _pivots[i])
			return false
	if not _pivots.is_empty():
		var skip: Vector2 = _pivots[1] if _pivots.size() > 1 else rig.anchor
		var clear: Dictionary = rig._ray(start, skip.move_toward(start, 0.05))
		if clear.is_empty():
			_signal_event("unwrap", _pivots[0])
			_pivots.remove_at(0)
			_inward.remove_at(0)
	var a := start
	var index := 0
	_length = 0.0
	# Each pass consumes one segment or one of three new bends. This includes
	# the final probe through the actual hook, never the player-to-hook chord.
	while index <= _pivots.size():
		var last := index == _pivots.size()
		var b: Vector2 = rig.anchor if last else _pivots[index]
		var end := b + a.direction_to(b) * 0.75 if last else b
		var hit: Dictionary = rig._ray(a, end)
		if last and (hit.is_empty() or Vector2(hit.position).distance_to(b) <= HIT_EPSILON):
			if hit.is_empty() or (hit.get("collider") != rig._anchor_body if _moving else not rig._static_hit(hit)):
				_break(rig, b)
				return false
		elif not hit.is_empty():
			if not _bend(rig, hit, a, b, index):
				_break(rig, hit.position)
				return false
			continue
		_length += a.distance_to(b)
		a = b
		index += 1
	if _length > rig.MAX_ROPE_LENGTH * 1.55:
		_break(rig, rig.anchor)
		return false
	return true


func _pull_line(rig, action: Dictionary, dt: float) -> void:
	var reel := clampf(float(action.get("reel", 0.0)), -1.0, 1.0)
	var requested: float = rig.rope_length - reel * float(tune.reel) * dt
	rig.rope_length = clampf(requested, rig.MIN_ROPE_LENGTH, rig.MAX_ROPE_LENGTH)
	if not _limited and requested != rig.rope_length:
		_signal_event("limit", rig.anchor)
	_limited = requested != rig.rope_length
	var stretch: float = _length - rig.rope_length
	rig.tension = 0.0
	if stretch <= 0.01:
		_taut = false
		return
	var first: Vector2 = rig.centre().direction_to(_pivots[0] if not _pivots.is_empty() else rig.anchor)
	var last: Vector2 = _pivots[-1].direction_to(rig.anchor) if not _pivots.is_empty() else first
	# The rate of separation projects onto different tangents at the ends of
	# a wrapped line. Mechanical advantage is limited by the effective mass
	# at the hook, including the moment arm on a rotating load.
	var rate: float = -Vector2(rig._velocities[0]).dot(first)
	var inverse_mass: float = 1.0 / rig._total_mass
	if _moving:
		var body: RigidBody2D = rig._anchor_body
		var rid := body.get_rid()
		var pose: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var offset: Vector2 = rig.anchor - pose * body.center_of_mass
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		velocity += Vector2(-offset.y, offset.x) * float(PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
		rate += velocity.dot(last)
		inverse_mass += 1.0 / body.mass
		if body.inertia > 0.0:
			inverse_mass += pow(offset.cross(last), 2) / body.inertia
	var max_accel := 1120.0 if profile in ["cw_hauler", "cw_winchbug"] else 860.0
	var correction := maxf(0.0, stretch * 13.0 + rate) * minf(1.0, 28.0 * dt)
	var impulse := minf(correction / inverse_mass, max_accel * dt * rig._total_mass)
	rig.tension = impulse / (rig._total_mass * dt)
	_pull = first * impulse
	rig._apply_rig_impulse(_pull)
	if _moving:
		_reaction = -last * impulse
		rig._pull_on_anchor(_reaction)
	if impulse > 0.0 and not _taut:
		_signal_event("taut", rig.anchor)
		_taut = true
	if rig._support.is_empty():
		var tangent := first.orthogonal()
		if tangent.x < 0.0:
			tangent = -tangent
		var pump: float = clampf(Vector2(action.get("move", Vector2.ZERO)).x, -1.0, 1.0)
		rig._apply_rig_impulse(tangent * pump * tune.pump * dt * rig._total_mass)


func refresh_hook(rig) -> void:
	# Presentation follows the post-step pose. Never run the solver again
	# here or emit a second pair of impulses for the same physics step.
	if rig.rope_attached and not _refresh_anchor(rig):
		_break(rig, rig.anchor)


func observation(rig) -> Dictionary:
	var points := PackedVector2Array()
	var span := 0.0
	if rig.rope_attached:
		points.append(rig.centre())
		points.append_array(_pivots)
		points.append(rig.anchor)
		for i in range(1, points.size()): span += points[i-1].distance_to(points[i])
	return {"next":_next, "profile": profile, "slot": slot, "points": points, "pivots": _pivots.duplicate(),
		"length": span, "force_length": _length, "tension": rig.tension, "event": _event, "serial": _serial,
		"event_time": _event_time, "event_point": _event_point, "reserve": reserve,
		"capacity": capacity, "jet": _jet, "local": rig._anchor_local, "moving": _moving,
		"pull": _pull, "reaction": _reaction, "limited": _limited}
