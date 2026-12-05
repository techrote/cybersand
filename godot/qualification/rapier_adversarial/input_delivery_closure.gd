extends RefCounted

# Separate from all frozen warm and first-input failure registrations.
# Centered bodies, isolated inactive space, exactly one integration per turn.
const MASS := 2.0
const INERTIA := 20.0
const STEPS := 8
const VE := 0.001
const PE := 0.02
const AE := 0.002
const OE := 0.0001
const DT := 1.0 / 60.0
const COLD_CASES := [
	["input_cold_direct_auto_com_central", "direct", "auto_com", "central"],
	["input_cold_direct_custom_central", "direct", "custom_both", "central"],
	["input_cold_direct_auto_com_offset", "direct", "auto_com", "offset"],
	["input_cold_direct_custom_offset", "direct", "custom_both", "offset"],
	["input_cold_direct_auto_com_force", "direct", "auto_com", "force"],
	["input_cold_direct_custom_force", "direct", "custom_both", "force"],
	["input_cold_owned_auto_com_central", "owned", "auto_com", "central"],
	["input_cold_owned_custom_central", "owned", "custom_both", "central"],
	["input_cold_direct_post_attach_central","direct","custom_after_attach","central"],
	["input_cold_direct_post_attach_offset","direct","custom_after_attach","offset"],
	["input_cold_direct_post_attach_force","direct","custom_after_attach","force"],
	["input_cold_owned_post_attach_central","owned","custom_after_attach","central"],
	["input_cold_direct_custom_velocity","direct","custom_both","velocity"],
	["input_cold_owned_custom_velocity","owned","custom_both","velocity"]
]
const QUEUE_CASES := ["reference", "sham", "caller_mutation", "drop_linear", "drop_torque", "drop_both", "skip_sham", "skip_call"]

var cfg: Dictionary
var session: RefCounted
var generation: int = 0
var sequence: int = 0
var rows: Array = []
var turn: Dictionary = {}
var input_tick: int = 0
var recovery_tick: int = 1

static func _row(id: String, adapter: String, props: String, input_kind: String, mode: String, treatment: String) -> Dictionary:
	return {"id": id, "lane": "flight_water", "steps": STEPS, "minimum_steps": STEPS,
		"minimum_bodies": 2, "adapters": [adapter], "expected": "pass",
		"description": "Cold first input or isolated two-body delivery audit; no hidden integration",
		"input_properties": props, "input_kind": input_kind, "input_mode": mode, "input_treatment": treatment,
		"linear_epsilon": VE, "position_epsilon": PE, "angle_epsilon": AE, "publication_epsilon": OE,
		"tags": ["first_input", "delivery", "wrench", "physics"]}

static func cases() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c: Array in COLD_CASES:
		result.append(_row(c[0], c[1], c[2], c[3], "cold", "reference"))
	for treatment: String in QUEUE_CASES:
		var row: Dictionary = _row("input_queue_" + treatment, "owned", "auto_com", "central", "queue", treatment)
		var codes: Array = []
		if treatment in ["drop_linear", "drop_both", "skip_call"]:
			codes.append_array(["input_delivery_linear", "input_delivery_translation"])
		if treatment in ["drop_torque", "drop_both", "skip_call"]:
			codes.append_array(["input_delivery_angular", "input_delivery_rotation"])
		if not codes.is_empty():
			row["expected"] = "fail"
			row["control_for"] = "input_queue_skip_sham" if treatment == "skip_call" else "input_queue_reference"
			row["expected_failure_codes"] = codes
			row.tags.append("hostile_control")
		result.append(row)
	return result

func _id(index: int) -> String:
	return "input_%04d" % index

func _record(lab) -> Array:
	var result: Array = []
	for index: int in range(int(cfg.bodies)):
		var s: Dictionary = lab.state(_id(index))
		if s.is_empty():
			continue
		result.append({"id": index + 1, "position": s.position, "angle": s.angle,
			"velocity": s.velocity, "angular": s.angular_velocity, "sleeping": s.sleeping,
			"mass": s.mass, "inertia": s.inertia, "com": s.center_of_mass,
			"inverse_mass": s.inverse_mass, "inverse_inertia": s.inverse_inertia})
	return result

