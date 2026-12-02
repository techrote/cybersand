extends SceneTree

# Extracted single-body fixture using the real Workbench sample/response bridge,
# native displacement/pressure path, and actual Rapier integration. This does
# not claim complete vehicle or thermal-law qualification.
const Bridge = preload("res://scripts/workbench_physics_bridge.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const DAM := "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"
const SIZE := Vector2(9, 9)
const CENTER := Vector2(50.5, 50.5)
const MASS := 2.0
const INERTIA := 27.0
const EPSILON := 0.00001

class FixtureRig extends RefCounted:
	var body: RigidBody2D
	func bodies() -> Array:
		return [body]
	func collision_rects(_part: int) -> Array:
		return [{"center":Vector2.ZERO, "size":Vector2(9, 9)}]

var assertions := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var checked: Dictionary

func _init() -> void:
	call_deferred("run")

func check(value: bool, detail: String) -> bool:
	assertions += 1
	if not value:
		failures.append(detail)
		push_error(detail)
	return value

func specimen(offset: int, displacement: bool, angle: float, treatment: String = "positive") -> Dictionary:
	var label := "%s/offset%d/angle%.3f/%s" % ["displacement" if displacement else "boundary", offset, angle, treatment]
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var body := RigidBody2D.new()
	body.mass = MASS
	body.inertia = INERTIA
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector2.ZERO
	body.position = CENTER - Vector2(0, 20) if displacement else CENTER
	body.rotation = angle
	body.gravity_scale = 0.0
	body.can_sleep = false
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	collider.shape = shape
	body.add_child(collider)
	viewport.add_child(body)
	var owner = Bridge.new()
	var bodies: Array[RigidBody2D] = [body]
	if not check(owner.initialize(viewport.world_2d.space, bodies, PackedVector2Array([SIZE])) == OK, label + " Rapier owner initializes"):
		viewport.free()
		return {}
	var rig := FixtureRig.new()
	rig.body = body
	var definitions: Array = [{"instance_id":42, "workbench_options":{"response":"LA-SELECTIVE", "budget":20.0}}]
	check(owner.configure_instances(definitions, [rig], 1) == OK, label + " Workbench roster admits")
	var initial: Dictionary = owner.pack_sample([false])
	var native = ClassDB.instantiate(&"CyberNativeCellWorld")
	var adapter = ClassDB.instantiate(&"CyberDemoBridge")
	var source := Vector2i(50 + offset, 54 if displacement else 55)
	var options := {"workbench_extent":Vector2i(256, 256), "workbench_response":"LA-SELECTIVE",
		"workbench_sample":initial, "region":PackedInt32Array([0, 0, 256, 256]),
		"intent":"exploratory", "definition_hash":checked.hash, "workbench_worker_threads":1,
		"initial_bodies":PackedFloat32Array([1, body.position.x, body.position.y, angle, 9, 9, 0, 0, 0, MASS, 1])}
	var token: int = adapter.prepare_liquid_world(native,
		PackedInt32Array([source.x, source.y, 1, 1, 3]), checked.transport.packed,
		PackedInt32Array(checked.definition.water_semantics),
		PackedInt32Array([source.x, source.y, 1, 1, 64, 7]), adapter.default_liquid_policy(), options)
	if not check(token > 0 and adapter.commit_liquid_world(native, token), label + " native World commits: " + str(adapter.get_last_error())):
		owner.shutdown()
		viewport.free()
		return {}
	var before: Dictionary = adapter.inspect_material_lab_cell(native, source)
	check(before.material == 3 and before.state_a == 64 and before.state_b == 7, label + " authoritative partial Water tuple admitted")
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(angle, CENTER))
	var sample: Dictionary = owner.pack_sample([false])
	if not check(native.prepare_workbench_coupling(sample.states, sample.geometry, sample.bodies,
		sample.session, sample.epoch, true), label + " actual native response computes"):
		owner.shutdown()
		viewport.free()
		return {}
	var packet: Dictionary = native.workbench_coupling_results()
	if not check(packet.get("valid", false) and packet.get("rows", []).size() == 1, label + " response has one admitted body"):
		owner.shutdown()
		viewport.free()
		return {}
	var row: Dictionary = packet.rows[0]
	var impulse: Vector2 = row.impulse
	var contact_point := Vector2(source.x + 0.5, source.y + 0.5)
	var expected_torque: float = (contact_point - CENTER).cross(impulse)
	check(absf(impulse.x) < EPSILON and impulse.y < -EPSILON and impulse.length() < 3.0, label + " nonzero bounded native reaction")
	check(Vector2(row.correction) == Vector2.ZERO and row.event_torque == 0.0 and row.passive_torque == 0.0,
		label + " isolated displacement/pressure wrench")
	check(absf(float(row.torque) - expected_torque) < EPSILON, label + " native torque preserves actual cell application point")
	var tuple_count := 0
	var quantity := 0
	var destination := Vector2i(-1, -1)
	for y: int in range(42, 61):
		for x: int in range(42, 61):
			var cell: Dictionary = adapter.inspect_material_lab_cell(native, Vector2i(x, y))
			if cell.material != 3: continue
			tuple_count += 1
			quantity += int(cell.state_a)
			destination = Vector2i(x, y)
			check(cell.state_a == before.state_a and cell.state_b == before.state_b
				and cell.stored_temperature_raw == before.stored_temperature_raw,
				label + " relocation preserves quantity, state bytes and stored temperature")
	check(tuple_count == 1 and quantity == 64, label + " native material has exactly one owner and exact quantity")
	# Quarter-turn float rounding can move ceil(penetration) from one to two
	# cells. Both are existing bounded ejection outcomes, with unchanged bytes.
	check(destination.x == source.x and destination.y >= 55 and destination.y <= (56 if displacement else 55),
		label + " native destination stays within bounded face displacement")
	if displacement:
		check(adapter.inspect_material_lab_cell(native, source).material == 0, label + " relocated source relinquishes material")
	check(native.get_tick_index() == 0, label + " contact preparation does not advance native time")
	var native_hash: String = native.get_physical_state_hash()
	if treatment == "drop_torque":
		packet.rows[0].torque = 0.0
	elif treatment == "mirror_torque":
		packet.rows[0].torque = -expected_torque
	check(owner.apply_packet(1, packet) == 1, label + " actual Workbench delivery applies one nonzero response")
	check(owner.apply_packet(2, packet) == 0, label + " repeated native sample cannot deliver twice")
	owner.step()
	var actual_velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var actual_omega: float = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	check(actual_velocity.distance_to(impulse / MASS) < EPSILON, label + " actual Rapier linear response matches impulse/mass")
	var angular_matches := absf(actual_omega - expected_torque / INERTIA) < EPSILON
	check(angular_matches if treatment == "positive" else not angular_matches,
		label + " actual Rapier angular oracle " + ("passes" if treatment == "positive" else "detects deliberate loss"))
	check(native.get_physical_state_hash() == native_hash, label + " physical delivery does not mutate native material ownership")
	var record := {"label":label, "offset":offset, "angle":angle, "impulse":[impulse.x, impulse.y],
		"native_torque":row.torque, "expected_torque":expected_torque, "actual_omega":actual_omega,
		"angular_matches":angular_matches, "treatment":treatment, "displaced":row.displaced,
		"source":[source.x, source.y], "destination":[destination.x, destination.y], "quantity":quantity}
	owner.shutdown()
	viewport.free()
	return record

