extends RefCounted

# One motor per participating rig. The rig alone owns the Rapier bodies and
# issues impulses. This class has no actor reference beyond the current call.
const Settings = preload("res://scripts/cableworks_settings.gd")
const MAX_BENDS := 3
const CLEARANCE := 0.20
const HIT_EPSILON := 0.36
const JET_LOCK := 0.12
# One centre ray then two matched pairs. Always prefer a direct hit to
# an assisted one. Never lock through an intervening collider.
const FAN := [0.5, 1.0]
const UNWRAP_MARGIN := 0.7

var profile: String
var slot: int
var tune: Dictionary
var reserve: float
var capacity: float
var _jet_wait := 0.0
var _jet := 0
var _cast_buffer := 0.0
var _buffer_aim := Vector2.ZERO
var _assisted := false
var _next_assisted := false
var _spool := 0.0
var _clear_for := Vector2.ZERO
var _braced := false
var _slip := 0.0
var _grip := 0.0
var _gear := 1.0
var _load := 0.0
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
# Retain the actual cast sample. The rig can move between acquisition
# and presentation, particularly on a fast downward pass.
var _sight_from := Vector2.INF
var _clear_end := Vector2.INF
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
	_sight_from = Vector2.INF
	_clear_end = Vector2.INF
	_next_assisted = false
	_cast_buffer = 0.0
	_braced = false
	_slip = 0.0
	_grip = 0.0
	_jet = 0


func detach(rig, deliberate: bool) -> void:
	if rig.rope_attached:
		if deliberate:
			_signal_event("release", rig.anchor)
		rig.cooldown = tune.rehook
	_pivots.clear()
	_inward.clear()
	_clear_for = Vector2.ZERO
	_assisted = false
	_spool = 0.0
	_gear = 1.0
	_load = 0.0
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


# Return the nearest angular sample with a clear line of sight. In the
# absence of a direct hit, compare both sides before choosing a shorter
# catch. The acquisition ray is also the preview. A preview never spends
# a ray needed to keep a hook alive.
func _sight(rig, direction: Vector2, reserve_rays: int = 0) -> Dictionary:
	var start: Vector2 = rig.centre()
	var reach: Vector2 = direction.normalized() * float(tune.reach)
	_next = Vector2.INF
	_next_assisted = false
	_sight_from = Vector2.INF
	_clear_end = Vector2.INF
	var remaining: int = rig.MAX_RAYS - rig._ray_count
	if remaining <= reserve_rays: return {}
	_sight_from = start
	var hit: Dictionary = rig._ray(start, start + reach)
	if not hit.is_empty():
		if not rig._holds(hit): return {}
		_next = hit.position
		return hit
	_clear_end = start + reach
	if tune.assist <= 0.0: return {}
	for fraction: float in FAN:
		if rig.MAX_RAYS - rig._ray_count < reserve_rays + 2: break
		for side: float in [-1.0, 1.0]:
			var angle := deg_to_rad(float(tune.assist)) * side * fraction
			var probe: Dictionary = rig._ray(start, start + reach.rotated(angle))
			if rig._holds(probe) and (hit.is_empty() or start.distance_squared_to(probe.position) < start.distance_squared_to(hit.position)):
				hit = probe
		if not hit.is_empty():
			_next = hit.position
			_clear_end = Vector2.INF
			_next_assisted = true
			break
	return hit


func cast(rig, direction: Vector2) -> bool:
	var start: Vector2 = rig.centre()
	var hit := _sight(rig, direction, _route_budget() if rig.rope_attached else 1)
	if hit.is_empty():
		rig.cooldown = tune.cast
		_signal_event("miss", start + direction.normalized() * float(tune.reach))
		return false
	if rig.rope_attached:
		rig.release_rope(false)
	rig._hold_to(hit)
	_assisted = _next_assisted
	_spool = tune.reach
	_moving = rig._anchor_body != null
	_length = start.distance_to(rig.anchor)
	rig.rope_length = clampf(_length, rig.MIN_ROPE_LENGTH, _spool)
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
	var spent_cast := false
	if release:
		_cast_buffer = 0.0
		rig.release_rope(true)
	elif pressed.x != 0 and not swapped:
		# A fresh press in the last few ticks of a cooldown is accepted once.
		# Held input never retries a miss and a release cancels this intention.
		_cast_buffer = tune.buffer
		_buffer_aim = rig._aim
	if not release and not swapped and (pressed.x != 0 or _cast_buffer > 0.0):
		if rig.cooldown <= 0.0:
			_cast_buffer = 0.0
			spent_cast = true
			cast(rig, _buffer_aim)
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
	_slip = 0.0
	_grip = 0.0
	_braced = profile in ["cw_hauler", "cw_winchbug"] and not rig._support.is_empty() \
			and Vector2(action.get("move", Vector2.ZERO)).y > 0.5
	if rig.rope_attached and _route(rig,dt):
		_pull_line(rig, action, dt)
	if _braced:
		_brake(rig,dt)
	if not spent_cast:
		_sight(rig, _buffer_aim if _cast_buffer > 0.0 else rig._aim)


