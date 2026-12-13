extends SceneTree

# Extracted shared native/Workbench lifecycle contract, not an ObjectShard or
# vehicle integration. Native cells stay native; mechanical cohorts are prepared
# in separate inactive spaces. Retained cell replacement resets native time.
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

func cohort(epoch: int, mode: int) -> Dictionary:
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
		body.center_of_mass = Vector2(0.25, -0.25) if slot == 0 else Vector2(-0.25, 0.25)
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

func payload() -> Array:
	var result: Array = []
	for y: int in 96:
		for x: int in 96:
			var cell: Dictionary = adapter.inspect_material_lab_cell(native, Vector2i(x,y))
			if int(cell.material) != 0 or int(cell.stored_temperature_raw) != 200:
				result.append([x,y,int(cell.material),int(cell.state_a),int(cell.state_b),int(cell.stored_temperature_raw)])
	var water: Dictionary = native.water_experiment_observation(Vector2i.ZERO, Vector2i(256,256))
	var scanned_water: int = 0
	for row: Array in result:
		if row[2] == 3: scanned_water += int(row[3])
	check(water.water_integer == 161 and scanned_water == 161, "full native Water quantity and inspected custody close exactly")
	check(result.filter(func(row: Array) -> bool: return row[2] == 1).size() == 1
		and result.filter(func(row: Array) -> bool: return row[2] == 2).size() == 4, "solid and granular inventory remain exact")
	return result

func physical(value: Dictionary) -> Array:
	var rows: Array = []
	for body: RigidBody2D in value.bodies:
		var rid: RID = body.get_rid()
		rows.append([PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)])
	return rows

func frontier(value: Dictionary, response: bool, material: bool) -> Dictionary:
	return {"generation":value.owner.generation(),"physics_step":value.owner.manual_step_count(),
		"native_tick":native.get_tick_index(),"native_pending":false,"response_pending":response,
		"material_pending":material,"replacing":false}

func publication(sample: Dictionary, expected: Dictionary) -> void:
	var before: String = native.get_physical_state_hash()
	var tick: int = native.get_tick_index()
	for treatment: String in ["positive","wrong_origin","wrong_com","wrong_proxy"]:
		var consumed: Dictionary = sample.duplicate(true)
		match treatment:
			"wrong_origin": consumed.display_poses[0].origin += Vector2(1,0)
			"wrong_com": consumed.bodies[0].local_com += Vector2(0.5,0)
			"wrong_proxy": consumed.geometry[0] += 0.25
		var thread := Thread.new()
		check(thread.start(Callable(publication_worker,"collect_consumed").bind(consumed)) == OK,
			"native publication worker starts for " + treatment)
		var collected: Dictionary = thread.wait_to_finish()
		check(collected.thread != OS.get_main_thread_id() and collected.packet == expected,
			"actual worker reads the unchanged completed native response")
		if treatment == "positive":
			check(collected.display.get("instances",{}).size() == sample.bodies.size(),
				"completed native response publishes every body-origin display pose")
			for slot: int in sample.bodies.size():
				var row: Dictionary = collected.display.get("instances",{}).get(sample.bodies[slot].instance_id,{})
				check(row.get("pose") == sample.display_poses[slot]
					and row.get("generation") == sample.bodies[slot].generation,
					"detached published pose exactly matches its consumed physical member")
		else:
			check(collected.display.is_empty(), "worker refuses mismatched consumed " + treatment)
	check(native.get_physical_state_hash() == before and native.get_tick_index() == tick,
		"all positive and negative publication reads preserve native state and time")

