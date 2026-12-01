extends RefCounted

# A continuous lower belt is integrated as disjoint width bins. Increasing
# samples refines contact resolution without multiplying spring or motor power.
# All support/traction are model impulses, never solver-contact measurements.
const MAX_SAMPLES: int = 32
var _host: Node2D
var _chassis: RigidBody2D
var _config: Dictionary = {}
var _samples: int = 18
var _rows: Array[Dictionary] = []
var _last: Dictionary = {}
var _lost_bin: int = -1
var _spring_scale: float = 1.0
var _traction_scale: float = 1.0
var _thrown: bool = false
var _saturation: int = 0
var _queries: int = 0
var _previous_pose := Transform2D.IDENTITY
var _has_previous_pose: bool = false
var _transport_velocity := Vector2.ZERO
var _transport_omega: float = 0.0
var _support_extensions := PackedFloat64Array()
var _quiet_ticks: int = 0
var _wake_pending: bool = false
var _previous_brake: float = 0.0

func configure(host: Node2D, chassis: RigidBody2D, config: Dictionary) -> void:
	_host = host
	_chassis = chassis
	_config = config.duplicate(true)
	_samples = clampi(int(config.get("footprint_samples", 18)), 6, MAX_SAMPLES)
	_chassis.mass = float(_config.get("mass_total", 6.0))
	_chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	_chassis.center_of_mass = Vector2.ZERO
	var size: Vector2 = _config.get("chassis_size", Vector2(40, 10))
	_chassis.inertia = _chassis.mass * size.length_squared() / 12.0
	_rows.clear()
	_last.clear()
	_lost_bin = -1
	_spring_scale = 1.0
	_traction_scale = 1.0
	_thrown = false
	_has_previous_pose = false
	_support_extensions.resize(_samples)
	_support_extensions.fill(-1.0)
	_quiet_ticks = 0
	_wake_pending = false
	_previous_brake = 0.0

