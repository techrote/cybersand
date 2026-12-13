extends "res://tests/test_rapier_native_property_frontier.gd"

# Native authority sampled in one World cannot follow a reparented body into
# another World. Same-World parenting remains a supported positive control.
func create_body(view: SubViewport, position: Vector2) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position
	body.mass = MASS
	body.inertia = INERTIA
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.gravity_scale = 0.0
	body.can_sleep = false
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	collision.shape = shape
	body.add_child(collision)
	view.add_child(body)
	return body


func create_bridge(view: SubViewport, bodies: Array[RigidBody2D], owned: bool, epoch: int) -> RefCounted:
	var bridge: RefCounted = Bridge.new()
	bridge.production_owned_requested = owned
	var sizes := PackedVector2Array()
	var definitions: Array = []
	var rigs: Array = []
	for index: int in range(bodies.size()):
		sizes.append(SIZE)
		definitions.append({"instance_id":73 + index, "workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}})
		var rig := FixtureRig.new()
		rig.body = bodies[index]
		rigs.append(rig)
	check(bridge.initialize(view.world_2d.space, bodies, sizes) == OK, "actual owner initializes")
	check(bridge.configure_instances(definitions, rigs, epoch) == OK, "actual native roster admits")
	return bridge


func response(bridge: RefCounted, count: int) -> Dictionary:
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"workbench":true, "extent":Vector2i(128,128), "workers":1,
		"displacement":0.0, "boundary":0.19, "contact":0.0, "cap":3.0}), "native World initializes")
	var drives: Array[bool] = []
	for index: int in range(count):
		drives.append(false)
		check(native.diagnostic_fill_rect(Vector2i(53 + index * 40,55), Vector2i.ONE,3,7), "actual native Water contact")
	var sample: Dictionary = bridge.pack_sample(drives)
	check(not sample.is_empty(), "live member sample admitted")
	if sample.is_empty(): return {}
	check(native.prepare_workbench_coupling(sample.states, sample.geometry, sample.bodies,
		sample.session, sample.epoch,true), "native response prepared")
	var packet: Dictionary = native.workbench_coupling_results()
	check(packet.get("valid",false) and packet.get("rows",[]).size() == count, "one actual row per member")
	for row: Dictionary in packet.get("rows",[]):
		check(Vector2(row.impulse).length() > EPS, "actual native response has measurable impulse")
	return {"native":native, "packet":packet}


func space_specimen(owned: bool, foreign: bool) -> void:
	var label := "owned%s/foreign%s" % [owned, foreign]
	var source := SubViewport.new()
	source.world_2d = World2D.new()
	root.add_child(source)
	PhysicsServer2D.space_set_active(source.world_2d.space,false)
	var target := SubViewport.new()
	target.world_2d = World2D.new()
	root.add_child(target)
	PhysicsServer2D.space_set_active(target.world_2d.space,false)
	var bodies: Array[RigidBody2D] = [create_body(source,Vector2(50.5,50.5)),create_body(source,Vector2(90.5,50.5))]
	var old: RefCounted = create_bridge(source,bodies,owned,1)
	var result: Dictionary = response(old,2)
	if result.is_empty():
		old.shutdown()
		source.free()
		target.free()
		return
	var native = result.native
	var packet: Dictionary = result.packet
	var native_before: String = native.get_physical_state_hash()
	var holder := Node2D.new()
	source.add_child(holder)
	bodies[0].reparent(target if foreign else holder)
	check(PhysicsServer2D.body_get_space(bodies[0].get_rid()) ==
		(target.world_2d.space if foreign else source.world_2d.space), label + ": actual World membership changed or retained")
	var primary_before: Dictionary = movement(bodies[0])
	var peer_before: Dictionary = movement(bodies[1])
	var drives: Array[bool] = [false,false]
	var later: Dictionary = old.pack_sample(drives)
	check(later.is_empty() == foreign, label + ": foreign member cannot grant a new sample")
	var applied: int = old.apply_packet(1,packet)
	var receipt: Dictionary = old.last_application.duplicate(true)
	var primary_after: Dictionary = movement(bodies[0])
	var peer_after: Dictionary = movement(bodies[1])
	if foreign:
		check(applied == 0 and not receipt.accepted and receipt.refusal == "retired_body",
			label + ": old owner explicitly refuses departed membership")
		check(movement(bodies[0]) == primary_before and movement(bodies[1]) == peer_before,
			label + ": entire stale batch refuses before either member is changed")
		check(old._last_snapshot == -1 and old._accepted_samples == PackedInt64Array([-1,-1]),
			label + ": refused ownership does not spend mailbox or sample authority")
		var successor_bodies: Array[RigidBody2D] = [bodies[0]]
		var successor: RefCounted = create_bridge(target,successor_bodies,owned,2)
		var successor_before: Dictionary = movement(bodies[0])
		old.shutdown()
		source.free()
		check(successor.is_initialized() and movement(bodies[0]) == successor_before,
			label + ": retiring former World preserves successor custody")
		check(old.apply_packet(2,packet) == 0 and movement(bodies[0]) == successor_before,
			label + ": fully retired old owner cannot deliver a later packet")
		var fresh: Dictionary = response(successor,1)
		if not fresh.is_empty():
			check(successor.apply_packet(1,fresh.packet) == 1, label + ": new World admits fresh native response")
			successor.step()
			check(successor.manual_step_count() == 1 and
				Vector2(movement(bodies[0]).linear).distance_to(Vector2(successor_before.linear) +
				Vector2(fresh.packet.rows[0].impulse) / MASS) < EPS,
				label + ": successor continues through actual physical response")
		successor.shutdown()
	else:
		check(applied == 2 and receipt.accepted, label + ": same-World parent change retains native authority")
		old.step()
		check(old.manual_step_count() == 1 and Vector2(movement(bodies[0]).linear).length() > EPS,
			label + ": same-World parent change continues mechanical activity")
		old.shutdown()
		source.free()
	check(native.get_tick_index() == 0 and native.get_physical_state_hash() == native_before,
		label + ": mechanical delivery or refusal preserves native material")
	records.append({"case":label,"applied":applied,"receipt":receipt,"sample_refused":later.is_empty(),
		"primary_before":primary_before,"primary_after":primary_after,
		"peer_before":peer_before,"peer_after":peer_after})
	target.free()


func run() -> void:
	for owned: bool in [false,true]:
		for foreign: bool in [false,true]:
			space_specimen(owned,foreign)
	await process_frame
	check((get_meta(Bridge.LEASES_META,{}) as Dictionary).is_empty(), "all old and successor World leases retire")
	print("RAPIER_NATIVE_SPACE_AUTHORITY ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records}))
	quit(0 if failures.is_empty() else 1)
