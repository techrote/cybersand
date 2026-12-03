extends RefCounted

# Qualification apparatus only. Private context access below observes resource
# identity or injects an explicitly registered, bounded cleanup fault.
# No freed RID is queried. WeakRef witnesses cannot keep the subject alive.
const CYCLE_STEPS := 60
const MEMORY_WARMUP_CYCLES := 6
const POSITION_EPSILON := 0.05
const VELOCITY_EPSILON := 0.001
const LEASES_META: StringName = &"_cybersand_physics_space_leases_v1"

static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [
		{"id": "lifecycle_world_identity_reuse", "steps": 600, "minimum_steps": 180, "expected": "pass", "description": "Reuse identical logical IDs after complete World replacement; independently witness body, shape, viewport and World retirement and continued motion."},
		{"id": "lifecycle_retained_world_control", "steps": 180, "minimum_steps": 180, "expected": "fail", "control_for": "lifecycle_world_identity_reuse", "expected_failure_codes": ["lifecycle_world_retired"], "description": "Retain one old World2D after its logical bodies are gone; weak resource identity must expose the otherwise balanced cleanup."},
		{"id": "lifecycle_partial_cleanup_control", "steps": 180, "minimum_steps": 180, "expected": "fail", "control_for": "lifecycle_world_identity_reuse", "expected_failure_codes": ["lifecycle_body_retired", "lifecycle_shape_nodes_retired", "lifecycle_shape_resources_retired"], "description": "Hide one detached body from a teardown enumeration, observe the real survivor, then restore accounting and destroy it before continuing."},
		{"id": "lifecycle_admission_atomicity", "steps": 360, "minimum_steps": 180, "expected": "pass", "capacity_matches_bodies": true, "description": "At exact capacity, reject duplicate IDs and overflow without changing physical state; free and reuse one ID, reject again and continue motion across Worlds."},
		{"id": "lifecycle_sleeping_world_replacement", "steps": 600, "minimum_steps": 180, "expected": "pass", "description": "Replace an initially sleeping population repeatedly; prove the new World stays asleep until its own mass-scaled impulse and then actually moves."},
		{"id": "lifecycle_omitted_replacement_wake_control", "steps": 180, "minimum_steps": 180, "expected": "fail", "control_for": "lifecycle_sleeping_world_replacement", "expected_failure_codes": ["lifecycle_sleep_wake_applied", "lifecycle_motion_witness"], "description": "Omit the wake impulse in exactly one replacement World; an earlier successful wake cannot stand in for that generation's missing motion."},
		{"id": "lifecycle_owned_generation_fence", "steps": 360, "minimum_steps": 180, "expected": "pass", "adapters": ["owned"], "description": "Retired sessions refuse commands and stepping; stale generation and partly invalid batches leave replacement bodies unchanged, while subsequent valid commands move them."},
		{"id": "lifecycle_owned_stale_reroute_control", "steps": 180, "minimum_steps": 180, "expected": "fail", "adapters": ["owned"], "control_for": "lifecycle_owned_generation_fence", "expected_failure_codes": ["lifecycle_stale_generation_refused", "lifecycle_stale_command_no_effect", "lifecycle_motion_witness"], "description": "Deliberately relabel one stale command with the current generation; unchanged admission and motion oracles must reject the routing error."},
		{"id": "lifecycle_memory_soak", "steps": 3600, "minimum_steps": 720, "expected": "pass", "description": "Repeated constant-population Worlds with bounded observer state; independent resource retirement and online memory statistics without an invented leak threshold."}
	]
	for row: Dictionary in rows:
		row["lane"] = "destruction"
		row["minimum_bodies"] = 1
		row["static_overhead"] = 0
		row["streaming_observer"] = true
		row["sample_retention_limit"] = 0
		row["success_check_retention_limit"] = 64
		row["tags"] = ["lifecycle", "resource-identity", "bounded-observer"]
		if row.expected == "fail":
			row.tags.append("hostile_control")
		if row.id == "lifecycle_memory_soak":
			row.tags.append("soak")
			row["allow_frame_drains"] = true
	return rows