func _brake(rig, dt: float) -> void:
	var tangent := Vector2(rig._support.normal).orthogonal()
	var relative: Vector2 = rig._velocities[0]
	var mobility := 1.0
	var rid: RID = rig._support.rid
	# Deck velocity includes the rotation of a salvaged platform. Apply the
	# opposing impulse back to the deck. Never pin the hull to world space.
	if rid.is_valid() and PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_RIGID:
		var state := PhysicsServer2D.body_get_direct_state(rid)
		if state == null:
			return
		var offset := Vector2(rig._support.position) - state.transform.origin
		relative -= state.get_velocity_at_local_position(offset)
		# The reaction moves and spins the deck. Include both contributions
		# to relative speed so an unsaturated stop cannot reverse the slip.
		var lever := (offset - state.center_of_mass).cross(tangent)
		mobility += rig._total_mass * (state.inverse_mass + state.inverse_inertia * lever * lever)
	_slip = tangent.dot(relative)
	# Anticipate the horizontal component of the just-issued line impulse.
	# Sustaining a load competes with arresting slip for one brake budget.
	var target: float = _slip + tangent.dot(_pull) * float(tune.traction) / rig._total_mass
	var limit: float = minf(float(tune.brake) * dt * _gear, rig.MAX_IMPULSE_PER_MASS)
	var change := clampf(target / mobility, -limit, limit)
	_grip = absf(change) / limit
	var brake: Vector2 = -tangent * change * rig._total_mass
	rig._apply_rig_impulse(brake)
	rig._react_support(-brake)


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
	_clear_for = Vector2.ZERO
	_signal_event("wrap", pin)
	return true


func _route_budget() -> int:
	# Every extant corner needs a support ray and an incoming segment.
	# A direct line with no bends only needs its final segment checked.
	return 1 if _pivots.is_empty() else 2 * _pivots.size() + 2


func _unwrap(rig, start: Vector2, dt: float, rear: bool) -> bool:
	# A swinging load can straighten the far end while the near lip is
	# still occluded. Protect support and final-segment queries first.
	var count := _pivots.size()
	if rig.MAX_RAYS - rig._ray_count <= count + 1: return false
	var from: Vector2 = _pivots[-2] if rear else start
	var to: Vector2 = rig.anchor if rear or count == 1 else _pivots[1]
	var side := 1 if rear else 0
	var index := count - 1 if rear else 0
	var clear: Dictionary = rig._ray(from, to.move_toward(from, 0.05))
	if not clear.is_empty():
		_clear_for[side] = 0.0
		return false
	_clear_for[side] += dt
	# Only debounce a grazing tangent. Let a committed reversal strip the
	# pin immediately instead of accelerating towards an old corner.
	var closest := Geometry2D.get_closest_point_to_segment(_pivots[index], from, to)
	if _clear_for[side] < tune.unwrap and _pivots[index].distance_to(closest) <= UNWRAP_MARGIN:
		return false
	_signal_event("unwrap", _pivots[index])
	_pivots.remove_at(index)
	_inward.remove_at(index)
	_clear_for = Vector2.ZERO
	return true


