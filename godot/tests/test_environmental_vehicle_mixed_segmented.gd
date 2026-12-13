extends SceneTree

# Actual-engine preflight, NOT a migrated vehicle application. Native World
# shares the authoritative interval clock and supplies observed Water wetness;
# this intentionally uses empty native occupancy payloads, with a separate
# authored fixed Rapier ray support. Native hull displacement, terrain
# mutation and ObjectShard custody require a subsequent owner adapter.
const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const Batch = preload("res://scripts/environmental_vehicle_batch.gd")
const Boat = preload("res://scripts/pixelboat_controller.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const DT: float = 1.0 / 60.0

class IntervalOwner extends "res://scripts/mechanical_interval_session.gd":
	func initialize_owned(space: RID, bodies: Array[RigidBody2D], sizes: PackedVector2Array, ids: PackedInt64Array) -> Error:
		if not _dynamic_roster:
			return initialize_cohort(space, bodies, sizes, ids)
		return super.initialize_owned(space, bodies, sizes, ids)

class Assembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	func _new_owner() -> RefCounted:
		return IntervalOwner.new()

var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var unsupported: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("ENVIRONMENTAL_VEHICLE_PREFLIGHT: " + label)
	return ok

func _retire(candidate: RefCounted, adapter: RefCounted) -> void:
	adapter.retire()
	var receipt: Dictionary = candidate.retire()
	for _frame: int in range(4):
		if receipt.get("complete", false):
			break
		await process_frame
		receipt = candidate.retire()
	check(receipt.get("complete", false), "mixed owner natural retirement")

func _contacts(candidate: RefCounted, sample: Dictionary) -> Array:
	var hits: Array = []
	var moving: Dictionary = sample.bodies[202]
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(candidate._view.world_2d.space)
	for x: float in [-18.0, -12.0, -6.0, 6.0, 12.0, 18.0]:
		var start: Vector2 = Transform2D(moving.pose) * Vector2(x, 3)
		var ray := PhysicsRayQueryParameters2D.create(start, start + Vector2.DOWN * 30.0, 2)
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			continue
		if hit.get("rid") != candidate._bodies[404].get_rid():
			check(false, "ray hit unexpected support")
			continue
		hits.append({"generation": sample.snapshot.generation, "step": sample.snapshot.step,
			"roster_revision": int(sample.status.roster_revision),
			"point": hit.position, "normal": hit.normal, "compression": 16.0 - start.distance_to(hit.position),
			"support": 1.0, "friction": 0.8, "support_id": 404, "support_velocity": Vector2.ZERO,
			"bearing_suppressed": false})
	return hits

# Independent per-segment rigid-body impulse ledger, about actual captured COM.
# No collision response expected in this isolated force witness (masks zero).
func _expected(sample: Dictionary, intents: Array) -> Dictionary:
	var result: Dictionary = {}
	for id: int in [101, 202, 303]:
		result[id] = {"linear": Vector2(sample.bodies[id].velocity), "angular": float(sample.bodies[id].omega)}
	for row: Dictionary in intents:
		var id: int = row.body_id
		if not result.has(id):
			continue
		var b: Dictionary = sample.bodies[id]
		var j := Vector2.ZERO
		var moment: float = 0.0
		var delta: float = float(sample.segment_delta)
		var com: Vector2 = Transform2D(b.pose).basis_xform(Vector2(b.com))
		match row.kind:
			"offset_force":
				j = Vector2(row.vector) * delta
				moment = (Vector2(row.point) - com).cross(j)
			"point_impulse":
				j = Vector2(row.vector)
				moment = (Vector2(row.point) - Transform2D(b.pose).origin - com).cross(j)
			"central_wrench":
				j = Vector2(row.vector) * delta
				moment = float(row.torque) * delta
			"central_impulse":
				j = Vector2(row.vector)
				moment = float(row.torque)
			"torque":
				moment = float(row.torque) * delta
			_:
				check(false, "unexpected mixed command vocabulary: " + str(row.kind))
		result[id].linear += j / float(b.mass)
		result[id].angular += moment / float(b.inertia)
	return result

func _case(segments: int, wet: bool) -> void:
	var label: String = "%d segments/wet=%s" % [segments, wet]
	var candidate: RefCounted = Assembly.new()
	var adapter: RefCounted = Adapter.new()
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	var inspector: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(native != null and inspector != null, label + " native types"):
		return
	if not check(native.diagnostic_reset({"extent": Vector2i(256, 256), "workbench": true, "workers": 1}), label + " native World"):
		return
	if wet and not check(native.diagnostic_fill_rect(Vector2i(8, 40), Vector2i(112, 100), 3, 7), label + " actual Water placement"):
		return
	var boat: Dictionary = Fixture.body(101, Vector2(64, 80), 400.0, false, Vector2(1, -0.5))
	var tank: Dictionary = Fixture.body(202, Vector2(180, 130), 400.0)
	var aircraft: Dictionary = Fixture.body(303, Vector2(64, 24), 80.0, false, Vector2(1, -0.5))
	aircraft.velocity = Vector2(45, -2)
	aircraft.shapes[0].data = Vector2(24, 3)
	var ground: Dictionary = Fixture.body(404, Vector2(180, 150), 400.0, true)
	ground.shapes[0].data = Vector2(120, 8)
	ground.layer = 2
	if not check(candidate.stage(self, Fixture.description([boat, tank, aircraft, ground])).get("ok", false), label + " stage"):
		await _retire(candidate, adapter)
		return
	if not check(candidate.activate().get("ok", false), label + " activate"):
		await _retire(candidate, adapter)
		return
	var owner: RefCounted = candidate._owner
	if not check(owner.bind_native_world(native).get("accepted", false), label + " sole authoritative native interval owner"):
		await _retire(candidate, adapter)
		return
	var identity: Callable = func() -> Dictionary:
		return {"world_generation": int(native.get_liquid_policy_session_generation()),
			"roster_revision": int(owner.roster_status().roster_revision)}
	if not check(adapter.bind(candidate, candidate.capture_for_commands, identity).get("ok", false), label + " one common adapter"):
		await _retire(candidate, adapter)
		return
	var boat_controller: RefCounted = Boat.new()
	var definition: Dictionary = BoatProfile.definition(BoatProfile.ID)
	var flight: RefCounted = Flight.new()
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.gravity = 0.0
	profile.max_thrust = 80.0
	profile.max_acceleration = 300.0
	profile.max_angular_acceleration = 20.0
	if not check(boat_controller.configure(definition.boat, definition.boat_thrust) and flight.configure(profile), label + " original controller laws"):
		await _retire(candidate, adapter)
		return
	var mount: Vector2 = definition.propulsor_mount
	var wet_turns: int = 0
	var thrust_turns: int = 0
	var ray_hits: int = 0
	var flight_turns: int = 0
	var completed: int = 0
	var single_impulses: int = 0
	var max_linear: float = 0.0
	var max_angular: float = 0.0
	var time_usec: int = Time.get_ticks_usec()
	var start_tick: int = int(native.get_tick_index())
	var start_step: int = int(owner.observe().step)
	var faulted: bool = false
	for tick: int in range(6):
		if not check(owner.begin_interval(segments).get("accepted", false), label + " interval begins"):
			faulted = true
			break
		check(not native.simulation_tick(), label + " uncoordinated native tick fenced")
		for segment: int in range(segments):
			if not check(owner.prepare_segment().get("accepted", false), label + " prepare"):
				faulted = true
				break
			var sample: Dictionary = adapter.sample()
			if not check(sample.get("ok", false), label + " one prepared frontier"):
				faulted = true
				break
			var delta: float = float(sample.segment_delta)
			var b: Dictionary = sample.bodies[101]
			var point: Vector2 = Transform2D(b.pose) * mount
			var actual: Dictionary = inspector.inspect_material_lab_cell(native, Vector2i(floori(point.x), floori(point.y)))
			var wetness: float = 1.0 if int(actual.get("material", 0)) == 3 and int(actual.get("state_a", 0)) > 0 else 0.0
			var marine_model: Dictionary = boat_controller.advance({"move": Vector2(0, -0.12), "boat": {}},
				Transform2D(b.pose).get_rotation(), mount - Vector2(b.com), wetness, delta, b.omega, b.inertia)
			wet_turns += int(wetness > 0.0)
			thrust_turns += int(Vector2(marine_model.get("force", Vector2.ZERO)) != Vector2.ZERO)
			check(wetness > 0.0 or Vector2(marine_model.get("force", Vector2.ZERO)) == Vector2.ZERO, label + " dry thrust refusal")
			var contacts: Array = _contacts(candidate, sample)
			ray_hits += contacts.size()
			var a: Dictionary = sample.bodies[303]
			var motion: Dictionary = {"position": a.pose.origin, "velocity": a.velocity, "angle": a.pose.get_rotation(),
				"angular_velocity": a.omega, "mass": a.mass, "inertia": a.inertia, "center_of_mass": a.com}
			var shared_time: float = tick * DT + float(owner.interval_status().consumed_delta)
			var wind: float = 3.0 + sin(shared_time)
			var air: Dictionary = {"valid": true, "density": 1.2, "wind": Vector2(wind, -0.5),
				"surface_samples": [{"id": "main_wing", "density": 1.2, "wind": Vector2(wind, -0.5)},
					{"id": "tail", "density": 1.19, "wind": Vector2(wind - 1, -0.25)}]}
			var model: Dictionary = flight.advance(motion, {"thrust": 0.45, "torque": 0.01, "assistance": "manual"}, air, delta)
			var marine: Dictionary = {"id": 101, "controller": marine_model, "mount": mount, "gravity": Vector2.ZERO}
			var tracked: Dictionary = {"id": 202, "contacts": contacts, "belt": 4.0,
				"ratings": {"spring_stiffness": 40.0, "spring_damping": 4.0, "traction_stiffness": 8.0, "traction": 0.6, "load_limit": 20.0}}
			var aerial: Dictionary = {"id": 303, "model": model}
			if tick == 0 and segment == 0:
				var wrong: Dictionary = aerial.duplicate(true)
				wrong.id = 101
				check(not Batch.compose(sample, marine, tracked, wrong).get("ok", false), label + " duplicate vehicle identity refused")
			var plan: Dictionary = Batch.compose(sample, marine, tracked, aerial)
			if not check(plan.get("ok", false), label + " combined translation: " + str(plan.get("reason", ""))):
				faulted = true
				break
			flight_turns += int(Vector2(plan.aerial.total_force).length() > 0.0)
			var intents: Array = plan.intents
			# Exactly one independent one-time impulse across the entire case.
			if tick == 0 and segment == 0:
				intents.append({"kind": "central_impulse", "body_id": 303, "vector": Vector2(0.5, 0), "torque": 0.0})
				single_impulses += 1
			var expected: Dictionary = _expected(sample, intents)
			if not check(adapter.deliver(sample.ticket, intents).get("ok", false), label + " one shared command submission"):
				faulted = true
				break
			var advanced: Dictionary = owner.advance_segment()
			if not check(advanced.get("accepted", false), label + " one owned step"):
				faulted = true
				break
			check(int(native.get_tick_index()) == start_tick + tick, label + " no native semantic advance per segment")
			check(not adapter.submit(sample.ticket).get("ok", false), label + " prior ticket cannot replay")
			for id: int in [101, 202, 303]:
				var rid: RID = candidate._bodies[id].get_rid()
				var velocity: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
				var omega: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
				var linear_error: float = velocity.distance_to(expected[id].linear)
				var angular_error: float = absf(omega - expected[id].angular)
				max_linear = maxf(max_linear, linear_error)
				max_angular = maxf(max_angular, angular_error)
				check(linear_error < 0.0002 and angular_error < 0.00004, label + " actual point-wrench response for " + str(id))
		if faulted:
			break
		var done: Dictionary = owner.complete_interval()
		if not check(done.get("accepted", false), label + " native interval completes"):
			faulted = true
			break
		completed += 1
		check(int(native.get_tick_index()) == start_tick + completed and int(owner.observe().step) == start_step + completed * segments,
			label + " exact independent clocks")
		check(absf(float(done.consumed_delta) - DT) < 1e-12 and absf(float(done.native_consumed_delta) - DT) < 1e-12,
			label + " equal elapsed durations")
	if faulted:
		owner.cancel_interval()
	check(completed == 6 and single_impulses == 1, label + " complete case and one impulse")
	check(ray_hits > 0 and flight_turns > 0, label + " terrestrial and aerial response")
	check(wet_turns > 0 and thrust_turns > 0 if wet else wet_turns == 0 and thrust_turns == 0, label + " actual wet/dry controls")
	check(not candidate.capture().get("ok", false), label + " native state capture explicitly unsupported")
	rows.append({"segments": segments, "wet": wet, "native_ticks": completed, "mechanical_steps": int(owner.observe().step) - start_step,
		"wet_turns": wet_turns, "thrust_turns": thrust_turns, "ray_hits": ray_hits, "flight_turns": flight_turns,
		"linear_error_max": max_linear, "angular_error_max": max_angular, "elapsed_wall_usec": Time.get_ticks_usec() - time_usec,
		"scope": "actual native wetness, authored fixed ray support, analytic wind; no native occupancy coupling"})
	await _retire(candidate, adapter)

func _run() -> void:
	# The original unexecuted #891 sixteen-segment positive contract has an
	# independently retained actual failure. The unchanged aircraft law refuses
	# 1/960 second; qualify its honest boundary separately from supported motion.
	for segments: int in [1, 2, 4, 8]:
		await _case(segments, true)
	await _case(4, false)
	await _unsupported_sixteen()
	check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all mixed owner leases released")
	print("ENVIRONMENTAL_VEHICLE_PREFLIGHT ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "measurements": rows, "unsupported":unsupported,"engine": Engine.get_version_info(),
		"physics_server": PhysicsServer2D.get_class(), "scope": "mixed representative consumer force/clock proof only"}))
	quit(0 if failures.is_empty() else 1)

