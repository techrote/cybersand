extends SceneTree

## Actual selected physics/space owner, explicit fixture clock, zero material.
const Destination = preload("res://scripts/object_shard_microfragment_destination.gd")
class FixtureClock:
	extends RefCounted
	var tick: int = 0
	func get_tick_index() -> int:
		return tick
class PhysicalOwner:
	extends "res://scripts/rapier_owned_session.gd"
	var _native_world: RefCounted = FixtureClock.new()
	var _material_incarnation: int = 1
	var _material_gravity: float = 156.0
	var _native_retirement_pending: bool = false
	# Empty because this control has no native-owned compact material or body.
	# The helper therefore releases every physical-only resource itself.
	var _native_retirement_receipt: Dictionary = {}
	var _interval_dispatch: bool = false
	func _native_is_current() -> bool:
		return _native_world != null
	func _material_boundary() -> bool:
		return _on_owner_thread() and _initialized and not _stepping and _queued_commands.is_empty()
	func shutdown() -> void:
		super.shutdown()
		_native_world = null
class PhysicalDestinationControl:
	extends "res://scripts/object_shard_microfragment_destination.gd"
	func bind_fixture(owner: RefCounted) -> void:
		# Test-only injection does not satisfy the actual native-class guard.
		_owner = weakref(owner)
		_space = owner._space
		_generation = owner.generation()
		_native_instance = owner._native_world.get_instance_id()
		_world_incarnation = owner._material_incarnation
		_last_step = owner._manual_step_count
		_last_tick = 0
var failures: Array[String] = []
var checks: int = 0

func _initialize() -> void:
	run.call_deferred()
func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)
	return condition
func spec(transaction: int, position: Vector2) -> Dictionary:
	return {"transaction":transaction,"reservation_generation":1,"destination_generation":1,
		"geometry_revision":1,"material_revision":1,"completed_tick":0,
		"component_digest":"physical-control-unbound-to-native-material",
		"occupied":PackedInt32Array([0,0,1,0,0,1,0,2]),"position":position,"rotation":0.0,
		"velocity":Vector2.ZERO,"angular_velocity":0.0,"mass":4.0,"com":Vector2(0.75,1.25),"inertia":25.0 / 6.0}
func collision(size: Vector2) -> CollisionShape2D:
	var result := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	result.shape = shape
	return result