func _physical_projection(states: Array) -> Array:
	var result: Array = []
	for s: Dictionary in states:
		result.append([s.id, s.position, s.angle, s.velocity, s.angular, s.sleeping])
	return result

func _publication() -> Dictionary:
	var o: Dictionary = session.call("observe")
	var result: Dictionary = o.duplicate(true)
	result["body_ids"] = Array(o.get("body_ids", PackedInt64Array()))
	result["states"] = Array(o.get("states", PackedFloat64Array()))
	return result

func _commands(recovery: bool) -> Array:
	if recovery:
		return [{"kind": "impulse", "body_id": 1, "impulse": Vector2(-2, 4), "torque": -10.0},
			{"kind": "impulse", "body_id": 2, "impulse": Vector2(4, 2), "torque": 20.0}]
	if cfg.input_kind == "velocity":
		return [{"kind": "velocity", "body_id": 1, "linear": Vector2(6, -4), "angular": 2.0},
			{"kind": "velocity", "body_id": 2, "linear": Vector2(-2, 3), "angular": -1.0}]
	return [{"kind": "impulse", "body_id": 1, "impulse": Vector2(12, -8), "torque": 40.0},
		{"kind": "impulse", "body_id": 2, "impulse": Vector2(-4, 6), "torque": -20.0}]

func _canonical(commands: Array) -> Array:
	var out: Array = []
	for command: Dictionary in commands:
		if command.kind == "velocity":
			out.append({"kind": command.kind, "slot": int(command.body_id) - 1,
				"linear": command.linear, "angular": command.angular})
		else:
			out.append({"kind": command.kind, "slot": int(command.body_id) - 1,
				"impulse": command.impulse, "torque": command.torque})
	return out

func _queue() -> Array:
	var value: Variant = session.get("_queued_commands")
	return value.duplicate(true) if value is Array else []

func _skip_wrapper() -> bool:
	return cfg.input_treatment in ["skip_sham", "skip_call"]

func configure(lab, config: Dictionary) -> void:
	cfg = config
	if cfg.input_mode == "queue":
		input_tick = 2
		recovery_tick = 4
	for index: int in range(int(cfg.bodies)):
		var spec: Dictionary = {"position": Vector2((index % 32) * 24, floori(float(index) / 32) * 24),
			"mass": MASS, "inertia": INERTIA, "gravity_scale": 0.0, "can_sleep": false,
			"collision_layer": 0, "collision_mask": 0,
			"shapes": [{"kind": "box", "size": Vector2(4, 4)}]}
		if cfg.input_properties == "custom_both":
			spec["center_of_mass"] = Vector2.ZERO
		if cfg.input_properties == "custom_after_attach":
			spec.erase("inertia")
		var created: bool = lab.add_body(_id(index), spec)
		lab.check(created, "input_body_created")
		if created and cfg.input_properties == "custom_after_attach":
			lab.set_inertia(_id(index), INERTIA)
			lab.set_center_of_mass(_id(index), Vector2.ZERO)
			var authored: Dictionary = lab.state(_id(index))
			lab.check(lab.step_index == 0 and absf(float(authored.inertia) - INERTIA) <= VE and Vector2(authored.center_of_mass).length() <= VE,
				"input_authored_after_attach")
			lab._event("input_properties_after_attach", {"id": index + 1, "inertia": INERTIA, "com": Vector2.ZERO})
	if cfg.adapter == "owned":
		var ready: bool = false
		if _skip_wrapper():
			# Only the two explicitly labelled subclass treatments use this path.
			# Construct the same membership exactly once, without a warm-up step.
			var start: int = Time.get_ticks_usec()
			var script: Script = load("res://qualification/rapier_adversarial/input_drop_owner.gd")
			if script != null:
				lab._adapter = script.new()
				var members: Array[RigidBody2D] = []
				var sizes := PackedVector2Array()
				for index: int in range(int(cfg.bodies)):
					members.append(lab._bodies[_id(index)])
					sizes.append(Vector2(4, 4))
				var error: int = lab._adapter.call("initialize", lab._space, members, sizes)
				ready = error == OK
				if ready:
					lab._adapter_dirty = false
					lab.counts.adapter_rebuilds += 1
					var elapsed: int = Time.get_ticks_usec() - start
					lab.costs.reconstruction += elapsed
					lab.costs.reconstruction_max = maxi(lab.costs.reconstruction_max, elapsed)
		else:
			ready = lab.prepare_adapter()
		lab.check(ready, "input_owner_ready")
		if ready:
			session = lab._adapter
			generation = int(session.call("generation"))
			lab.check(generation > 0 and int(session.call("next_step")) == 1, "input_owner_initial_generation")
	lab.check(lab.step_index == 0, "input_initial_no_steps")
	lab.check(not PhysicsServer2D.space_is_active(lab._space), "input_space_inactive")
	lab.metric("input_delivery_registration", {"mass": MASS, "inertia": INERTIA,
		"input_tick": input_tick, "recovery_tick": recovery_tick, "dt": DT,
		"mode": cfg.input_mode, "properties": cfg.input_properties, "input_kind": cfg.input_kind,
		"treatment": cfg.input_treatment, "wrapper": _skip_wrapper()})