func _unsupported_sixteen() -> void:
	var native: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"extent":Vector2i(256,256),"workbench":true,"workers":1}),"refused mixed native World")
	var candidate: RefCounted = Assembly.new()
	var adapter: RefCounted = Adapter.new()
	var bodies: Array = [Fixture.body(101,Vector2(40,40),400.0),Fixture.body(202,Vector2(120,40),400.0),
		Fixture.body(303,Vector2(200,40),80.0)]
	if not check(candidate.stage(self,Fixture.description(bodies)).get("ok",false),"refused mixed stage"):
		await _retire(candidate,adapter);return
	if not check(candidate.activate().get("ok",false),"refused mixed activation"):
		await _retire(candidate,adapter);return
	var owner: RefCounted = candidate._owner
	check(owner.bind_native_world(native).get("accepted",false),"refused mixed binds actual native owner")
	var identity: Callable = func() -> Dictionary:
		return {"world_generation":int(native.get_liquid_policy_session_generation()),"roster_revision":int(owner.roster_status().roster_revision)}
	check(adapter.bind(candidate,candidate.capture_for_commands,identity).get("ok",false),"refused mixed adapter")
	var tick: int = int(native.get_tick_index())
	var step: int = int(owner.observe().step)
	var before: String = str(native.get_physical_state_hash())
	check(owner.begin_interval(16).get("accepted",false),"native owner independently supports sixteen")
	check(owner.prepare_segment().get("accepted",false),"sixteen prepares without consuming time")
	var sample: Dictionary = adapter.sample()
	check(sample.get("ok",false),"refused mixed uses actual prepared sample")
	var refused: Dictionary = Batch.compose(sample,{"id":101},{"id":202},{"id":303})
	check(not refused.get("ok",false) and refused.get("reason")=="mixed_segment_delta","whole mixed batch explicitly refuses aircraft duration")
	check(int(native.get_tick_index())==tick and int(owner.observe().step)==step,"refused mixed batch consumes neither clock")
	check(str(native.get_physical_state_hash())==before,"refused mixed batch preserves native material exactly")
	check(owner.cancel_interval().get("accepted",false),"unconsumed mixed reservation cancels")
	unsupported.append({"segments":16,"reason":refused.get("reason"),"native_ticks_consumed":int(native.get_tick_index())-tick,
		"mechanical_steps_consumed":int(owner.observe().step)-step,"original_flight_minimum_delta":1.0/600.0})
	await _retire(candidate,adapter)
