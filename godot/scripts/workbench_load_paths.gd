extends RefCounted

# Main-thread observer for one Workbench actor epoch. Only the solver's
# reported contact points and applied virtual struts can create load paths.
# This is bounded bearing evidence, not a complete CCD momentum ledger.
const TrackedRig = preload("res://scripts/pixeltanks/workbench_tracked_rig.gd")
const RaycastTrack = preload("res://track_lab/models/raycast_track.gd")
const WINDOW := 90
const MAX_GAP := 3
const MAX_PAIRS := 64
const MAX_REPORTS := 2048
const MIN_IMPULSE := 0.00001
const MIN_UP_NORMAL := 0.5

var _epoch: int
var _tick: int
var _step: int
var _by_rid := {}
var _by_node := {}
var _sections: Array[Dictionary] = []
var _pairs := {}
var _history := {}
var _contacts := {}
var _reports := 0
var _saturated := 0
var _overflow := false
var _snapshot := {}
# A shared Structures turn is segmented. Keep provisional point values
# separate from the immutable, already published frame.
var _pending := {}
var _provisional_step := -1
var _sampled := 0
var _clipped := false
var _full := {}
var _segment := 0


func _init(rigs: Array, definitions: Array, epoch: int, tick: int, step: int) -> void:
	_epoch = epoch
	_tick = tick
	_step = step
	# Session admission bounds the part map. Key internal pairs by dense
	# slots so Vector2i never truncates a sparse authored instance ID.
	for slot: int in rigs.size():
		var parts: Array = rigs[slot].bodies()
		for part: int in parts.size():
			var body: RigidBody2D = parts[part]
			var owner := {"id":int(definitions[slot].instance_id), "slot":slot, "part":part,
				"rid":body.get_rid(), "root":parts[0].get_rid(), "limit":body.max_contacts_reported}
			_by_rid[body.get_rid()] = owner
			_by_node[body.get_instance_id()] = owner
		if rigs[slot] is TrackedRig and rigs[slot]._virtual:
			for vehicle in rigs[slot]._sections:
				_sections.append({"vehicle":vehicle, "owner":_by_rid[vehicle._chassis.get_rid()],
					"seen":vehicle._tick})


func sample_segment(step: int, segment: int) -> void:
	if segment == 1:
		_pending.clear()
		_sampled = 0
		_clipped = false
		_full.clear()
		_provisional_step = step
		_segment = 0
	if step != _provisional_step or segment != _segment + 1: return
	_segment = segment
	_direct_contacts(true)


func publish(tick: int, step: int) -> void:
	if step != _provisional_step: return
	completed(tick, step, true)
	_provisional_step = -1
	_pending.clear()


func completed(tick: int, step: int, shared: bool = false) -> void:
	_snapshot = {}
	_pairs.clear()
	_reports = _sampled if shared else 0
	_saturated = _full.size() if shared else 0
	_overflow = shared and _clipped
	_tick = tick
	_step = step
	for section: Dictionary in _sections:
		var vehicle = section.vehicle
		var fresh: bool = vehicle._tick == section.seen + 1
		section.seen = vehicle._tick
		if fresh and vehicle._raycast_track != null:
			_struts(section.owner, vehicle._raycast_track._sleep_support_ids,
				vehicle._raycast_rows, vehicle._last_delta)
	if shared:
		# The strongest upward point witnesses support on this turn. It is
		# neither a sum of repeated reports nor an extra impulse. Root
		# displacement is sampled here, at the accepted end of the turn.
		for p: Dictionary in _pending.values():
			_bearing(p.cargo, p.support, p.point, p.normal, p.impulse, -1, p.detail)
	else:
		_direct_contacts()
	# A reappearing pair is allowed after three missing observations. At
	# most MAX_PAIRS * (MAX_GAP + 1) paths can survive this pruning.
	for key: Vector2i in _history.keys():
		var path: Dictionary = _history[key]
		var missing := _step - int(path.last_step) - int(_pairs.has(key))
		if missing > MAX_GAP:
			_history.erase(key)
		else:
			while path.samples[0].step <= _step - WINDOW: path.samples.pop_front()
	for key: Vector2i in _pairs:
		_record(key, _pairs[key])


