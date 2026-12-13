extends SceneTree

## Same-owner physical control. No Registry debit or microfragment material
## credit is requested or claimed by this supplementary specimen.
const Owner = preload("res://scripts/object_shard_owned_session.gd")
const Destination = preload("res://scripts/object_shard_microfragment_destination.gd")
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


func spec(transaction: int, tick: int, position: Vector2) -> Dictionary:
	return {"transaction":transaction,"reservation_generation":1,"destination_generation":1,
		"geometry_revision":1,"material_revision":1,"completed_tick":tick,
		"component_digest":"supplementary-physical-control-no-material-credit",
		"occupied":PackedInt32Array([0,0,1,0,0,1,0,2]),"position":position,"rotation":0.0,
		"velocity":Vector2.ZERO,"angular_velocity":0.0,"mass":4.0,"com":Vector2(0.75,1.25),"inertia":25.0 / 6.0}


func census(frame: Dictionary, material: int) -> int:
	var count: int = frame.world_material_counts[material]
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			for actual: int in shard.materials:
				count += int(actual == material)
	return count


func run() -> void:
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space,false)
	var host := Node2D.new()
	view.add_child(host)
	var world: Object = ClassDB.instantiate(&"CyberNativeCellWorld")
	if not check(world != null,"actual_native_class"):
		quit(1)
		return
	var owner: RefCounted = Owner.new()
	var destination: RefCounted = Destination.new()
	var initialized: bool = world.diagnostic_reset({"extent":Vector2i(256,256),"workbench":true,"workers":1})
	if initialized:
		world.set_simulation_window_enabled(false)
		initialized = world.diagnostic_fill_rect(Vector2i(0,220),Vector2i(256,2),1) and world.simulation_tick()
	if not check(initialized,"native_fixture"):
		quit(1)
		return
	var attached: Dictionary = owner.initialize_material_owner(host,world,Rect2i(0,0,256,256),156.0)
	if not check(attached.get("accepted",false),"actual_owner"):
		quit(1)
		return
	for y: int in range(4):
		for x: int in range(20):
			var edit: Dictionary = world.object_shard_edit_cell(Vector2i(100 + x,180 + y),43,0,0,200)
			check(edit.get("ok",false),"author_full_body")
	check(owner.synchronize_population().get("accepted",false),"full_body_synchronization")
	var initial: Dictionary = owner.material_snapshot()
	check(owner._material_bodies.size() == 1,"one_actual_full_body")
	check(census(initial,43) == 80,"initial_actual_inventory")
	check(destination.initialize(owner).get("accepted",false),"bind_same_owner")
	var tick0: int = world.get_tick_index()
	var step0: int = owner._manual_step_count
	var bad: Dictionary = spec(900,tick0,Vector2(104,150))
	bad.occupied = PackedInt32Array([0,0,0,0])
	check(not destination.reserve_physics(bad).get("accepted",false),"duplicate_cell_refusal")
	bad = spec(901,tick0,Vector2(104,150))
	bad.mass = 6.0
	check(not destination.reserve_physics(bad).get("accepted",false),"empty_extent_mass_refusal")
	var first: Dictionary = destination.reserve_physics(spec(1,tick0,Vector2(104,150)))
	var second: Dictionary = destination.reserve_physics(spec(2,tick0,Vector2(180,180)))
	check(first.get("accepted",false) and second.get("accepted",false),"derived_reservation")
	check(not first.get("material_credit",true),"reservation_zero_material")
	check(first.get("shape_count",0) == 2,"exact_nonrectangular_geometry")
	var reserved_rid: RID = destination._slots[1].rid
	check(not PhysicsServer2D.body_get_space(reserved_rid).is_valid(),"reservation_detached_before_installation")
	check(PhysicsServer2D.body_get_mode(reserved_rid) == PhysicsServer2D.BODY_MODE_STATIC
		and PhysicsServer2D.body_get_collision_layer(reserved_rid) == 0
		and PhysicsServer2D.body_get_collision_mask(reserved_rid) == 0,"reservation_inactive_before_installation")
	check(not destination.reserve_physics(spec(1,tick0,Vector2.ZERO)).get("accepted",false),"duplicate_transaction_refusal")
	# Exercise the separate experimental slot budget, then cancel every extra
	# preparation before progression. No full-body capacity is changed.
	for tx: int in range(3,33):
		check(destination.reserve_physics(spec(tx,tick0,Vector2(20,20))).get("accepted",false),"bounded_preparation")
	check(not destination.reserve_physics(spec(33,tick0,Vector2(20,20))).get("accepted",false),"separate_slot_capacity")
	for tx: int in range(3,33):
		check(destination.cancel_prepared(tx,1).get("accepted",false),"precommit_resource_retirement")
	check(not destination.install_physics(1,2).get("accepted",false),"stale_generation_refusal")
	var installed: Dictionary = destination.install_physics(1,1)
	var installed_second: Dictionary = destination.install_physics(2,1)
	check(installed.get("accepted",false) and installed_second.get("accepted",false),"actual_resource_installation")
	check(int(installed.get("space_id",0)) == owner._space.get_id(),"actual_same_space")
	check(not destination.install_physics(1,1).get("accepted",false),"duplicate_install_refusal")
	check(not destination.cancel_prepared(1,1).get("accepted",false),"postinstall_cancellation_refusal")
	check(not destination.close_after_owner_retirement().get("accepted",false),"live_owner_disposal_refusal")
	check(not destination.collect_completed().get("accepted",false),"unconsumed_frontier_refusal")
	check(world.get_tick_index() == tick0 and owner._manual_step_count == step0,"preparation_consumes_zero_time")
	var full_rid: int = 0
	for record: Dictionary in owner._material_bodies.values():
		full_rid = record.node.get_rid().get_id()
	var full_contact: bool = false
	var terrain_contact: bool = false
	var moved: bool = false
	var completed: int = 0
	var timings: Array[int] = []
	for interval: int in range(180):
		if not check(destination.validate_before_interval().get("accepted",false),"preinterval_readback"):
			break
		var started: int = Time.get_ticks_usec()
		var advanced: Dictionary = owner.run_material_interval(4)
		timings.append(Time.get_ticks_usec() - started)
		if not check(advanced.get("accepted",false),"existing_owner_interval"):
			print("M5_MICRO_INTERVAL_FAILURE ",JSON.stringify(advanced))
			break
		var observation: Dictionary = destination.collect_completed()
		if not check(observation.get("accepted",false),"completed_readback"):
			break
		completed += 1
		check(world.get_tick_index() == tick0 + completed,"one_native_tick")
		check(owner._manual_step_count == step0 + completed * 4,"single_owner_steps")
		check(owner._material_bodies.size() == 1,"full_roster_unchanged")
		check(census(owner.material_snapshot(),43) == 80,"actual_material_inventory_unchanged")
		for row: Dictionary in observation.rows:
			if int(row.transaction) == 1:
				moved = moved or Vector2(row.transform.origin).distance_to(Vector2(104,150)) > 2.0
				full_contact = full_contact or full_rid in row.contact_resource_ids
			if int(row.transaction) == 2:
				for terrain: Dictionary in owner._material_terrain.values():
					terrain_contact = terrain_contact or terrain.node.get_rid().get_id() in row.contact_resource_ids
		if interval == 0:
			check(not destination.collect_completed().get("accepted",false),"duplicate_completed_frontier_refusal")
	check(completed == 180,"complete_interval_population")
	check(moved,"continued_raw_resource_translation")
	check(full_contact,"actual_full_body_contact")
	check(terrain_contact,"actual_native_terrain_contact")
	var diagnostics: Dictionary = destination.diagnostics()
	owner.shutdown()
	var retired: Dictionary = destination.close_after_owner_retirement()
	check(retired.get("resources_retired",false),"actual_whole_owner_resource_retirement")
	view.free()
	print("M5_MICRO_SAME_SPACE_CONTROL ",JSON.stringify({"case_id":"M5-supp-same-owner-raw-physics-001",
		"ok":failures.is_empty(),"status":"PASS" if failures.is_empty() else "FAIL","checks":checks,"failures":failures,"completed_intervals":completed,
		"actual_full_body_contact":full_contact,"actual_native_terrain_contact":terrain_contact,"translation_observed":moved,
		"installation_expected":{"occupied":[0,0,1,0,0,1,0,2],"mass":4.0,"inertia":25.0 / 6.0,"com":[0.75,1.25],"pose":[104.0,150.0,0.0],"velocity":[0.0,0.0,0.0]},
		"installation_actual":installed.get("physical_evidence",{}),
		"diagnostics":diagnostics,"interval_usec":timings,"resources_retired":retired,
		"scope":"derived same-space physical resources only; actual microfragment material admission NOT_RUN",
		"authoritative_microfragment_cells":0,"G5":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