var _cfg: Dictionary
var _id := ""
var _n := 0
var _cycles := 0
var _faults := 0
var _expected_created := 0
var _expected_removed := 0
var _expected_refused := 0
var _body_origins: Dictionary = {}
var _oracle: Dictionary = {}
var _memory: Dictionary = {}
var _maximum_samples_retained := 0
var _maximum_checks_retained := 0
var _maximum_lifecycle_retained := 0
var _retirement_witnesses := 0
var _body_identity_changes := 0
var _motion_witnesses := 0
var _stale_attempts := 0
var _retired_attempts := 0
var _invalid_batches := 0
var _valid_commands := 0
var _retiring_queued_commands := 0
var _sleeping_windows := 0
var _wake_windows := 0
var _drain_requests := 0

func configure(lab, settings: Dictionary) -> void:
	_cfg = settings.duplicate(true)
	_id = str(settings.id)
	_n = int(settings.bodies)
	_record(_n >= 1, "lifecycle_population_nonempty")
	if _id == "lifecycle_admission_atomicity":
		_record(int(settings.capacity) == _n, "lifecycle_exact_capacity", {"bodies": _n, "capacity": settings.capacity})
	_populate(lab)
	lab.metric("lifecycle_registration", {"cycle_steps": CYCLE_STEPS, "memory_warmup_cycles": MEMORY_WARMUP_CYCLES, "position_epsilon_pixels": POSITION_EPSILON, "velocity_epsilon_pixels_per_second": VELOCITY_EPSILON, "observer_growth_policy": "fixed oracle keys, one-generation weak witnesses, online memory statistics; complete samples streamed by shared harness"})
	lab.metric("lifecycle_scope", "Isolated World/body identity, laboratory admission and opt-in owned-session command fencing. No ObjectShard ownership, native memory-accounting equivalence, or production architecture acceptance is claimed.")

func _body_spec(index: int) -> Dictionary:
	# All trajectories are parallel and separated. Contacts cannot substitute
	# for a motion witness, and world replacement restores bounded coordinates.
	return {"position": Vector2(0, index * 24.0), "velocity": Vector2.ZERO if _sleep_case() else Vector2(12, 0), "gravity_scale": 0.0, "mass": 1.0 + index % 3, "can_sleep": _sleep_case(), "sleeping": _sleep_case(), "ccd": true, "shapes": [{"kind": "box", "size": Vector2(4, 4)}]}

func _body_id(index: int) -> String:
	return "lifetime_%04d" % index

func _populate(lab) -> void:
	_body_origins.clear()
	for i: int in range(_n):
		var spec := _body_spec(i)
		_record(lab.add_body(_body_id(i), spec), "lifecycle_body_admitted", {"index": i})
		_body_origins[_body_id(i)] = spec.position
		_expected_created += 1
	_record(lab.body_ids().size() == _n, "lifecycle_population_exact")
	if _owned():
		_record(lab.prepare_adapter(), "lifecycle_owned_prepared")
		_check_leases(lab, 1, "lifecycle_current_lease_exact")

func before_step(lab, tick: int) -> void:
	if tick > 0 and tick % CYCLE_STEPS == 0:
		_replace_world(lab)
	var phase := tick % CYCLE_STEPS
	if _sleep_case() and phase == 30:
		if _id == "lifecycle_omitted_replacement_wake_control" and _cycles == 1:
			_faults += 1
		else:
			for i: int in range(_n):
				lab.apply_impulse(_body_id(i), Vector2(12.0 * (1.0 + i % 3), 0))
	if _id == "lifecycle_admission_atomicity":
		if phase == 5:
			_reject_without_mutation(lab, _body_id(0), "duplicate")
		if phase == 10 or phase == 21:
			_reject_without_mutation(lab, "overflow", "capacity")
		if phase == 20:
			_reuse_one_slot(lab)
	if _owned_case():
		if phase == 1:
			_submit_valid_velocity(lab, 24.0)
		if phase == 10:
			_reject_partial_batch(lab)
		if phase == 11:
			_submit_valid_velocity(lab, 24.0)