func _struts(cargo: Dictionary, ids: PackedInt64Array, rows: Array[Dictionary], delta: float) -> void:
	# RaycastTrack applies a single impulse for both half-load belt rows.
	# Approach rays do not have a station with a verified support identity.
	for index: int in range(0, rows.size() - 1, 2):
		if _reports >= MAX_REPORTS:
			_overflow = true
			return
		_reports += 1
		var a := rows[index]
		var b := rows[index + 1]
		var station := int(a.station)
		if not a.contact or a.approach or not a.dynamic_support or not a.impulse_applied \
				or a.normal_load <= 0.0 or b.station != station or station < 0 or station >= ids.size():
			continue
		var support: Dictionary = _by_node.get(ids[station], {})
		if support.is_empty() or support.slot == cargo.slot: continue
		var load := float(a.normal_load) + float(b.normal_load)
		var traction := float(a.traction_applied) + float(b.traction_applied)
		var force := Vector2(a.normal) * load
		force += Vector2(a.tangent) * float(a.traction_applied)
		force += Vector2(b.tangent) * float(b.traction_applied)
		if force.length_squared() <= RaycastTrack.FORCE_EPSILON or force.y >= 0.0: continue
		_bearing(cargo, support, a.position, a.normal, force * delta, station,
			{"normal_load":load, "traction":traction})


func _direct_contacts(shared: bool = false) -> void:
	for rid: RID in _by_rid:
		var state := PhysicsServer2D.body_get_direct_state(rid)
		if state == null or state.sleeping: continue
		var cargo: Dictionary = _by_rid[rid]
		var count := state.get_contact_count()
		if count > 0 and count == cargo.limit:
			if shared: _full[rid] = true
			else: _saturated += 1
		for i: int in count:
			if shared:
				if _sampled >= MAX_REPORTS:
					_clipped = true
					return
				_sampled += 1
			else:
				if _reports >= MAX_REPORTS:
					_overflow = true
					return
				_reports += 1
			var peer := state.get_contact_collider(i)
			if not _by_rid.has(peer): continue
			var support: Dictionary = _by_rid[peer]
			if support.slot == cargo.slot: continue
			# Read only the upper body's side of this contact. Orient the
			# reported pair impulse into that body and exclude predictive
			# manifolds, side scrapes and points without an upward reaction.
			var normal := state.get_contact_local_normal(i)
			if normal.y > -MIN_UP_NORMAL: continue
			var reported := state.get_contact_impulse(i)
			var impulse := reported * signf(reported.dot(normal))
			if impulse.y >= -MIN_IMPULSE or not impulse.is_finite(): continue
			if shared:
				var key := Vector2i(cargo.slot, support.slot)
				if _pending.has(key):
					if impulse.y >= _pending[key].impulse.y: continue
				elif _pending.size() >= MAX_PAIRS:
					_clipped = true
					continue
				_pending[key] = {"cargo":cargo,"support":support,"point":state.get_contact_local_position(i),
					"normal":normal,"impulse":impulse,"detail":{"reported_impulse":reported,"segment":_segment}}
			else:
				_bearing(cargo, support, state.get_contact_local_position(i), normal, impulse, -1,
					{"reported_impulse":reported})


