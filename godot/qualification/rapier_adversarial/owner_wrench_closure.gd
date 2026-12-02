extends RefCounted

# Additive warmed specimen. Never substitutes for first-input or mass mutation.
const MASS := 2.0
const INERTIA := 20.0
const IMPULSE := Vector2(12.0, -8.0)
const TORQUE := 40.0
const TURN := 30
const STEPS := 90
const VE := 0.001
const PE := 0.02
const AE := 0.002
const OE := 0.0001
const FAULTS := ["omit", "refuse", "wrong_body", "late", "stale", "dropped"]
var cfg: Dictionary
var session: RefCounted
var generation: int = 0
var sequence: int = 0
var before: Dictionary = {}
var prior: Dictionary = {}
var fault: String = ""
var witnessed: int = 0
var submitted: int = 0

static func _row(id: String, adapters: Array) -> Dictionary:
	return {"id": id, "lane": "flight_water", "steps": STEPS, "minimum_steps": STEPS,
		"minimum_bodies": 2, "adapters": adapters, "expected": "pass",
		"description": "Signed velocity and warmed central impulse plus independent torque; physical and publication witnesses",
		"wrench_tick": TURN, "linear_epsilon": VE, "angular_epsilon": VE,
		"position_epsilon": PE, "angle_epsilon": AE, "publication_epsilon": OE,
		"tags": ["commands", "torque", "publication"]}

static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [_row("wrench_direct_reference", ["direct"]), _row("wrench_owned_reference", ["owned"]), _row("wrench_direct_offset_reference", ["direct"])]
	for treatment: String in FAULTS:
		var row: Dictionary = _row("wrench_owned_" + treatment + "_control", ["owned"])
		row.expected = "fail"
		row["fault"] = treatment
		row["control_for"] = "wrench_owned_reference"
		row.tags.append("hostile_control")
		var codes: Array = ["wrench_linear", "wrench_angular", "wrench_translation", "wrench_rotation"]
		if treatment in ["omit", "refuse", "late"]:
			codes.append("wrench_consumption")
		if treatment == "stale":
			codes = ["wrench_publication_identity", "wrench_publication_state"]
		row["expected_failure_codes"] = codes
		rows.append(row)
	return rows

func _id(index: int) -> String:
	return "wrench_%04d" % index

func _linear(index: int) -> Vector2:
	return Vector2(3.0, -2.0) if index % 2 == 0 else Vector2(-2.0, 4.0)

func _angular(index: int) -> float:
	return 0.25 if index % 2 == 0 else -0.5

func configure(lab, config: Dictionary) -> void:
	cfg = config
	fault = str(cfg.get("fault", ""))
	for index: int in range(int(cfg.bodies)):
		lab.check(lab.add_body(_id(index), {"position": Vector2((index % 32) * 24, floori(float(index) / 32) * 24),
			"mass": MASS, "inertia": INERTIA, "gravity_scale": 0.0, "can_sleep": false,
			"collision_layer": 0, "collision_mask": 0,
			"shapes": [{"kind": "box", "size": Vector2(4, 4)}]}), "wrench_created")
	if cfg.adapter == "owned":
		var ready: bool = lab.prepare_adapter()
		lab.check(ready, "wrench_owner_ready")
		if ready:
			session = lab._adapter
			generation = int(session.call("generation"))
			lab.check(generation > 0, "wrench_generation")
	lab.metric("wrench_registration", {"impulse": IMPULSE, "torque": TORQUE, "turn": TURN,
		"mass": MASS, "inertia": INERTIA, "velocity_turn": 1,
		"scope": "central impulse plus explicit torque; no public application-point API; warmed mass properties"})

func _projection(lab) -> Dictionary:
	var result: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var s: Dictionary = lab.state(_id(index))
		if not s.is_empty():
			result[_id(index)] = {"position": s.position, "velocity": s.velocity, "angle": s.angle,
				"angular_velocity": s.angular_velocity, "mass": s.mass, "sleeping": s.sleeping}
	return result

