extends SceneTree

# Independent compensated-origin challenge. Setup and single-field controls
# reuse the native replacement fixture. The additional negative control shifts
# the claimed origin and local COM in opposite directions: all world proxy
# centres and world COM remain unchanged, but the claimed origin is false.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM := "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var retired_rows: Array[Dictionary] = []
var checked: Dictionary
var native: Object
var adapter: Object
var owned: bool = false
var sequence: int = 0
var publication_worker: RefCounted

class PublicationWorker extends "res://scripts/simulation_worker.gd":
	# Execute the production collection/publication method on a worker thread,
	# using a real completed native response. The ordinary scheduler is covered
	# separately; this fixture isolates the consumed geometry/origin boundary.
	func collect_consumed(sample: Dictionary) -> Dictionary:
		_workbench_consumed_sample = sample
		_capture_workbench_result()
		return {"display":_workbench_display.duplicate(true),"packet":_workbench_result.duplicate(true),
			"thread":OS.get_thread_caller_id(),"native_tick":int(_world.tick_index)}

class Rig extends RefCounted:
	var body: RigidBody2D
	var rectangles: Array
	func bodies() -> Array: return [body]
	func collision_rects(_part: int) -> Array: return rectangles

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("NATIVE_REPLACEMENT: " + label)
	return value