func after_step(lab, tick: int) -> void:
	var phase := tick % CYCLE_STEPS
	if phase in [0, 1, 10, 11, 21, 59]:
		_motion(lab, phase)
	if _sleep_case() and phase in [21, 30]:
		for i: int in range(_n):
			var state: Dictionary = lab.state(_body_id(i))
			if phase == 21:
				_record(not state.is_empty() and state.get("sleeping") == true and Vector2(state.get("velocity", Vector2.ZERO)).length() <= VELOCITY_EPSILON, "lifecycle_replacement_starts_asleep", {"id": _body_id(i), "state": state})
			else:
				_record(not state.is_empty() and state.get("sleeping") == false and absf(Vector2(state.get("velocity", Vector2.ZERO)).x - 12.0) <= VELOCITY_EPSILON, "lifecycle_sleep_wake_applied", {"id": _body_id(i), "state": state})
		if phase == 21:
			_sleeping_windows += 1
		else:
			_wake_windows += 1
	if _owned_case() and _cycles > 0 and phase == 0:
		var now: Dictionary = lab.state(_body_id(0))
		_record(not now.is_empty() and Vector2(now.get("velocity", Vector2.ZERO)).distance_to(Vector2(12, 0)) <= VELOCITY_EPSILON, "lifecycle_stale_command_no_effect", {"velocity": now.get("velocity")})
	if _owned_case() and phase == 10:
		var now: Dictionary = lab.state(_body_id(0))
		_record(not now.is_empty() and Vector2(now.get("velocity", Vector2.ZERO)).distance_to(Vector2(24, 0)) <= VELOCITY_EPSILON, "lifecycle_invalid_batch_no_effect", {"velocity": now.get("velocity")})
	_observer_bounds(lab)
	if phase == CYCLE_STEPS - 1 and _cycles >= MEMORY_WARMUP_CYCLES:
		_memory_sample("steady_world", lab.step_index, OS.get_static_memory_usage())

func drain_after_step(_lab, tick: int) -> bool:
	# The shared runner owns the await and its timing/state-invariance evidence.
	# A fixture callback itself must stay synchronous with the stepping loop.
	if _id == "lifecycle_memory_soak" and bool(_cfg.get("lifecycle_drain_world_boundaries", false)) and tick % CYCLE_STEPS == CYCLE_STEPS - 1:
		_drain_requests += 1
		return true
	return false

func _capture(lab) -> Dictionary:
	var result := {"generation": lab.generation, "space": lab._space.get_id(), "world": weakref(lab._viewport.world_2d), "viewport": weakref(lab._viewport), "owner": weakref(lab._owner), "bodies": [], "shape_nodes": [], "shape_resources": [], "rids": {}}
	for id: String in lab.body_ids():
		var body: RigidBody2D = lab._bodies[id]
		result.bodies.append(weakref(body))
		result.rids[id] = body.get_rid().get_id()
		for child: Node in body.get_children():
			if child is CollisionShape2D:
				result.shape_nodes.append(weakref(child))
				result.shape_resources.append(weakref(child.shape))
	return result

func _survivors(witnesses: Array) -> int:
	var count := 0
	for witness: WeakRef in witnesses:
		if witness.get_ref() != null:
			count += 1
	return count