func before_step(lab, tick: int) -> void:
	var before: Array = _record(lab)
	turn = {"tick": tick, "completed_before": lab.step_index, "before": before, "submitted": [],
		"queue_before": [], "queue_after": [], "caller_after": [], "admission": {},
		"owner_before": {}, "owner_after": {}, "immediate": []}
	lab.check(lab.step_index == tick and before.size() == int(cfg.bodies), "input_before_turn")
	if tick == 0:
		for s: Dictionary in before:
			lab.check(Vector2(s.velocity).length() <= VE and absf(float(s.angular)) <= VE and absf(float(s.angle)) <= AE,
				"input_initial_rest", {"state": s})
	if cfg.adapter == "owned" and session == null:
		return
	if session != null:
		turn.owner_before = _publication()
		lab.check(int(session.call("next_step")) == tick + 1 and int(turn.owner_before.step) == tick,
			"input_owner_before_step")
		lab.check(_queue().is_empty(), "input_empty_queue_before")
	if tick != input_tick and tick != recovery_tick:
		return
	var commands: Array = _commands(tick == recovery_tick)
	turn.submitted = commands.duplicate(true)
	if session == null:
		for command: Dictionary in commands:
			var id: String = _id(int(command.body_id) - 1)
			if command.kind == "velocity":
				lab.set_velocity(id, command.linear, float(command.angular))
				continue
			var rid: RID = lab._bodies[id].get_rid()
			var impulse: Vector2 = command.impulse
			var offset: Vector2 = Vector2(-5, 0) if command.body_id == 1 else Vector2(0, -5)
			if tick == recovery_tick and command.body_id == 1:
				offset = Vector2(-2.5, 0)
			lab.check(absf(offset.cross(impulse) - float(command.torque)) <= VE, "input_lever_arm")
			if cfg.input_kind == "force":
				PhysicsServer2D.body_apply_force(rid, impulse / DT, offset)
			elif cfg.input_kind == "offset":
				PhysicsServer2D.body_apply_impulse(rid, impulse, offset)
			else:
				lab.apply_impulse(id, impulse, float(command.torque))
		turn.immediate = _record(lab)
	else:
		var admission: Dictionary = session.call("submit_commands", {"generation": generation,
			"sequence": sequence + 1, "target_step": tick + 1, "commands": commands})
		turn.admission = admission.duplicate(true)
		var accepted: bool = admission.get("accepted") == true and admission.get("reason") == "queued" \
			and int(admission.get("generation", -1)) == generation and int(admission.get("sequence", -1)) == sequence + 1 \
			and int(admission.get("target_step", -1)) == tick + 1 and int(admission.get("command_count", -1)) == 2
		lab.check(accepted, "input_admission_identity")
		if accepted:
			sequence += 1
		turn.queue_before = _queue()
		var canonical: Array = _canonical(turn.submitted)
		lab.check(turn.queue_before == canonical, "input_queue_original")
		var intended: Array = canonical.duplicate(true)
		var treatment: String = str(cfg.input_treatment)
		if tick == input_tick:
			var queue: Variant = session.get("_queued_commands")
			if treatment in ["sham", "drop_linear", "drop_torque", "drop_both"] and queue is Array and queue.size() == 2:
				var item: Dictionary = queue[0]
				if treatment in ["drop_linear", "drop_both"]:
					intended[0].impulse = Vector2.ZERO
				if treatment in ["drop_torque", "drop_both"]:
					intended[0].torque = 0.0
				item["impulse"] = intended[0].impulse
				item["torque"] = intended[0].torque
			if treatment == "caller_mutation":
				commands[0].impulse = Vector2.ZERO
				commands[0].torque = 0.0
				commands[0].body_id = 2
			if treatment == "skip_call":
				session.set("audit_armed", true)
		turn.caller_after = commands.duplicate(true)
		turn.queue_after = _queue()
		lab.check(turn.queue_after == intended, "input_queue_treatment")
		lab.check(_physical_projection(_record(lab)) == _physical_projection(before) and _publication() == turn.owner_before,
			"input_admission_deferred")
		turn.immediate = _record(lab)
	lab._event("input_delivery_submission", {"tick": tick, "mode": cfg.input_mode, "treatment": cfg.input_treatment,
		"commands": turn.submitted, "admission": turn.admission, "queue_before": turn.queue_before,
		"queue_after": turn.queue_after, "caller_after": turn.caller_after})

