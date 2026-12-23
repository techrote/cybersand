extends RefCounted

# TRACK-LAB-001 A: real Rapier rays, unilateral springs and bounded virtual
# belt traction. Units: cells, seconds, authored game mass. The principal owns
# the chassis, space and every Rapier step; this model never drives its pose.
const MODEL_ID: String = "raycast"
const MIN_UP_DOT: float = 0.25
const FORCE_EPSILON: float = 0.000001

var _host: Node2D
var _chassis: RigidBody2D
var _config: Dictionary = {}
var _mounts := PackedVector2Array()
var _queries: Array[PhysicsRayQueryParameters2D] = []
var _rows: Array[Dictionary] = []
# TRACKED-GROUND-003 optional approach/departure track runs (see _approach_sample).
var _approach_rows: Array[Dictionary] = []
# TRACKED-GROUND-002: the rows the terrain adapter receives. Identical to _rows
# unless a loaded run on native soil folds into its end station (see
# _fuse_approach_terrain); never more than the ordinary stations x 2 rows.
var _terrain_rows: Array[Dictionary] = []
var _approach_terrain: Dictionary = {}
# Engaged run strength. A live toggle ramps it at APPROACH_ENGAGE_RATE per
# second, so switching runs on against a bank does not apply a full preloaded
# spring in one tick. -1: snap to the configured value on the first step
# (construction and restore start engaged, preserving continuation).
const APPROACH_ENGAGE_RATE: float = 4.0
var _approach_engaged: float = -1.0
var _centers := PackedVector2Array()
var _last_mounts := PackedVector2Array()
var _lost_wheel: int = -1
var _damaged_suspension: int = -1
var _grip_scale: float = 1.0
var _thrown: bool = false
var _wake_pending: bool = false
var _quiet_ticks: int = 0
var _previous_brake: float = 0.0
var _previous_pose := Transform2D.IDENTITY
var _has_previous_pose: bool = false
var _previous_support_poses: Dictionary = {}
var _current_support_poses: Dictionary = {}
var _sleep_support := PackedFloat64Array()
var _sleep_support_ids := PackedInt64Array()
var _sleep_material_ids := PackedInt32Array()
var _sleep_mu := PackedFloat64Array()
var _sleep_load := PackedFloat64Array()
var _sleep_normals := PackedVector2Array()
var _actuator_rest := PackedFloat64Array()
var _actuator_work: float = 0.0
var _actuator_absorbed_work: float = 0.0
var _actuator_stalled: int = 0
var _drive_target: float = 0.0
var _diag: Dictionary = {}
var _configured: bool = false

func configure(host: Node2D, chassis: RigidBody2D, config: Dictionary) -> void:
	shutdown()
	_host = host
	_chassis = chassis
	_config = config.duplicate(true)
	var count: int = clampi(int(_config.get("wheel_count", 4)), 2, 12)
	var span: float = float(_config.get("mount_span", 30.0))
	var size: Vector2 = Vector2(_config.get("chassis_size", Vector2(40, 10)))
	for index: int in range(count):
		_mounts.append(Vector2(lerpf(-span * 0.5, span * 0.5, float(index) / float(count - 1)), size.y * 0.25))
		var query := PhysicsRayQueryParameters2D.new()
		query.collision_mask = 1
		query.collide_with_areas = false
		query.collide_with_bodies = true
		query.hit_from_inside = false
		query.exclude = [chassis.get_rid()]
		_queries.append(query)
	_centers.resize(count)
	_last_mounts.resize(count)
	_sleep_support.resize(count)
	_sleep_support.fill(-1.0)
	_sleep_support_ids.resize(count)
	_sleep_material_ids.resize(count)
	_sleep_material_ids.fill(-2)
	_sleep_mu.resize(count)
	_sleep_mu.fill(-1.0)
	_sleep_load.resize(count)
	_sleep_normals.resize(count)
	_actuator_rest.resize(count)
	_actuator_rest.fill(float(_config.get("rest_length", 7.0)))
	_configured = is_instance_valid(host) and is_instance_valid(chassis)
	_diag = {"model": MODEL_ID, "ray_count": count, "normal_load_source": "unilateral_spring_estimate", "belt_speed_source": "virtual_command", "fault": ""}

func bodies() -> Array[RigidBody2D]:
	return []

func joints() -> Array[Joint2D]:
	return []