func _replace_world(lab) -> void:
	if _owned_case():
		var queued: Dictionary = lab.submit_owned([_velocity_command(600.0)])
		_record(queued.get("accepted") == true and queued.get("reason") == "queued", "lifecycle_retiring_command_queued", queued)
		_retiring_queued_commands += 1
	var old := _capture(lab)
	var retired_session: RefCounted = lab._adapter
	var old_owned_generation := 0
	if _owned() and retired_session != null:
		old_owned_generation = int(retired_session.call("generation"))
	var held_world: World2D
	var escaped_body: RigidBody2D
	var escaped_spec: Dictionary = {}
	# One-shot controls create actual surviving resources, then clean them up.
	if _cycles == 0 and _id == "lifecycle_retained_world_control":
		held_world = lab._viewport.world_2d
		_faults += 1
	if _cycles == 0 and _id == "lifecycle_partial_cleanup_control":
		# Release the adapter before intentionally changing its member registry.
		lab._release_adapter()
		escaped_body = lab._bodies[_body_id(0)]
		escaped_spec = lab._specs[_body_id(0)]
		lab._owner.remove_child(escaped_body)
		lab._bodies.erase(_body_id(0))
		lab._specs.erase(_body_id(0))
		_faults += 1
	lab.reset_world()
	_expected_removed += _n
	_cycles += 1
	_retirement_witnesses += 1
	_record(_survivors(old.bodies) == 0, "lifecycle_body_retired", {"survivors": _survivors(old.bodies), "generation": old.generation})
	_record(_survivors(old.shape_nodes) == 0, "lifecycle_shape_nodes_retired", {"survivors": _survivors(old.shape_nodes)})
	_record(_survivors(old.shape_resources) == 0, "lifecycle_shape_resources_retired", {"survivors": _survivors(old.shape_resources)})
	_record(old.world.get_ref() == null, "lifecycle_world_retired", {"generation": old.generation})
	_record(old.viewport.get_ref() == null and old.owner.get_ref() == null, "lifecycle_scene_owners_retired")
	_record(lab.body_ids().is_empty() and lab._joints.is_empty(), "lifecycle_replacement_empty")
	_record(lab.generation == int(old.generation) + 1 and lab._space.get_id() != old.space, "lifecycle_new_world_identity")
	if _owned():
		_check_leases(lab, 0, "lifecycle_retired_leases_empty")
		_probe_retired_session(retired_session, old_owned_generation)
	# Release strong diagnostic references before the steady-state measurement.
	held_world = null
	if is_instance_valid(escaped_body):
		lab._bodies["control_escaped_body"] = escaped_body
		lab._specs["control_escaped_body"] = escaped_spec
		_record(lab.remove_body("control_escaped_body"), "lifecycle_control_survivor_cleaned")
		escaped_body = null
	retired_session = null
	_record(_survivors(old.bodies) == 0 and _survivors(old.shape_nodes) == 0 and _survivors(old.shape_resources) == 0 and old.world.get_ref() == null, "lifecycle_control_cleanup_complete")
	_record(int(lab.counts.created) == int(lab.counts.removed), "lifecycle_retirement_accounting")
	if _cycles >= MEMORY_WARMUP_CYCLES:
		_memory_sample("retired_population", lab.step_index, OS.get_static_memory_usage())
	_populate(lab)
	for id: String in lab.body_ids():
		var body: RigidBody2D = lab._bodies[id]
		_record(old.rids.has(id) and body.get_rid().get_id() != int(old.rids.get(id, 0)), "lifecycle_reused_id_new_body", {"id": id})
		_record(PhysicsServer2D.body_get_space(body.get_rid()) == lab._space, "lifecycle_body_in_current_world", {"id": id})
		_body_identity_changes += 1
	if _owned_case():
		_probe_stale_generation(lab, old_owned_generation)

func _probe_retired_session(session: RefCounted, generation: int) -> void:
	_record(session != null, "lifecycle_retired_session_exists")
	if session == null:
		return
	var observation: Dictionary = session.call("observe")
	_record(bool(observation.get("retired", false)) and observation.get("body_ids", []).is_empty() and observation.get("states", []).is_empty(), "lifecycle_retired_publication_empty")
	var command: Dictionary = session.call("submit_commands", {"generation": generation, "sequence": 1, "target_step": 1, "commands": [_velocity_command(600.0)]})
	_record(command.get("accepted") == false and command.get("reason") == "retired", "lifecycle_retired_command_refused", command)
	var step: Dictionary = session.call("advance")
	_record(step.get("accepted") == false and step.get("reason") == "retired", "lifecycle_retired_step_refused", step)
	_retired_attempts += 1