func deliver(value: Dictionary, previous_packet: Dictionary) -> Dictionary:
	var sample: Dictionary = value.owner.pack_sample(value.drives)
	check(native.prepare_workbench_coupling(sample.states,sample.geometry,sample.bodies,sample.session,sample.epoch,true),
		"current cohort prepares actual native overlap/reaction")
	var packet: Dictionary = native.workbench_coupling_results()
	check(packet.get("valid",false) and packet.rows.size() == value.bodies.size(), "one actual native row per current coherent body")
	publication(sample,packet)
	if owned:
		check(value.owner.capture_frontier(frontier(value,true,false)).reason == "response_pending",
			"actual retained response blocks complete capture")
	if not previous_packet.is_empty():
		var before: Array = physical(value)
		sequence += 1
		check(value.owner.apply_packet(sequence,previous_packet) == 0 and value.owner.last_application.refusal == "owner_or_response",
			"retired native epoch/session cannot deliver to replacement body IDs")
		check(physical(value) == before, "stale response changes no actual body state")
	sequence += 1
	value.owner.apply_packet(sequence,packet)
	check(value.owner.last_application.accepted and value.owner.last_application.bodies.all(
		func(row: Dictionary) -> bool: return not row.has("refusal")), "fresh current response accepted for every current body")
	var delivered: Array = physical(value)
	sequence += 1
	check(value.owner.apply_packet(sequence,packet) == 0 and physical(value) == delivered,
		"duplicate native sample cannot repeat any physical effect")
	var tick: int = value.owner.manual_step_count()
	value.owner.step()
	check(value.owner.manual_step_count() == tick + 1, "one admitted mechanical step completes")
	if owned: check(value.owner.capture_frontier(frontier(value,false,false)).ok, "acknowledged completed turn admits capture frontier")
	check(native.simulation_tick(), "actual native material tick completes")
	payload()
	return packet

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
	owned = OS.get_cmdline_user_args().has("--rapier-production-owned")
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	native = ClassDB.instantiate(&"CyberNativeCellWorld")
	adapter = ClassDB.instantiate(&"CyberDemoBridge")
	publication_worker = PublicationWorker.new()
	publication_worker._world = native
	var current: Dictionary = cohort(1,0)
	check(native.diagnostic_reset({"workbench":true,"extent":Vector2i(256,256),"workers":1}),
		"actual native diagnostic World admits isolated publication control")
	var first_sample: Dictionary = current.owner.pack_sample(current.drives)
	check(native.prepare_workbench_coupling(first_sample.states,first_sample.geometry,first_sample.bodies,
		first_sample.session,first_sample.epoch,true), "isolated native publication specimen admits custom COM")
	publication(first_sample,native.workbench_coupling_results())
	var token: int = prepare(current,false)
	if not check(token > 0 and adapter.commit_liquid_world(native,token), "initial exact partial-material World commits: " + str(adapter.get_last_error())):
		retire(current); finish(); return
	var previous_packet: Dictionary = deliver(current,{})
	for cycle: int in 12:
		var candidate: Dictionary = cohort(cycle + 2, (cycle + 1) % 3)
		var before: Array = payload()
		var before_physics: Array = physical(current)
		var before_hash: String = native.get_physical_state_hash()
		var before_generation: int = native.get_liquid_policy_session_generation()
		for invalid: String in ["geometry","origin","com","missing_com"]:
			check(prepare(candidate,true,invalid) == 0, "invalid replacement " + invalid + " refuses before native activation")
			check(native.get_physical_state_hash() == before_hash and physical(current) == before_physics,
				"invalid " + invalid + " preparation preserves both live owners")
		token = prepare(candidate,true)
		if not check(token > 0, "changed geometry/body roster prepares privately: " + str(adapter.get_last_error())):
			retire(candidate); break
		check(native.get_physical_state_hash() == before_hash and native.get_liquid_policy_session_generation() == before_generation
			and physical(current) == before_physics, "successful private preparation preserves the playable source")
		if owned:
			check(current.owner.capture_frontier(frontier(current,false,true)).reason == "material_pending",
				"actual prepared native transfer blocks complete capture")
		if cycle == 0:
			# An ordinary native tick after preparation changes the true source.
			check(native.simulation_tick(), "explicit source mutation advances real native state")
			var changed_hash: String = native.get_physical_state_hash()
			before = payload()
			check(not adapter.commit_liquid_world(native,token) and native.get_physical_state_hash() == changed_hash
				and physical(current) == before_physics, "stale prepared transfer refuses and preserves newer native source plus old mechanics")
			check(not adapter.commit_liquid_world(native,token), "refused preparation token is single-use")
			token = prepare(candidate,true)
			check(token > 0, "fresh private preparation recovers after stale refusal")
		if cycle % 3 == 1:
			adapter.discard_liquid_world(native,token)
			check(not adapter.commit_liquid_world(native,token) and payload() == before, "explicit preparation retirement preserves exact cell payload")
			token = prepare(candidate,true)
			check(token > 0, "retired candidate token can be rebuilt from current source")
		check(adapter.commit_liquid_world(native,token), "fresh prepared native/coherent roster activates")
		check(native.get_liquid_policy_session_generation() == before_generation + 1 and payload() == before,
			"activation advances native generation and preserves every admitted material/state/temperature byte")
		var new_hash: String = native.get_physical_state_hash()
		check(not adapter.commit_liquid_world(native,token) and native.get_physical_state_hash() == new_hash,
			"duplicate activation cannot replace the new native World")
		var old_session: int = current.owner._session
		retire(current)
		current = candidate
		check(current.owner._session != old_session, "new native/coherent admission fences reused logical body IDs")
		previous_packet = deliver(current,previous_packet)
		records.append({"cycle":cycle,"mode":current.mode,"native_generation":native.get_liquid_policy_session_generation(),
			"session":current.owner._session,"bodies":current.bodies.size(),"native_tick":native.get_tick_index(),
			"manual_steps":current.owner.manual_step_count(),"payload_sha256":JSON.stringify(payload()).sha256_text()})
	retire(current)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(), "all final shared-space leases retire")
	check(records.size() == 12, "all repeated hull/compound/fragment replacements complete")
	finish()

func finish() -> void:
	print("RAPIER_NATIVE_REPLACEMENT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,"owned":owned,
		"records":records,"retired_rows":retired_rows,"temperature_scope":"exact stored bytes; ambient fixture, no heat-law proof",
		"worker_scope":"production collection on worker thread; ordinary scheduler qualification is separate",
		"scope":"extracted shared native/Workbench lifecycle; cell-retaining reset, not full coupled save or ObjectShard integration"}))
	quit(0 if failures.is_empty() else 1)