func step(dt: float, command: Dictionary, contact_provider: Callable = Callable(), operating: Dictionary = {}) -> Array[Dictionary]:
	_rows.clear()
	_terrain_rows.clear()
	if not _configured:
		return _rows
	if not is_finite(dt) or dt <= 0.0 or dt > 1.0 / 30.0:
		_diag["fault"] = "raycast step requires finite 0 < dt <= 1/30"
		return _rows
	# Genesis supplies its current assembly mass, loading and ride setting.
	# The proving-ground callers leave this dictionary empty.
	var operating_changed: bool = false
	for key: String in ["mass_total", "gravity", "rest_length", "rest_pitch", "spring_rate", "damping", "preload"]:
		if operating.has(key) and not is_equal_approx(float(operating[key]), float(_config.get(key, operating[key]))):
			operating_changed = true
	_config.merge(operating, true)
	_actuator_work = 0.0
	_actuator_absorbed_work = 0.0
	_actuator_stalled = 0
	var pose: Transform2D = _pose(_chassis)
	var linear: Vector2 = _velocity(_chassis)
	var omega: float = _omega(_chassis)
	if not pose.origin.is_finite() or not linear.is_finite() or not is_finite(omega):
		_diag["fault"] = "nonfinite chassis state"
		return _rows
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(_host.get_world_2d().space)
	if space == null:
		_diag["fault"] = "missing owned physics space"
		return _rows
	var left: float = _axis(command.get("left", 0.0))
	var right: float = _axis(command.get("right", 0.0))
	var brake: float = clampf(_axis(command.get("brake", 0.0)), 0.0, 1.0)
	var radius: float = float(_config.get("radius", 4.5))
	var travel: float = float(_config.get("travel", 10.0))
	var projected_radius: bool = bool(_config.get("projected_wheel_radius",false))
	var rest: float = clampf(float(_config.get("rest_length", 7.0)), 0.0, travel)
	var mass: float = float(_config.get("mass_total", 6.0))
	var gravity: float = float(_config.get("gravity", 156.0))
	var spring_rate: float = float(_config.get("spring_rate", 110.0))
	var damping: float = float(_config.get("damping", 16.0))
	var normal_cap: float = mass * gravity * 6.0 / float(_mounts.size())
	var down: Vector2 = pose.y.normalized()
	var com: Vector2 = pose * _local_com(_chassis)
	var transport: Vector3 = _pose_velocity(pose, _previous_pose, dt) if _has_previous_pose else Vector3(linear.x, linear.y, omega)
	# Pose differences describe the body ORIGIN. Endpoint velocity describes
	# the COM. Mixing these levers invents motion when ballast offsets the COM.
	var transport_origin: Vector2 = pose.origin if _has_previous_pose else com
	_previous_pose = pose
	_has_previous_pose = true
	_current_support_poses.clear()
	var points: Array[Dictionary] = []
	var total_load: float = 0.0
	var rejected_normals: int = 0
	var saturated: int = 0
	var active_contacts: int = 0
	var support_changed: bool = false
	var previous_sleep: bool = bool(PhysicsServer2D.body_get_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING))
	# Capture all contact state BEFORE applying impulses: front impulses must
	# not contaminate rear damping measurements within this same input tick.
	for index: int in range(_mounts.size()):
		var mount: Vector2 = pose * _mounts[index]
		_last_mounts[index] = mount
		var query: PhysicsRayQueryParameters2D = _queries[index]
		query.from = mount
		query.to = mount + down * (travel + radius * (4.0 if projected_radius else 1.0))
		var hit: Dictionary = contact_provider.call(query.from, query.to) if contact_provider.is_valid() else space.intersect_ray(query)
		var sample: Dictionary = {"position": query.to, "normal": -down, "extension": travel, "normal_load": 0.0, "relative_speed": 0.0, "transport_relative_speed": 0.0, "compression": 0.0, "spring_force": 0.0, "damping_force": 0.0, "bump_force": 0.0, "geometric_contact": false, "contact": false, "normal_rejected": false, "support_body": null, "support_id": 0, "support_velocity": Vector2.ZERO, "tangent": pose.x.normalized(), "material_mu": float(_config.get("terrain_mu", 0.8)), "native_support": false, "displaceable": false, "native_bearing_suppressed": false, "source": "none", "material_id": -1, "support_distance_offset": 0.0}
		_centers[index] = mount + down * travel
		if not hit.is_empty() and index != _lost_wheel:
			var normal: Vector2 = Vector2(hit.normal).normalized()
			var point: Vector2 = Vector2(hit.position)
			sample["geometric_contact"] = true
			sample["position"] = point
			sample["normal"] = normal
			sample["native_support"] = str(hit.get("source", "")) == "cellular"
			sample["displaceable"] = bool(hit.get("displaceable", false))
			sample["source"] = str(hit.get("source", "rapier"))
			sample["material_id"] = int(hit.get("material_id", -1))
			# Gravity-frame admission refuses walls/ceilings even if the chassis
			# rotates so that its nominally downward struts point at a wall.
			if normal.dot(Vector2.UP) < MIN_UP_DOT or (projected_radius and -down.dot(normal)<MIN_UP_DOT):
				rejected_normals += 1
				sample["normal_rejected"] = true
			else:
				# Only the admitted native finite-pad geometry can supply a bounded
				# subcell distance. Actual reaction and terrain ownership stay at point.
				var support_offset: float = float(hit.get("support_distance_offset", 0.0)) if str(hit.get("source", "")) == "cellular" else 0.0
				if not is_finite(support_offset) or absf(support_offset) > 0.75: support_offset = 0.0
				sample["support_distance_offset"] = support_offset
				# A wheel radius is measured along the support normal. At a crest
				# or step it projects further along the inclined suspension ray;
				# subtracting an unprojected radius loses the leading support early.
				var radius_along_ray: float = radius / maxf(MIN_UP_DOT,-down.dot(normal)) if projected_radius else radius
				# A longer search ray is not longer suspension travel. In free
				# fall it may see distant ground; that witness supplies no spring
				# or damping reaction until the circular wheel can reach it.
				var geometric_extension: float = mount.distance_to(point) + support_offset - radius_along_ray
				var within_travel: bool = not projected_radius or geometric_extension <= travel + 0.0001
				sample["geometric_contact"] = within_travel
				sample["out_of_reach"] = not within_travel
				var extension: float = clampf(geometric_extension, 0.0, travel)
				var support_velocity: Vector2 = _support_velocity(hit, point, dt)
				var relative: Vector2 = linear + _cross_velocity(omega, point - com) - _support_endpoint_velocity(hit, point)
				var transport_relative: Vector2 = Vector2(transport.x, transport.y) + _cross_velocity(transport.z, point - transport_origin) - support_velocity
				var tangent := Vector2(-normal.y, normal.x)
				if tangent.dot(pose.x) < 0.0:
					tangent = -tangent
				var strength: float = 0.2 if index == _damaged_suspension else 1.0
				var stiffness: float = spring_rate * strength * float(hit.get("support", 1.0))
				var station_rest: float = _advance_rest(index, rest, extension, stiffness, dt)
				var compression: float = station_rest - extension
				var spring: float = stiffness * compression + float(_config.get("preload", 0.0))
				# Endpoint velocity contains the solver's gravity/kick phase.
				# Damping observes actual consecutive rigid-pose displacement.
				var damp: float = -damping * strength * transport_relative.dot(normal)
				var bump: float = spring_rate * 4.0 * maxf(0.0, travel * 0.12 - extension)
				var raw_load: float = spring + damp + bump
				var load: float = clampf(raw_load, 0.0, normal_cap) if within_travel else 0.0
				# A native hull-bearing sample must not receive another strut reaction.
				if bool(hit.get("native_granular_bearing", false)) and mount.distance_to(point) <= Vector2(_config.get("chassis_size", Vector2(40, 10))).y * 0.5 - _mounts[index].y:
					load = 0.0
					sample["native_bearing_suppressed"] = true
				if within_travel and (raw_load >= normal_cap or extension <= travel * 0.12):
					saturated += 1
				var support_body: RigidBody2D = hit.get("collider") as RigidBody2D
				if is_instance_valid(support_body) and support_body.freeze:
					support_body = null
				var terrain_mu: float = float(_config.get("terrain_mu", 0.8))
				var collider: Object = hit.get("collider") as Object
				if contact_provider.is_valid():
					terrain_mu *= float(hit.get("friction", 1.0))
				elif collider != null and collider.has_meta("track_lab_mu"):
					terrain_mu = maxf(0.0, float(collider.get_meta("track_lab_mu")))
				sample.merge({"extension": extension, "compression": compression, "normal_load": load, "spring_force": spring, "damping_force": damp, "bump_force": bump, "relative_speed": relative.dot(tangent), "transport_relative_speed": transport_relative.dot(tangent), "contact": load > FORCE_EPSILON, "support_body": support_body, "support_id": collider.get_instance_id() if collider != null else 0, "support_velocity": support_velocity, "tangent": tangent, "material_mu": terrain_mu}, true)
				_centers[index] = mount + down * extension if projected_radius else point + normal * radius
				total_load += load
				if load > FORCE_EPSILON:
					active_contacts += 1
		var support_value: float = float(sample.extension) if bool(sample.contact) else -1.0
		if absf(support_value - _sleep_support[index]) > 0.1:
			support_changed = true
		# A conveyor can move tangentially without changing a ray's length.
		# Material changes and replaced supports also invalidate a sleeping hold.
		if bool(sample.geometric_contact):
			if Vector2(sample.support_velocity).length() > 0.03 or int(sample.support_id) != _sleep_support_ids[index] or int(sample.material_id) != _sleep_material_ids[index] or absf(float(sample.material_mu) - _sleep_mu[index]) > 0.0001 or absf(float(sample.normal_load) - _sleep_load[index]) > maxf(0.01, normal_cap * 0.0001) or Vector2(sample.normal).distance_squared_to(_sleep_normals[index]) > 0.0001:
				support_changed = true
		else:
			_advance_rest(index, rest, travel, 0.0, dt)
		_sleep_support[index] = support_value
		_sleep_support_ids[index] = int(sample.support_id)
		_sleep_material_ids[index] = int(sample.material_id)
		_sleep_mu[index] = float(sample.material_mu)
		_sleep_load[index] = float(sample.normal_load)
		_sleep_normals[index] = sample.normal
		points.append(sample)
	# Optional inclined track runs. They join the same load-share budget below,
	# so total traction stays within the rated force, power and friction.
	_approach_rows.clear()
	var approach_target: float = clampf(float(_config.get("approach_run", 0.0)), 0.0, 1.0) if is_finite(float(_config.get("approach_run", 0.0))) else 0.0
	_approach_engaged = approach_target if _approach_engaged < 0.0 else move_toward(_approach_engaged, approach_target, APPROACH_ENGAGE_RATE * dt)
	var approach_strength: float = _approach_engaged
	if approach_strength > 0.0:
		for end: int in [1, -1]:
			var approach: Dictionary = _approach_sample(end, approach_strength, pose, com, linear, omega, transport, transport_origin, down, contact_provider, space, dt, normal_cap)
			if approach.is_empty(): continue
			points.append(approach)
			total_load += float(approach.normal_load)
			if bool(approach.contact):
				active_contacts += 1
				support_changed = true
	_previous_support_poses = _current_support_poses.duplicate()
	var wants_motion: bool = absf(left) + absf(right) > 0.0001
	# A controller may sleep one unconstrained chassis. It cannot suspend an
	# island containing machinery or another section using only its own force
	# balance: a joint can wake that chassis after its support impulse was
	# omitted. Coupled owners keep this local shortcut disabled.
	var allow_explicit_sleep: bool = bool(_config.get("allow_explicit_sleep", true))
	var should_wake: bool = not allow_explicit_sleep or wants_motion or _wake_pending or support_changed or operating_changed or _actuator_work + _actuator_absorbed_work > FORCE_EPSILON or not is_equal_approx(brake, _previous_brake)
	_previous_brake = brake
	if previous_sleep and should_wake:
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)
	var apply_forces: bool = not previous_sleep or should_wake
	_wake_pending = false
	var maximum_speed: float = float(_config.get("max_speed", 46.0))
	var maximum_force: float = float(_config.get("max_force", 220.0))
	var maximum_power: float = float(_config.get("max_power", 8000.0))
	var maximum_brake_force: float = _number("max_brake_force", maximum_force, 0.0, maximum_force * 4.0)
	var maximum_brake_power: float = _number("max_brake_power", maximum_brake_force * maximum_speed, 0.0, maximum_brake_force * maximum_speed * 4.0)
	var span: float = float(_config.get("mount_span", 30.0))
	var footprint := Vector2(span / float(_mounts.size()), float(_config.get("track_width", 3.0)))
	# A wide shoe spans the pitch between two adjacent loaded stations.
	# Never synthesize a support, or a new terrain row, across a void.
	var pad_width := float(_config.get("travel_pad",0.0))
	if pad_width > 0.0:
		footprint = Vector2(span / float(_mounts.size() - 1), pad_width)
	var drive: float = (left + right) * 0.5
	var regulated: bool = str(_config.get("drive_controller", "legacy_endpoint")) == "grade_transport"
	if regulated:
		_drive_target = move_toward(_drive_target, drive * maximum_speed, _number("drive_slew", maximum_speed * 2.0, 0.0, maximum_speed * 8.0) * dt)
	else:
		_drive_target = drive * maximum_speed
	# A lower reduction exchanges belt speed for force. It cannot
	# increase the shaft rating, the power budget or the number of contacts.
	# Project normals into the drive axis: rear-run traction has the
	# opposite tangent convention and must not be summed as forward force.
	var travel_drive := bool(_config.get("climb_trial",false))
	var grip := _grip_scale
	var ratio := 1.0
	var trial_belt := _drive_target
	if travel_drive and regulated and brake == 0.0 and drive * _drive_target > 0.0 \
			and total_load > 0.0 and mass * gravity > 0.0 and maximum_force > 0.0:
		var resistance := 0.0
		for pt: Dictionary in points:
			resistance -= Vector2(pt.normal).x * float(pt.normal_load) * signf(drive)
		var weight := mass * gravity
		var grade_load := maxf(resistance, -pose.x.y * signf(drive) * weight)
		var progress := Vector2(transport.x,transport.y).dot(pose.x) / _drive_target
		var activation := smoothstep(0.05,0.25,grade_load / weight) * (1.0 - smoothstep(0.35,0.95,progress))
		ratio = lerpf(1.0,clampf(0.78 * weight / maximum_force,1.0,4.0),activation)
		var pitch := -pose.x.y * signf(drive)
		var rising := maxf(0.0, -transport.z * signf(drive))
		var high_lift := bool(_config.get("high_lift",false))
		var unload := smoothstep(0.42,0.70,pitch + rising * 0.18) if high_lift else smoothstep(0.54,0.85,pitch + rising * 0.14)
		# Roll off the extra tractive effort before unloading the leading end.
		grip *= 1.0 + 0.32 * activation * (1.0-unload)
		ratio = lerpf(ratio,1.0,unload)
		maximum_force *= ratio
		trial_belt = clampf(_drive_target,-maximum_speed / ratio,maximum_speed / ratio)
		if high_lift:
			trial_belt *= 1.0 - unload
			maximum_force *= 1.0 - unload * 0.9
	var commands: Array[float] = [drive, drive]
	var accumulated_force := Vector2.ZERO
	var accumulated_torque: float = 0.0
	var traction_total: float = 0.0
	var traction_absolute: float = 0.0
	var power_bound_used: float = 0.0
	var brake_power_used: float = 0.0
	var max_slip: float = 0.0
	for index: int in range(points.size()):
		var sample: Dictionary = points[index]
		var load: float = float(sample.normal_load)
		var load_weight: float = load / total_load if total_load > FORCE_EPSILON else 0.0
		var normal: Vector2 = Vector2(sample.normal)
		var tangent: Vector2 = Vector2(sample.tangent)
		var point: Vector2 = Vector2(sample.position)
		var speed: float = float(sample.relative_speed)
		var force: Vector2 = normal * load
		var pad_grip := grip if bool(sample.displaceable) else _grip_scale
		for side: int in range(2):
			var axis: float = commands[side]
			var commanded_speed: float = axis * maximum_speed
			var belt: float = trial_belt
			# The rear run's tangent points backward-up, so the same belt motion is
			# negative along it: reversing climbs a face behind the machine.
			if int(sample.get("approach_end", 1)) < 0:
				belt = -belt
				commanded_speed = -commanded_speed
			var requested: float = 0.0
			var share: float = 0.5 * load_weight
			var force_limit: float = maximum_force * share
			if brake > 0.0:
				belt = 0.0
				# Locked belts supply bounded static friction at zero speed;
				# inclines beyond friction/brake authority still slide.
				var transport_speed: float = float(sample.transport_relative_speed)
				requested = (-transport_speed * _number("brake_response", 12.0, 1.0, 30.0) - Vector2(0.0, gravity).dot(tangent)) * mass * share * brake
				force_limit = minf(maximum_brake_force * share, maximum_brake_power * share / maxf(1.0, maxf(absf(speed), absf(transport_speed)))) * brake
			elif absf(axis) > 0.0001:
				# Same completed-pose phase as damping/braking, with explicit
				# gravity feedforward. The old endpoint law remains a named control.
				var controlled_speed: float = float(sample.transport_relative_speed) if regulated else speed
				var grade: float = Vector2(0.0, gravity).dot(tangent) if regulated else 0.0
				var response: float = _number("drive_response", 10.0, 1.0, 24.0)
				force_limit = minf(force_limit, maximum_power * share / maxf(1.0, maxf(absf(belt), absf(speed))))
				# TRACKED-GROUND-002 traction control (optional, 0..1): a belt never
				# spins faster than the slip that already delivers this contact's
				# available traction (x1.25, +1 cell/s) where that target lies
				# between the slewed demand and zero. Keep the force and power limits.
				var control: float = clampf(_number("traction_control", 0.0, 0.0, 1.0), 0.0, 1.0)
				if control > 0.0 and share > 0.0 and regulated:
					var available: float = minf(force_limit, maxf(0.0, float(sample.material_mu)) * pad_grip * load * 0.5)
					var direction: float = signf(belt - controlled_speed)
					var needed: float = (direction * available / (mass * share) + grade) / response
					var cap: float = controlled_speed + needed * 1.25 + direction
					# Wide shoes need less surplus slip on yielding ground.
					if travel_drive and pad_width >= 9.0:
						cap = controlled_speed + needed * 1.02 + direction * 0.12
					if (belt - cap) * direction > 0.0:
						# Grade feedforward or rollback can put the slip cap past zero.
						# Reduce the slewed demand without reversing or amplifying it.
						belt = lerpf(belt, clampf(cap, minf(0.0, belt), maxf(0.0, belt)), control)
				requested = ((belt - controlled_speed) * response - grade) * mass * share
			else:
				# Neutral coasts: no hidden target-velocity drag.
				belt = speed
			var traction_limit: float = minf(force_limit, maxf(0.0, float(sample.material_mu)) * pad_grip * load * 0.5)
			var traction: float = clampf(requested, -traction_limit, traction_limit)
			if _thrown or index == _lost_wheel or not apply_forces:
				traction = 0.0
			var slip: float = (belt - speed) / maxf(1.0, maxf(absf(belt), absf(speed))) if bool(sample.contact) else 0.0
			max_slip = maxf(max_slip, absf(slip))
			force += tangent * traction
			traction_total += traction
			traction_absolute += absf(traction)
			if brake == 0.0:
				power_bound_used += absf(traction) * maxf(absf(belt), absf(speed))
			else:
				brake_power_used += absf(traction) * maxf(absf(speed), absf(float(sample.transport_relative_speed)))
			var target_rows: Array[Dictionary] = _approach_rows if bool(sample.get("approach", false)) else _rows
			target_rows.append({"approach": bool(sample.get("approach", false)), "approach_end": int(sample.get("approach_end", 0)), "support": float(sample.get("support", 1.0)), "approach_suppressed": str(sample.get("approach_suppressed", "")), "position": point, "normal": normal, "tangent": tangent, "footprint": footprint, "normal_load": load * 0.5, "traction_requested": requested, "traction_applied": traction, "slip": slip, "relative_speed": speed, "transport_relative_speed": float(sample.transport_relative_speed), "belt_speed": belt, "commanded_speed": commanded_speed, "left_command": left, "right_command": right, "contact_id": index * 2 + side, "station": index, "track_side": "left" if side == 0 else "right", "contact": bool(sample.contact), "geometric_contact": bool(sample.geometric_contact), "out_of_reach": bool(sample.get("out_of_reach",false)), "normal_rejected": bool(sample.normal_rejected), "extension": float(sample.extension), "compression": float(sample.compression), "suspension_travel": float(sample.extension), "saturation": float(sample.extension) <= travel * 0.12 or load >= normal_cap, "spring_force": float(sample.spring_force) * 0.5, "damping_force": float(sample.damping_force) * 0.5, "bump_force": float(sample.bump_force) * 0.5, "terrain_mu": float(sample.material_mu) * pad_grip, "normal_load_measured": false, "normal_load_source": "unilateral_spring_estimate", "belt_speed_measured": false, "belt_speed_source": "virtual_command_or_free_coast", "traction_source": "applied_impulse", "contact_measured": true, "dynamic_support": is_instance_valid(sample.support_body), "impulse_applied": apply_forces, "native_support": bool(sample.native_support), "displaceable": bool(sample.displaceable), "native_bearing_suppressed": bool(sample.native_bearing_suppressed), "source": str(sample.source), "material_id": int(sample.material_id), "support_distance_offset": float(sample.support_distance_offset)})
		accumulated_force += force
		accumulated_torque += (point - com).cross(force)
		if apply_forces and force.length_squared() > FORCE_EPSILON:
			_apply_at(_chassis, force * dt, point)
			var support: RigidBody2D = sample.support_body
			if is_instance_valid(support):
				_apply_at(support, -force * dt, point)
	# Explicit sleep avoids spring impulses perpetually waking settled bodies.
	# It requires actual near-balance; any changed support or drive wakes again.
	var balanced: bool = (accumulated_force + Vector2(0, mass * gravity)).length() < mass * gravity * 0.01 and absf(accumulated_torque) < mass * gravity * span * 0.001
	if allow_explicit_sleep and not wants_motion and active_contacts > 0 and Vector2(transport.x, transport.y).length() < 0.03 and absf(transport.z) < 0.002 and balanced:
		_quiet_ticks += 1
	else:
		_quiet_ticks = 0
	if _quiet_ticks >= 120 and apply_forces:
		PhysicsServer2D.body_set_state(_chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	_diag = {"model": MODEL_ID, "fault": "", "ray_count": _mounts.size(), "contact_stations": active_contacts, "footprint_rows": _rows.size(), "normal_rejections": rejected_normals, "suspension_saturated": saturated, "normal_load": total_load, "traction_applied": traction_total, "traction_absolute": traction_absolute, "drive_power_bound_used": power_bound_used, "maximum_slip": max_slip, "quiet_ticks": _quiet_ticks, "sleep_source": "pose_quiescence_and_force_balance", "raw_velocity": linear, "pose_velocity": Vector2(transport.x, transport.y), "damping_velocity_source": "successive_rigid_poses", "sleeping_before": previous_sleep, "wake_requested": should_wake, "lost_wheel": _lost_wheel, "damaged_suspension": _damaged_suspension, "track_thrown": _thrown, "grip_scale": _grip_scale, "normal_load_source": "unilateral_spring_estimate", "belt_speed_source": "virtual_command", "side_profile_yaw_supported": false}
	_diag.merge({"drive_controller": "grade_transport" if regulated else "legacy_endpoint", "drive_target": _drive_target, "brake_power_bound_used": brake_power_used, "maximum_brake_force": maximum_brake_force, "maximum_brake_power": maximum_brake_power, "suspension_rest": Array(_actuator_rest), "suspension_actuator_work": _actuator_work, "suspension_absorbed_work": _actuator_absorbed_work, "suspension_actuator_power": (_actuator_work + _actuator_absorbed_work) / dt, "suspension_actuator_stalled": _actuator_stalled}, true)
	if _config.has("climb_trial"):
		_diag["climb_ratio"] = ratio
	_diag["explicit_sleep_admitted"] = allow_explicit_sleep
	var approach_load: float = 0.0
	var approach_traction: float = 0.0
	for row: Dictionary in _approach_rows:
		approach_load += float(row.normal_load)
		approach_traction += float(row.traction_applied)
	_diag.merge({"approach_run": approach_target, "approach_engaged": approach_strength, "approach_contacts": _approach_rows.filter(func(r: Dictionary) -> bool: return bool(r.contact)).size() / 2,
		"approach_load": approach_load, "approach_traction": approach_traction}, true)
	_fuse_approach_terrain()
	_diag.merge(_approach_terrain, true)
	return _rows.duplicate(true)

# Rows for the terrain adapter: the ordinary station rows, with any loaded run
# on native soil folded into its end station.
func terrain_rows() -> Array[Dictionary]:
	return _terrain_rows.duplicate(true)

# TRACKED-GROUND-002 bounded load/shear transfer. The native soil seam admits
# at most six stations x two rows, one horizontal pressure patch per station.
# A run is the end of the same belt as its end station, so its load and shear
# join that station's patch instead of adding rows:
# * end station not on soil: the patch moves to the run's contact;
# * both on soil: one patch spans both supported contacts (longer footprint,
#   lower pressure), carries both loads, and its slip and speeds are the
#   load-weighted horizontal mean. The Rapier impulses are unchanged.
# Contacts more than FUSE_HEIGHT apart vertically cannot share a patch (native
# scans 32 rows up); that load is reported unforwarded, not invented elsewhere.
const FUSE_HEIGHT: float = 24.0
func _fuse_approach_terrain() -> void:
	_terrain_rows = _rows.duplicate(true)
	var forwarded := 0.0
	var unforwarded := 0.0
	var fused := 0
	var moved := 0
	for a: Dictionary in _approach_rows:
		if not bool(a.contact) or not bool(a.native_support) or bool(a.dynamic_support): continue
		var station: int = _mounts.size() - 1 if int(a.approach_end) > 0 else 0
		var index: int = station * 2 + (0 if str(a.track_side) == "left" else 1)
		if index >= _terrain_rows.size(): continue
		var w: Dictionary = _terrain_rows[index]
		var a_tx: float = Vector2(a.tangent).x
		if absf(a_tx) < 0.25:
			unforwarded += float(a.normal_load)
			continue
		var w_soil: bool = bool(w.contact) and bool(w.native_support) and not bool(w.dynamic_support)
		if not w_soil:
			# The belt end on soil is this station's only native footprint.
			var replaced: Dictionary = w.duplicate(true)
			for key: String in ["position", "normal", "tangent", "footprint", "normal_load", "relative_speed", "transport_relative_speed",
					"belt_speed", "slip", "contact", "geometric_contact", "native_support", "displaceable", "dynamic_support", "source", "material_id"]:
				replaced[key] = a[key]
			replaced["approach_fused"] = "replaced"
			replaced["approach_load"] = float(a.normal_load)
			_terrain_rows[index] = replaced
			forwarded += float(a.normal_load)
			moved += 1
			continue
		var wp: Vector2 = w.position
		var ap: Vector2 = a.position
		if absf(ap.y - wp.y) > FUSE_HEIGHT:
			unforwarded += float(a.normal_load)
			continue
		var w_tx: float = Vector2(w.tangent).x
		var w_half: float = Vector2(w.footprint).x * absf(w_tx) * 0.5
		var a_half: float = Vector2(a.footprint).x * absf(a_tx) * 0.5
		var left_x: float = minf(wp.x - w_half, ap.x - a_half)
		var right_x: float = maxf(wp.x + w_half, ap.x + a_half)
		var span: float = minf(right_x - left_x, 120.0)
		var lw: float = float(w.normal_load)
		var la: float = float(a.normal_load)
		var total: float = maxf(lw + la, FORCE_EPSILON)
		# Horizontal components, then expressed along the station tangent.
		var rel: float = (lw * float(w.relative_speed) * w_tx + la * float(a.relative_speed) * a_tx) / total / w_tx
		var belt: float = (lw * float(w.belt_speed) * w_tx + la * float(a.belt_speed) * a_tx) / total / w_tx
		var merged: Dictionary = w.duplicate(true)
		merged["position"] = Vector2((left_x + right_x) * 0.5, wp.y)
		merged["footprint"] = Vector2(span / absf(w_tx), Vector2(w.footprint).y)
		merged["normal_load"] = lw + la
		merged["relative_speed"] = rel
		merged["belt_speed"] = belt
		merged["slip"] = (belt - rel) / maxf(1.0, maxf(absf(belt), absf(rel)))
		merged["approach_fused"] = "spanned"
		merged["approach_load"] = la
		merged["load_centroid_x"] = (lw * wp.x + la * ap.x) / total
		_terrain_rows[index] = merged
		forwarded += la
		fused += 1
	_approach_terrain = {"approach_soil_forwarded": forwarded, "approach_soil_unforwarded": unforwarded,
		"approach_spanned_rows": fused, "approach_replaced_rows": moved, "terrain_rows": _terrain_rows.size()}

# One ray per strut. Each inclined end can additionally probe one riser.
# Count live fade-out too. A primary native probe can sample four shoulders.
func probe_limit() -> int:
	return _mounts.size() + (4 if _approach_engaged > 0.0 else 0)

func approach_rows() -> Array[Dictionary]:
	return _approach_rows.duplicate(true)

# One inclined track run at the front (end = 1) or rear (end = -1) mount. The
# ray leaves the strut top along the approach angle; its rest length is 85% of
# the flat-ground distance at the loaded static ride height, so level ground
# never loads it and a face ahead
# compresses it. Faces are admitted when they oppose the ray (steep banks
# included) but never ceilings. Load is a passive spring/damper. Traction runs
# along the face toward forward-up and is resolved with the ordinary stations.
func _approach_sample(end: int, strength: float, pose: Transform2D, com: Vector2, linear: Vector2, omega: float,
		transport: Vector3, transport_origin: Vector2, down: Vector2, contact_provider: Callable,
		space: PhysicsDirectSpaceState2D, dt: float, normal_cap: float) -> Dictionary:
	var radius: float = float(_config.get("radius", 4.5))
	var travel: float = float(_config.get("travel", 10.0))
	var rest: float = clampf(float(_config.get("rest_length", 7.0)), 0.0, travel)
	var angle: float = deg_to_rad(clampf(float(_config.get("approach_angle", 40.0)), 15.0, 75.0))
	var local_mount: Vector2 = _mounts[_mounts.size() - 1 if end > 0 else 0]
	var mount: Vector2 = pose * local_mount
	var forward: Vector2 = pose.x.normalized() * float(end)
	var direction: Vector2 = (forward * cos(angle) + down * sin(angle)).normalized()
	# Reference the loaded static ride height, not the nominal rest length, so a
	# level machine standing on flat ground never loads its inclined runs.
	var per_station: float = float(_config.get("mass_total", 6.0)) * float(_config.get("gravity", 156.0)) / float(_mounts.size())
	var static_extension: float = clampf(rest - per_station / maxf(1.0, float(_config.get("spring_rate", 110.0))), travel * 0.12, travel)
	var flat_distance: float = (static_extension + radius) / sin(angle)
	# approach_reach: rest length as a fraction of that flat distance. Below 1 the
	# runs touch only faces ahead/behind; at 1 they meet level ground with zero
	# load and share it whenever the hull squats or pitches; above 1 they preload.
	var reach_fraction: float = clampf(float(_config.get("approach_reach", 1.0)), 0.6, 1.25)
	var rest_distance: float = flat_distance * reach_fraction
	var reach: float = flat_distance * maxf(1.05, reach_fraction + 0.1)
	var hit: Dictionary
	if contact_provider.is_valid():
		hit = contact_provider.call(mount, mount + direction * reach)
	else:
		var query: PhysicsRayQueryParameters2D = _queries[0]
		var saved_from: Vector2 = query.from
		var saved_to: Vector2 = query.to
		query.from = mount
		query.to = mount + direction * reach
		hit = space.intersect_ray(query)
		query.from = saved_from
		query.to = saved_to
	if hit.is_empty(): return {}
	var normal: Vector2 = Vector2(hit.normal).normalized()
	var point: Vector2 = Vector2(hit.position)
	if normal.dot(-direction) < 0.2 or normal.dot(Vector2.UP) < -0.3: return {}
	# A near-vertical face may be one pixel riser of a stepped slope. Probe the
	# surface STAIR_PROBE cells further along: if it continues within that rise,
	# the contact takes the slope's chord normal; a tall riser keeps its own.
	if absf(normal.y) < 0.25:
		var along: float = signf(-normal.x) if absf(normal.x) > 0.001 else float(end)
		var top: Vector2 = point + Vector2(along * STAIR_PROBE, -STAIR_PROBE - 0.5)
		var above: Dictionary = contact_provider.call(top, top + Vector2(0.0, STAIR_PROBE + 0.5)) if contact_provider.is_valid() else _probe(space, top, top + Vector2(0.0, STAIR_PROBE + 0.5))
		if not above.is_empty() and Vector2(above.normal).dot(Vector2.UP) >= MIN_UP_DOT:
			var chord: Vector2 = Vector2(above.position) - point
			if chord.length() > 0.5:
				var slope_normal := Vector2(chord.y, -chord.x).normalized()
				if slope_normal.dot(Vector2.UP) < 0.0: slope_normal = -slope_normal
				normal = slope_normal
	var distance: float = mount.distance_to(point)
	var compression: float = rest_distance - distance
	# TRACKED-GROUND-002: the same support law as the ordinary stations. Soft
	# native support scales stiffness; a damaged end station is weak here too.
	var end_station: int = _mounts.size() - 1 if end > 0 else 0
	var support: float = clampf(float(hit.get("support", 1.0)), 0.05, 1.0)
	var station_strength: float = 0.2 if end_station == _damaged_suspension else 1.0
	var spring_rate: float = float(_config.get("spring_rate", 110.0)) * strength * station_strength * support
	var damping: float = float(_config.get("damping", 16.0)) * strength * station_strength
	var transport_relative: Vector2 = Vector2(transport.x, transport.y) + _cross_velocity(transport.z, point - transport_origin) - _support_velocity(hit, point, dt)
	var relative: Vector2 = linear + _cross_velocity(omega, point - com) - _support_endpoint_velocity(hit, point)
	var raw_load: float = spring_rate * compression - damping * transport_relative.dot(normal)
	var load: float = clampf(raw_load, 0.0, normal_cap) if compression > 0.0 else 0.0
	var tangent := Vector2(-normal.y, normal.x)
	# Front run: forward-up. Rear run: backward-up (its belt sign flips below).
	if tangent.dot(pose.x.normalized() * float(end) - down) < 0.0: tangent = -tangent
	# Every native material is a "cellular" contact; only displaceable native
	# material yields. Rigid native material (concrete, rock) keeps the run.
	var native_soil: bool = str(hit.get("source", "")) == "cellular" and bool(hit.get("displaceable", false))
	var suppressed: String = ""
	if end_station == _lost_wheel:
		suppressed = "lost_end_station"
	elif bool(hit.get("native_granular_bearing", false)) and _inside_hull(pose, point):
		# The hull already bears on this native soil; no second strut reaction.
		suppressed = "native_bearing"
	elif native_soil and str(_config.get("approach_terrain", "coupled")) == "rigid":
		# Rigid-only fallback: runs bear only on Rapier/rigid supports.
		suppressed = "rigid_only"
	elif absf(tangent.x) < 0.25:
		# A near-vertical face (over ~75 deg, any material) is a step riser:
		# a run pressing on it only pushes the machine back, and soil there has
		# no native footprint. Stations and hull climb the edge; the run takes
		# inclined faces only.
		suppressed = "near_vertical_face"
	if not suppressed.is_empty(): load = 0.0
	var support_body: RigidBody2D = hit.get("collider") as RigidBody2D
	if is_instance_valid(support_body) and support_body.freeze: support_body = null
	var mu: float = float(_config.get("terrain_mu", 0.8)) * (float(hit.get("friction", 1.0)) if contact_provider.is_valid() else 1.0)
	return {"approach": true, "approach_end": end, "position": point, "normal": normal, "tangent": tangent,
		"extension": distance, "compression": compression, "normal_load": load, "spring_force": spring_rate * compression,
		"damping_force": raw_load - spring_rate * compression, "bump_force": 0.0, "relative_speed": relative.dot(tangent),
		"transport_relative_speed": transport_relative.dot(tangent), "contact": load > FORCE_EPSILON, "geometric_contact": true,
		"normal_rejected": false, "support_body": support_body, "support_id": 0, "support_velocity": Vector2.ZERO,
		"material_mu": mu, "native_support": str(hit.get("source", "")) == "cellular", "displaceable": bool(hit.get("displaceable", false)),
		"native_bearing_suppressed": suppressed == "native_bearing", "source": str(hit.get("source", "rapier")), "material_id": int(hit.get("material_id", -1)),
		"support_distance_offset": 0.0, "support": support, "approach_suppressed": suppressed}

const STAIR_PROBE: float = 3.0

func _probe(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> Dictionary:
	var query: PhysicsRayQueryParameters2D = _queries[0]
	var saved_from: Vector2 = query.from
	var saved_to: Vector2 = query.to
	query.from = from
	query.to = to
	var hit: Dictionary = space.intersect_ray(query)
	query.from = saved_from
	query.to = saved_to
	return hit

func _inside_hull(pose: Transform2D, point: Vector2) -> bool:
	var half: Vector2 = Vector2(_config.get("chassis_size", Vector2(40, 10))) * 0.5
	var local: Vector2 = pose.affine_inverse() * point
	return absf(local.x) <= half.x and absf(local.y) <= half.y

func damage(kind: String) -> void:
	match kind:
		"lost_wheel": _lost_wheel = _mounts.size() - 1
		"damaged_suspension", "suspension": _damaged_suspension = _mounts.size() - 1
		"thrown_track": _thrown = true
		"reduced_traction": _grip_scale = 0.35
		"repair", "reset":
			_lost_wheel = -1
			_damaged_suspension = -1
			_thrown = false
			_grip_scale = 1.0
		_: return
	_wake_pending = true
	_quiet_ticks = 0

func diagnostics() -> Dictionary:
	return _diag.duplicate(true)

func draw(canvas: Node2D) -> void:
	if not _configured or _centers.is_empty():
		return
	var radius: float = float(_config.get("radius", 4.5))
	var color := Color(0.26, 0.82, 0.88)
	var pose: Transform2D = _pose(_chassis)
	var down: Vector2 = pose.y.normalized()
	for index: int in range(_centers.size()):
		if index == _lost_wheel:
			continue
		var local: Vector2 = canvas.to_local(_centers[index])
		canvas.draw_line(canvas.to_local(_last_mounts[index]), local, Color(0.70, 0.75, 0.8), 0.8)
		canvas.draw_arc(local, radius, 0.0, TAU, 18, color, 1.0, true)
		canvas.draw_circle(local, 0.7, color)
	if _thrown:
		return
	# Procedural belt appearance does not imply physical segment bodies.
	var belt := PackedVector2Array()
	for center: Vector2 in _centers:
		belt.append(canvas.to_local(center + down * (radius + 0.6)))
	var front: Vector2 = _centers[-1]
	for index: int in range(1, 9):
		belt.append(canvas.to_local(front + down.rotated(-PI * float(index) / 8.0) * (radius + 0.6)))
	for index: int in range(_centers.size() - 2, -1, -1):
		belt.append(canvas.to_local(_centers[index] - down * (radius + 0.6)))
	var back: Vector2 = _centers[0]
	for index: int in range(1, 9):
		belt.append(canvas.to_local(back - down.rotated(-PI * float(index) / 8.0) * (radius + 0.6)))
	canvas.draw_polyline(belt, Color(0.2, 0.50, 0.57), 1.5, true)

func shutdown() -> void:
	_configured = false
	_host = null
	_chassis = null
	_config.clear()
	_mounts.clear()
	_queries.clear()
	_rows.clear()
	_approach_rows.clear()
	_terrain_rows.clear()
	_approach_engaged = -1.0
	_centers.clear()
	_last_mounts.clear()
	_sleep_support.clear()
	_sleep_support_ids.clear()
	_sleep_material_ids.clear()
	_sleep_mu.clear()
	_sleep_load.clear()
	_sleep_normals.clear()
	_actuator_rest.clear()
	_actuator_work = 0.0
	_actuator_absorbed_work = 0.0
	_actuator_stalled = 0
	_drive_target = 0.0
	_previous_support_poses.clear()
	_current_support_poses.clear()
	_previous_pose = Transform2D.IDENTITY
	_has_previous_pose = false
	_previous_brake = 0.0
	_lost_wheel = -1
	_damaged_suspension = -1
	_grip_scale = 1.0
	_thrown = false
	_wake_pending = false
	_quiet_ticks = 0
	_diag.clear()

func _axis(value: Variant) -> float:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return 0.0
	return clampf(float(value), -1.0, 1.0)

func _number(key: String, fallback: float, minimum: float, maximum: float) -> float:
	var value: Variant = _config.get(key, fallback)
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return clampf(fallback, minimum, maximum)
	return clampf(float(value), minimum, maximum)

func _spring_energy(rest: float, extension: float, stiffness: float, preload_force: float) -> float:
	var compression: float = maxf(0.0, rest - extension)
	return 0.5 * stiffness * compression * compression + preload_force * compression

func _advance_rest(index: int, requested: float, extension: float, stiffness: float, dt: float) -> float:
	# A virtual hydraulic adjuster changes spring rest length, never a body
	# transform. Work is the exact change of positive spring potential at the
	# observed extension; both charging and controlled release share the power
	# budget. Passive impact force can exceed actuator force and stall raising.
	if not bool(_config.get("active_suspension", false)):
		_actuator_rest[index] = requested
		return requested
	var count: float = float(_mounts.size())
	var travel: float = maxf(0.0, float(_config.get("travel", 10.0)))
	var pitch: float = _number("rest_pitch", 0.0, -travel * 0.35, travel * 0.35)
	var target: float = clampf(requested + pitch * (2.0 * float(index) / (count - 1.0) - 1.0), 0.5, travel)
	var previous: float = clampf(_actuator_rest[index], 0.5, travel)
	var rate: float = _number("suspension_actuator_speed", 8.0, 0.0, 24.0)
	var change: float = clampf(target - previous, -rate * dt, rate * dt)
	var weight: float = float(_config.get("mass_total", 6.0)) * float(_config.get("gravity", 156.0))
	var force_limit: float = _number("suspension_actuator_force", weight * 2.0, 0.0, weight * 4.0) / count
	var power_limit: float = _number("suspension_actuator_power", weight * 8.0, 0.0, weight * 32.0) / count
	var preload_force: float = maxf(0.0, float(_config.get("preload", 0.0)))
	if change > 0.0 and stiffness > FORCE_EPSILON:
		var limited: float = minf(change, maxf(0.0, extension + (force_limit - preload_force) / stiffness - previous))
		if limited + FORCE_EPSILON < change:
			_actuator_stalled += 1
		change = limited
	var before: float = _spring_energy(previous, extension, stiffness, preload_force)
	var work: float = _spring_energy(previous + change, extension, stiffness, preload_force) - before
	var budget: float = power_limit * dt
	if absf(work) > budget:
		var low: float = 0.0
		var high: float = 1.0
		# Fixed work: twelve iterations, at most six production stations.
		for _iteration: int in range(12):
			var middle: float = (low + high) * 0.5
			var trial: float = _spring_energy(previous + change * middle, extension, stiffness, preload_force) - before
			if absf(trial) <= budget: low = middle
			else: high = middle
		change *= low
		work = _spring_energy(previous + change, extension, stiffness, preload_force) - before
	_actuator_rest[index] = previous + change
	_actuator_work += maxf(0.0, work)
	_actuator_absorbed_work += maxf(0.0, -work)
	return _actuator_rest[index]

func capture_actuation_state() -> Dictionary:
	return {"schema_version": 1, "rest_lengths": Array(_actuator_rest), "drive_target": _drive_target}

func can_restore_actuation_state(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 3 or value.get("schema_version") != 1 or not value.get("rest_lengths") is Array:
		return false
	if value.rest_lengths.size() != _mounts.size(): return false
	for rest: Variant in value.rest_lengths:
		if typeof(rest) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(rest)) or float(rest) < 0.0 or float(rest) > float(_config.get("travel", 10.0)):
			return false
	var target: Variant = value.get("drive_target")
	return typeof(target) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(target)) and absf(float(target)) <= float(_config.get("max_speed", 46.0))

func restore_actuation_state(value: Variant) -> bool:
	if not can_restore_actuation_state(value): return false
	for index: int in range(_mounts.size()): _actuator_rest[index] = float(value.rest_lengths[index])
	_drive_target = float(value.drive_target)
	_has_previous_pose = false
	_previous_support_poses.clear()
	_current_support_poses.clear()
	_wake_pending = true
	return true

func _pose(body: RigidBody2D) -> Transform2D:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)