func run() -> void:
	var requested: int = int(OS.get_environment("CYBERSAND_M5_RAW_POPULATION"))
	if requested not in [2,8,16,32]:
		requested = 2
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var terrain := StaticBody2D.new()
	terrain.position = Vector2(128,221)
	terrain.add_child(collision(Vector2(256,2)))
	view.add_child(terrain)
	var body := RigidBody2D.new()
	body.position = Vector2(110,182)
	body.mass = 80.0
	body.inertia = 80.0 * (20.0 * 20.0 + 4.0 * 4.0) / 12.0
	body.gravity_scale = 156.0 / 980.0
	body.max_contacts_reported = 32
	body.add_child(collision(Vector2(20,4)))
	view.add_child(body)
	var owner := PhysicalOwner.new()
	var nodes: Array[RigidBody2D] = [body]
	if not check(owner.initialize_cohort(view.world_2d.space,nodes,PackedVector2Array([Vector2(20,4)]),PackedInt64Array([1])) == OK,"actual_selected_owner"):
		quit(1)
		return
	var real_guard: RefCounted = Destination.new()
	check(not real_guard.initialize(owner).get("accepted",false),"fixture_cannot_satisfy_actual_native_guard")
	var destination := PhysicalDestinationControl.new()
	destination.bind_fixture(owner)
	var malformed: Dictionary = spec(1000,Vector2.ZERO)
	malformed.occupied = PackedInt32Array([0,0,0,0])
	check(not destination.reserve_physics(malformed).get("accepted",false),"duplicate_occupied_refusal")
	var reserved: Dictionary = destination.reserve_physics(spec(1,Vector2(104,150)))
	check(reserved.get("accepted",false),"real_resource_reservation")
	check(reserved.get("shape_count",0) == 2,"exact_L_cover")
	check(destination.reserve_physics(spec(2,Vector2(180,180))).get("accepted",false),"second_real_reservation")
	for tx: int in range(3,33):
		var position := Vector2(12 + ((tx - 3) % 8) * 28,40 + ((tx - 3) / 8) * 10)
		check(destination.reserve_physics(spec(tx,position)).get("accepted",false),"bounded_reservation")
	check(not destination.reserve_physics(spec(33,Vector2(10,10))).get("accepted",false),"separate_slot_budget")
	for tx: int in range(requested + 1,33):
		check(destination.cancel_prepared(tx,1).get("accepted",false),"prepared_resource_retirement")
	var installed: Dictionary = destination.install_physics(1,1)
	check(installed.get("accepted",false),"actual_install_readback")
	check(destination.install_physics(2,1).get("accepted",false),"actual_second_install")
	for tx: int in range(3,requested + 1):
		check(destination.install_physics(tx,1).get("accepted",false),"actual_population_install")
	check(not destination.install_physics(1,1).get("accepted",false),"duplicate_install_refusal")
	check(not destination.cancel_prepared(1,1).get("accepted",false),"postinstall_cancellation_refusal")
	check(not destination.close_after_owner_retirement().get("accepted",false),"live_owner_disposal_refusal")
	var body_contact: bool = false
	var terrain_contact: bool = false
	var moved: bool = false
	var intervals: int = 0
	var timing: Array[int] = []
	var preflight_timing: Array[int] = []
	var observation_timing: Array[int] = []
	var active_counts: Array[int] = []
	var contact_samples: int = 0
	for index: int in range(180):
		var preflight_started: int = Time.get_ticks_usec()
		var preflight: Dictionary = destination.validate_before_interval()
		preflight_timing.append(Time.get_ticks_usec() - preflight_started)
		if not check(preflight.get("accepted",false),"prestep_readback"):
			break
		var started: int = Time.get_ticks_usec()
		var advance: Dictionary = owner.advance()
		timing.append(Time.get_ticks_usec() - started)
		if not check(advance.get("accepted",false),"sole_owner_step"):
			break
		owner._native_world.tick += 1
		var observation_started: int = Time.get_ticks_usec()
		var completed: Dictionary = destination.collect_completed()
		observation_timing.append(Time.get_ticks_usec() - observation_started)
		if not check(completed.get("accepted",false),"actual_completed_readback"):
			break
		intervals += 1
		var active: int = 0
		for row: Dictionary in completed.rows:
			active += int(not bool(row.sleeping))
			contact_samples += row.contact_resource_ids.size()
			if int(row.transaction) == 1:
				moved = moved or Vector2(row.transform.origin).distance_to(Vector2(104,150)) > 2.0
				body_contact = body_contact or body.get_rid().get_id() in row.contact_resource_ids
			if int(row.transaction) == 2:
				terrain_contact = terrain_contact or terrain.get_rid().get_id() in row.contact_resource_ids
		active_counts.append(active)
	check(intervals == 180,"completed_population")
	check(moved,"actual_translation")
	check(body_contact,"raw_to_scene_body_contact")
	check(terrain_contact,"raw_to_static_terrain_contact")
	var diagnostics: Dictionary = destination.diagnostics()
	owner.shutdown()
	var disposal: Dictionary = destination.close_after_owner_retirement()
	check(disposal.get("resources_retired",false),"real_resource_disposal")
	view.free()
	print("M5_MICRO_RAW_PHYSICS_CONTROL ",JSON.stringify({"case_id":"M5-supp-raw-same-owner-physical-001",
		"ok":failures.is_empty(),"status":"PASS" if failures.is_empty() else "FAIL","checks":checks,"failures":failures,
		"actual_body_contact":body_contact,"actual_terrain_contact":terrain_contact,"actual_translation":moved,
		"installation_expected":{"occupied":[0,0,1,0,0,1,0,2],"mass":4.0,"inertia":25.0 / 6.0,"com":[0.75,1.25],"pose":[104.0,150.0,0.0],"velocity":[0.0,0.0,0.0]},
		"installation_actual":installed.get("physical_evidence",{}),
		"completed_steps":intervals,"raw_population":requested,"preflight_usec":preflight_timing,"step_usec":timing,"observation_usec":observation_timing,
		"active_counts":active_counts,"cumulative_contact_samples":contact_samples,"diagnostics":diagnostics,"disposal":disposal,
		"scope":"actual selected backend and sole space owner; fixture clock; no native World or material admission",
		"native_semantic_intervals":0,"authoritative_microfragment_cells":0,"G5":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
