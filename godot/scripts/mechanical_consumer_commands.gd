extends RefCounted

# Shared value translation for consumer forces. This file never owns a body,
# touches native material, queries a live space or advances a solver. The live
# binding in mechanical_consumer_adapter.gd authenticates these captured values.
const Owner = preload("res://scripts/rapier_owned_session.gd")
const Semantic = preload("res://scripts/rapier_semantic_reconstruction.gd")


static func fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "dispatch_required": false}


static func number(value: Variant, low: float = -Owner.MAX_COMMAND_COMPONENT,
		high: float = Owner.MAX_COMMAND_COMPONENT) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) \
		and float(value) >= low and float(value) <= high


static func vector(value: Variant) -> bool:
	return typeof(value) == TYPE_VECTOR2 and value.is_finite() \
		and number(value.x) and number(value.y)


static func keys(value: Dictionary, names: Array) -> bool:
	if value.size() != names.size():
		return false
	for name: String in names:
		if not value.has(name):
			return false
	return true


static func _counter(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and value >= 0 and value <= Owner.MAX_ID


static func frame(snapshot: Dictionary, status: Dictionary,
		configuration: Dictionary) -> Dictionary:
	if snapshot.get("schema") != 1 or snapshot.get("retired", true) != false \
		or status.get("retired", true) != false:
		return fail("owner")
	for value: Variant in [snapshot.get("generation"), snapshot.get("step"),
		snapshot.get("applied_sequence"), status.get("generation"),
		status.get("completed_step"), status.get("published_step"),
		status.get("accepted_sequence"), status.get("dispatched_sequence"),
		status.get("published_sequence"), status.get("retained_count")]:
		if not _counter(value):
			return fail("identity")
	if snapshot.generation == 0 or snapshot.generation != status.generation \
		or snapshot.step != status.completed_step or snapshot.step != status.published_step:
		return fail("stale_frontier")
	if status.get("dynamic_roster", false):
		if not _counter(status.get("roster_revision")) or status.roster_revision <= 0 \
			or status.roster_revision != snapshot.get("roster_revision"):
			return fail("roster_frontier")
	var settled: Variant = status.get("settled_sequence", status.dispatched_sequence)
	var cancelled: Variant = status.get("cancelled_sequence", 0)
	if not _counter(settled) or not _counter(cancelled) \
		or settled != maxi(int(status.dispatched_sequence), int(cancelled)):
		return fail("settled_sequence")
	# Cancellation settles accepted work without pretending it was dispatched.
	# The completed physical publication still names the last real dispatch.
	if status.retained_count != 0 or status.accepted_sequence != settled \
		or status.dispatched_sequence != status.published_sequence \
		or status.published_sequence != snapshot.applied_sequence \
		or status.accepted_sequence == Owner.MAX_ID or snapshot.step == Owner.MAX_ID:
		return fail("pending_or_exhausted")
	var reason: String = Semantic.validate(configuration)
	if not reason.is_empty():
		return fail("configuration_" + reason)
	if configuration.source_generation != snapshot.generation \
		or configuration.source_step != snapshot.step \
		or configuration.fixed_delta != snapshot.get("fixed_delta"):
		return fail("configuration_frontier")
	var command_delta: float = float(configuration.fixed_delta)
	if status.has("command_boundary"):
		if not status.command_boundary is Dictionary:
			return fail("command_boundary_schema")
		var boundary: Dictionary = status.command_boundary
		for key: String in ["generation", "roster_revision", "interval_id", "segment_count", "completed_segments",
			"native_completed_segments", "native_lease", "native_generation"]:
			if not _counter(boundary.get(key)):
				return fail("command_boundary_identity")
		# RefCounted ObjectIDs are opaque signed 64-bit values in GDScript; the
		# high-bit instance flag must not be treated as a bounded owner counter.
		if typeof(boundary.get("native_instance_id")) != TYPE_INT:
			return fail("command_boundary_instance")
		if boundary.generation != snapshot.generation or boundary.roster_revision != status.get("roster_revision") \
			or boundary.get("phase") not in ["idle", "prepared"]:
			return fail("command_boundary_phase")
		if not number(boundary.get("command_delta"), 0.000001, 1.0):
			return fail("command_duration")
		command_delta = float(boundary.command_delta)
		if boundary.phase == "prepared":
			if boundary.segment_count < 1 or boundary.segment_count > 16 \
				or boundary.completed_segments >= boundary.segment_count \
				or boundary.native_completed_segments != boundary.completed_segments \
				or not number(boundary.get("interval_delta"), 0.000001, 1.0) \
				or not number(boundary.get("consumed_delta"), 0.0, 1.0) \
				or boundary.get("native_consumed_delta") != boundary.consumed_delta:
				return fail("command_segment_frontier")
			var expected_delta: float = float(boundary.interval_delta) - float(boundary.consumed_delta) \
				if boundary.completed_segments + 1 == boundary.segment_count else float(boundary.interval_delta) / int(boundary.segment_count)
			if command_delta != expected_delta:
				return fail("command_duration")
	if snapshot.get("stride") != Owner.OBSERVATION_STRIDE \
		or not snapshot.get("body_ids") is PackedInt64Array \
		or not snapshot.get("states") is PackedFloat64Array:
		return fail("observation")
	var ids: PackedInt64Array = snapshot.body_ids
	var states: PackedFloat64Array = snapshot.states
	if ids.size() != configuration.bodies.size() \
		or states.size() != ids.size() * Owner.OBSERVATION_STRIDE:
		return fail("roster")
	for value: float in states:
		if not is_finite(value):
			return fail("observation")
	var properties: Dictionary = {}
	for body: Dictionary in configuration.bodies:
		properties[body.id] = body
	var completed: Dictionary = {}
	for index: int in range(ids.size()):
		var id: int = ids[index]
		if completed.has(id) or not properties.has(id):
			return fail("roster")
		var at: int = index * Owner.OBSERVATION_STRIDE
		var body: Dictionary = properties[id]
		var pose: Transform2D = body.pose
		# Configuration comes from live, verified capture. It must describe the
		# same completed state, not raw edits made after the publication frontier.
		if pose.origin != Vector2(states[at], states[at + 1]) \
			or pose.get_rotation() != states[at + 2] \
			or body.velocity != Vector2(states[at + 3], states[at + 4]) \
			or float(body.omega) != states[at + 5] \
			or not Semantic._same_float32(float(body.mass), states[at + 6]) \
			or (not body.static and bool(body.sleeping) != (states[at + 9] == 1.0)):
			return fail("configuration_observation_drift")
		# Static sleep is inapplicable in semantic capture. The selected backend
		# reports fixed bodies inactive/asleep in the raw observation field.
		completed[id] = {"pose": pose, "velocity": Vector2(body.velocity),
			"omega": float(body.omega), "mass": float(body.mass),
			"inertia": float(body.inertia), "com": Vector2(body.com),
			"static": bool(body.static), "sleeping": bool(body.sleeping)}
	return {"ok": true, "reason": "", "bodies": completed,
		"generation": snapshot.generation, "step": snapshot.step,
		"sequence": status.accepted_sequence + 1,
		"segment_delta": command_delta, "observation_delta": float(configuration.fixed_delta)}


static func build(snapshot: Dictionary, status: Dictionary,
		configuration: Dictionary, intents: Array) -> Dictionary:
	var admitted: Dictionary = frame(snapshot, status, configuration)
	if not admitted.ok:
		return admitted
	if intents.size() > Owner.MAX_COMMANDS:
		return fail("capacity")
	var commands: Array[Dictionary] = []
	for raw: Variant in intents:
		if not raw is Dictionary or not _counter(raw.get("body_id")) \
			or not admitted.bodies.has(raw.body_id):
			return fail("body_identity")
		var row: Dictionary = raw
		var body: Dictionary = admitted.bodies[row.body_id]
		if body.static:
			return fail("static_command_target")
		match row.get("kind"):
			"central_wrench", "central_impulse":
				if not keys(row, ["kind", "body_id", "vector", "torque"]) \
					or not vector(row.get("vector")) or not number(row.get("torque")):
					return fail("wrench")
				if row.vector == Vector2.ZERO and float(row.torque) == 0.0:
					continue
				var kind: String = "force" if row.kind == "central_wrench" else "impulse"
				var command: Dictionary = {"kind": kind, "body_id": row.body_id,
					"torque": float(row.torque)}
				command[kind] = Vector2(row.vector)
				commands.append(command)
			"point_force", "point_impulse", "local_force", "local_impulse", "offset_force", "offset_impulse":
				if not keys(row, ["kind", "body_id", "vector", "point"]) \
					or not vector(row.get("vector")) or not vector(row.get("point")):
					return fail("point")
				var pose: Transform2D = body.pose
				var applied: Vector2 = row.vector
				var offset: Vector2 = row.point
				if str(row.kind).begins_with("point_"):
					offset -= pose.origin
				elif str(row.kind).begins_with("local_"):
					offset = pose.basis_xform(offset)
					applied = pose.basis_xform(applied)
				if not vector(offset) or not vector(applied):
					return fail("transformed_point")
				if applied == Vector2.ZERO:
					continue
				var kind: String = "force" if str(row.kind).ends_with("force") else "impulse"
				# Offset is relative to BODY ORIGIN. The backend accounts for COM.
				var command: Dictionary = {"kind": kind + "_at", "body_id": row.body_id,
					"offset": offset}
				command[kind] = applied
				commands.append(command)
			"torque":
				if not keys(row, ["kind", "body_id", "torque"]) or not number(row.get("torque")):
					return fail("torque")
				if float(row.torque) != 0.0:
					commands.append({"kind": "torque", "body_id": row.body_id,
						"torque": float(row.torque)})
			"sleep":
				if not keys(row, ["kind", "body_id", "sleeping"]) or typeof(row.get("sleeping")) != TYPE_BOOL:
					return fail("sleep")
				if row.sleeping != body.sleeping:
					commands.append({"kind": "sleep", "body_id": row.body_id,
						"sleeping": row.sleeping})
			_:
				return fail("unsupported_operation")
	var result: Dictionary = {"ok": true, "reason": "", "dispatch_required": not commands.is_empty(),
		"command_count": commands.size(), "input_count": intents.size(),
		"segment_delta": admitted.segment_delta}
	if not commands.is_empty():
		result.envelope = {"generation": admitted.generation,
			"sequence": admitted.sequence, "target_step": admitted.step + 1,
			"commands": commands}
		if status.get("dynamic_roster", false):
			result.envelope["roster_revision"] = status.roster_revision
	return result


static func point_velocity(body: Dictionary, world_point: Vector2) -> Vector2:
	var lever: Vector2 = world_point - Transform2D(body.pose) * Vector2(body.com)
	return Vector2(body.velocity) + Vector2(-lever.y, lever.x) * float(body.omega)
