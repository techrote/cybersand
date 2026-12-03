extends SceneTree

# Independent auxiliary refusal witness. It does not extend the published #885
# registry, create a native motion lease, or replace a native ACK with a callback.
# This fixture is the exclusive caller of an unstarted worker's actual World.
const SegmentedOwner = preload("res://qualification/consumer_contracts/segmented_owned_session.gd")
const ProductionOwner = preload("res://scripts/rapier_owned_session.gd")
const Worker = preload("res://scripts/simulation_worker.gd")
const EXTENT := Vector2i(128, 128)
const NATIVE_METHODS: Array[String] = [
	"object_shard_attach", "object_shard_status", "object_shard_snapshot",
	"object_shard_prepare_next", "object_shard_acknowledge",
	"object_shard_accept_motion", "object_shard_accept_workbench_motion",
	"object_shard_constrain_motion"]
const WORKER_METHODS: Array[String] = [
	"object_shard_acquire_motion", "object_shard_submit_owner_control",
	"object_shard_take_owner_results"]
const OWNER_METHODS: Array[String] = [
	"begin_interval", "advance_segment", "attest_segment",
	"attest_native_completion", "attest_native_tick", "interval_status"]
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var native_inventory: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("NATIVE_SEGMENT_BOUNDARY: " + label)


func _missing(object: Object, names: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for method: String in names:
		if not object.has_method(method): result.append(method)
	return result


func _inspect_boundary(native: Object, worker: Object, owner: Object, segments: int) -> Dictionary:
	# Method discovery is necessary evidence of the current refusal, never proof
	# of a sound future implementation. Even a future API-compatible native build
	# would still require the real identity/pose/material receipt decoder here.
	var missing_native := _missing(native, NATIVE_METHODS)
	var missing_worker := _missing(worker, WORKER_METHODS)
	var missing_owner := _missing(owner, OWNER_METHODS)
	return {"accepted": false,
		"reason": "native_motion_api_missing" if not missing_native.is_empty() else "native_receipt_binding_unimplemented",
		"requested_segments": segments, "missing_native_methods": missing_native,
		"missing_worker_methods": missing_worker, "missing_segment_methods": missing_owner,
		"native_class": native.get_class(), "native_instance_id": native.get_instance_id(),
		"native_tick": native.get_tick_index(), "owner_generation": owner.generation(),
		"physics_step": owner.manual_step_count(), "actual_solver_segments": 0,
		"consumed_duration": 0.0, "actual_native_material_operations": 0,
		"native_acknowledgements": 0, "native_lease_acquired": false,
		"scope": "actual selected API discovery and preflight refusal; no synthetic ACK"}


func _physical_state(body: RigidBody2D) -> Dictionary:
	return {"transform": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM),
		"linear": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}