func _bearing(cargo: Dictionary, support: Dictionary, point: Vector2, normal: Vector2,
		impulse: Vector2, station: int, sample: Dictionary) -> void:
	var key := Vector2i(cargo.slot, support.slot)
	if not _pairs.has(key):
		if _pairs.size() >= MAX_PAIRS:
			_overflow = true
			return
		var a: Transform2D = PhysicsServer2D.body_get_state(cargo.root, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var b: Transform2D = PhysicsServer2D.body_get_state(support.root, PhysicsServer2D.BODY_STATE_TRANSFORM)
		_pairs[key] = {"cargo":cargo.id, "support":support.id, "step":_step,
			"cargo_position":a.origin, "support_position":b.origin, "bodies":[],
			"point":Vector2.ZERO, "impulse":Vector2.ZERO, "upward":0.0, "stations":0, "contacts":0}
	var pair: Dictionary = _pairs[key]
	pair.point += point * -impulse.y
	pair.impulse += impulse
	pair.upward -= impulse.y
	sample.merge({"cargo_rid":cargo.rid.get_id(), "support_rid":support.rid.get_id(),
		"cargo_part":cargo.part, "support_part":support.part, "point":point,
		"normal":normal, "impulse":impulse, "station":station})
	pair.bodies.append(sample)
	if station >= 0:
		pair.stations += 1
	else:
		pair.contacts += 1
		# Keep just the strongest direct point at the last observed step.
		# Do not refresh it on zero-impulse manifolds or sleeping reports.
		var last: Dictionary = _contacts.get(key, {})
		if last.is_empty() and _contacts.size() >= MAX_PAIRS:
			_overflow = true
			_contacts.erase(_contacts.keys()[0])
		if last.is_empty() or last.step != _step or impulse.y < last.impulse.y:
			# Maintain recency order for both eviction and last_contacts.back().
			_contacts.erase(key)
			_contacts[key] = sample.merged({"cargo":cargo.id, "support":support.id, "step":_step})


func _record(key: Vector2i, pair: Dictionary) -> void:
	pair.point /= pair.upward
	if not _history.has(key):
		_history[key] = {"samples":[], "last_step":-1, "span":0}
	var path: Dictionary = _history[key]
	if path.last_step != _step - 1:
		path.span = 0
		path.cargo_start = pair.cargo_position
		path.support_start = pair.support_position
	path.last_step = _step
	path.span += 1
	pair.span = path.span
	pair.cargo_delta = pair.cargo_position - path.cargo_start
	pair.support_delta = pair.support_position - path.support_start
	path.samples.append({"step":_step, "cargo":pair.cargo_position, "support":pair.support_position})
	path.point = pair.point
	path.cargo = pair.cargo
	path.support = pair.support


# A job needs one contact on this turn only. Avoid materialising the
# presentation history or sharing the live dictionary with a consumer.
func bearing(epoch: int, step: int, cargo: int, deck: int) -> Dictionary:
	if epoch != _epoch or _tick != step or _step != step: return {}
	var pair: Dictionary = _pairs.get(Vector2i(cargo,deck),{})
	if pair.is_empty() or pair.step != step or pair.upward <= 0.0: return {}
	return {"upward":pair.upward,"contacts":pair.contacts,"stations":pair.stations}


func summary() -> Dictionary:
	if not _snapshot.is_empty(): return _snapshot
	var history: Array[Dictionary] = []
	for path: Dictionary in _history.values():
		var samples: Array = path.samples
		var first: Dictionary = samples[0]
		var last: Dictionary = samples[-1]
		var age := _step - int(last.step)
		var window := _step - int(first.step) + 1
		history.append({"cargo":path.cargo, "support":path.support, "point":path.point,
			"first_step":first.step, "last_step":last.step, "age":age,
			"span":path.span if age == 0 else 0, "window_steps":window,
			"bearing_steps":samples.size(), "coverage":float(samples.size()) / window,
			"interrupted":samples.size() < window, "cargo_delta":last.cargo - first.cargo,
			"support_delta":last.support - first.support})
	var contacts: Array[Dictionary] = []
	for last: Dictionary in _contacts.values():
		contacts.append(last.merged({"age":_step - last.step}))
	_snapshot = {"enabled":true, "epoch":_epoch, "tick":_tick, "step":_step, "overflow":_overflow,
		"saturated_bodies":_saturated, "pairs":_pairs.values(), "history":history, "last_contacts":contacts}
	_freeze(_snapshot)
	return _snapshot


static func disabled(epoch: int, tick: int, step: int) -> Dictionary:
	var result := {"enabled":false, "epoch":epoch, "tick":tick, "step":step, "overflow":false,
		"saturated_bodies":0, "pairs":[], "history":[], "last_contacts":[]}
	_freeze(result)
	return result


static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value: _freeze(value[key])
		value.make_read_only()
	elif value is Array:
		for item: Variant in value: _freeze(item)
		value.make_read_only()