func _delta(command: Array, id: int, old: Dictionary) -> Vector3:
	for row: Dictionary in command:
		if row.body_id == id:
			if row.kind == "velocity":
				var change: Vector2 = Vector2(row.linear) - Vector2(old.velocity)
				return Vector3(change.x, change.y, float(row.angular) - float(old.angular))
			var v: Vector2 = row.impulse / MASS
			return Vector3(v.x, v.y, float(row.torque) / INERTIA)
	return Vector3.ZERO

func _checks(lab, before: Dictionary, after: Dictionary, delta: Vector3, prefix: String, motion: bool) -> void:
	var v: Vector2 = Vector2(before.velocity) + Vector2(delta.x, delta.y)
	var w: float = float(before.angular) + delta.z
	var detail: Dictionary = {"tick": turn.tick, "id": before.id,
		"linear_delta": Vector2(after.velocity) - Vector2(before.velocity),
		"angular_delta": float(after.angular) - float(before.angular),
		"expected_linear_delta": Vector2(delta.x, delta.y), "expected_angular_delta": delta.z}
	lab.check(Vector2(after.velocity).distance_to(v) <= VE, prefix + "_linear", detail)
	lab.check(absf(float(after.angular) - w) <= VE, prefix + "_angular", detail)
	if motion:
		lab.check(Vector2(after.position).distance_to(Vector2(before.position) + v * DT) <= PE,
			prefix + "_translation", detail)
		var e: float = wrapf(float(after.angle) - float(before.angle) - w * DT, -PI, PI)
		lab.check(absf(e) <= AE, prefix + "_rotation", detail)

