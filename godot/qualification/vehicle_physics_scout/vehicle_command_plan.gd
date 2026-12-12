extends RefCounted

# Experimental value adapter only. This does not acquire a lease, mutate a
# body, consume a native receipt, query a live space, or perform a physics step.
# The host supplies independently authenticated generation/revision frontiers
# and is responsible for phase ordering. Not safe as a substitute for them.
const Owner = preload("res://scripts/rapier_owned_session.gd")

static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}

static func _id(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value <= Owner.MAX_ID

static func _scalar(value: Variant) -> bool:
	return (typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value))
		and absf(float(value)) <= Owner.MAX_COMMAND_COMPONENT)

static func _vector(value: Variant) -> bool:
	return typeof(value) == TYPE_VECTOR2 and value.is_finite() and _scalar(value.x) and _scalar(value.y)

static func _keys(value: Dictionary, expected: Array) -> bool:
	if value.size() != expected.size():
		return false
	for key: String in expected:
		if not value.has(key):
			return false
	return true

static func build(snapshot: Dictionary, status: Dictionary, frontier: Dictionary,
		intents: Array) -> Dictionary:
	if snapshot.get("schema") != 1 or snapshot.get("retired", true) != false or status.get("retired", true) != false:
		return _fail("owner")
	for value: Variant in [
		snapshot.get("generation"), snapshot.get("step"), snapshot.get("applied_sequence"),
		status.get("generation"), status.get("completed_step"), status.get("published_step"),
		status.get("accepted_sequence"), status.get("dispatched_sequence"), status.get("published_sequence"),
		status.get("retained_count"), frontier.get("generation"), frontier.get("step"),
		frontier.get("revision"), frontier.get("current_revision")]:
		if not _id(value):
			return _fail("identity")
	if frontier.generation == 0 or frontier.revision == 0:
		return _fail("identity")
	if (snapshot.generation != status.generation or snapshot.generation != frontier.generation
		or snapshot.step != status.completed_step or snapshot.step != status.published_step
		or snapshot.step != frontier.step or frontier.revision != frontier.current_revision):
		return _fail("stale_frontier")
	if (status.retained_count != 0 or status.accepted_sequence != status.dispatched_sequence
		or status.accepted_sequence != status.published_sequence or status.published_sequence != snapshot.applied_sequence
		or status.accepted_sequence == Owner.MAX_ID or snapshot.step == Owner.MAX_ID):
		return _fail("pending_or_exhausted")
	if (snapshot.get("stride") != Owner.OBSERVATION_STRIDE
		or not snapshot.get("body_ids") is PackedInt64Array or not snapshot.get("states") is PackedFloat64Array):
		return _fail("observation")
	var ids: PackedInt64Array = snapshot.body_ids
	var states: PackedFloat64Array = snapshot.states
	if ids.is_empty() or states.size() != ids.size() * Owner.OBSERVATION_STRIDE:
		return _fail("observation")
	for value: float in states:
		if not is_finite(value):
			return _fail("observation")
	var origins: Dictionary = {}
	for i: int in range(ids.size()):
		if not _id(ids[i]) or ids[i] == 0 or origins.has(ids[i]):
			return _fail("roster")
		var k: int = i * Owner.OBSERVATION_STRIDE
		origins[ids[i]] = Vector2(states[k], states[k + 1])
	if intents.is_empty() or intents.size() > Owner.MAX_COMMANDS:
		return _fail("capacity")
	var commands: Array[Dictionary] = []
	for raw: Variant in intents:
		if not raw is Dictionary:
			return _fail("body_identity")
		var row: Dictionary = raw
		if not _id(row.get("body_id")) or not origins.has(row.body_id):
			return _fail("body_identity")
		match row.get("kind"):
			"central_wrench", "central_impulse":
				if (not _keys(row, ["kind", "body_id", "vector", "torque"])
					or not _vector(row.get("vector")) or not _scalar(row.get("torque"))):
					return _fail("wrench")
				var kind: String = "force" if row.kind == "central_wrench" else "impulse"
				var command: Dictionary = {"kind": kind, "body_id": row.body_id, "torque": float(row.torque)}
				command[kind] = Vector2(row.vector)
				commands.append(command)
			"point_force", "point_impulse":
				if (not _keys(row, ["kind", "body_id", "vector", "point"])
					or not _vector(row.get("vector")) or not row.get("point") is Vector2
					or not row.point.is_finite()):
					return _fail("point")
				# Use world-axis offset from BODY ORIGIN. Backend supplies COM.
				var offset: Vector2 = row.point - origins[row.body_id]
				if not _vector(offset):
					return _fail("offset")
				var kind: String = "force" if row.kind == "point_force" else "impulse"
				var command: Dictionary = {"kind": kind + "_at", "body_id": row.body_id, "offset": offset}
				command[kind] = Vector2(row.vector)
				commands.append(command)
			"torque":
				if not _keys(row, ["kind", "body_id", "torque"]) or not _scalar(row.get("torque")):
					return _fail("torque")
				commands.append({"kind": "torque", "body_id": row.body_id, "torque": float(row.torque)})
			_:
				return _fail("unsupported_operation")
	return {"ok": true, "envelope": {"generation": snapshot.generation,
		"sequence": status.accepted_sequence + 1, "target_step": snapshot.step + 1, "commands": commands}}