func _route(rig, dt: float) -> bool:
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
	if not _pivots.is_empty() and not _unwrap(rig,start,dt,false):
		if _moving and _pivots.size() > 1: _unwrap(rig,start,dt,true)
	var a := start
	var index := 0
	_length = 0.0
	# Each pass consumes one segment or one of three new bends. This includes
	# the final probe through the actual hook, never the player-to-hook chord.
	while index <= _pivots.size():
		var last := index == _pivots.size()
		var b: Vector2 = rig.anchor if last else _pivots[index]
		if rig._ray_count >= rig.MAX_RAYS:
			_break(rig,b)
			return false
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
	if _length > _spool * 1.55:
		_break(rig, rig.anchor)
		return false
	return true


func _pull_line(rig, action: Dictionary, dt: float) -> void:
	var first: Vector2 = rig.centre().direction_to(_pivots[0] if not _pivots.is_empty() else rig.anchor)
	var normal := Vector2(rig._support.normal).normalized() if _braced else Vector2.ZERO
	var lift := first.dot(normal)
	_gear = 1.0
	_load = 0.0
	# S selects low gear when the line bears down on the shoes. No purchase
	# in open air, on the hook itself, or while pulling the winch upward.
	if _braced and profile == "cw_winchbug" and _moving and lift < 0.0 \
			and rig.anchor.y > rig.centre().y and rig._support.rid != rig._anchor_body.get_rid():
		_gear += 2.7 * float(tune.traction)
	var reel := clampf(float(action.get("reel", 0.0)), -1.0, 1.0)
	var requested: float = rig.rope_length - reel * float(tune.reel) * dt / _gear
	# A shorter range selected in flight limits future payout only. Do not
	# truncate a taut rope, or mistake that change for a broken anchor.
	var maximum := maxf(rig.rope_length, tune.reach)
	rig.rope_length = clampf(requested, rig.MIN_ROPE_LENGTH, maximum)
	_spool = maxf(_spool, rig.rope_length)
	if not _limited and requested != rig.rope_length:
		_signal_event("limit", rig.anchor)
	_limited = requested != rig.rope_length
	var stretch: float = _length - rig.rope_length
	rig.tension = 0.0
	if stretch <= 0.01:
		_taut = false
		return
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
	var correction := maxf(0.0, stretch * float(tune.stiffness) + rate * float(tune.damping))
	correction *= minf(1.0, float(tune.response) * dt)
	var cap: float = float(tune.winch) * _gear
	if _braced and lift > 0.0:
		# Ease off before the upward component unweights both shoes. This
		# governs the line force, never adds a downforce to pin the pilot.
		cap = lerpf(cap, minf(cap, 0.78 * rig._gravity / lift), tune.traction)
	var limit: float = minf(cap * dt, rig.MAX_IMPULSE_PER_MASS) * rig._total_mass
	var impulse := minf(correction / inverse_mass, limit)
	_load = impulse / limit if limit > 0.0 else 0.0
	rig.tension = impulse / (rig._total_mass * dt)
	_pull = first * impulse
	rig._apply_rig_impulse(_pull)
	if _gear > 1.0:
		# Send compressive load into the actual support. The deck can
		# move under the winch and receives the opposite normal impulse.
		var shoes := normal * (-lift * impulse * float(tune.traction))
		rig._apply_rig_impulse(shoes)
		rig._react_support(-shoes)
	if _moving:
		_reaction = -last * impulse
		rig._pull_on_anchor(_reaction)
	if impulse > 0.0 and not _taut:
		if _event_time < 0.24 or _event == "cast":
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
		"clear_end":_clear_end, "sampled":_sight_from.is_finite(),
		"catch_distance":_sight_from.distance_to(_next) if _next.is_finite() else 0.0,
		"latched":rig.rope_attached and not rig._action.get("primary",false),
		"reach":tune.reach, "payout":rig.rope_length, "slack":maxf(0.0,rig.rope_length - span),
		"lead":tune.lead, "assist":tune.assist, "next_assisted":_next_assisted, "assisted":_assisted,
		"buffered":_cast_buffer, "braced":_braced, "slip":_slip, "grip":_grip,
		"load":_load, "gear":_gear,
		"length": span, "force_length": _length, "tension": rig.tension, "event": _event, "serial": _serial,
		"event_time": _event_time, "event_point": _event_point, "reserve": reserve,
		"capacity": capacity, "jet": _jet, "local": rig._anchor_local, "moving": _moving,
		"pull": _pull, "reaction": _reaction, "limited": _limited}
