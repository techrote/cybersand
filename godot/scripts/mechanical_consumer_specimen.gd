extends RefCounted

# Executable hosts for the opt-in Physics Workshop. Each has one semantic
# assembly and one mechanical owner. Water and Sand use the existing one-segment
# Workbench route; complete vehicle applications are not migrated here.
const Semantic = preload("res://scripts/rapier_semantic_reconstruction.gd")
const Adapter = preload("res://scripts/mechanical_consumer_adapter.gd")
const Commands = preload("res://scripts/mechanical_consumer_commands.gd")
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
const Actuator = preload("res://scripts/mechanical_finite_actuator.gd")
const Boat = preload("res://scripts/pixelboat_controller.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const MaterialFlight = preload("res://scripts/mechanical_material_flight_specimen.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DT: float = 1.0 / 60.0
const EXTENT := Vector2i(256, 256)
const FAMILIES: Array[String] = ["water", "traction", "flight", "rotary", "sand_boom", "material_glider"]
const DAM: String = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"

class NativeAssembly extends "res://scripts/rapier_semantic_reconstruction.gd":
	const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
	func _new_owner() -> RefCounted:
		var bridge: RefCounted = Bridge.new()
		bridge.production_owned_requested = true
		return bridge

class NativeRig extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array
	func bodies() -> Array:
		return [body]
	func collision_rects(_part: int) -> Array:
		return rectangles.duplicate(true)

var candidate: RefCounted
var adapter: RefCounted
var native: Object
var native_adapter: Object
var family: String = ""
var controller: RefCounted
var definition: Dictionary = {}
var last: Dictionary = {}
var elapsed: float = 0.0
var worker_count: int = 1
var _tree: SceneTree
var _retired: bool = true
var _failed: bool = false
var _native_generation: int = 0
var _snapshot_serial: int = 0
var _retirements: Array[RefCounted] = []

static func body(id: int, point: Vector2, size: Vector2,
		fixed: bool = false, mass: float = 2.0, inertia: float = 200.0) -> Dictionary:
	return {"id": id, "rest_pose": Transform2D(0.0, point), "pose": Transform2D(0.0, point),
		"velocity": Vector2.ZERO, "omega": 0.0, "sleeping": false, "can_sleep": true,
		"static": fixed, "mass": mass, "inertia": inertia, "com": Vector2.ZERO,
		"gravity": 0.0, "linear_damp": 0.0, "angular_damp": 0.0, "friction": 0.4,
		"bounce": 0.0, "layer": 1, "mask": 0, "ccd": 2,
		"shapes": [{"kind": "rectangle", "data": size, "pose": Transform2D.IDENTITY, "disabled": false}]}

func _description() -> Dictionary:
	var bodies: Array = []
	var joints: Array = []
	match family:
		"water":
			definition = BoatProfile.definition(BoatProfile.ID)
			var hull: Dictionary = definition.parts[0]
			var moving: Dictionary = body(101, Vector2(128, 92), hull.size, false, hull.mass, hull.inertia)
			moving.com = Vector2(1.25, -0.75)
			moving.shapes = []
			for rectangle: Dictionary in hull.collision_rects:
				moving.shapes.append({"kind": "rectangle", "data": rectangle.size,
					"pose": Transform2D(0.0, rectangle.center), "disabled": false})
			bodies = [moving]
		"traction":
			var moving: Dictionary = body(101, Vector2(96, 130), Vector2(48, 8), false, 2.0, 400.0)
			moving.mask = 2
			var ground: Dictionary = body(202, Vector2(128, 150), Vector2(640, 8), true)
			ground.layer = 2
			ground.mask = 1
			bodies = [moving, ground]
		"flight":
			var moving: Dictionary = body(101, Vector2(64, 130), Vector2(24, 3), false, 2.0, 80.0)
			moving.velocity = Vector2(32, 0)
			moving.com = Vector2(1, -0.5)
			bodies = [moving]
		"rotary":
			var fixed: Dictionary = body(101, Vector2(128, 128), Vector2(8, 8), true)
			var moving: Dictionary = body(202, Vector2(128, 128), Vector2(70, 7), false, 2.0, 820.0)
			bodies = [fixed, moving]
			joints = [{"id": 501, "kind": "pin", "a": 101, "b": 202,
				"anchor_a": Vector2.ZERO, "anchor_b": Vector2.ZERO, "collisions_disabled": true,
				"parameters": {"softness": 0.0, "lower": -0.85, "upper": 0.85,
					"motor_velocity": 0.0, "limit_enabled": true, "motor_enabled": false}}]
		"sand_boom":
			var fixed: Dictionary = body(101, Vector2(84, 136), Vector2(8, 8), true)
			var moving: Dictionary = body(202, Vector2(116, 136), Vector2(70, 7), false, 2.0, 820.0)
			bodies = [fixed, moving]
			joints = [{"id": 501, "kind": "pin", "a": 101, "b": 202,
				"anchor_a": Vector2.ZERO, "anchor_b": Vector2(-32, 0), "collisions_disabled": true,
				"parameters": {"softness": 0.0, "lower": -0.65, "upper": 0.85,
					"motor_velocity": 0.0, "limit_enabled": true, "motor_enabled": false}}]
	return {"schema": 1, "source_generation": 0, "source_step": 0,
		"fixed_delta": DT, "bodies": bodies, "joints": joints}

func initialize(tree: SceneTree, requested_family: String, workers: int = 1,
		with_water: bool = true) -> Dictionary:
	if not _retired or not family.is_empty() or OS.get_thread_caller_id() != OS.get_main_thread_id() \
		or requested_family not in FAMILIES or workers not in [1, 2, 4, 6]:
		return {"ok": false, "reason": "specimen_lifecycle_or_configuration"}
	_tree = tree
	family = requested_family
	worker_count = workers
	_failed = false
	_retired = false
	if family == "material_glider":
		candidate = MaterialFlight.new()
		var material_admission: Dictionary = candidate.initialize(tree, workers)
		native = candidate.native
		adapter = candidate.adapter
		last = material_admission.duplicate(true)
		_failed = not material_admission.get("ok", false)
		return material_admission
	candidate = NativeAssembly.new() if family in ["water", "sand_boom"] else Semantic.new()
	var staged: Dictionary = candidate.stage(tree, _description())
	if not staged.get("ok", false):
		return _fault("stage", staged)
	var active: Dictionary = candidate.activate()
	if not active.get("ok", false):
		return _fault("activate", active)
	if family in ["water", "sand_boom"]:
		var prepared: Dictionary = _create_native(with_water)
		if not prepared.ok:
			return _fault("native_world", prepared)
	if family == "water":
		controller = Boat.new()
		if not controller.configure(definition.boat, definition.boat_thrust):
			return _fault("vessel_controller", {})
	elif family == "flight":
		controller = Flight.new()
		var profile: Dictionary = Flight.default_profile("surfaces")
		profile.gravity = 0.0
		profile.max_thrust = 80.0
		profile.max_acceleration = 300.0
		profile.max_angular_acceleration = 20.0
		if not controller.configure(profile):
			return _fault("flight_controller", {})
	adapter = Adapter.new()
	var bound: Dictionary = adapter.bind(candidate, candidate.capture, _identity)
	if not bound.ok:
		return _fault("binding", bound)
	last = {"ok": true, "family": family, "mechanical_steps": 0, "native_tick": 0,
		"elapsed": 0.0, "scope": scope()}
	return last.duplicate(true)

func snapshot() -> Dictionary:
	if family == "material_glider":
		return candidate.snapshot() if candidate != null and not _retired else {}
	return candidate.observe() if candidate != null and not _retired else {}

func geometry() -> Array:
	if family == "material_glider":
		return candidate.geometry() if candidate != null and not _retired else []
	return candidate._spec.bodies.duplicate(true) if candidate != null and not _retired else []

func capture_state() -> Dictionary:
	if _retired or _failed or native != null:
		return {"ok": false, "reason": "native_or_inactive_capture_scope"}
	var captured: Dictionary = candidate.capture()
	if not captured.ok:
		return captured
	return {"ok": true, "state": {"family": family, "mechanics": captured.state,
		"elapsed": elapsed, "controller": controller.continuation_state() if family == "flight" else {}}}

func reconstruct(value: Dictionary) -> Dictionary:
	if _retired or _failed or native != null or not Commands.keys(value, ["family", "mechanics", "elapsed", "controller"]) \
		or value.family != family or not value.mechanics is Dictionary or not value.controller is Dictionary \
		or not Commands.number(value.elapsed, 0.0, 1000000000.0):
		return {"ok": false, "reason": "reconstruction_scope"}
	if family == "flight" and not Flight.validate_continuation(value.controller, controller.configuration()).is_empty():
		return {"ok": false, "reason": "flight_continuation"}
	var replacement: RefCounted = Semantic.new()
	var staged: Dictionary = replacement.stage(_tree, value.mechanics)
	if not staged.ok:
		replacement.retire()
		_retirements.append(replacement)
		return staged
	var activated: Dictionary = replacement.activate(candidate)
	if not activated.ok:
		replacement.retire()
		_retirements.append(replacement)
		return activated
	adapter.retire()
	_retirements.append(candidate)
	candidate = replacement
	adapter = Adapter.new()
	var bound: Dictionary = adapter.bind(candidate, candidate.capture, _identity)
	if not bound.ok:
		return _fault("reconstructed_binding", bound)
	if family == "flight":
		controller.restore_continuation(value.controller)
	elapsed = float(value.elapsed)
	last = {"ok": true, "family": family, "reason": "supported_semantic_reconstruction",
		"mechanical_steps": candidate.observe().step, "native_tick": -1, "elapsed": elapsed}
	return last.duplicate(true)

func cancel_controls() -> void:
	if family == "material_glider" and candidate != null:
		candidate.cancel_controls()
	if controller != null:
		controller.cancel()

func retire() -> Dictionary:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return {"ok": false, "complete": false, "reason": "owner_thread"}
	_retired = true
	if adapter != null:
		adapter.retire()
	cancel_controls()
	var complete: bool = true
	if candidate != null:
		complete = bool(candidate.retire().get("complete", false))
	for old: RefCounted in _retirements:
		complete = bool(old.retire().get("complete", false)) and complete
	if complete:
		_retirements.clear()
		native = null
		native_adapter = null
	return {"ok": true, "complete": complete, "reason": "specimen_retirement"}

func _fault(reason: String, detail: Dictionary) -> Dictionary:
	_failed = true
	last = {"ok": false, "reason": reason, "detail": detail.duplicate(true),
		"recovery": "retire and create a fresh specimen; consumed mechanical/native effects are retained"}
	return last.duplicate(true)

func _identity() -> Dictionary:
	return {"world_generation": int(native.get_liquid_policy_session_generation()) if native != null else candidate.generation(),
		"roster_revision": 1}

func _create_native(with_material: bool) -> Dictionary:
	if not ClassDB.class_exists(&"CyberNativeCellWorld") or not ClassDB.class_exists(&"CyberDemoBridge"):
		return {"ok": false, "reason": "native_extensions"}
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	native_adapter = ClassDB.instantiate(&"CyberDemoBridge")
	var checked: Dictionary = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	if not checked.get("ok", false):
		return {"ok": false, "reason": "liquid_contract"}
	var owner: RefCounted = candidate._owner
	var rigs: Array = []
	var definitions: Array = []
	for description: Dictionary in candidate._spec.bodies:
		var rig := NativeRig.new()
		rig.body = candidate._bodies[description.id]
		if family == "water":
			rig.rectangles = definition.parts[0].collision_rects.duplicate(true)
		else:
			rig.rectangles = [{"center": Vector2.ZERO, "size": description.shapes[0].data}]
		rigs.append(rig)
		definitions.append({"instance_id": description.id,
			"workbench_options": {"response": "LA-SELECTIVE", "budget": 20.0}})
	if owner.configure_instances(definitions, rigs, 1) != OK:
		return {"ok": false, "reason": "native_roster"}
	var drives: Array[bool] = []
	drives.resize(rigs.size())
	drives.fill(false)
	var sample: Dictionary = owner.pack_sample(drives)
	var placements := PackedInt32Array([44, 88, 3, 64, 1, 209, 88, 3, 64, 1, 44, 149, 168, 3, 1])
	if family == "water":
		if with_material:
			placements.append_array(PackedInt32Array([47, 98, 162, 51, 3]))
	else:
		placements = PackedInt32Array([44, 100, 3, 93, 1, 209, 100, 3, 93, 1, 44, 190, 168, 3, 1])
		if with_material:
			placements.append_array(PackedInt32Array([125, 140, 64, 50, 2]))
	var options: Dictionary = {"workbench_extent": EXTENT, "workbench_response": "LA-SELECTIVE",
		"workbench_sample": sample, "region": PackedInt32Array([0, 0, EXTENT.x, EXTENT.y]),
		"intent": "exploratory", "definition_hash": checked.hash,
		"workbench_worker_threads": worker_count, "initial_bodies": owner.pack_body_states()}
	var token: int = native_adapter.prepare_liquid_world(native, placements, checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics), PackedInt32Array(),
		native_adapter.default_liquid_policy(), options)
	if token <= 0 or not native_adapter.commit_liquid_world(native, token):
		return {"ok": false, "reason": "native_commit", "detail": native_adapter.get_last_error()}
	_native_generation = int(native.get_liquid_policy_session_generation())
	return {"ok": true, "reason": "native_environment_committed", "native_generation": _native_generation}