func before_step(lab, tick: int) -> void:
	before = _projection(lab)
	if cfg.adapter == "owned" and session == null:
		return
	if session != null:
		prior = session.call("observe")
	var commands: Array = []
	if tick == 1:
		for index: int in range(int(cfg.bodies)):
			commands.append({"kind": "velocity", "body_id": index + 1, "linear": _linear(index), "angular": _angular(index)})
	elif tick == TURN or (fault == "late" and tick == TURN + 1):
		if fault in ["omit", "late"] and tick == TURN:
			lab._event("wrench_deliberate_omission", {"tick": tick, "treatment": fault})
			return
		commands.append({"kind": "impulse", "body_id": 2 if fault == "wrong_body" else 1, "impulse": IMPULSE, "torque": TORQUE})
	if commands.is_empty():
		return
	if session == null:
		for command: Dictionary in commands:
			if command.kind == "velocity":
				lab.set_velocity(_id(int(command.body_id) - 1), command.linear, command.angular)
			elif cfg.id == "wrench_direct_offset_reference":
				# Public Godot server API, global-axis offset from body origin. The
				# centered box COM is at the origin and (-5,0) cross (12,-8) = 40.
				var body: RigidBody2D = lab._bodies[_id(int(command.body_id) - 1)]
				var offset := Vector2(-5.0, 0.0)
				lab.check(is_instance_valid(body) and absf(offset.cross(IMPULSE) - TORQUE) <= VE,
					"wrench_offset_geometry", {"offset": offset, "impulse": IMPULSE})
				PhysicsServer2D.body_apply_impulse(body.get_rid(), command.impulse, offset)
				lab._event("wrench_offset_stimulus", {"tick": tick, "offset": offset, "impulse": command.impulse})
			else:
				lab.apply_impulse(_id(int(command.body_id) - 1), command.impulse, command.torque)
		lab._event("wrench_direct_stimulus", {"tick": tick, "commands": commands})
		return
	var rejected: bool = fault == "refuse" and tick == TURN
	var admission: Dictionary = session.call("submit_commands", {"generation": generation + (1 if rejected else 0),
		"sequence": sequence + 1, "target_step": int(session.call("next_step")), "commands": commands})
	if rejected:
		lab.check(admission.get("accepted") == false and admission.get("reason") == "generation",
			"wrench_refusal_exercised", {"admission": admission})
	else:
		var accepted: bool = admission.get("accepted") == true and int(admission.get("command_count", -1)) == commands.size()
		lab.check(accepted, "wrench_admission", {"tick": tick, "admission": admission})
		if accepted:
			sequence += 1
			submitted += 1
			if fault == "dropped" and tick == TURN:
				# Deliberate test-only mutation of this pinned owner implementation.
				# Preserve count, slot, generation, sequence and acceptance; discard
				# only the physical payload before consumption. Never production code.
				var queue: Variant = session.get("_queued_commands")
				var original_ok: bool = queue is Array and queue.size() == 1 and queue[0] is Dictionary \
					and queue[0].get("kind") == "impulse" and queue[0].get("slot") == 0 \
					and queue[0].get("impulse") == IMPULSE and queue[0].get("torque") == TORQUE
				lab.check(original_ok, "wrench_queue_original", {"tick": tick})
				if original_ok:
					var item: Dictionary = queue[0]
					item["impulse"] = Vector2.ZERO
					item["torque"] = 0.0
					var readback: Array = session.get("_queued_commands")
					lab.check(readback.size() == 1 and readback[0].get("slot") == 0 \
						and readback[0].get("impulse") == Vector2.ZERO and readback[0].get("torque") == 0.0,
						"wrench_queue_injection", {"tick": tick})
					lab._event("wrench_accepted_payload_discarded", {"tick": tick, "sequence": sequence})
	lab.check(_projection(lab) == before and session.call("observe") == prior, "wrench_deferred", {"tick": tick})
	lab._event("wrench_submission", {"tick": tick, "commands": commands, "admission": admission})

func _expected(index: int, tick: int, old: Dictionary, injected: bool) -> Dictionary:
	var v: Vector2 = old.velocity
	var w: float = float(old.angular_velocity)
	if tick == 1:
		v = _linear(index)
		w = _angular(index)
	var target: int = 0
	var delivery: int = TURN
	if injected:
		if fault == "wrong_body":
			target = 1
		elif fault == "late":
			delivery += 1
		elif fault in ["omit", "refuse", "dropped"]:
			delivery = -1
	if tick == delivery and index == target:
		v += IMPULSE / MASS
		w += TORQUE / INERTIA
	return {"velocity": v, "angular": w}