func _probe_stale_generation(lab, old_generation: int) -> void:
	var session: RefCounted = lab._adapter
	if session == null:
		_record(false, "lifecycle_stale_generation_refused", {"reason": "missing_session"})
		return
	var new_generation: int = session.call("generation")
	_record(new_generation > old_generation, "lifecycle_owned_generation_increased")
	var envelope := {"generation": old_generation, "sequence": 1, "target_step": 1, "commands": [_velocity_command(600.0)]}
	if _id == "lifecycle_owned_stale_reroute_control" and _cycles == 1:
		envelope.generation = new_generation
		_faults += 1
	var outcome: Dictionary = session.call("submit_commands", envelope)
	_record(outcome.get("accepted") == false and outcome.get("reason") == "generation", "lifecycle_stale_generation_refused", outcome)
	_stale_attempts += 1

func _velocity_command(speed: float) -> Dictionary:
	return {"kind": "velocity", "body_id": 1, "linear": Vector2(speed, 0), "angular": 0.0}

func _submit_valid_velocity(lab, speed: float) -> void:
	var admitted: Dictionary = lab.submit_owned([_velocity_command(speed)])
	_record(admitted.get("accepted") == true and admitted.get("reason") == "queued", "lifecycle_valid_command_admitted", admitted)
	_valid_commands += 1

func _reject_partial_batch(lab) -> void:
	var invalid := _velocity_command(700.0)
	invalid.body_id = _n + 100
	var outcome: Dictionary = lab.submit_owned([_velocity_command(600.0), invalid])
	_record(outcome.get("accepted") == false and outcome.get("reason") == "body_identity", "lifecycle_partial_batch_refused", outcome)
	_invalid_batches += 1

func _reject_without_mutation(lab, id: String, kind: String) -> void:
	var before: Dictionary = lab.state(_body_id(0))
	var rid_before: int = lab._bodies[_body_id(0)].get_rid().get_id()
	var created_before: int = lab.counts.created
	var count_before: int = lab.body_ids().size()
	var shape_before: int = lab.shape_count()
	var refused: bool = not lab.add_body(id, {"position": Vector2(9999, 9999), "velocity": Vector2(900, 900), "mass": 100.0, "gravity_scale": 0.0})
	_expected_refused += 1
	_record(refused, "lifecycle_admission_refused", {"kind": kind})
	_record(lab.state(_body_id(0)) == before and lab._bodies[_body_id(0)].get_rid().get_id() == rid_before and int(lab.counts.created) == created_before and lab.body_ids().size() == count_before and lab.shape_count() == shape_before, "lifecycle_refusal_atomic", {"kind": kind})

func _reuse_one_slot(lab) -> void:
	var id := _body_id(0)
	var prior: Dictionary = lab.state(id)
	var old: WeakRef = weakref(lab._bodies[id])
	var old_rid: int = lab._bodies[id].get_rid().get_id()
	_record(lab.remove_body(id), "lifecycle_slot_removed")
	_expected_removed += 1
	_record(old.get_ref() == null and lab.body_ids().size() == _n - 1, "lifecycle_slot_physically_retired")
	var spec := _body_spec(0)
	spec.position = prior.get("position", Vector2.ZERO)
	spec.mass = 2.0
	spec.shapes = [{"kind": "box", "size": Vector2(2, 4), "position": Vector2(-1, 0)}, {"kind": "box", "size": Vector2(2, 4), "position": Vector2(1, 0)}]
	_record(lab.add_body(id, spec), "lifecycle_slot_recovered")
	_expected_created += 1
	var now: Dictionary = lab.state(id)
	_record(lab.body_ids().size() == _n and not now.is_empty() and now.get("shape_count") == 2 and absf(float(now.get("mass", 0.0)) - 2.0) < 0.0001 and lab._bodies[id].get_rid().get_id() != old_rid, "lifecycle_slot_recovery_exact")
	_body_identity_changes += 1