func scope() -> String:
	match family:
		"water": return "Original stepped hull and controls, actual native Water wetness and bounded cellular pressure; complete boat hydrodynamics/equipment not migrated. One native tick and one owned mechanical step per turn."
		"traction": return "Six actual suspension rays, bounded spring/friction response and explicit fixed-ground reaction; excavation and complete finite tank drivetrain remain outside this specimen."
		"flight": return "Original distributed aerodynamic model and propulsor; host-owned spatial wind samples. Native cellular damage and full aircraft application remain outside this specimen."
		"rotary": return "Finite rotary effort and instantaneous work bound at a passive COM pin with angular limits. Off-COM and compound constrained actuation remain refused."
		"sand_boom": return "One fixed passive pin, finite boom drive and actual native Sand contact/displacement. Drive ratings use the completed mechanical sample; native work is additional. Bucket cargo, calibrated soil work and general multibody actuation remain outside this specimen."
		"material_glider": return candidate.scope() if candidate != null else "Native material glider"
	return ""

func damage_airframe(operation: String) -> Dictionary:
	if family != "material_glider" or _retired or _failed:
		return {"ok": false, "reason": "native_material_glider_required"}
	var result: Dictionary = candidate.damage(operation)
	adapter = candidate.adapter
	if result.get("ok", false):
		last = candidate.last.duplicate(true)
	return result

