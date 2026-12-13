extends SceneTree

# Real native response plus real backend property mutation. A response computed
# for one effective body cannot acquire a later body's mass/COM authority.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const SIZE := Vector2(9, 9)
const MASS := 2.0
const INERTIA := 27.0
const EPS := 0.00002
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []

class FixtureRig extends RefCounted:
	var body: RigidBody2D
	func bodies() -> Array:
		return [body]
	func collision_rects(_part: int) -> Array:
		return [{"center":Vector2.ZERO, "size":Vector2(9, 9)}]


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func movement(body: RigidBody2D) -> Dictionary:
	return {"linear":PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular":PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)}


func specimen(treatment: String, owned: bool, angle: float, initially_frozen: bool = false) -> void:
	var label := "%s/owned%s/angle%.3f/frozen%s" % [treatment, owned, angle, initially_frozen]
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var bodies: Array[RigidBody2D] = []
	var rigs: Array = []
	var definitions: Array = []
	for index: int in range(2):
		var body := RigidBody2D.new()
		body.position = Vector2(50.5 + index * 40, 50.5)
		body.rotation = angle
		body.mass = MASS
		body.inertia = INERTIA
		body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector2(1.25, -0.75)
		body.gravity_scale = 0.0
		body.can_sleep = false
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0
		body.freeze = initially_frozen and index == 0
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = SIZE
		collision.shape = shape
		body.add_child(collision)
		view.add_child(body)
		bodies.append(body)
		var rig := FixtureRig.new()
		rig.body = body
		rigs.append(rig)
		definitions.append({"instance_id":73 + index, "workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}})
	var bridge: RefCounted = Bridge.new()
	bridge.production_owned_requested = owned
	if not check(bridge.initialize(view.world_2d.space, bodies, PackedVector2Array([SIZE, SIZE])) == OK
		and bridge.configure_instances(definitions, rigs, 1) == OK, label + ":actual coherent owner admitted"):
		bridge.shutdown()
		view.free()
		return
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"workbench":true, "extent":Vector2i(128,128), "workers":1,
		"displacement":0.0,"boundary":0.19,"contact":0.0,"cap":3.0}), label + ":native World admitted")
	for index: int in range(2):
		check(native.diagnostic_fill_rect(Vector2i(53 + index * 40, 55), Vector2i.ONE, 3, 7), label + ":native Water contact authored")
	var drives: Array[bool] = [false, false]
	var sample: Dictionary = bridge.pack_sample(drives)
	check(native.prepare_workbench_coupling(sample.states, sample.geometry, sample.bodies, sample.session, sample.epoch, true),
		label + ":actual native response prepared")
	var packet: Dictionary = native.workbench_coupling_results()
	if not check(packet.get("valid", false) and packet.get("rows", []).size() == 2,
		label + ":one response for each coherent body"):
		bridge.shutdown()
		view.free()
		return
	check(Vector2(packet.rows[0].impulse).length() > EPS and Vector2(packet.rows[1].impulse).length() > EPS,
		label + ":both native responses exert measurable impulses")
	var hash_before: String = native.get_physical_state_hash()
	var rid: RID = bodies[0].get_rid()
	match treatment:
		"mass": PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, MASS * 2.0)
		"inertia": PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, INERTIA * 2.0)
		"com": PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, Vector2(-1.25,0.75))
		"static": PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC)
	var primary_before: Dictionary = movement(bodies[0])
	var applied: int = bridge.apply_packet(1, packet)
	var receipt: Dictionary = bridge.last_application.duplicate(true)
	var expected_count: int = 2 if treatment == "unchanged" else 1
	check(applied == expected_count, label + ":only current physical properties receive native delivery")
	if treatment == "unchanged":
		check(not receipt.bodies[0].has("refusal"), label + ":unchanged authority remains admitted")
	else:
		check(receipt.bodies[0].get("refusal") == "mass_properties", label + ":stale properties have explicit refusal")
		check(movement(bodies[0]) == primary_before, label + ":refused response cannot alter linear/angular motion")
	check(not receipt.bodies[1].has("refusal"), label + ":independent unchanged peer remains admitted")
	bridge.step()
	var peer: Dictionary = movement(bodies[1])
	check(Vector2(peer.linear).distance_to(Vector2(packet.rows[1].impulse) / MASS) < EPS
		and absf(float(peer.angular) - float(packet.rows[1].torque) / INERTIA) < EPS,
		label + ":peer's actual linear/angular response remains exact")
	check(native.get_tick_index() == 0 and native.get_physical_state_hash() == hash_before,
		label + ":mechanical refusal cannot mutate native cells or tick authority")
	if treatment != "unchanged":
		# The stale body did not consume its independent sampled authority. Restore
		# the exact original properties and retry through a new mailbox snapshot.
		PhysicsServer2D.body_set_mode(rid, PhysicsServer2D.BODY_MODE_STATIC if initially_frozen else PhysicsServer2D.BODY_MODE_RIGID)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, MASS)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, INERTIA)
		PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, Vector2(1.25,-0.75))
		check(bridge.apply_packet(2, packet) == 1, label + ":refusal preserves unconsumed sample for exact-property retry")
		check(bridge.last_application.bodies[1].get("refusal") == "duplicate", label + ":valid peer is never replayed on retry")
		bridge.step()
		var primary_after: Dictionary = movement(bodies[0])
		if initially_frozen:
			check(primary_after == primary_before, label + ":a restored fixed body cannot fabricate physical motion")
			bodies[0].freeze = false
			var fresh: Dictionary = bridge.pack_sample(drives)
			check(native.prepare_workbench_coupling(fresh.states, fresh.geometry, fresh.bodies, fresh.session, fresh.epoch, true),
				label + ":unfrozen body obtains a new native sample")
			var fresh_packet: Dictionary = native.workbench_coupling_results()
			check(bridge.apply_packet(3, fresh_packet) > 0 and not bridge.last_application.bodies[0].has("refusal"),
				label + ":new dynamic sample admits actual response")
			bridge.step()
			primary_after = movement(bodies[0])
			check(Vector2(primary_after.linear).distance_to(Vector2(fresh_packet.rows[0].impulse) / MASS) < EPS
				and absf(float(primary_after.angular) - float(fresh_packet.rows[0].torque) / INERTIA) < EPS,
				label + ":first unfrozen response uses current authored mass and inertia")
		else:
			check(Vector2(primary_after.linear).distance_to(Vector2(packet.rows[0].impulse) / MASS) < EPS
				and absf(float(primary_after.angular) - float(packet.rows[0].torque) / INERTIA) < EPS,
				label + ":restored properties receive exactly one physical response")
	records.append({"case":label,"applied":applied,"receipt":receipt,"steps":bridge.manual_step_count()})
	bridge.shutdown()
	view.free()


func run() -> void:
	for owned: bool in [false,true]:
		for angle: float in [0.0,PI * 0.5]:
			for treatment: String in ["unchanged","mass","inertia","com","static"]:
				specimen(treatment,owned,angle)
			for treatment: String in ["unchanged","mass","inertia","com"]:
				specimen(treatment,owned,angle,true)
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(), "all native property leases retired")
	print("RAPIER_NATIVE_PROPERTY_FRONTIER ", JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records}))
	quit(0 if failures.is_empty() else 1)