func _velocity(body: RigidBody2D) -> Vector2:
	return PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)

func _omega(body: RigidBody2D) -> float:
	return float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))

func _local_com(body: RigidBody2D) -> Vector2:
	var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
	return state.center_of_mass_local if state != null else body.center_of_mass

func _cross_velocity(omega: float, lever: Vector2) -> Vector2:
	return Vector2(-lever.y, lever.x) * omega

func _pose_velocity(current: Transform2D, previous: Transform2D, dt: float) -> Vector3:
	var linear: Vector2 = (current.origin - previous.origin) / dt
	return Vector3(linear.x, linear.y, wrapf(current.get_rotation() - previous.get_rotation(), -PI, PI) / dt)

func _support_velocity(hit: Dictionary, point: Vector2, dt: float) -> Vector2:
	var collider: Object = hit.get("collider") as Object
	if collider is RigidBody2D:
		var body: RigidBody2D = collider as RigidBody2D
		var pose: Transform2D = _pose(body)
		_current_support_poses[body.get_rid()] = pose
		if _previous_support_poses.has(body.get_rid()):
			var transport: Vector3 = _pose_velocity(pose, _previous_support_poses[body.get_rid()], dt)
			return Vector2(transport.x, transport.y) + _cross_velocity(transport.z, point - pose.origin)
		return _velocity(body) + _cross_velocity(_omega(body), point - pose * _local_com(body))
	if collider is StaticBody2D:
		var body: StaticBody2D = collider as StaticBody2D
		return body.constant_linear_velocity + _cross_velocity(body.constant_angular_velocity, point - body.global_position)
	return Vector2.ZERO

func _support_endpoint_velocity(hit: Dictionary, point: Vector2) -> Vector2:
	var collider: Object = hit.get("collider") as Object
	if collider is RigidBody2D:
		var body: RigidBody2D = collider as RigidBody2D
		return _velocity(body) + _cross_velocity(_omega(body), point - _pose(body) * _local_com(body))
	if collider is StaticBody2D:
		var body: StaticBody2D = collider as StaticBody2D
		return body.constant_linear_velocity + _cross_velocity(body.constant_angular_velocity, point - body.global_position)
	return Vector2.ZERO

func _apply_at(body: RigidBody2D, impulse: Vector2, point: Vector2) -> void:
	PhysicsServer2D.body_apply_impulse(body.get_rid(), impulse, point - _pose(body).origin)