func _water_plan(sample: Dictionary, controls: Dictionary) -> Dictionary:
	if native == null or int(native.get_liquid_policy_session_generation()) != _native_generation:
		return {"ok": false, "reason": "native_generation_changed"}
	var moving: Dictionary = sample.bodies[101]
	var point: Vector2 = Transform2D(moving.pose) * Vector2(definition.propulsor_mount)
	var cell := Vector2i(floori(point.x), floori(point.y))
	var actual: Dictionary = native_adapter.inspect_material_lab_cell(native, cell)
	# One current authoritative propulsor cell; this is not the donor's
	# distributed hydro wetness estimator or a complete flooding implementation.
	var wetness: float = 1.0 if int(actual.get("material", 0)) == 3 and int(actual.get("state_a", 0)) > 0 else 0.0
	var response: Dictionary = controller.advance({"move": Vector2(float(controls.get("steer", 0.0)), -float(controls.get("drive", 0.0))),
		"effort": 1.0, "boat": {"pump": bool(controls.get("pump", false)), "unweight": bool(controls.get("unweight", false)),
			"brace": bool(controls.get("brake", false))}}, Transform2D(moving.pose).get_rotation(),
		Vector2(definition.propulsor_mount) - Vector2(moving.com), wetness, DT, moving.omega, moving.inertia)
	var plan: Dictionary = Forces.boat(sample, 101, response, definition.propulsor_mount, Vector2.ZERO)
	plan["wetness"] = wetness
	plan["wetness_cell"] = cell
	plan["wetness_material"] = int(actual.get("material", -1))
	plan["control_force"] = response.get("force", Vector2.ZERO)
	plan["control_torque"] = response.get("torque", 0.0)
	return plan