func after_step(lab, tick: int) -> void:
	if cfg.adapter == "owned" and session == null:
		return
	var actual: Dictionary = _projection(lab)
	if session != null:
		var outcome: Dictionary = session.call("outcome")
		var count: int = int(cfg.bodies) if tick == 1 else (1 if tick == TURN else 0)
		lab.check(int(outcome.get("command_count", -1)) == count and int(outcome.get("applied_sequence", -1)) == sequence,
			"wrench_consumption", {"tick": tick, "outcome": outcome})
	var injection_ok: bool = true
	for index: int in range(int(cfg.bodies)):
		var id: String = _id(index)
		var old: Dictionary = before.get(id, {})
		var now: Dictionary = actual.get(id, {})
		lab.check(not old.is_empty() and not now.is_empty(), "wrench_state_available", {"id": id})
		if old.is_empty() or now.is_empty():
			injection_ok = false
			continue
		var expected: Dictionary = _expected(index, tick, old, false)
		var detail: Dictionary = {"tick": tick, "id": id, "expected": expected,
			"linear": now.velocity, "angular": now.angular_velocity, "position": now.position, "angle": now.angle}
		lab.check(Vector2(now.velocity).distance_to(expected.velocity) <= VE, "wrench_linear", detail)
		lab.check(absf(float(now.angular_velocity) - float(expected.angular)) <= VE, "wrench_angular", detail)
		lab.check(Vector2(now.position).distance_to(Vector2(old.position) + Vector2(expected.velocity) * lab.dt) <= PE,
			"wrench_translation", detail)
		var angle_error: float = wrapf(float(now.angle) - float(old.angle) - float(expected.angular) * lab.dt, -PI, PI)
		lab.check(absf(angle_error) <= AE, "wrench_rotation", detail)
		if not fault.is_empty() and fault != "stale":
			var treatment: Dictionary = _expected(index, tick, old, true)
			injection_ok = injection_ok and Vector2(now.velocity).distance_to(treatment.velocity) <= VE
			injection_ok = injection_ok and absf(float(now.angular_velocity) - float(treatment.angular)) <= VE
	if session != null:
		var fresh: Dictionary = session.call("observe")
		var stale: bool = fault == "stale" and tick == TURN
		_publication(lab, prior if stale else fresh, actual)
		if stale:
			injection_ok = int(fresh.get("step", -1)) == lab.step_index and int(prior.get("step", -1)) == lab.step_index - 1
	if not fault.is_empty() and (tick == TURN or (fault == "late" and tick == TURN + 1)):
		lab.check(injection_ok, "wrench_control_witness", {"tick": tick, "fault": fault})
		witnessed += 1

func _publication(lab, observation: Dictionary, actual: Dictionary) -> void:
	var valid: bool = observation.get("schema") == 1 and observation.get("stride") == 10 \
		and observation.get("retired") == false and typeof(observation.get("body_ids")) == TYPE_PACKED_INT64_ARRAY \
		and typeof(observation.get("states")) == TYPE_PACKED_FLOAT64_ARRAY
	lab.check(valid, "wrench_publication_schema")
	if not valid:
		return
	lab.check(observation.get("generation") == generation and observation.get("step") == lab.step_index \
		and observation.get("applied_sequence") == sequence and absf(float(observation.get("fixed_delta", NAN)) - lab.dt) <= 0.000000001,
		"wrench_publication_identity")
	var ids: PackedInt64Array = observation.body_ids
	var values: PackedFloat64Array = observation.states
	var complete: bool = ids.size() == int(cfg.bodies) and values.size() == 10 * ids.size()
	lab.check(complete, "wrench_publication_shape")
	if not complete:
		return
	var seen: Dictionary = {}
	for slot: int in range(ids.size()):
		var logical_id: int = ids[slot]
		var id: String = _id(logical_id - 1)
		var identified: bool = logical_id > 0 and logical_id <= int(cfg.bodies) and not seen.has(logical_id) and actual.has(id)
		lab.check(identified, "wrench_publication_body")
		if not identified:
			continue
		seen[logical_id] = true
		var s: Dictionary = actual[id]
		var expected: Array = [s.position.x, s.position.y, s.angle, s.velocity.x, s.velocity.y,
			s.angular_velocity, s.mass, 4.0, 4.0, 1.0 if s.sleeping else 0.0]
		var agrees: bool = true
		for component: int in range(10):
			var v: float = values[slot * 10 + component]
			agrees = agrees and is_finite(v) and absf(v - float(expected[component])) <= OE
		lab.check(agrees, "wrench_publication_state", {"body_id": logical_id})

func finish(lab) -> void:
	lab.check(lab.step_index >= STEPS, "wrench_duration")
	if cfg.adapter == "owned":
		var batches: int = 1 if fault in ["omit", "refuse"] else 2
		lab.check(submitted == batches, "wrench_submission_coverage", {"submitted": submitted})
	if not fault.is_empty():
		lab.check(witnessed == (2 if fault == "late" else 1), "wrench_control_coverage")
	session = null