func step(dt: float, command: Dictionary) -> Array[Dictionary]:
	_rows.clear()
	_saturation = 0
	_queries = 0
	if not is_instance_valid(_chassis) or dt <= 0.0 or not is_finite(dt): return _rows
	var pose: Transform2D = _pose()
	if _has_previous_pose:
		_transport_velocity = (pose.origin - _previous_pose.origin) / dt
		_transport_omega = angle_difference(_previous_pose.get_rotation(), pose.get_rotation()) / dt
	else:
		_transport_velocity = PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		_transport_omega = float(PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	_previous_pose = pose
	_has_previous_pose = true
	var was_sleeping: bool = bool(PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING))
	var support_changed: bool = false
	var next_extensions := PackedFloat64Array()
	next_extensions.resize(_samples)
	next_extensions.fill(-1.0)
	var down: Vector2 = pose.y.normalized()
	var size: Vector2 = _config.get("chassis_size", Vector2(40, 10))
	var radius: float = float(_config.get("radius", 4.5))
	var span: float = float(_config.get("mount_span", 30.0))
	var width: float = span + 2.0 * radius
	var bin_width: float = width / float(_samples)
	var mount_y: float = size.y * 0.25
	var rest: float = float(_config.get("rest_length", 7.0))
	var travel: float = float(_config.get("travel", 10.0))
	var equivalent_stations: float = float(_config.get("wheel_count", 4))
	var k: float = float(_config.get("spring_rate", 110.0)) * equivalent_stations / float(_samples) * _spring_scale
	var c: float = float(_config.get("damping", 16.0)) * equivalent_stations / float(_samples) * sqrt(_spring_scale)
	var weight: float = float(_config.get("mass_total", 6.0)) * float(_config.get("gravity", 156.0))
	var brake: float = _axis(command.get("brake", 0.0), 0.0, 1.0)
	var drive: float = 0.5 * (_axis(command.get("left", 0.0), -1.0, 1.0) + _axis(command.get("right", 0.0), -1.0, 1.0))
	var target: float = drive * float(_config.get("max_speed", 46.0)) * (1.0 - brake)
	var total_load: float = 0.0
	var pending: Array[Dictionary] = []
	var state: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_host.get_world_2d().space)
	if state == null: return _rows
	for index: int in range(_samples):
		if _lost_bin >= 0 and index >= int(ceil(float(_samples) * 0.75)): continue
		var x: float = -width * 0.5 + (float(index) + 0.5) * bin_width
		# Rounded ends follow the same radius as the wheel candidates. Their
		# contact plane is raised, avoiding a longer flat magic skid comparator.
		var beyond: float = maxf(0.0, absf(x) - span * 0.5)
		var effective_radius: float = sqrt(maxf(0.0, radius * radius - beyond * beyond))
		var mount: Vector2 = pose * Vector2(x, mount_y)
		var query := PhysicsRayQueryParameters2D.create(mount, mount + down * (travel + effective_radius), 1, [_chassis.get_rid()])
		query.hit_from_inside = false
		var hit: Dictionary = state.intersect_ray(query)
		_queries += 1
		if hit.is_empty(): continue
		var point: Vector2 = hit.position
		var normal: Vector2 = Vector2(hit.normal).normalized()
		# No positive support on walls, ceilings, or inverted suspension.
		if normal.dot(Vector2.UP) < 0.2 or normal.dot(-down) < 0.15: continue
		var extension: float = (point - mount).dot(down) - effective_radius
		var compression: float = rest - extension
		var relative: Vector2 = _point_velocity(point) - _support_velocity(hit, point)
		var transport_relative: Vector2 = _transport_point_velocity(point) - _support_velocity(hit, point)
		var normal_speed: float = transport_relative.dot(normal)
		var load: float = maxf(0.0, k * compression + float(_config.get("preload", 0.0)) * equivalent_stations / float(_samples) - c * normal_speed)
		# Stiff bounded bump stop. The hull collider remains the final stop.
		if extension < 0.0:
			load += -extension * k * 4.0
			_saturation += 1
		elif extension >= travel * 0.98:
			_saturation += 1
		load = minf(load, weight * 4.0 / float(_samples))
		if load <= 0.00001: continue
		var tangent: Vector2 = Vector2(-normal.y, normal.x)
		var relative_speed: float = relative.dot(tangent)
		var belt: float = relative_speed if absf(drive) < 0.0001 and brake < 0.0001 else target
		var slip: float = (belt - relative_speed) / maxf(1.0, maxf(absf(belt), absf(relative_speed)))
		pending.append({"position": point, "normal": normal, "tangent": tangent,
			"footprint": Vector2(bin_width, 2.0 * float(_config.get("track_width", 6.0))), "normal_load": load,
			"relative_speed": relative_speed, "belt_speed": belt, "commanded_belt_speed": target, "slip": slip,
			"transport_speed": transport_relative.dot(tangent),
			"contact_id": index, "suspension_extension": extension,
			"suspension_compression": clampf(compression / maxf(rest, 0.001), 0.0, 1.0),
			"suspension_fraction": clampf(1.0 - extension / maxf(travel, 0.001), 0.0, 1.0),
			"saturation": extension < 0.0 or extension >= travel * 0.98,
			"footprint_measured": false, "side": "both_projected",
			"support_body": hit.get("collider"), "normal_load_measured": false,
			"traction_measured": false, "model": "continuous"})
		total_load += load
		next_extensions[index] = extension
	for i: int in range(_samples):
		if absf(next_extensions[i] - _support_extensions[i]) > 0.1: support_changed = true
	_support_extensions = next_extensions
	var wants_motion: bool = absf(drive) > 0.0001
	var should_wake: bool = wants_motion or _wake_pending or support_changed or not is_equal_approx(brake, _previous_brake)
	_previous_brake = brake
	_wake_pending = false
	if was_sleeping and should_wake:
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	var apply_forces: bool = not was_sleeping or should_wake
	var force_budget: float = float(_config.get("max_force", 220.0))
	var power_budget: float = float(_config.get("max_power", 8000.0))
	var mu: float = maxf(0.0, float(_config.get("terrain_mu", 0.8))) * _traction_scale
	var applied_sum: float = 0.0
	var force_sum := Vector2.ZERO
	var torque_sum: float = 0.0
	for row: Dictionary in pending:
		var share: float = float(row.normal_load) / maxf(total_load, 0.00001)
		var request: float = (target - float(row.relative_speed)) * float(_config.get("mass_total", 6.0)) * 10.0 * share
		if brake > 0.0:
			request = (-float(row.transport_speed) * 12.0 - Vector2(0.0, float(_config.get("gravity", 156.0))).dot(Vector2(row.tangent))) * float(_config.get("mass_total", 6.0)) * share * brake
		# At zero throttle the belt coasts; explicit brake dissipates velocity.
		if absf(drive) < 0.0001 and brake < 0.0001: request = 0.0
		var power_cap: float = power_budget * share / maxf(1.0, maxf(absf(target), absf(float(row.relative_speed))))
		var limit: float = minf(mu * float(row.normal_load), force_budget * share * (brake if brake > 0.0 else 1.0))
		if brake < 0.0001: limit = minf(limit, power_cap)
		var applied: float = clampf(request, -limit, limit) if not _thrown else 0.0
		row["traction_requested"] = request
		row["traction_applied"] = applied
		row["traction_limit"] = limit
		row["tangential_direction"] = row.tangent
		var force: Vector2 = Vector2(row.normal) * float(row.normal_load) + Vector2(row.tangent) * applied
		force_sum += force
		torque_sum += (Vector2(row.position) - pose * _chassis.center_of_mass).cross(force)
		var impulse: Vector2 = force * dt
		if apply_forces: _apply(_chassis, impulse, row.position)
		var support: Variant = row.support_body
		if apply_forces and support is RigidBody2D: _apply(support, -impulse, row.position)
		if not apply_forces: row["traction_applied"] = 0.0
		row.erase("support_body")
		_rows.append(row)
		applied_sum += absf(float(row.traction_applied))
	var force_residual: float = (force_sum + Vector2.DOWN * weight).length()
	if not wants_motion and not pending.is_empty() and not _thrown and _transport_velocity.length() < 0.03 and absf(_transport_omega) < 0.003 and force_residual < weight * 0.03 and absf(torque_sum) < weight * 0.1:
		_quiet_ticks += 1
	else:
		_quiet_ticks = 0
	if _quiet_ticks >= 120:
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	_last = {"body_count": 1, "joint_count": 0, "sample_count": _samples,
		"query_count": _queries, "normal_load": total_load,
		"traction_absolute": applied_sum, "suspension_saturated": _saturation,
		"suspension_count": _samples, "thrown": _thrown,
		"load_kind": "modeled spring load", "traction_kind": "applied modeled impulse",
		"footprint_length": width, "max_samples": MAX_SAMPLES,
		"spring_equivalent_stations": equivalent_stations,
		"sample_partition": "nonoverlapping bins along lower capsule profile",
		"quiet_ticks": _quiet_ticks, "sleep_source": "explicit_force_balance_quiescence",
		"sleeping_before": was_sleeping, "wake_requested": should_wake,
		"damping_velocity": "consecutive completed pose difference",
		"force_balance_residual": force_residual}
	return _rows.duplicate(true)