func _traction_plan(sample: Dictionary, controls: Dictionary) -> Dictionary:
	var moving: Dictionary = sample.bodies[101]
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(candidate._view.world_2d.space)
	var contacts: Array = []
	for x: float in [-18.0, -12.0, -6.0, 6.0, 12.0, 18.0]:
		var from: Vector2 = Transform2D(moving.pose) * Vector2(x, 3)
		var down: Vector2 = Transform2D(moving.pose).y * 30.0
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + down, 2))
		if hit.is_empty():
			continue
		contacts.append({"generation": sample.snapshot.generation, "step": sample.snapshot.step,
			"point": hit.position, "normal": hit.normal, "compression": 16.0 - from.distance_to(hit.position),
			"support": 1.0, "friction": 0.8, "support_id": 202, "support_velocity": Vector2.ZERO,
			"bearing_suppressed": false})
	var plan: Dictionary = Forces.virtual_contacts(sample, 101, contacts,
		{"spring_stiffness": 40.0, "spring_damping": 4.0, "traction_stiffness": 8.0,
			"traction": 0.6, "load_limit": 20.0}, float(controls.get("drive", 0.0)) * 12.0)
	if plan.ok:
		plan.intents.append({"kind": "central_wrench", "body_id": 101,
			"vector": Vector2(0, 60.0 * float(moving.mass)), "torque": 0.0})
	return plan

