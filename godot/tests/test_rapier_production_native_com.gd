extends SceneTree

# A native cell reaction must produce the same coherent-body wrench when an
# symmetric empty occupancy proxies are present. Rotation and authored nonzero COM
# distinguish cell, proxy-centre and body-origin mistakes mechanically.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const CENTER := Vector2(50.5, 50.5)
const SIZE := Vector2(9, 9)
const MASS := 2.0
const INERTIA := 27.0
const EPS := 0.00002
var checks: int = 0
var failures: Array[String] = []
var records: Array[Dictionary] = []

class FixtureRig extends RefCounted:
	var body: RigidBody2D
	var compound: bool = false
	func bodies() -> Array:
		return [body]
	func collision_rects(_part: int) -> Array:
		var result: Array = [{"center":Vector2.ZERO, "size":Vector2(9, 9)}]
		if compound:
			result.append({"center":Vector2(12, 0), "size":Vector2(3, 3)})
			result.append({"center":Vector2(-12, 0), "size":Vector2(3, 3)})
		return result


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> bool:
	checks += 1
	if not condition:
		failures.append(label)
	return condition


func specimen(angle: float, local_com: Vector2, offset: int, compound: bool, owned: bool, drop_torque: bool = false) -> Dictionary:
	var label := "angle%.3f/com%s/offset%d/compound%s/owned%s/drop%s" % [angle, local_com, offset, compound, owned, drop_torque]
	var view := SubViewport.new()
	view.world_2d = World2D.new()
	root.add_child(view)
	PhysicsServer2D.space_set_active(view.world_2d.space, false)
	var body := RigidBody2D.new()
	body.position = CENTER
	body.rotation = angle
	body.mass = MASS
	body.inertia = INERTIA
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = local_com
	body.gravity_scale = 0.0
	body.can_sleep = false
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var rig := FixtureRig.new()
	rig.body = body
	rig.compound = compound
	for rectangle: Dictionary in rig.collision_rects(0):
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rectangle.size
		collision.shape = shape
		collision.position = rectangle.center
		body.add_child(collision)
	view.add_child(body)
	var bridge = Bridge.new()
	bridge.production_owned_requested = owned
	var bodies: Array[RigidBody2D] = [body]
	if not check(bridge.initialize(view.world_2d.space, bodies, PackedVector2Array([SIZE])) == OK, label + ":owner admitted"):
		view.free()
		return {}
	if not check(bridge.configure_instances([{"instance_id":73, "workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}}], [rig], 1) == OK, label + ":coherent roster admitted"):
		bridge.shutdown()
		view.free()
		return {}
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	check(native.diagnostic_reset({"workbench":true, "extent":Vector2i(128, 128), "workers":1,
		"displacement":0.0, "boundary":0.19, "contact":0.0, "cap":3.0}), label + ":native World admitted")
	var source := Vector2i(50 + offset, 55)
	check(native.diagnostic_fill_rect(source, Vector2i.ONE, 3, 7), label + ":single Water cell admitted")
	var sampled: Dictionary = bridge.pack_sample([false])
	check(native.prepare_workbench_coupling(sampled.states, sampled.geometry, sampled.bodies, sampled.session, sampled.epoch, true), label + ":native reaction prepared")
	var packet: Dictionary = native.workbench_coupling_results()
	if not check(packet.get("valid", false) and packet.get("rows", []).size() == 1, label + ":one coherent response"):
		bridge.shutdown()
		view.free()
		return {}
	var row: Dictionary = packet.rows[0]
	var expected_com: Vector2 = Transform2D(angle, CENTER) * local_com
	var contact_point := Vector2(source.x + 0.5, source.y + 0.5)
	var impulse: Vector2 = row.impulse
	var expected_torque: float = (contact_point - expected_com).cross(impulse)
	check(Vector2(row.com).distance_to(expected_com) < EPS, label + ":sampled authored world COM")
	check(int(row.proxy_count) == (3 if compound else 1), label + ":actual proxy topology")
	check(impulse.y < -EPS and absf(impulse.x) < EPS and impulse.length() < 3.0, label + ":nonzero unclipped reaction")
	check(row.event_torque == 0.0 and row.passive_torque == 0.0 and Vector2(row.correction) == Vector2.ZERO, label + ":isolated native reaction")
	check(absf(float(row.torque) - expected_torque) < EPS, label + ":point-to-COM moment rebased exactly once")
	var material_hash: String = native.get_physical_state_hash()
	if drop_torque:
		packet.rows[0].torque = 0.0
	check(bridge.apply_packet(1, packet) == 1, label + ":reaction applied")
	check(bridge.apply_packet(2, packet) == 0, label + ":duplicate delivery refused")
	bridge.step()
	var actual_linear: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var actual_angular: float = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	check(actual_linear.distance_to(impulse / MASS) < EPS, label + ":actual linear momentum")
	var angular_matches: bool = absf(actual_angular - expected_torque / INERTIA) < EPS
	check(not angular_matches if drop_torque else angular_matches, label + ":actual angular momentum or deliberate-loss detection")
	check(native.get_tick_index() == 0 and native.get_physical_state_hash() == material_hash, label + ":delivery does not advance or mutate native matter")
	var result := {"label":label, "impulse":impulse, "expected_com":expected_com, "reported_com":row.com,
		"expected_torque":expected_torque, "reported_torque":row.torque, "actual_angular":actual_angular,
		"compound":compound, "owned":owned, "drop_torque":drop_torque}
	bridge.shutdown()
	view.free()
	return result


func run() -> void:
	for owned: bool in [false, true]:
		for angle: float in [0.0, PI * 0.5]:
			for com: Vector2 in [Vector2.ZERO, Vector2(1.25, -0.75), Vector2(-1.25, 0.75)]:
				for offset: int in [-3, 3]:
					var single: Dictionary = specimen(angle, com, offset, false, owned)
					var compound: Dictionary = specimen(angle, com, offset, true, owned)
					if not single.is_empty() and not compound.is_empty():
						check(Vector2(single.impulse).distance_to(compound.impulse) < EPS and absf(float(single.reported_torque) - float(compound.reported_torque)) < EPS,
							"empty secondary proxies neither duplicate force nor change coherent torque")
					records.append(single)
					records.append(compound)
		records.append(specimen(PI * 0.5, Vector2(1.25, -0.75), 3, true, owned, true))
	check((get_meta(&"_cybersand_physics_space_leases_v1", {}) as Dictionary).is_empty(), "all test leases retired")
	print("RAPIER_PRODUCTION_NATIVE_COM_TEST ", JSON.stringify({"ok":failures.is_empty(), "checks":checks, "failures":failures, "records":records}))
	quit(0 if failures.is_empty() else 1)
