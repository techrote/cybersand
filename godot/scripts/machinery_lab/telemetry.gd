extends RefCounted

# Bounded copied observations. Quantiles are nearest-rank samples of the
# retained window, not an extrapolated benchmark or target-hardware claim.
const CAPACITY: int = 4096
var _rows: Array[Dictionary] = []
var _cursor: int = 0
var total_steps: int = 0
var invalid_samples: int = 0
var max_bodies: int = 0
var max_joints: int = 0
var max_reported_contacts: int = 0
var sleep_transitions: int = 0
var wake_transitions: int = 0
var _sleep: Dictionary = {}

func record(step_ms: float, physics_ms: float, bodies: Array[RigidBody2D], joints: int) -> bool:
	if not is_finite(step_ms) or not is_finite(physics_ms) or step_ms < 0.0 or physics_ms < 0.0 or joints < 0:
		invalid_samples += 1
		return false
	var sleeping: int = 0
	var reported_contacts: int = 0
	var max_speed: float = 0.0
	for body: RigidBody2D in bodies:
		if not is_instance_valid(body):
			invalid_samples += 1
			return false
		var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		if state == null or not state.transform.is_finite() or not state.linear_velocity.is_finite() or not is_finite(state.angular_velocity):
			invalid_samples += 1
			return false
		var id: int = body.get_instance_id()
		if _sleep.has(id) and bool(_sleep[id]) != state.sleeping:
			if state.sleeping: sleep_transitions += 1
			else: wake_transitions += 1
		_sleep[id] = state.sleeping
		sleeping += int(state.sleeping)
		reported_contacts += state.get_contact_count()
		max_speed = maxf(max_speed, state.linear_velocity.length())
	# Retire past body identities; never grow the lifetime map with replacements.
	if _sleep.size() > bodies.size():
		var live: Dictionary = {}
		for body: RigidBody2D in bodies: live[body.get_instance_id()] = _sleep[body.get_instance_id()]
		_sleep = live
	var row: Dictionary = {"step_ms": step_ms, "physics_ms": physics_ms,
		"body_count": bodies.size(), "joint_count": joints, "reported_contacts": reported_contacts,
		"sleeping_bodies": sleeping, "max_speed": max_speed}
	if _rows.size() < CAPACITY: _rows.append(row)
	else:
		_rows[_cursor] = row
		_cursor = (_cursor + 1) % CAPACITY
	total_steps += 1
	max_bodies = maxi(max_bodies, bodies.size())
	max_joints = maxi(max_joints, joints)
	max_reported_contacts = maxi(max_reported_contacts, reported_contacts)
	return true

static func quantile(values: Array[float], fraction: float) -> float:
	if values.is_empty(): return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[clampi(int(ceil(clampf(fraction, 0.0, 1.0) * sorted.size())) - 1, 0, sorted.size() - 1)]

func summary() -> Dictionary:
	var step: Array[float] = []
	var physics: Array[float] = []
	for row: Dictionary in _rows:
		step.append(float(row.step_ms))
		physics.append(float(row.physics_ms))
	return {"samples": _rows.size(), "total_steps": total_steps, "capacity": CAPACITY,
		"step_p50_ms": quantile(step, 0.50), "step_p95_ms": quantile(step, 0.95), "step_p99_ms": quantile(step, 0.99),
		"physics_p50_ms": quantile(physics, 0.50), "physics_p95_ms": quantile(physics, 0.95), "physics_p99_ms": quantile(physics, 0.99),
		"max_bodies": max_bodies, "max_joints": max_joints, "max_reported_contacts": max_reported_contacts,
		"sleep_transitions": sleep_transitions, "wake_transitions": wake_transitions, "invalid_samples": invalid_samples,
		"contact_scope": "sum of per-body reported contacts, capped by each body's contact monitor",
		"timing_scope": "current process and retained sample window; no physical-owner qualification"}