func _axis(value: Variant, low: float, high: float) -> float:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL] or not is_finite(float(value)): return 0.0
	return clampf(float(value), low, high)

func _pose() -> Transform2D:
	return PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _point_velocity(point: Vector2) -> Vector2:
	var pose: Transform2D = _pose()
	var velocity: Vector2 = PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var omega: float = float(PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var offset: Vector2 = point - pose * _chassis.center_of_mass
	return velocity + Vector2(-offset.y, offset.x) * omega

func _transport_point_velocity(point: Vector2) -> Vector2:
	var offset: Vector2 = point - _pose() * _chassis.center_of_mass
	return _transport_velocity + Vector2(-offset.y, offset.x) * _transport_omega

func _support_velocity(hit: Dictionary, point: Vector2) -> Vector2:
	var other: Variant = hit.get("collider")
	if not other is RigidBody2D: return Vector2.ZERO
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(other.get_rid())
	if state == null: return Vector2.ZERO
	var offset: Vector2 = point - state.transform * state.center_of_mass_local
	return state.linear_velocity + Vector2(-offset.y, offset.x) * state.angular_velocity

func _apply(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	if impulse.length_squared() < 0.000000001 or not impulse.is_finite(): return
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - pose.origin)

func bodies() -> Array[RigidBody2D]: return []
func joints() -> Array[Joint2D]: return []
func diagnostics() -> Dictionary: return _last.duplicate(true)

func damage(kind: String) -> void:
	_wake_pending = true
	match kind:
		"lost_wheel": _lost_bin = _samples - 2
		"suspension", "damaged_suspension": _spring_scale = 0.35
		"thrown_track": _thrown = true
		"traction", "reduced_traction": _traction_scale = 0.35
		"repair":
			_lost_bin = -1
			_spring_scale = 1.0
			_traction_scale = 1.0
			_thrown = false

func draw(canvas: Node2D) -> void:
	if not is_instance_valid(_chassis): return
	var pose: Transform2D = _pose()
	var span: float = float(_config.get("mount_span", 30.0))
	var radius: float = float(_config.get("radius", 4.5))
	var mount_y: float = Vector2(_config.get("chassis_size", Vector2(40, 10))).y * 0.25
	var y: float = mount_y + float(_config.get("rest_length", 7.0))
	var line := PackedVector2Array()
	for i: int in range(17):
		var a: float = -PI * 0.5 + PI * float(i) / 16.0
		line.append(canvas.to_local(pose * (Vector2(span * 0.5, y) + Vector2.RIGHT.rotated(a) * radius)))
	for i: int in range(17):
		var a: float = PI * 0.5 + PI * float(i) / 16.0
		line.append(canvas.to_local(pose * (Vector2(-span * 0.5, y) + Vector2.RIGHT.rotated(a) * radius)))
	line.append(line[0])
	canvas.draw_polyline(line, Color(0.90, 0.70, 0.24) if not _thrown else Color(0.8, 0.25, 0.20), 1.2, true)
	for row: Dictionary in _rows:
		var point: Vector2 = canvas.to_local(row.position)
		canvas.draw_circle(point, 0.8, Color(0.95, 0.82, 0.3))
		canvas.draw_line(point, canvas.to_local(Vector2(row.position) + Vector2(row.normal) * minf(8.0, float(row.normal_load) / 30.0)), Color(0.30, 0.90, 0.55), 0.6)

func shutdown() -> void:
	_rows.clear()
	_last.clear()
	_chassis = null
	_host = null
	_has_previous_pose = false
	_support_extensions.clear()