func run() -> void:
	checked = Contract.validate(Contract.parse(FileAccess.get_file_as_string(DAM)).definition)
	for displacement: bool in [false, true]:
		for angle: float in [0.0, PI / 2.0, -PI / 2.0]:
			var triplet: Array[Dictionary] = []
			for offset: int in [-3, 0, 3]:
				var row: Dictionary = specimen(offset, displacement, angle)
				if not row.is_empty():
					records.append(row)
					triplet.append(row)
			if triplet.size() == 3:
				check(absf(float(triplet[0].expected_torque) / float(triplet[0].impulse[1])
					+ float(triplet[2].expected_torque) / float(triplet[2].impulse[1])) < EPSILON,
					"mirrored material footprints have opposite equal moment arms")
				check(absf(float(triplet[1].actual_omega)) < EPSILON, "centred material response has zero angular motion")
	for treatment: String in ["drop_torque", "mirror_torque"]:
		var row: Dictionary = specimen(3, true, 0.0, treatment)
		if not row.is_empty(): records.append(row)
	print("RAPIER_NATIVE_APPLICATION_POINTS ", JSON.stringify({"ok":failures.is_empty(),
		"assertions":assertions, "failures":failures, "specimens":records,
		"engine":Engine.get_version_info(), "platform":OS.get_name(),
		"test_sha256":FileAccess.get_sha256("res://tests/test_rapier_native_application_points.gd")}))
	quit(0 if failures.is_empty() else 1)