func after_step(lab, tick: int) -> void:
	var actual: Array = _record(lab)
	turn["completed_after"] = lab.step_index
	turn["after"] = actual
	turn["outcome"] = {}
	turn["queue_remaining"] = []
	turn["wrapper_skipped"] = []
	turn["wrapper_forwarded"] = []
	if cfg.adapter == "owned" and session == null:
		return
	lab.check(lab.step_index == tick + 1 and actual.size() == int(cfg.bodies), "input_after_turn")
	if session != null:
		turn.outcome = session.call("outcome")
		turn.owner_after = _publication()
		turn.queue_remaining = _queue()
		var count: int = 2 if tick == input_tick or tick == recovery_tick else 0
		var o: Dictionary = turn.outcome
		lab.check(o.get("accepted") == true and o.get("reason") == "stepped" and int(o.get("generation", -1)) == generation \
			and int(o.get("step", -1)) == tick + 1 and int(o.get("command_count", -1)) == count \
			and int(o.get("applied_sequence", -1)) == sequence, "input_consumption_identity")
		lab.check(turn.queue_remaining.is_empty(), "input_queue_drained")
		var pub: Dictionary = turn.owner_after
		lab.check(pub.get("schema") == 1 and pub.get("stride") == 10 and pub.get("retired") == false \
			and pub.get("generation") == generation and pub.get("step") == tick + 1 and pub.get("applied_sequence") == sequence \
			and absf(float(pub.get("fixed_delta", NAN)) - DT) <= 0.000000001 \
			and pub.body_ids.size() == int(cfg.bodies) and pub.states.size() == int(cfg.bodies) * 10,
			"input_publication_identity")
		var seen: Dictionary = {}
		for slot: int in range(pub.body_ids.size()):
			var id: int = int(pub.body_ids[slot])
			var valid: bool = id > 0 and id <= actual.size() and not seen.has(id) and pub.states.size() >= (slot + 1) * 10
			lab.check(valid, "input_publication_body")
			if not valid:
				continue
			seen[id] = true
			var s: Dictionary = actual[id - 1]
			var expect: Array = [s.position.x, s.position.y, s.angle, s.velocity.x, s.velocity.y, s.angular, s.mass, 4.0, 4.0, 1.0 if s.sleeping else 0.0]
			var equal: bool = true
			for j: int in range(10):
				var v: float = float(pub.states[slot * 10 + j])
				equal = equal and is_finite(v) and absf(v - float(expect[j])) <= OE
			lab.check(equal, "input_publication_physics", {"id": id, "tick": tick})
		if _skip_wrapper():
			turn.wrapper_skipped = session.get("audit_skipped").duplicate(true)
			turn.wrapper_forwarded = session.get("audit_forwarded").duplicate(true)
	if turn.before.size() == actual.size():
		for index: int in range(actual.size()):
			var old: Dictionary = turn.before[index]
			var delta: Vector3 = _delta(turn.submitted, index + 1, old)
			var prefix: String = "input_coast"
			if tick == input_tick:
				prefix = "input_delivery" if index == 0 else "input_sentinel"
			elif tick == recovery_tick:
				prefix = "input_recovery"
			_checks(lab, old, actual[index], delta, prefix, true)
			if session == null and cfg.input_kind != "force" and tick in [input_tick, recovery_tick] and turn.immediate.size() == actual.size():
				var immediate_prefix: String = "input_immediate_first" if tick == input_tick else "input_immediate_recovery"
				_checks(lab, old, turn.immediate[index], delta, immediate_prefix, false)
			if cfg.input_mode == "queue" and tick == input_tick:
				var treated: Vector3 = delta
				if index == 0:
					if cfg.input_treatment in ["drop_linear", "drop_both", "skip_call"]:
						treated.x = 0.0
						treated.y = 0.0
					if cfg.input_treatment in ["drop_torque", "drop_both", "skip_call"]:
						treated.z = 0.0
				_checks(lab, old, actual[index], treated, "input_injection_witness", true)
	# Bind this independently read full projection to the ordinary harness sample.
	var projection: Array = []
	for s: Dictionary in actual:
		projection.append([_id(int(s.id) - 1), "dynamic", snappedf(s.position.x, 0.0001),
			snappedf(s.position.y, 0.0001), snappedf(float(s.angle), 0.0001), snappedf(s.velocity.x, 0.0001),
			snappedf(s.velocity.y, 0.0001), snappedf(float(s.angular), 0.0001), bool(s.sleeping), float(s.mass)])
	turn["state_serialized"] = JSON.stringify(projection)
	rows.append(turn.duplicate(true))
	lab._event("input_delivery_observed", {"tick": tick, "outcome": turn.outcome, "queue_remaining": turn.queue_remaining,
		"wrapper_skipped": turn.wrapper_skipped, "wrapper_forwarded": turn.wrapper_forwarded})

func finish(lab) -> void:
	lab.check(rows.size() == lab.step_index and lab.step_index >= STEPS, "input_duration")
	if session != null:
		lab.check(sequence == 2, "input_two_batches")
		if _skip_wrapper():
			var skipped: Array = session.get("audit_skipped")
			var forwarded: Array = session.get("audit_forwarded")
			var want_skip: bool = cfg.input_treatment == "skip_call"
			var complete: bool = skipped.size() == (1 if want_skip else 0) and forwarded.size() == (3 if want_skip else 4) and not bool(session.get("audit_armed"))
			if want_skip and skipped.size() == 1:
				complete = complete and skipped[0] == _canonical(_commands(false))[0]
			lab.check(complete, "input_wrapper_coverage")
	lab.metric("input_delivery_rows", rows)
	session = null