func _flight_plan(sample: Dictionary, controls: Dictionary) -> Dictionary:
	var moving: Dictionary = sample.bodies[101]
	var motion: Dictionary = {"position": moving.pose.origin, "velocity": moving.velocity,
		"angle": moving.pose.get_rotation(), "angular_velocity": moving.omega,
		"mass": moving.mass, "inertia": moving.inertia, "center_of_mass": moving.com}
	var wind: float = 3.0 + sin(elapsed * 0.4)
	var air: Dictionary = {"valid": true, "density": 1.2, "wind": Vector2(wind, -0.5),
		"surface_samples": [{"id": "main_wing", "density": 1.2, "wind": Vector2(wind, -0.5)},
			{"id": "tail", "density": 1.19, "wind": Vector2(wind - 1.0, -0.25)}]}
	var model: Dictionary = controller.advance(motion, {"thrust": float(controls.get("drive", 0.0)),
		"torque": float(controls.get("steer", 0.0)) * 0.05, "assistance": "manual"}, air, DT)
	var plan: Dictionary = Forces.flight(sample, 101, model)
	plan["model"] = model
	return plan

func _rotary_plan(sample: Dictionary, controls: Dictionary) -> Dictionary:
	return Actuator.rotary(sample, {"a": 101, "b": 202,
		"mode": "brake" if bool(controls.get("brake", false)) else "velocity",
		"target": float(controls.get("drive", 0.0)) * 1.2, "kp": 2.0, "kd": 500.0,
		"speed_limit": 1.5, "torque_limit": 400.0, "power_limit": 80.0})

func _boom_plan(sample: Dictionary, controls: Dictionary) -> Dictionary:
	if native == null or int(native.get_liquid_policy_session_generation()) != _native_generation:
		return {"ok": false, "reason": "native_generation_changed"}
	return Actuator.fixed_pivot(sample, {"a": 101, "b": 202,
		"mode": "brake" if bool(controls.get("brake", false)) else "velocity",
		"target": float(controls.get("drive", 0.0)) * 0.6, "kp": 2.0, "kd": 15000.0,
		"speed_limit": 0.8, "torque_limit": 6000.0, "power_limit": 1200.0})

