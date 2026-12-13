extends SceneTree

# Actual existing Workbench native response ordering with a queued production
# owner command. This does not implement ObjectShard motion ACKs or native cargo.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM: String = "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const MASS: float = 2.0
const INERTIA: float = 27.0
const COM := Vector2(1.25, -0.75)
const CENTER := Vector2(50.5, 50.5)
const EPS: float = 0.00002
var checks: int = 0
var failures: Array[String] = []
var ledger: Array[Dictionary] = []

class Rig extends RefCounted:
	var body: RigidBody2D
	func bodies() -> Array:
		return [body]
	func collision_rects(_part: int) -> Array:
		return [{"center": Vector2.ZERO, "size": Vector2(9, 9)}]


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("NATIVE_COMMAND_ORDERING: " + label)


func _movement(body: RigidBody2D) -> Dictionary:
	return {"linear": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": float(PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)),
		"pose": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)}


func _boundary(owner: RefCounted, native: Object, response_pending: bool) -> Dictionary:
	return {"generation": owner.generation(), "physics_step": owner.manual_step_count(),
		"native_tick": native.get_tick_index(), "native_pending": false,
		"response_pending": response_pending, "material_pending": false, "replacing": false}


func _run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var body := RigidBody2D.new()
	body.position = CENTER
	body.mass = MASS
	body.inertia = INERTIA
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = COM
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(9, 9)
	collision.shape = rectangle
	body.add_child(collision)
	view.add_child(body)
	var owner: RefCounted = Bridge.new()
	owner.production_owned_requested = true
	var bodies: Array[RigidBody2D] = [body]
	_check(owner.initialize(view.world_2d.space, bodies, PackedVector2Array([Vector2(9, 9)])) == OK,
		"one actual production owner admits physical body")
	var rig := Rig.new()
	rig.body = body
	_check(owner.configure_instances([{"instance_id": 42, "workbench_options": {"response": "LA-SELECTIVE", "budget": 20.0}}],
		[rig], 1) == OK, "actual native sample roster admits custom COM")
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	var adapter = ClassDB.instantiate(&"CyberDemoBridge")
	var checked: Dictionary = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	var drives: Array[bool] = [false]
	var initial_sample: Dictionary = owner.pack_sample(drives)
	var options: Dictionary = {"workbench_extent": Vector2i(256, 256), "workbench_response": "LA-SELECTIVE",
		"workbench_sample": initial_sample, "region": PackedInt32Array([0, 0, 256, 256]),
		"intent": "exploratory", "definition_hash": checked.hash, "workbench_worker_threads": 1,
		"initial_bodies": owner.pack_body_states()}
	var token: int = adapter.prepare_liquid_world(native, PackedInt32Array([53, 55, 1, 1, 3]),
		checked.transport.packed, PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array([53, 55, 1, 1, 64, 7]), adapter.default_liquid_policy(), options)
	_check(token > 0 and adapter.commit_liquid_world(native, token), "actual native partial-Water World commits")
	var cell: Dictionary = adapter.inspect_material_lab_cell(native, Vector2i(53, 55))
	_check(cell.material == 3 and cell.state_a == 64 and cell.state_b == 7,
		"native World owns the exact authored partial material tuple")
	ledger.append({"phase": "native_world_committed", "native_tick": native.get_tick_index(),
		"physics_step": owner.manual_step_count(), "water_quantity": cell.state_a})
	var before: Dictionary = _movement(body)
	var initial_observation: Dictionary = owner.observe()
	var authored_impulse := Vector2(0.4, 0.2)
	var offset := Vector2(4, -2)
	var logical_id: int = initial_observation.body_ids[0]
	_check(owner.submit_commands({"generation": owner.generation(), "sequence": 1, "target_step": 1,
		"commands": [{"kind": "impulse_at", "body_id": logical_id,
			"impulse": authored_impulse, "offset": offset}]}).accepted,
		"consumer point command queues under production generation")
	_check(_movement(body) == before and owner.command_status().dispatched_sequence == 0,
		"queueing before native sampling does not deliver pre-native actuation")
	_check(owner.capture_frontier(_boundary(owner, native, false)).reason == "commands_pending",
		"actual retained command blocks completed capture")
	var sample: Dictionary = owner.pack_sample(drives)
	_check(Vector2(sample.states[6], sample.states[7]) == Vector2.ZERO and sample.states[8] == 0.0,
		"actual native sample sees completed pre-command velocity")
	ledger.append({"phase": "owner_command_queued_then_native_sampled", "native_tick": native.get_tick_index(),
		"physics_step": owner.manual_step_count(), "sample_velocity": [sample.states[6], sample.states[7]],
		"sample_angular_velocity": sample.states[8], "command_dispatched": owner.command_status().dispatched_sequence})
	_check(native.prepare_workbench_coupling(sample.states, sample.geometry, sample.bodies,
		sample.session, sample.epoch, true), "actual native response prepares from admitted sample")
	var packet: Dictionary = native.workbench_coupling_results()
	_check(packet.get("valid", false) and packet.get("rows", []).size() == 1,
		"actual native response contains one coherent body")
	if not packet.get("valid", false) or packet.get("rows", []).size() != 1:
		owner.shutdown()
		view.free()
		_finish()
		return
	var row: Dictionary = packet.rows[0]
	var impulse: Vector2 = row.impulse
	var torque: float = float(row.torque)
	_check(impulse.length() > EPS and row.correction == Vector2.ZERO,
		"actual native reaction is nonzero with no pose correction in this specimen")
	_check(native.get_tick_index() == 0, "native response preparation is not semantic progression")
	var native_hash: String = native.get_physical_state_hash()
	_check(owner.apply_packet(1, packet) == 1, "real native packet delivers once to current physical member")
	var native_motion: Dictionary = _movement(body)
	_check(Vector2(native_motion.linear).distance_to(impulse / MASS) < EPS
		and absf(float(native_motion.angular) - torque / INERTIA) < EPS,
		"actual native linear/angular effect precedes queued command dispatch")
	_check(owner.command_status().dispatched_sequence == 0 and owner.manual_step_count() == 0,
		"native response delivery does not consume queued owner command or solver step")
	_check(owner.observe() == initial_observation,
		"completed observation is retained while live pre-step native response is pending")
	_check(native.get_physical_state_hash() == native_hash,
		"physical delivery cannot mutate native material state")
	ledger.append({"phase": "actual_native_response_delivered", "native_tick": native.get_tick_index(),
		"physics_step": owner.manual_step_count(), "impulse": [impulse.x, impulse.y], "torque": torque,
		"actual_velocity": [native_motion.linear.x, native_motion.linear.y], "actual_angular_velocity": native_motion.angular})
	var authored_torque: float = (offset - before.pose.basis_xform(COM)).cross(authored_impulse)
	var expected_linear: Vector2 = (impulse + authored_impulse) / MASS
	var expected_angular: float = (torque + authored_torque) / INERTIA
	_check(owner.advance().accepted and owner.manual_step_count() == 1, "one owner step dispatches command and completes mechanics")
	var completed: Dictionary = _movement(body)
	_check(Vector2(completed.linear).distance_to(expected_linear) < EPS
		and absf(float(completed.angular) - expected_angular) < EPS,
		"actual completed result contains native and point-command effects exactly once")
	_check(owner.command_status().dispatched_sequence == 1 and owner.command_status().published_sequence == 1,
		"command dispatch and completed publication share exact sequence")
	var publication: Dictionary = owner.observe()
	_check(Vector2(publication.states[3], publication.states[4]).distance_to(completed.linear) < EPS
		and absf(float(publication.states[5]) - float(completed.angular)) < EPS,
		"completed detached observation reports actual combined physical outcome")
	_check(owner.apply_packet(2, packet) == 0 and _movement(body) == completed,
		"duplicate native response cannot repeat physical delivery")
	_check(native.get_physical_state_hash() == native_hash and native.get_tick_index() == 0,
		"mechanical progression preserves separate native material/time authority")
	ledger.append({"phase": "mechanics_completed", "native_tick": native.get_tick_index(),
		"physics_step": owner.manual_step_count(), "expected_velocity": [expected_linear.x, expected_linear.y],
		"actual_velocity": [completed.linear.x, completed.linear.y], "expected_angular_velocity": expected_angular,
		"actual_angular_velocity": completed.angular})
	_check(native.simulation_tick() and native.get_tick_index() == 1, "later actual native semantic progression completes")
	var water: Dictionary = native.water_experiment_observation(Vector2i.ZERO, Vector2i(256, 256))
	_check(water.water_integer == 64, "native progression preserves exact total Water quantity")
	_check(owner.capture_frontier(_boundary(owner, native, false)).ok,
		"true completed host events admit explicit coupled host capture frontier")
	ledger.append({"phase": "later_native_tick_completed", "native_tick": native.get_tick_index(),
		"physics_step": owner.manual_step_count(), "water_quantity": water.water_integer,
		"capture_scope": owner.capture_frontier(_boundary(owner, native, false)).scope})
	owner.shutdown()
	var accounting: Dictionary = owner.terrain_resource_accounting()
	_check(accounting.unreleased.is_empty() and accounting.registered_bodies == 0 and accounting.registered_shapes == 0,
		"actual mechanical response owner resources retire")
	view.free()
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "native ordering specimen leaves no mechanical lease")
	_finish()


func _finish() -> void:
	print("RAPIER_NATIVE_COMMAND_ORDERING ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "ledger": ledger, "consumer_admission": "HOLD",
		"scope": "actual existing Workbench native response then owned command/mechanical progression then native tick",
		"unsupported": ["pre_native_command_delivery", "ObjectShard_motion_acknowledgements", "native_cargo_custody"],
		"engine": Engine.get_version_info(),
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/test_native_command_ordering.gd")}))
	quit(0 if failures.is_empty() else 1)