func _run() -> void:
	_check(ClassDB.class_exists(&"CyberNativeCellWorld"), "selected actual native class is loaded")
	_check(not ClassDB.class_exists(&"CyberObjectShardLab"), "ObjectShard native coordinator class is absent")
	var worker: RefCounted = Worker.new()
	var native: Object = worker._world
	_check(native.get_class() == &"CyberNativeCellWorld", "actual worker constructed native World, no script fallback")
	_check(not worker._thread.is_started(), "fixture has exclusive World authority; worker thread is unstarted")
	_check(native.diagnostic_reset({"workbench": true, "extent": EXTENT, "workers": 1}),
		"native World constructs bounded diagnostic material authority")
	_check(native.diagnostic_fill_rect(Vector2i(0, 126), Vector2i(128, 2), 1, 0), "exact Wall floor authored")
	_check(native.diagnostic_fill_rect(Vector2i(30, 10), Vector2i(2, 2), 2, 0), "exact four Sand cells authored")
	_check(native.diagnostic_fill_rect(Vector2i(50, 10), Vector2i(2, 2), 3, 7), "exact four full Water cells authored")
	var before_native: Dictionary = native.diagnostic_snapshot(Vector2i.ZERO, EXTENT)
	_check(before_native.counts[1] == 256 and before_native.counts[2] == 4 and before_native.counts[3] == 4,
		"authoritative material census contains exact authored Wall, Sand and Water counts")
	_check(before_native.water_mass == 1020 and before_native.completed_ticks == 0,
		"authoritative Water mass is exactly four times selected maximum 255 at native tick zero")
	var native_hash: String = native.get_physical_state_hash()
	for method: String in NATIVE_METHODS:
		_check(not native.has_method(method), "actual native binding missing: " + method)
	for method: String in WORKER_METHODS:
		_check(not worker.has_method(method), "actual worker transport missing: " + method)

	var viewport := SubViewport.new()
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	PhysicsServer2D.space_set_active(viewport.world_2d.space, false)
	var body := RigidBody2D.new()
	body.position = Vector2(64, 64)
	body.mass = 2.0
	body.inertia = 27.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.can_sleep = false
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(9, 9)
	collision.shape = shape
	body.add_child(collision)
	viewport.add_child(body)
	var owner: RefCounted = SegmentedOwner.new()
	var bodies: Array[RigidBody2D] = [body]
	_check(owner.initialize_owned(viewport.world_2d.space, bodies, PackedVector2Array([shape.size]), PackedInt64Array([101])) == OK,
		"existing derived segment owner acquires one production space lease")
	for method: String in OWNER_METHODS:
		_check(owner.has_method(method), "mechanical segment mechanism is actually present: " + method)
	_check((get_meta(ProductionOwner.LEASES_META, {}) as Dictionary).size() == 1,
		"one authoritative mechanical owner exists")
	_check(owner.submit_commands({"generation": owner.generation(), "sequence": 1, "target_step": 1,
		"commands": [{"kind": "force", "body_id": 101, "force": Vector2(12, 0), "torque": 3.0}]}).accepted,
		"ordinary finite force command is admitted before attempted consumer interval")
	var before_commands: Dictionary = owner.command_status()
	var before_interval: Dictionary = owner.interval_status()
	var before_mechanics := _physical_state(body)
	var before_observation: Dictionary = owner.observe()
	for segments: int in [1, 4, 8, 16]:
		var refusal := _inspect_boundary(native, worker, owner, segments)
		_check(not refusal.accepted and refusal.reason == "native_motion_api_missing", "%d segments refuse without native primitive" % segments)
		_check(refusal.missing_native_methods == NATIVE_METHODS and refusal.missing_worker_methods == WORKER_METHODS,
			"refusal identifies exact missing native and worker methods")
		_check(refusal.missing_segment_methods.is_empty(), "missing native contract is separate from implemented mechanical segments")
		_check(refusal.actual_solver_segments == 0 and refusal.consumed_duration == 0.0
			and refusal.actual_native_material_operations == 0 and refusal.native_acknowledgements == 0
			and not refusal.native_lease_acquired, "refused interval consumes no physical/native operation or forged lease")
		_check(owner.command_status() == before_commands and owner.interval_status() == before_interval,
			"refusal preserves command, generation, segment and duration accounting")
		_check(_physical_state(body) == before_mechanics and owner.observe() == before_observation,
			"refusal preserves actual mechanical state and detached completed observation")
		_check(native.get_physical_state_hash() == native_hash and native.get_tick_index() == 0,
			"refusal preserves complete native physical identity and completed tick")
		var after_refusal: Dictionary = native.diagnostic_snapshot(Vector2i.ZERO, EXTENT)
		_check(after_refusal.cells == before_native.cells and after_refusal.counts == before_native.counts
			and after_refusal.water_mass == before_native.water_mass, "refusal preserves exact authoritative material cells and quantity")
		records.append(refusal)

	_check(owner.advance().accepted and owner.manual_step_count() == 1,
		"ordinary single-step route remains usable after refused segmented preflight")
	var after_first := _physical_state(body)
	_check(Vector2(after_first.linear).distance_to(Vector2(0.1, 0.0)) < 0.00002
		and absf(float(after_first.angular) - (3.0 / 27.0 / 60.0)) < 0.00002,
		"actual ordinary force and torque obey original one-step duration")
	_check(owner.command_status().dispatched_sequence == 1 and owner.command_status().published_sequence == 1,
		"only the actual ordinary step dispatches and publishes the retained command")
	_check(owner.interval_status().completed_intervals == 0 and owner.interval_status().completed_duration == 0.0,
		"ordinary completion does not relabel an unexecuted native segment interval")
	_check(native.get_physical_state_hash() == native_hash and native.get_tick_index() == 0,
		"ordinary physics completion is not native material or semantic progression")
	_check(native.simulation_tick() and native.get_tick_index() == 1, "later actual ordinary native tick completes independently")
	var completed_native: Dictionary = native.diagnostic_snapshot(Vector2i.ZERO, EXTENT)
	_check(completed_native.water_mass == 1020 and completed_native.counts[1] == 256 and completed_native.counts[2] == 4,
		"later native progression retains exact Water mass, Wall and Sand quantities")
	_check(completed_native.completed_ticks == 1 and not completed_native.failed,
		"later native progression is a real healthy completed tick")
	_check(owner.advance().accepted and owner.manual_step_count() == 2, "ordinary empty successor step completes")
	var after_second := _physical_state(body)
	_check(Vector2(after_second.linear).distance_to(after_first.linear) < 0.00002
		and absf(float(after_second.angular) - float(after_first.angular)) < 0.00002,
		"refused segmented preflight never replays the ordinary command")
	native_inventory = {"before_counts": before_native.counts, "before_water_mass": before_native.water_mass,
		"after_tick_counts": completed_native.counts, "after_tick_water_mass": completed_native.water_mass,
		"before_physical_hash": native_hash, "after_physical_hash": native.get_physical_state_hash(),
		"actual_native_completed_ticks": native.get_tick_index(), "ordinary_mechanical_steps": owner.manual_step_count(),
		"ordinary_actual_velocity": [after_first.linear.x, after_first.linear.y],
		"ordinary_actual_angular_velocity": after_first.angular}
	owner.shutdown()
	_check(owner.command_status().retired and (get_meta(ProductionOwner.LEASES_META, {}) as Dictionary).is_empty(),
		"existing owner and sole mechanical lease retire")
	viewport.free()
	worker.stop_worker()
	_check(not worker._thread.is_started(), "unstarted native worker retires without background mutation")
	native = null
	worker = null
	print("RAPIER_NATIVE_SEGMENT_BOUNDARY ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "records": records, "native_inventory": native_inventory,
		"classification": "EXPECTED_GAP_REPRODUCED", "native_segment_admission": "HOLD",
		"actual_native_segment_acknowledgements": 0, "synthetic_acknowledgements": 0,
		"scope": "actual selected native/worker API refusal with exact material preservation and independent ordinary progression",
		"fixture_sha256": FileAccess.get_sha256("res://qualification/consumer_contracts/test_native_segment_boundary.gd")}))
	quit(0 if failures.is_empty() else 1)