func turn(controls: Dictionary = {}) -> Dictionary:
	if _retired or _failed or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return {"ok": false, "reason": "inactive_specimen"}
	if family == "material_glider":
		last = candidate.turn(controls)
		elapsed = candidate.elapsed
		adapter = candidate.adapter
		_failed = not last.get("ok", false)
		return last.duplicate(true)
	for key: String in ["drive", "steer"]:
		if not Commands.number(controls.get(key, 0.0), -1.0, 1.0):
			return {"ok": false, "reason": "control_range"}
	var started: int = Time.get_ticks_usec()
	var sample: Dictionary = adapter.sample()
	if not sample.ok:
		return _fault("sample", sample)
	var plan: Dictionary
	match family:
		"water": plan = _water_plan(sample, controls)
		"traction": plan = _traction_plan(sample, controls)
		"flight": plan = _flight_plan(sample, controls)
		"rotary": plan = _rotary_plan(sample, controls)
		"sand_boom": plan = _boom_plan(sample, controls)
	if not plan.get("ok", false):
		return _fault("consumer_plan", plan)
	var submitted: Dictionary = adapter.deliver(sample.ticket, plan.intents)
	if not submitted.ok:
		return _fault("command_submit", submitted)
	var native_before: int = -1
	var native_applied: int = 0
	var native_usec: int = 0
	var native_action: Dictionary = {}
	var native_contact: Array = []
	var native_completed_readback: Dictionary = {}
	if native != null:
		var begin_native: int = Time.get_ticks_usec()
		native_before = int(native.get_tick_index())
		var owner: RefCounted = candidate._owner
		var drives: Array[bool] = []
		if family == "water":
			drives.assign([Vector2(plan.control_force) != Vector2.ZERO or float(plan.control_torque) != 0.0])
		else:
			drives.assign([false, float(plan.law.impulse) != 0.0])
		var native_sample: Dictionary = owner.pack_sample(drives)
		if not native.prepare_workbench_coupling(native_sample.states, native_sample.geometry,
			native_sample.bodies, native_sample.session, native_sample.epoch, true):
			return _fault("native_prepare_after_queued_commands", {})
		_snapshot_serial += 1
		var packet: Dictionary = native.workbench_coupling_results()
		for row: Dictionary in packet.get("rows", []):
			native_contact.append({"id": row.id, "contacts": row.contacts, "displaced": row.displaced,
				"unresolved": row.unresolved, "passive_impulse": row.passive_impulse,
				"passive_torque": row.passive_torque})
		native_applied = owner.apply_packet(_snapshot_serial, packet)
		native_action = owner.last_application.duplicate(true)
		if not native_action.get("accepted", false):
			return _fault("native_response", native_action)
		native_usec += Time.get_ticks_usec() - begin_native
	var mechanical_started: int = Time.get_ticks_usec()
	var advanced: Dictionary = candidate.advance()
	var mechanical_usec: int = Time.get_ticks_usec() - mechanical_started
	if not advanced.get("accepted", false):
		return _fault("mechanical_advance", advanced)
	if native != null:
		var begin_native: int = Time.get_ticks_usec()
		if not native.simulation_tick():
			return _fault("native_tick_after_consumed_mechanics", {"consumed_delta": DT})
		if family == "sand_boom":
			# These counters retain preparation observations across the native
			# tick. This readback is a completion witness, not another transfer.
			native_completed_readback = {"contacts": int(native.get_rigid_body_contacts_last_tick()),
				"displaced": int(native.get_rigid_body_displaced_last_tick()),
				"unresolved": int(native.get_rigid_body_unresolved_last_tick()),
				"scope": "retained preparation observations after native completion; not additive effects"}
		native_usec += Time.get_ticks_usec() - begin_native
	elapsed += DT
	last = {"ok": true, "family": family, "mechanical_steps": candidate.observe().step,
		"native_tick": int(native.get_tick_index()) if native != null else -1,
		"native_tick_before": native_before, "elapsed": elapsed, "consumed_delta": DT,
		"segment_count": 1, "native_applied": native_applied, "native_action": native_action,
		"native_contact": native_contact, "native_completed_readback": native_completed_readback,
		"plan": plan, "mechanical_usec": mechanical_usec, "native_usec": native_usec,
		"turn_usec": Time.get_ticks_usec() - started, "consumer_cost": adapter.statistics()}
	return last.duplicate(true)