func _motion(lab, phase: int) -> void:
	for i: int in range(_n):
		var id := _body_id(i)
		var current: Dictionary = lab.state(id)
		if current.is_empty():
			_record(false, "lifecycle_motion_witness", {"id": id, "reason": "missing_body"})
			continue
		var speed := 24.0 if _owned_case() and i == 0 and phase >= 1 else 12.0
		var distance: float = (12.0 + 24.0 * phase) * lab.dt if _owned_case() and i == 0 else 12.0 * (phase + 1) * lab.dt
		if _sleep_case():
			speed = 0.0 if phase < 30 else 12.0
			distance = 12.0 * maxi(0, phase - 29) * lab.dt
		var expected: Vector2 = Vector2(_body_origins[id]) + Vector2(distance, 0)
		_record(Vector2(current.position).distance_to(expected) <= POSITION_EPSILON and Vector2(current.velocity).distance_to(Vector2(speed, 0)) <= VELOCITY_EPSILON, "lifecycle_motion_witness", {"id": id, "phase": phase, "position": current.position, "velocity": current.velocity, "expected_position": expected})
		_record(int(current.contacts) == 0, "lifecycle_no_ghost_contacts", {"id": id, "contacts": current.contacts})
		_motion_witnesses += 1

func _owned() -> bool:
	return str(_cfg.get("adapter", "direct")) == "owned"

func _owned_case() -> bool:
	return _id in ["lifecycle_owned_generation_fence", "lifecycle_owned_stale_reroute_control"]

func _sleep_case() -> bool:
	return _id in ["lifecycle_sleeping_world_replacement", "lifecycle_omitted_replacement_wake_control"]

func _check_leases(lab, expected: int, code: String) -> void:
	var leases: Variant = lab._tree.get_meta(LEASES_META, {})
	_record(leases is Dictionary and leases.size() == expected, code, {"expected": expected, "count": leases.size() if leases is Dictionary else -1})

func _observer_bounds(lab) -> void:
	_maximum_samples_retained = maxi(_maximum_samples_retained, lab.samples.size())
	_maximum_checks_retained = maxi(_maximum_checks_retained, lab.checks.size())
	_maximum_lifecycle_retained = maxi(_maximum_lifecycle_retained, lab.lifecycle.size())
	var limit := int(_cfg.get("sample_retention_limit", -1))
	if limit >= 0:
		_record(lab.samples.size() <= limit, "lifecycle_sample_retention_bounded", {"retained": lab.samples.size(), "limit": limit})
	var check_limit := int(_cfg.get("success_check_retention_limit", -1))
	if check_limit >= 0:
		_record(lab.checks.size() <= check_limit + lab._failure_count, "lifecycle_success_check_retention_bounded", {"retained": lab.checks.size(), "limit": check_limit, "failures": lab._failure_count})
	_record(lab.lifecycle.size() <= 128, "lifecycle_event_retention_bounded")
	_record(_body_origins.size() == _n and _oracle.size() <= 64 and _memory.size() <= 2, "lifecycle_fixture_observer_bounded")

func _memory_sample(kind: String, step: int, bytes: int) -> void:
	if not _memory.has(kind):
		_memory[kind] = {"n": 0, "mean_x": 0.0, "mean_y": 0.0, "sxx": 0.0, "sxy": 0.0, "minimum": bytes, "maximum": bytes, "first_step": step, "first_bytes": bytes}
	var stats: Dictionary = _memory[kind]
	stats.n += 1
	var dx := float(step) - float(stats.mean_x)
	var dy := float(bytes) - float(stats.mean_y)
	stats.mean_x += dx / stats.n
	stats.mean_y += dy / stats.n
	stats.sxx += dx * (float(step) - float(stats.mean_x))
	stats.sxy += dx * (float(bytes) - float(stats.mean_y))
	stats.minimum = mini(int(stats.minimum), bytes)
	stats.maximum = maxi(int(stats.maximum), bytes)
	stats["last_step"] = step
	stats["last_bytes"] = bytes