func cohort(epoch: int, mode: int, custom: bool) -> Dictionary:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var bodies: Array[RigidBody2D] = []
	var rigs: Array = []
	var definitions: Array = []
	var sizes := PackedVector2Array()
	var drives: Array[bool] = []
	for slot: int in (2 if mode == 2 else 1):
		var body := RigidBody2D.new()
		body.position = Vector2(50.5 + (slot * 6 - 3 if mode == 2 else 0), 50.5)
		body.rotation = 0.15 if mode == 1 else 0.0
		body.mass = 1.0 if mode == 2 else 2.0
		body.inertia = 9.0 if mode == 2 else 27.0
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = (Vector2(0.25, -0.25) if slot == 0 else Vector2(-0.25, 0.25)) if custom else Vector2.ZERO
		body.gravity_scale = 0.0
		body.can_sleep = false
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		var rig := Rig.new()
		rig.body = body
		rig.rectangles = [{"center":Vector2.ZERO, "size":Vector2(4,9) if mode == 2 else Vector2(9,9)}]
		if mode == 1:
			rig.rectangles.append({"center":Vector2(12,0), "size":Vector2(3,3)})
			rig.rectangles.append({"center":Vector2(-12,0), "size":Vector2(3,3)})
		for rectangle: Dictionary in rig.rectangles:
			var shape := RectangleShape2D.new()
			shape.size = rectangle.size
			var collision := CollisionShape2D.new()
			collision.shape = shape
			collision.position = rectangle.center
			body.add_child(collision)
		view.add_child(body)
		bodies.append(body)
		rigs.append(rig)
		sizes.append(Vector2(27,9) if mode == 1 else rig.rectangles[0].size)
		drives.append(false)
		definitions.append({"instance_id":101 + slot, "workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}})
	var owner = Bridge.new()
	var has_selection: bool = owner.get_property_list().any(func(row: Dictionary) -> bool: return row.name == "production_owned_requested")
	if has_selection: owner.production_owned_requested = owned
	check(not owned or has_selection, "requested owned route exists")
	check(owner.initialize(view.world_2d.space, bodies, sizes) == OK, "private mechanical cohort admits")
	check(owner.configure_instances(definitions, rigs, epoch) == OK, "private native roster identity admits")
	return {"owner":owner,"view":view,"bodies":bodies,"drives":drives,"sample":owner.pack_sample(drives),"epoch":epoch,"mode":mode}

func prepare(value: Dictionary, retained: bool, invalid: String = "") -> int:
	var sample: Dictionary = value.sample.duplicate(true)
	var physical_states: PackedFloat32Array = value.owner.pack_body_states()
	match invalid:
		"geometry": sample.geometry[2] = 0.5
		"origin": physical_states[1] += 1.0
		"com": sample.bodies[0].local_com += Vector2(0.5,0)
		"missing_com": sample.bodies[0].erase("local_com")
	var options := {"workbench_extent":Vector2i(256,256),"workbench_response":"LA-SELECTIVE",
		"workbench_sample":sample,"region":PackedInt32Array([0,0,256,256]),
		"intent":"exploratory","definition_hash":checked.hash,"workbench_worker_threads":1,
		"workbench_retain_cells":retained,"initial_bodies":physical_states}
	return adapter.prepare_liquid_world(native,
		PackedInt32Array() if retained else PackedInt32Array([5,5,1,1,1, 18,10,2,2,2, 47,54,1,1,3, 53,54,1,1,3]),
		checked.transport.packed, PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array() if retained else PackedInt32Array([47,54,1,1,64,7, 53,54,1,1,97,11]),
		adapter.default_liquid_policy(), options)

func publication(sample: Dictionary, expected: Dictionary) -> void:
	var before: String = native.get_physical_state_hash()
	var tick: int = native.get_tick_index()
	for treatment: String in ["positive","wrong_origin","wrong_com","wrong_proxy","compensated_pair","legacy_zero_com"]:
		if treatment == "legacy_zero_com" and sample.bodies[0].local_com != Vector2.ZERO:
			continue
		var consumed: Dictionary = sample.duplicate(true)
		match treatment:
			"wrong_origin": consumed.display_poses[0].origin += Vector2(1,0)
			"wrong_com": consumed.bodies[0].local_com += Vector2(0.5,0)
			"wrong_proxy": consumed.geometry[0] += 0.25
			"compensated_pair":
				var shift := Vector2(2.0,-1.0)
				var pose: Transform2D = consumed.display_poses[0]
				consumed.display_poses[0].origin += pose.basis_xform(shift)
				consumed.bodies[0].local_com -= shift
			"legacy_zero_com": consumed.bodies[0].erase("local_com")
		var thread := Thread.new()
		check(thread.start(Callable(publication_worker,"collect_consumed").bind(consumed)) == OK,
			"native publication worker starts for " + treatment)
		var collected: Dictionary = thread.wait_to_finish()
		check(collected.thread != OS.get_main_thread_id() and collected.packet == expected,
			"actual worker reads the unchanged completed native response")
		if treatment in ["positive","legacy_zero_com"]:
			check(collected.display.get("instances",{}).size() == sample.bodies.size(),
				"completed native response publishes every body-origin display pose")
			for slot: int in sample.bodies.size():
				var row: Dictionary = collected.display.get("instances",{}).get(sample.bodies[slot].instance_id,{})
				check(row.get("pose") == sample.display_poses[slot]
					and row.get("generation") == sample.bodies[slot].generation,
					"detached published pose exactly matches its consumed physical member")
		else:
			check(collected.display.is_empty(), "worker refuses mismatched consumed " + treatment)
		records.append({"treatment":treatment,"owned":owned,"local_com":sample.bodies[0].local_com,
			"true_origin":sample.display_poses[0].origin,"claimed_origin":consumed.display_poses[0].origin,"published":collected.display})
	check(native.get_physical_state_hash() == before and native.get_tick_index() == tick,
		"all positive and negative publication reads preserve native state and time")

func retire(value: Dictionary) -> void:
	value.owner.shutdown()
	var accounting: Dictionary = value.owner.terrain_resource_accounting()
	check(accounting.unreleased.is_empty() and accounting.registered_bodies == 0 and accounting.registered_shapes == 0
		and accounting.created_bodies == accounting.released_bodies and accounting.created_shapes == accounting.released_shapes,
		"every retired physical cohort has strict raw-resource final rows")
	retired_rows.append(accounting)
	value.view.free()
	check(not value.owner.is_initialized(), "retired cohort has no step authority")

func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	adapter = ClassDB.instantiate(&"CyberDemoBridge")
	for route: bool in [false,true]:
		owned = route
		for custom: bool in [false,true]:
			for mode: int in [0,1,2]:
				native = ClassDB.instantiate(&"CyberNativeCellWorld")
				publication_worker = PublicationWorker.new()
				publication_worker._world = native
				var current: Dictionary = cohort(1,mode,custom)
				var token: int = prepare(current,false)
				if check(token > 0 and adapter.commit_liquid_world(native,token), "actual prepared native World commits"):
					var sample: Dictionary = current.owner.pack_sample(current.drives)
					check(native.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true),
						"actual prepared coupling computes completed response")
					publication(sample,native.workbench_coupling_results())
				retire(current)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"all final shared-space leases retire")
	print("RAPIER_PRODUCTION_CONSUMED_ORIGIN_TEST ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"retired_rows":retired_rows,"scope":"actual prepared native World and production worker collector; no scheduler or opaque-cache claim"}))
	quit(0 if failures.is_empty() else 1)