func _record(passed: bool, code: String, details: Dictionary = {}) -> void:
	if not _oracle.has(code):
		_oracle[code] = {"observations": 0, "failures": 0}
	var record: Dictionary = _oracle[code]
	record.observations += 1
	if not passed:
		record.failures += 1
		if not record.has("first_failure"):
			record["first_failure"] = details.duplicate(true)

func _phase_count(phase: int) -> int:
	return maxi(0, floori(float(int(_cfg.steps) - 1 - phase) / CYCLE_STEPS) + 1)

func finish(lab) -> void:
	_observer_bounds(lab)
	var expected_cycles := floori(float(int(_cfg.steps) - 1) / CYCLE_STEPS)
	_record(_cycles == expected_cycles and _cycles >= 2, "lifecycle_all_generations_observed", {"actual": _cycles, "expected": expected_cycles})
	_record(lab.step_index == int(_cfg.steps), "lifecycle_all_steps_observed")
	_record(int(lab.counts.created) == _expected_created and int(lab.counts.removed) == _expected_removed and int(lab.counts.refused) == _expected_refused, "lifecycle_independent_accounting", {"expected_created": _expected_created, "expected_removed": _expected_removed, "expected_refused": _expected_refused, "observed": lab.counts})
	_record(int(lab.counts.created) - int(lab.counts.removed) == _n and lab.body_ids().size() == _n, "lifecycle_final_live_exact")
	if str(_cfg.expected) == "fail":
		_record(_faults == 1, "lifecycle_control_injected_once", {"faults": _faults})
	if _owned_case():
		_record(_stale_attempts == expected_cycles and _retiring_queued_commands == expected_cycles and _invalid_batches == _phase_count(10) and _valid_commands == _phase_count(1) + _phase_count(11), "lifecycle_command_attempts_complete")
	if _sleep_case():
		_record(_sleeping_windows == _phase_count(21) and _wake_windows == _phase_count(30), "lifecycle_sleep_wake_windows_complete")
	if _id == "lifecycle_memory_soak":
		_record(_memory.has("steady_world") and int(_memory.get("steady_world", {}).get("n", 0)) >= 6 and _memory.has("retired_population") and int(_memory.get("retired_population", {}).get("n", 0)) >= 6, "lifecycle_memory_window_observed")
		_record(_drain_requests == (_phase_count(59) if bool(_cfg.get("lifecycle_drain_world_boundaries", false)) else 0), "lifecycle_frame_drain_requests_complete", {"requested": _drain_requests})
	for kind: String in _memory:
		var stats: Dictionary = _memory[kind]
		stats["slope_bytes_per_1000_steps"] = 1000.0 * float(stats.sxy) / float(stats.sxx) if float(stats.sxx) > 0 else null
	for code: String in _oracle:
		var result: Dictionary = _oracle[code]
		lab.check(int(result.failures) == 0 and int(result.observations) > 0, code, result)
	lab.metric("lifecycle_oracle_counters", _oracle)
	lab.metric("lifecycle_diagnostics", {"replacements": _cycles, "retirement_witnesses": _retirement_witnesses, "body_identity_changes": _body_identity_changes, "motion_witnesses": _motion_witnesses, "stale_generation_attempts": _stale_attempts, "retired_session_attempts": _retired_attempts, "retiring_queued_commands": _retiring_queued_commands, "invalid_command_batches": _invalid_batches, "valid_command_batches": _valid_commands, "sleeping_windows": _sleeping_windows, "wake_windows": _wake_windows, "frame_drain_requests": _drain_requests, "fault_injections": _faults, "maximum_samples_retained": _maximum_samples_retained, "maximum_checks_retained": maxi(_maximum_checks_retained, lab.checks.size()), "maximum_lifecycle_retained": _maximum_lifecycle_retained, "fixture_oracle_keys": _oracle.size(), "fixture_body_origins": _body_origins.size(), "memory_is_descriptive": true})
	lab.metric("lifecycle_memory_windows", _memory)
